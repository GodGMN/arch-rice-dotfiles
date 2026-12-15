import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: root

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string time: clock.date.toLocaleString(Qt.locale(), "HH:mm")
    readonly property string date: clock.date.toLocaleString(Qt.locale(), "d MMMM yyyy")
    readonly property string dayName: clock.date.toLocaleString(Qt.locale(), "dddd")

    // Named once here and read by LevelsPanel's stream filter, so the tag and
    // the thing filtering on it cannot drift apart.
    readonly property string feedbackStreamName: "hyperion-osd"

    property int volumePercent: 0
    property bool volumeMuted: false
    property int brightnessPercent: 0

    property string networkSsid: ""
    property int networkSignal: 0
    readonly property bool networkOnline: networkSsid.length > 0

    property bool wifiEnabled: true
    property var networkList: []
    property var vpnList: []
    property bool networkBusy: false
    // What we were trying to do, kept only so a failure can say so.
    property string networkIntent: ""

    // Quiet hours: everything is still recorded, only the interruption stops.
    // A duration is the honest form of this — "quiet forever" is how you miss
    // things a week later — so the untimed case is only there when chosen.
    property bool doNotDisturb: false
    property double quietUntil: 0
    // Which preset was picked, purely so the quiet menu can tick its own row.
    property int quietFor: -1
    // The bar's bell asks for the quiet menu with a right-click; the centre
    // answers it.
    signal quietMenuRequested()

    readonly property string quietRemaining: {
        if (!doNotDisturb) return "";
        if (quietUntil <= 0) return "until reboot";
        const minutes = Math.ceil((quietUntil - quietTick.now) / 60000);
        if (minutes <= 0) return "";
        if (minutes < 60) return minutes + "m left";
        return Math.floor(minutes / 60) + "h " + (minutes % 60) + "m left";
    }

    function setQuiet(minutes) {
        doNotDisturb = true;
        quietFor = minutes;
        quietUntil = minutes > 0 ? Date.now() + minutes * 60000 : 0;
    }

    function clearQuiet() {
        doNotDisturb = false;
        quietUntil = 0;
        quietFor = -1;
    }

    Timer {
        id: quietTick
        property double now: Date.now()
        interval: 20000
        running: root.doNotDisturb && root.quietUntil > 0
        repeat: true
        onTriggered: {
            now = Date.now();
            if (root.quietUntil > 0 && now >= root.quietUntil) root.clearQuiet();
        }
    }

    // The idle daemon's two persisted choices, read back from it rather than
    // guessed so they survive restarts of either process: stayAwake keeps the
    // screens on (and blocks idle suspend); autoLock locks after 5 min idle.
    property bool stayAwake: false
    property bool autoLock: true

    readonly property string idlePath: "/home/sergio/.config/quickshell-idle"

    property string cpu: "--"
    property string memory: "--"
    property int cpuPercent: 0
    property int memoryPercent: 0
    property string memoryDetail: ""
    property real memoryUsedGb: 0
    property real memoryTotalGb: 0
    property int diskPercent: 0
    property string diskDetail: ""
    property string uptime: ""
    property string loadAverage: ""
    property string batteryStatus: ""
    // Two physical cells; the headline number is the energy-weighted
    // aggregate, not an average of the two percentages.
    property int batteryInternal: -1
    property int batteryExternal: -1
    property int batteryPercent: -1
    // Values are in micro watt-hours / micro watts, matching power_supply.
    property var batteryCells: []
    property real batteryEnergyNow: -1
    property real batteryEnergyFull: -1
    property real batteryPower: -1
    property int batteryTimeSeconds: -1
    property var batteryHistory: []
    // Processor load, one sample per metrics tick (2.5 s): ten minutes.
    property var cpuHistory: []
    property var batteryChargeHistory: []
    // A ten-minute EMA is steady enough to be useful while still following a
    // real change in workload. The timestamp prevents yesterday's workload
    // from becoming today's estimate after a long shutdown.
    property real batteryPowerBaseline: -1
    property int batteryBaselineSamples: 0
    readonly property string batteryBaselinePath: "/home/sergio/.cache/quickshell/battery-power-baseline"
    property bool acOnline: false
    property string batteryPreferredProfile: "balanced"
    property bool powerProfilePreferenceLoaded: false
    property bool batteryObserved: false
    property bool powerPolicyInitialized: false
    property bool lowBatteryOverride: false
    property int brightnessBeforeLowBattery: -1
    readonly property string powerProfilePath: "/home/sergio/.cache/quickshell/battery-power-profile"
    // Plugged in is not the same as charging: a full battery on AC reports
    // "Not charging", and the bar should not claim otherwise.
    readonly property bool batteryCharging: batteryStatus === "Charging"

    function batteryEnergyText(value) {
        return value >= 0 ? (value / 1000000).toFixed(1) + " Wh" : "--";
    }

    function batteryTimeText(seconds) {
        if (seconds < 0) return "calculating";
        const minutes = Math.max(1, Math.round(seconds / 60));
        return Math.floor(minutes / 60) + "h " + (minutes % 60) + "m";
    }

    function batteryRuntimeText() {
        if (batteryCharging)
            return batteryTimeSeconds >= 0
                ? batteryTimeText(batteryTimeSeconds) + " to full" : "calculating charge time";
        const power = batteryPowerBaseline;
        if (power <= 0 || batteryEnergyNow < 0 || batteryEnergyFull < 0) return "";
        const energy = batteryEnergyNow / 1000000;
        const seconds = Math.floor(energy * 3600 / power);
        return batteryTimeText(seconds) + " left";
    }

    function addBatterySample(watts) {
        if (watts <= 0 || (batteryStatus !== "Charging" && batteryStatus !== "Discharging")) return;
        const samples = (batteryCharging ? batteryChargeHistory : batteryHistory).slice();
        samples.push(watts);
        if (samples.length > 72) samples.shift();
        if (batteryCharging) {
            batteryChargeHistory = samples;
            return;
        }
        batteryHistory = samples;
        const alpha = 1 - Math.exp(-2.5 / 600);
        batteryPowerBaseline = batteryPowerBaseline > 0
            ? batteryPowerBaseline + alpha * (watts - batteryPowerBaseline) : watts;
        batteryBaselineSamples++;
    }

    function setPowerProfile(profile, rememberOnBattery) {
        if (profile !== "performance" && profile !== "balanced" && profile !== "power-saver") return;
        if (rememberOnBattery && !acOnline && !lowBatteryOverride) {
            batteryPreferredProfile = profile;
            if (!powerProfileSave.running) {
                powerProfileSave.command = ["sh", "-c",
                    "mkdir -p /home/sergio/.cache/quickshell; printf '%s\\n' \"$1\" > /home/sergio/.cache/quickshell/battery-power-profile",
                    "quickshell", profile];
                powerProfileSave.running = true;
            }
        }
        if (powerProfileWrite.running) return;
        powerProfileWrite.command = ["busctl", "--system", "call",
            "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles",
            "org.freedesktop.DBus.Properties", "Set", "ssv",
            "net.hadess.PowerProfiles", "ActiveProfile", "s", profile];
        powerProfileWrite.running = true;
    }

    function updatePowerPolicy(previousAc) {
        if (!batteryObserved || !powerProfilePreferenceLoaded) return;

        if (!acOnline && batteryPercent >= 0 && batteryPercent <= 15) {
            if (!lowBatteryOverride) {
                lowBatteryOverride = true;
                brightnessBeforeLowBattery = brightnessPercent;
                if (brightnessPercent > 25) setBrightness(25);
                setPowerProfile("power-saver", false);
            }
            return;
        }

        if (lowBatteryOverride) {
            if (!acOnline && batteryPercent < 20) return;
            lowBatteryOverride = false;
            if (brightnessBeforeLowBattery > 25 && brightnessPercent === 25)
                setBrightness(brightnessBeforeLowBattery);
            brightnessBeforeLowBattery = -1;
            setPowerProfile(acOnline ? "performance" : batteryPreferredProfile, false);
            powerPolicyInitialized = true;
            return;
        }

        if (!powerPolicyInitialized || previousAc !== acOnline) {
            setPowerProfile(acOnline ? "performance" : batteryPreferredProfile, false);
            powerPolicyInitialized = true;
        }
    }

    property string capsLockState: ""
    property int keyboardBrightnessLevel: -1

    property string osdKind: ""
    property string osdValue: ""
    property string osdIcon: ""
    property int osdPercent: 0
    property bool osdVisible: false

    // ---- Toasts ---------------------------------------------------------
    // On-screen toasts, newest first, as {notification, createdAt, expiresAt}
    // entries. The deadline is fixed when the toast arrives so it survives the
    // entry shifting between stack slots, and a toast clearing never dismisses
    // the notification — that is the centre's job. createdAt lets the toast
    // draw its drain line from the same clock.
    property var toastEntries: []
    property int toastLimit: 3
    property var mutedNotificationApps: ({})
    property bool notificationMuteSavePending: false
    readonly property string notificationMutePath: "/home/sergio/.local/state/quickshell/muted-notification-apps.json"

    // How long a toast stays up. expireTimeout is the client's request in ms
    // (0 = stay until dismissed, negative/unset = server's choice). Without
    // the floor everything would flash by — notify-send's implicit request
    // is 5s — so short asks are raised instead of honored.
    function toastDurationFor(notification) {
        const critical = notification.urgency === NotificationUrgency.Critical;
        const floor = critical ? 10000 : 6000;
        const standard = critical ? 15000
            : notification.urgency === NotificationUrgency.Low ? 6000 : 8000;
        const requested = notification.expireTimeout;
        if (requested === 0) return Infinity;
        return Math.max(requested > 0 ? requested : standard, floor);
    }

    function removeToastEntry(entry) {
        toastEntries = toastEntries.filter(current => current !== entry);
    }

    function notificationAppKey(notification) {
        const desktopEntry = (notification.desktopEntry || "").trim().toLowerCase();
        if (desktopEntry.length > 0) return "desktop:" + desktopEntry;
        return "app:" + (notification.appName || "Notification").trim().toLowerCase();
    }

    function notificationAppMuted(notification) {
        return mutedNotificationApps[notificationAppKey(notification)] === true;
    }

    function saveMutedNotificationApps() {
        notificationMuteSavePending = true;
        if (notificationMuteSave.running) return;
        notificationMuteSavePending = false;
        notificationMuteSave.command = ["sh", "-c",
            "mkdir -p /home/sergio/.local/state/quickshell; printf '%s\\n' \"$1\" > /home/sergio/.local/state/quickshell/muted-notification-apps.json",
            "quickshell", JSON.stringify(mutedNotificationApps)];
        notificationMuteSave.running = true;
    }

    function setNotificationAppMuted(notification, muted) {
        const key = notificationAppKey(notification);
        const next = {};
        for (const current of Object.keys(mutedNotificationApps)) next[current] = true;
        if (muted) next[key] = true; else delete next[key];
        mutedNotificationApps = next;
        if (muted)
            toastEntries = toastEntries.filter(entry => notificationAppKey(entry.notification) !== key
                || entry.notification.urgency === NotificationUrgency.Critical);
        saveMutedNotificationApps();
    }

    function toggleNotificationAppMuted(notification) {
        setNotificationAppMuted(notification, !notificationAppMuted(notification));
    }

    property real previousCpuIdle: 0
    property real previousCpuTotal: 0

    property alias trackedNotifications: notificationServer.trackedNotifications
    readonly property int notificationCount: trackedNotifications.values.length

    // Thunderbird runs hidden (thunderbird-daemon.service, special:mail). The
    // bar's mail shortcut is optional; its dot shows while a Thunderbird
    // notification is pending, and opening mail clears them.
    readonly property var mailNotifications: trackedNotifications.values.filter(n => isMailNotification(n))
    function isMailNotification(notification) {
        return /thunderbird/i.test((notification.desktopEntry || "") + " " + (notification.appName || ""));
    }
    function toggleMail() {
        if (mailNotifications.length > 0) openMail();
        else Quickshell.execDetached(["/home/sergio/.local/bin/mail-toggle"]);
    }
    function openMail() {
        Quickshell.execDetached(["/home/sergio/.local/bin/mail-toggle", "--show"]);
        for (const notification of mailNotifications.slice()) notification.dismiss();
    }

    function runCommand(command) {
        Quickshell.execDetached(command);
    }

    function runSessionAction(action) {
        if (action === "lock") Quickshell.execDetached([
            "quickshell", "--daemonize", "--no-duplicate", "--path",
            "/home/sergio/.config/quickshell-lock"
        ]);
        else if (action === "suspend") Quickshell.execDetached(["systemctl", "suspend"]);
        else if (action === "logout") Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exit()"]);
        else if (action === "restart") Quickshell.execDetached(["systemctl", "reboot"]);
        else if (action === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    function showOsd(kind, value, percent, icon) {
        osdKind = kind;
        osdValue = value;
        osdPercent = percent;
        osdIcon = icon;
        osdVisible = true;
        osdTimer.restart();
    }

    // Like setVolume, this updates the local value before the process even
    // starts: wpctl is a fire-and-forget write, and the OSD reading its own
    // stale property until the 120ms refresh lands is what made spamming a
    // key feel dead — every repeat just re-armed that timer, so the number
    // sat frozen for as long as you kept pressing. The refresh still runs
    // afterward to reconcile with whatever wpctl actually landed on.
    function adjustVolume(action) {
        if (action === "up") {
            volumePercent = Math.min(100, volumePercent + 5);
            runCommand(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "5%+"]);
        } else if (action === "down") {
            volumePercent = Math.max(0, volumePercent - 5);
            runCommand(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%-"]);
        } else if (action === "mute") {
            volumeMuted = !volumeMuted;
            runCommand(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        }
        showOsd("Volume", volumeMuted ? "Muted" : volumePercent + "%", volumePercent,
                Icons.volume(volumePercent, volumeMuted));
        metricRefreshTimer.restart();
    }

    function setVolume(percent) {
        runCommand(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (percent / 100).toFixed(2)]);
        volumePercent = percent;
        metricRefreshTimer.restart();
        // Only the panel slider blips. The keyboard keys deliberately do not:
        // they land in adjustVolume and are their own feedback already.
        if (!volumeMuted) volumeFeedbackTimer.restart();
    }

    function setBrightness(percent) {
        if (!hasBacklight) return;
        runCommand(["brightnessctl", "-c", "backlight", "set", Math.max(1, percent) + "%"]);
        brightnessPercent = percent;
        metricRefreshTimer.restart();
    }

    // Same reasoning as adjustVolume: reflect the step locally instead of
    // waiting on the refresh round-trip.
    function adjustBrightness(action) {
        if (!hasBacklight) return;
        if (action === "up") {
            brightnessPercent = Math.min(100, brightnessPercent + 5);
            runCommand(["brightnessctl", "-c", "backlight", "set", "+5%"]);
        } else if (action === "down") {
            brightnessPercent = Math.max(0, brightnessPercent - 5);
            runCommand(["brightnessctl", "-c", "backlight", "set", "5%-"]);
        }
        showOsd("Brightness", brightnessPercent + "%", brightnessPercent, Icons.brightness);
        metricRefreshTimer.restart();
    }

    // The spec's "default" action is what clicking the notification itself
    // does; it is not a button. Chromium labels it "Activate" and kitty sends
    // it with no label at all, so rendering it gave a stray or empty button.
    // Chromium's "settings" action is browser boilerplate on every site
    // notification, so it is dropped too.
    function buttonActions(notification) {
        if (!notification || !notification.actions) return [];
        return notification.actions.filter(action => action.identifier !== "default"
            && action.identifier !== "settings"
            && (action.text ?? "").trim().length > 0);
    }

    // Clicking the body: run the default action if there is one (focuses the
    // tab or the kitty window that sent it).
    function activateNotification(notification) {
        if (!notification || !notification.actions) return false;
        const fallback = notification.actions.find(action => action.identifier === "default");
        if (!fallback) return false;
        fallback.invoke();
        return true;
    }

    // Arrival time per notification id (ms), for the centre's timestamps.
    // The freedesktop spec carries no timestamp, so the shell stamps it; the
    // map is a PersistentProperties so the times survive shell reloads
    // along with the carried-over notifications. Pruned to live ids on add.
    PersistentProperties {
        id: notificationClock
        reloadableId: "notificationArrivals"
        // A string, not a var: a JS object cannot cross into the new engine.
        property string arrivalsJson: "{}"
    }
    readonly property var notificationArrivals: JSON.parse(notificationClock.arrivalsJson)
    function notificationArrival(notification) {
        return notification ? (notificationArrivals[notification.id] || 0) : 0;
    }

    function addNotification(notification) {
        notification.tracked = true;
        const arrivals = {};
        for (const live of trackedNotifications.values) {
            const at = notificationArrivals[live.id];
            if (at) arrivals[live.id] = at;
        }
        if (!arrivals[notification.id] && !notification.lastGeneration)
            arrivals[notification.id] = Date.now();
        notificationClock.arrivalsJson = JSON.stringify(arrivals);
        // Quickshell re-emits carried-over notifications after a reload. Keep
        // them in the centre, but do not show them as fresh toasts.
        if (notification.lastGeneration) return;
        // Do Not Disturb suppresses the toast, never the record, and never
        // a critical notification.
        if ((!doNotDisturb && !notificationAppMuted(notification))
                || notification.urgency === NotificationUrgency.Critical) {
            const now = Date.now();
            const entry = {
                notification: notification,
                createdAt: now,
                expiresAt: now + toastDurationFor(notification)
            };
            toastEntries = [entry, ...toastEntries].slice(0, toastLimit);
        }
    }

    function refreshIdle() {
        if (!idleStateProcess.running) idleStateProcess.running = true;
    }

    function setStayAwake(enabled) {
        stayAwake = enabled;
        runCommand(["qs", "--path", idlePath, "ipc", "call", "idle",
                    "setStayAwake", enabled ? "true" : "false"]);
        idleRefresh.restart();
    }

    function setAutoLock(enabled) {
        autoLock = enabled;
        runCommand(["qs", "--path", idlePath, "ipc", "call", "idle",
                    "setAutoLock", enabled ? "true" : "false"]);
        idleRefresh.restart();
    }

    function dismissAllNotifications() {
        const pending = trackedNotifications.values.slice();
        for (const notification of pending) notification.dismiss();
        toastEntries = [];
    }

    // ---- Network -------------------------------------------------------
    // NetworkManager does the work; the panel only ever calls these.

    function refreshNetworks() {
        if (!networkScanProcess.running) {
            networkBusy = true;
            networkScanProcess.running = true;
        }
    }

    // nmcli -t escapes literal colons as "\\:", so a naive split corrupts any
    // SSID or connection name containing one.
    function splitNmcli(line) {
        const parts = [];
        let current = "";
        for (let index = 0; index < line.length; index++) {
            const character = line[index];
            if (character === "\\" && index + 1 < line.length) {
                current += line[index + 1];
                index++;
            } else if (character === ":") {
                parts.push(current);
                current = "";
            } else {
                current += character;
            }
        }
        parts.push(current);
        return parts;
    }

    function applyNetworkScan(payload) {
        const accessPoints = [];
        // Map a radio SSID to its profile UUID. Profile names are user-editable
        // and do not have to match the SSID they connect to.
        const saved = {};
        const vpnKinds = {};
        const activeNames = {};
        let section = "";

        for (const line of payload.split("\n")) {
            if (line.startsWith("#WIFI")) { wifiEnabled = line.indexOf("enabled") >= 0; continue; }
            if (line.startsWith("#")) { section = line.trim(); continue; }
            if (!line.trim()) continue;
            const fields = splitNmcli(line);

            if (section === "#APS") {
                if (!fields[1]) continue;
                accessPoints.push({
                    "active": fields[0] === "yes",
                    "ssid": fields[1],
                    "signal": parseInt(fields[2]) || 0,
                    "secure": (fields[3] || "").trim().length > 0,
                    "saved": false,
                    "inRange": true
                });
            } else if (section === "#CONNECTIONS") {
                if (!fields[0]) continue;
                if ((fields[1] || "").match(/vpn|wireguard/)) vpnKinds[fields[0]] = fields[1];
            } else if (section === "#SAVED") {
                if (fields[0] && fields[1]) saved[fields[1]] = fields[0];
            } else if (section === "#ACTIVE") {
                if (fields[0]) activeNames[fields[0]] = true;
            }
        }

        // One row per SSID, keeping the strongest sighting of each.
        const bySsid = {};
        for (const point of accessPoints) {
            point.connectionUuid = saved[point.ssid] || "";
            point.saved = point.connectionUuid.length > 0;
            const existing = bySsid[point.ssid];
            if (!existing || point.signal > existing.signal || point.active) bySsid[point.ssid] = point;
        }
        // A network you have joined before should still be listed when it is
        // out of range, otherwise the list looks empty whenever you are away
        // from home and there is nothing to click to reconnect.
        for (const name of Object.keys(saved)) {
            if (bySsid[name]) continue;
            bySsid[name] = {
                "active": false, "ssid": name, "signal": -1,
                "secure": true, "saved": true, "inRange": false,
                "connectionUuid": saved[name]
            };
        }
        const networks = Object.keys(bySsid).map(key => bySsid[key]);
        // Strongest first, but whatever we are on stays pinned to the top.
        networks.sort((left, right) => (right.active - left.active)
            || (right.inRange - left.inRange) || (right.signal - left.signal));

        vpnList = Object.keys(vpnKinds).map(name => ({
            "name": name,
            "kind": vpnKinds[name],
            "active": activeNames[name] === true
        }));
        networkList = networks;
        networkBusy = false;
    }

    function runNetworkAction(args, intent, temporaryConnection, network) {
        networkBusy = true;
        networkIntent = intent;
        networkTemporaryConnection = temporaryConnection || "";
        networkActionNetwork = network || null;
        networkPasswordRetry = null;
        networkActionError = "";
        networkActionProcess.command = args;
        networkActionProcess.running = true;
    }

    property string networkActionError: ""
    property var networkActionNetwork: null
    property var networkPasswordRetry: null
    // `nmcli device wifi connect` creates a connection profile before it knows
    // whether a new network's password works. Remove that profile on failure
    // so a bad attempt does not make the AP look saved.
    property string networkTemporaryConnection: ""

    function toggleWifi() {
        runNetworkAction(["nmcli", "radio", "wifi", wifiEnabled ? "off" : "on"],
                         wifiEnabled ? "Turning Wi-Fi off" : "Turning Wi-Fi on");
    }

    function connectNetwork(network, password) {
        if (network.saved && !password)
            runNetworkAction(["nmcli", "connection", "up", "uuid", network.connectionUuid],
                             "Connecting to " + network.ssid, "", network);
        else if (password)
            runNetworkAction(["nmcli", "device", "wifi", "connect", network.ssid, "password", password],
                               "Connecting to " + network.ssid,
                               network.saved ? "" : network.ssid, network);
        else
            runNetworkAction(["nmcli", "device", "wifi", "connect", network.ssid],
                               "Connecting to " + network.ssid,
                               network.saved ? "" : network.ssid, network);
    }

    function disconnectNetwork(network) {
        runNetworkAction(["nmcli", "connection", "down", "id", network.ssid],
                         "Disconnecting from " + network.ssid);
    }

    function toggleVpn(vpn) {
        runNetworkAction(["nmcli", "connection", vpn.active ? "down" : "up", "id", vpn.name],
                         (vpn.active ? "Stopping " : "Starting ") + vpn.name);
    }

    function updateCapsLock(value) {
        const nextState = value.trim() === "1" ? "On" : "Off";
        if (capsLockState !== "" && nextState !== capsLockState)
            showOsd("Caps Lock", nextState, nextState === "On" ? 100 : 0, Icons.caps);
        capsLockState = nextState;
    }

    function updateKeyboardBrightness(value) {
        const nextLevel = parseInt(value.trim());
        if (isNaN(nextLevel) || nextLevel < 0) return;
        if (keyboardBrightnessLevel >= 0 && nextLevel !== keyboardBrightnessLevel) {
            const percent = Math.min(100, nextLevel * 50);
            showOsd("Keyboard Backlight", nextLevel === 0 ? "Off" : percent + "%",
                    percent, Icons.keyboard);
        }
        keyboardBrightnessLevel = nextLevel;
    }

    function refreshMetrics() {
        if (!volumeProcess.running) volumeProcess.running = true;
        if (hasBacklight && !brightnessProcess.running) brightnessProcess.running = true;
        if (!networkProcess.running) networkProcess.running = true;
        cpuStat.reload();
        memoryInfo.reload();
        if (!temperatureProcess.running) temperatureProcess.running = true;
        if (!batteryProcess.running) batteryProcess.running = true;
    }

    function updateCpu(stat) {
        const fields = stat.split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        const total = fields.reduce((sum, value) => sum + value, 0);
        const idle = fields[3] + fields[4];
        if (previousCpuTotal > 0 && total > previousCpuTotal) {
            cpuPercent = Math.round((1 - (idle - previousCpuIdle) / (total - previousCpuTotal)) * 100);
            cpu = cpuPercent + "%";
            const history = cpuHistory.slice();
            history.push(cpuPercent);
            if (history.length > 240) history.shift();
            cpuHistory = history;
        }
        previousCpuIdle = idle;
        previousCpuTotal = total;
    }

    NotificationServer {
        id: notificationServer
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        onNotification: notification => root.addNotification(notification)
    }

    Process {
        command: ["sh", "-c", "cat /home/sergio/.local/state/quickshell/muted-notification-apps.json 2>/dev/null || printf '{}\\n'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const saved = JSON.parse(text.trim() || "{}");
                    root.mutedNotificationApps = saved && typeof saved === "object" ? saved : {};
                } catch (error) {
                    root.mutedNotificationApps = {};
                }
            }
        }
    }

    Process {
        id: notificationMuteSave
        onExited: if (root.notificationMuteSavePending) Qt.callLater(root.saveMutedNotificationApps)
    }

    IpcHandler {
        target: "osd"
        function volume(action: string): void { root.adjustVolume(action); }
        function brightness(action: string): void { root.adjustBrightness(action); }
        function keyboard(layout: string): void {
            const labels = { es: "Español", ja: "日本語" };
            root.showOsd("Keyboard", labels[layout] ?? layout, 0, Icons.language);
        }
    }

    // Discover LED paths on hotplug without spawning utilities on every tick.
    Process {
        id: findLeds
        command: ["sh", "-c", `
            for led in /sys/class/leds/*::capslock/brightness /sys/class/leds/*::kbd_backlight/brightness; do
                if [ -r "$led" ]; then echo "$led"; fi
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const paths = text.trim().split("\n");
                const caps = paths.filter(p => p.includes("::capslock/"));
                if (caps.join() !== root.capsPaths.join()) root.capsPaths = caps;
                keyboardLed.path = paths.find(p => p.includes("::kbd_backlight/")) || "";
            }
        }
    }
    property var capsPaths: []
    Timer {
        interval: 15000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!findLeds.running) findLeds.running = true
    }
    Instantiator {
        id: capsLeds
        model: root.capsPaths
        delegate: FileView {
            required property string modelData
            path: modelData
            printErrors: false
        }
    }
    FileView {
        id: keyboardLed
        printErrors: false
        onLoaded: root.updateKeyboardBrightness(text())
    }
    Timer {
        interval: 300; repeat: true
        running: capsLeds.count > 0 || keyboardLed.path !== ""
        onTriggered: {
            let active = false;
            for (let i = 0; i < capsLeds.count; i++) {
                const led = capsLeds.objectAt(i);
                led.reload();
                if (led.text().trim() === "1") active = true;
            }
            if (capsLeds.count) root.updateCapsLock(active ? "1" : "0");
            if (keyboardLed.path) keyboardLed.reload();
        }
    }

    Process {
        id: volumeProcess
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/Volume:\s*([\d.]+)/);
                root.volumeMuted = text.includes("MUTED");
                if (match) root.volumePercent = Math.round(Number(match[1]) * 100);
                if (root.osdKind === "Volume" && root.osdVisible) {
                    root.osdValue = root.volumeMuted ? "Muted" : root.volumePercent + "%";
                    root.osdPercent = root.volumePercent;
                    root.osdIcon = Icons.volume(root.volumePercent, root.volumeMuted);
                }
            }
        }
    }

    Process {
        id: brightnessProcess
        command: ["brightnessctl", "-c", "backlight", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const percent = parseInt((text.trim().split(",")[3] || "").replace("%", ""));
                if (!isNaN(percent)) root.brightnessPercent = percent;
                if (root.osdKind === "Brightness" && root.osdVisible) {
                    root.osdValue = root.brightnessPercent + "%";
                    root.osdPercent = root.brightnessPercent;
                }
            }
        }
    }

    Process {
        id: networkProcess
        command: ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL", "dev", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n").find(entry => entry.startsWith("yes:"));
                const fields = line ? line.split(":") : [];
                root.networkSsid = fields.length > 2 ? fields[1] : "";
                root.networkSignal = fields.length > 2 ? parseInt(fields[2]) || 0 : 0;
            }
        }
    }

    Process {
        id: idleStateProcess
        command: ["qs", "--path", root.idlePath, "ipc", "call", "idle", "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const state = JSON.parse(text.trim());
                    root.stayAwake = state.stayAwake === true;
                    root.autoLock = state.autoLock !== false;
                } catch (error) {}
            }
        }
    }

    Timer { id: idleRefresh; interval: 400; onTriggered: root.refreshIdle() }
    // The idle daemon starts beside this shell at login; read its saved
    // state once it has had a moment to come up.
    Timer { interval: 3000; running: true; onTriggered: root.refreshIdle() }

    Process {
        id: networkScanProcess
        command: ["sh", "-c",
            "echo \"#WIFI $(nmcli radio wifi)\"; " +
            "nmcli device wifi rescan >/dev/null 2>&1; " +
            "echo '#APS'; nmcli -t -f ACTIVE,SSID,SIGNAL,SECURITY device wifi list; " +
            "echo '#CONNECTIONS'; nmcli -t -f NAME,TYPE connection show; " +
            "echo '#SAVED'; nmcli -t -f UUID,TYPE connection show | while IFS=: read -r uuid type; do " +
                "[ \"$type\" = '802-11-wireless' ] || continue; " +
                "ssid=$(nmcli -g 802-11-wireless.ssid connection show uuid \"$uuid\" 2>/dev/null); " +
                "[ -n \"$ssid\" ] && printf '%s:%s\\n' \"$uuid\" \"$ssid\"; " +
            "done; " +
            "echo '#ACTIVE'; nmcli -t -f NAME connection show --active"]
        stdout: StdioCollector { onStreamFinished: root.applyNetworkScan(text) }
    }

    Process {
        id: networkActionProcess
        stdout: StdioCollector {}
        stderr: StdioCollector {
            onStreamFinished: root.networkActionError = text.trim().split("\n")[0]
        }
        // Progress is not worth a line of text that pushes the whole list
        // down and back; only a failure is worth interrupting for, and the
        // shell already owns a perfectly good place to say so.
        onExited: exitCode => {
            root.networkBusy = false;
            const temporaryConnection = root.networkTemporaryConnection;
            const actionNetwork = root.networkActionNetwork;
            root.networkTemporaryConnection = "";
            root.networkActionNetwork = null;
            if (exitCode !== 0) {
                if (actionNetwork && actionNetwork.secure && root.networkActionError.includes("no secrets"))
                    root.networkPasswordRetry = actionNetwork;
                else
                    Quickshell.execDetached([
                        "notify-send", "-u", "critical", "-a", "Network",
                        root.networkIntent.length > 0 ? root.networkIntent + " failed" : "Network action failed",
                        root.networkActionError.length > 0 ? root.networkActionError : "nmcli exited with " + exitCode
                    ]);
                if (temporaryConnection.length > 0)
                    Quickshell.execDetached(["nmcli", "connection", "delete", "id", temporaryConnection]);
            }
            root.refreshMetrics();
            root.refreshNetworks();
        }
    }

    FileView {
        id: cpuStat
        path: "/proc/stat"
        onLoaded: root.updateCpu(text())
    }

    FileView {
        id: memoryInfo
        path: "/proc/meminfo"
        onLoaded: {
            const contents = text();
            const total = Number((contents.match(/MemTotal:\s+(\d+)/) || [])[1]);
            const available = Number((contents.match(/MemAvailable:\s+(\d+)/) || [])[1]);
            if (total) {
                root.memoryPercent = Math.round((1 - available / total) * 100);
                root.memory = root.memoryPercent + "%";
                const usedGb = (total - available) / 1048576;
                root.memoryDetail = usedGb.toFixed(1) + " of " + (total / 1048576).toFixed(0) + " GB";
                root.memoryUsedGb = usedGb;
                root.memoryTotalGb = total / 1048576;
            } else {
                root.memory = "--";
            }
        }
    }

    Process {
        id: batteryProcess
        command: ["sh", "-c",
            "energy=0; full=0; charge_rate=0; discharge_rate=0; status=Unknown; ac=0; " +
            "for dir in /sys/class/power_supply/*; do [ -d \"$dir\" ] || continue; " +
            // scope=Device = a peripheral's battery (mouse, headset): not the machine's.
            "[ \"$(cat \"$dir/scope\" 2>/dev/null)\" = Device ] && continue; " +
            "type=$(cat \"$dir/type\" 2>/dev/null); " +
            "if [ \"$type\" != Battery ]; then [ \"$(cat \"$dir/online\" 2>/dev/null)\" = 1 ] && ac=1; continue; fi; " +
            "[ \"$(cat \"$dir/present\" 2>/dev/null || echo 1)\" = 1 ] || continue; name=${dir##*/}; " +
            "pct=$(cat \"$dir/capacity\" 2>/dev/null || echo -1); now=$(cat \"$dir/energy_now\" 2>/dev/null || echo 0); max=$(cat \"$dir/energy_full\" 2>/dev/null || echo 0); " +
            "watts=$(cat \"$dir/power_now\" 2>/dev/null || echo 0); [ \"$watts\" -lt 0 ] && watts=$((-watts)); " +
            "if [ \"$watts\" -le 0 ]; then current=$(cat \"$dir/current_now\" 2>/dev/null || echo 0); voltage=$(cat \"$dir/voltage_now\" 2>/dev/null || echo 0); watts=$((current * voltage / 1000000)); fi; " +
            "cellstatus=$(cat \"$dir/status\" 2>/dev/null || echo Unknown); " +
            "[ \"$cellstatus\" = Charging ] && charge_rate=$((charge_rate + watts)); [ \"$cellstatus\" = Discharging ] && discharge_rate=$((discharge_rate + watts)); [ \"$status\" = Unknown ] && status=\"$cellstatus\"; " +
            "echo \"CELL|$name|$pct|$now|$max|$watts|$cellstatus\"; energy=$((energy + now)); full=$((full + max)); done; " +
            "[ \"$full\" -gt 0 ] && pct=$((energy * 100 / full)) || pct=-1; " +
            "flow=$((charge_rate - discharge_rate)); if [ \"$flow\" -gt 0 ]; then status=Charging; rate=$flow; elif [ \"$flow\" -lt 0 ]; then status=Discharging; rate=$((-flow)); else rate=0; fi; " +
            "time=-1; [ \"$rate\" -gt 0 ] && [ \"$status\" = Discharging ] && time=$((energy * 3600 / rate)); " +
            "[ \"$rate\" -gt 0 ] && [ \"$status\" = Charging ] && time=$(((full - energy) * 3600 / rate)); " +
            "echo \"SUMMARY|$pct|$energy|$full|$rate|$time|$status|$ac\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const previousAc = root.acOnline;
                const cells = [];
                root.batteryInternal = -1;
                root.batteryExternal = -1;
                root.batteryPercent = -1;
                root.batteryEnergyNow = -1;
                root.batteryEnergyFull = -1;
                root.batteryPower = -1;
                root.batteryTimeSeconds = -1;
                root.batteryStatus = "";
                root.acOnline = false;
                for (const line of text.trim().split("\n")) {
                    const parts = line.trim().split("|");
                    if (parts[0] === "CELL") {
                        const cell = { name: parts[1], percent: parseInt(parts[2]), energy: Number(parts[3]), full: Number(parts[4]), power: Number(parts[5]), status: parts[6] };
                        cells.push(cell);
                        if (cell.name === "BAT0") root.batteryInternal = cell.percent;
                        if (cell.name === "BAT1") root.batteryExternal = cell.percent;
                    } else if (parts[0] === "SUMMARY") {
                        root.batteryPercent = parseInt(parts[1]);
                        root.batteryEnergyNow = Number(parts[2]);
                        root.batteryEnergyFull = Number(parts[3]);
                        root.batteryPower = Number(parts[4]);
                        root.batteryTimeSeconds = parseInt(parts[5]);
                        root.batteryStatus = parts[6];
                        root.acOnline = parts[7] === "1";
                    }
                }
                root.batteryCells = cells;
                if (cells.length === 0) root.batteryStatus = "No battery";
                root.batteryObserved = cells.length > 0;
                root.addBatterySample(root.batteryPower / 1000000);
                root.updatePowerPolicy(previousAc);
            }
        }
    }

    Process { id: powerProfileWrite }
    Process { id: powerProfileSave }

    Process {
        command: ["sh", "-c", "cat /home/sergio/.cache/quickshell/battery-power-profile 2>/dev/null || printf 'balanced\\n'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const profile = text.trim();
                if (profile === "performance" || profile === "balanced" || profile === "power-saver")
                    root.batteryPreferredProfile = profile;
                root.powerProfilePreferenceLoaded = true;
                root.updatePowerPolicy(root.acOnline);
            }
        }
    }

    Process {
        id: batteryBaselineLoad
        command: ["cat", root.batteryBaselinePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("|");
                const watts = Number(parts[0]);
                const savedAt = Number(parts[1]);
                const age = Date.now() - savedAt;
                if (watts > 0 && watts < 100 && age >= 0 && age < 21600000)
                    root.batteryPowerBaseline = watts;
            }
        }
    }

    Process { id: batteryBaselineSave }

    function saveBatteryBaseline() {
        if (batteryPowerBaseline <= 0 || batteryBaselineSave.running) return;
        batteryBaselineSave.command = ["sh", "-c",
            "mkdir -p /home/sergio/.cache/quickshell; printf '%s\\n' \"$1\" > /home/sergio/.cache/quickshell/battery-power-baseline",
            "quickshell", batteryPowerBaseline + "|" + Date.now()];
        batteryBaselineSave.running = true;
    }

    // Disk, uptime and load move slowly; they don't belong on the 2.5s loop.
    Process {
        id: hostProcess
        running: true
        command: ["sh", "-c",
            "df -h --output=target,pcent,used,size / | tail -1; " +
            "cat /proc/loadavg; uptime -p"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const disk = (lines[0] || "").trim().split(/\s+/);
                if (disk.length >= 4) {
                    root.diskPercent = parseInt(disk[1]) || 0;
                    root.diskDetail = disk[2] + " of " + disk[3];
                }
                const load = (lines[1] || "").trim().split(/\s+/);
                if (load.length >= 3) root.loadAverage = load[0] + "  " + load[1] + "  " + load[2];
                root.uptime = (lines[2] || "").replace("up ", "").trim();
            }
        }
    }

    Timer {
        interval: 30000; running: true; repeat: true
        onTriggered: { if (!hostProcess.running) hostProcess.running = true; }
    }

    Timer { id: metricRefreshTimer; interval: 120; onTriggered: root.refreshMetrics() }

    // A blip through the sink you just moved, so the slider's level is audible
    // and not only a number. The 70ms delay is load-bearing: wpctl is spawned
    // fire-and-forget, so playing immediately would sound at the *previous*
    // level. Restarting rather than starting collapses a drag into one blip at
    // the level you let go on, instead of one per pixel of travel.
    //
    // Tagged on both node.name and application.name because LevelsPanel has to
    // filter it out on whichever lands first: the properties map is populated
    // asynchronously after the node appears, so a filter reading only that map
    // misses a brand-new node and the blip flickers into the very panel you are
    // dragging in.
    Timer {
        id: volumeFeedbackTimer
        interval: 70
        onTriggered: root.runCommand([
            "pw-play", "-P", "{ node.name = " + root.feedbackStreamName
                + " application.name = " + root.feedbackStreamName + " }",
            "--media-role=Notification",
            "/usr/share/sounds/freedesktop/stereo/audio-volume-change.oga"
        ])
    }
    Timer { id: osdTimer; interval: 2200; onTriggered: root.osdVisible = false }
    Timer { interval: 2500; running: true; repeat: true; onTriggered: root.refreshMetrics() }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.saveBatteryBaseline() }

    // ---- Hardware: which parts this machine has -----------------------------
    // One tree for both machines: theseus (desktop: RTX 4070, local model, cable)
    // and knossos (ThinkPad T480: batteries, Wi-Fi, backlight). Read once at
    // start; the bar and panels show only what exists here.
    //   hasSystemBattery: a Battery power_supply whose scope is not "Device"
    //                     (wireless mice/headsets expose Device batteries).
    property bool hasSystemBattery: false
    property bool hasWifi: false
    property bool hasBacklight: false
    property bool hasNvidia: false
    property bool hasLocalModel: false
    property bool hardwareKnown: false
    // Short CPU name for the System panel: "Ryzen 5 3600", "Core i5-8250U".
    property string cpuModel: ""
    Process {
        id: hardwareProcess
        running: true
        command: ["sh", "-c",
            "bat=0; for d in /sys/class/power_supply/*; do [ \"$(cat \"$d/type\" 2>/dev/null)\" = Battery ] || continue; " +
            "[ \"$(cat \"$d/scope\" 2>/dev/null)\" = Device ] || bat=1; done; " +
            "wifi=0; for n in /sys/class/net/*; do [ -d \"$n/wireless\" ] && wifi=1; done; " +
            "bl=0; for b in /sys/class/backlight/*; do [ -e \"$b\" ] && bl=1; done; " +
            "nv=0; command -v nvidia-smi >/dev/null 2>&1 && nv=1; " +
            "lm=0; [ -e \"$HOME/.config/systemd/user/tintero-qwen4.socket\" ] && lm=1; " +
            "echo \"$bat $wifi $bl $nv $lm\"; grep -m1 '^model name' /proc/cpuinfo | cut -d: -f2-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const flags = lines[0].split(" ");
                root.cpuModel = (lines[1] || "")
                    .replace(/\((R|TM)\)/g, "").replace(/\s+CPU\s+@.*$/, "")
                    .replace(/\s+\d+-Core Processor$/, "").replace(/^\s*(AMD|Intel)\s+/, "").trim();
                root.hasSystemBattery = flags[0] === "1";
                root.hasWifi = flags[1] === "1";
                root.hasBacklight = flags[2] === "1";
                root.hasNvidia = flags[3] === "1";
                root.hasLocalModel = flags[4] === "1";
                root.hardwareKnown = true;
            }
        }
    }

    // ---- Connectivity, GPU, updates, local model ---------------------------

    // NetworkManager's own Internet check (NCSI-style: it fetches
    // ping.archlinux.org/nm-check.txt every 60 s and on every network change).
    // Reading the result is a local query and
    // sends nothing out. full | limited | portal | none | unknown.
    property string connectivity: "unknown"
    Process {
        id: connectivityProcess
        command: ["nmcli", "-t", "networking", "connectivity"]
        stdout: StdioCollector {
            onStreamFinished: {
                const state = text.trim();
                root.connectivity = state.length > 0 ? state : "unknown";
            }
        }
    }
    Timer {
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!connectivityProcess.running) connectivityProcess.running = true
    }

    // Temperatures, in whole °C; -1 until read or when the sensor is missing.
    // hwmon numbers are not stable across boots, so sensors are found by name:
    // k10temp's Tctl for the Ryzen (theseus), coretemp's Package for the
    // Intel (T480), the NVMe's Composite for the disk.
    property int cpuTemperature: -1
    property int diskTemperature: -1
    Process {
        id: temperatureProcess
        command: ["sh", "-c",
            "for h in /sys/class/hwmon/hwmon*; do case $(cat \"$h/name\" 2>/dev/null) in " +
            "k10temp|coretemp) printf 'cpu %s\\n' \"$(cat \"$h/temp1_input\")\" ;; " +
            "nvme) printf 'disk %s\\n' \"$(cat \"$h/temp1_input\")\" ;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.trim().split("\n")) {
                    const [sensor, milli] = line.split(" ");
                    const celsius = Math.round(parseInt(milli) / 1000);
                    if (isNaN(celsius)) continue;
                    if (sensor === "cpu") root.cpuTemperature = celsius;
                    else if (sensor === "disk") root.diskTemperature = celsius;
                }
            }
        }
    }

    // RTX 4070. One long-lived nvidia-smi streaming a CSV line every 2.5 s,
    // instead of spawning it on every metrics tick. Only where nvidia-smi
    // exists (not on the T480's Intel GPU).
    property bool gpuAvailable: false
    property int gpuPercent: 0
    property real gpuMemoryUsed: 0      // MiB
    property real gpuMemoryTotal: 0     // MiB
    readonly property int gpuMemoryPercent: gpuMemoryTotal > 0 ? Math.round(gpuMemoryUsed / gpuMemoryTotal * 100) : 0
    property string gpuName: "NVIDIA"
    property int gpuTemperature: 0
    property real gpuPower: 0           // W
    property var gpuHistory: []
    Process {
        id: gpuProcess
        running: root.hasNvidia
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,name",
                  "--format=csv,noheader,nounits", "-lms", "2500"]
        stdout: SplitParser {
            onRead: line => {
                const values = line.split(",");
                const fields = values.slice(0, 5).map(field => parseFloat(field));
                if (values[5]) root.gpuName = values[5].trim().replace(/^NVIDIA (GeForce )?/, "");
                if (fields.length < 5 || fields.some(field => isNaN(field))) return;
                root.gpuAvailable = true;
                root.gpuPercent = Math.round(fields[0]);
                root.gpuMemoryUsed = fields[1];
                root.gpuMemoryTotal = fields[2];
                root.gpuTemperature = Math.round(fields[3]);
                root.gpuPower = fields[4];
                const history = root.gpuHistory.slice();
                history.push(root.gpuPercent);
                if (history.length > 240) history.shift();
                root.gpuHistory = history;
            }
        }
        // Driver reloads and suspend can kill it; come back on our own.
        onExited: gpuRestart.restart()
    }
    Timer { id: gpuRestart; interval: 10000; onTriggered: if (root.hasNvidia) gpuProcess.running = true }

    // Pending updates via update-guard (not included): checkupdates (throwaway copy of the sync DBs,
    // never -Sy on the real ones) + yay -Qua, plus days since the last full
    // upgrade and action-required Arch news. The badge only shows once an
    // update is due (7 days, or such news), so it does not invite
    // updating several times a day. -1 means not known yet.
    property int updatesRepo: -1
    property int updatesAur: -1
    readonly property int updatesTotal: Math.max(0, updatesRepo) + Math.max(0, updatesAur)
    property bool updatesDue: false
    property real updatesDays: -1
    property var updatesNews: []
    property bool updating: false
    function refreshUpdates() { if (!updatesProcess.running) updatesProcess.running = true; }
    Process {
        id: updatesProcess
        command: LocalTools.has("update-guard")
            ? ["/home/sergio/.local/bin/update-guard", "status"]
            : ["sh", "-c", `
                list=$(checkupdates); status=$?
                case "$status" in
                    0) n=$(printf '%s\\n' "$list" | wc -l) ;;
                    2) n=0 ;;
                    *) exit 1 ;;
                esac
                printf '{"repo":%s,"aur":0,"due":true,"days":null}' "$n"`]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    root.updatesRepo = s.repo;
                    root.updatesAur = s.aur;
                    root.updatesDue = !!s.due;
                    root.updatesDays = s.days === null ? -1 : s.days;
                    root.updatesNews = s.news || [];
                } catch (e) {}
            }
        }
    }
    Timer { interval: 90000; running: true; onTriggered: root.refreshUpdates() }
    Timer { interval: 3600000; running: true; repeat: true; onTriggered: root.refreshUpdates() }
    // A terminal running yay; the count is refreshed when it closes.
    function runUpdates() {
        if (updateProcess.running) return;
        updating = true;
        updateProcess.running = true;
    }
    Process {
        id: updateProcess
        // update-guard holds back AUR updates younger than 48 h or that look
        // tampered with, then runs yay -Syu --ignore <held>.
        command: ["kitty", "--title", "System update", "sh", "-c",
                  (LocalTools.has("update-guard") ? '"$HOME/.local/bin/update-guard" run' : "checkupdates")
                  + "; echo; printf 'Pulsa Enter para cerrar.'; read _"]
        onExited: { root.updating = false; root.refreshUpdates(); }
    }

    // Local model: an LLM server behind a systemd socket. Polling systemd never touches the socket, so it never
    // wakes the model; probing the HTTP endpoint would.
    readonly property string localModelUrl: "http://127.0.0.1:18747/v1"
    property bool localModelEnabled: false    // socket enabled at login
    property string localModelSocket: "inactive"
    property string localModelEngine: "inactive"  // systemd ActiveState
    readonly property string localModelState:
        localModelEngine === "active" ? "loaded"
        : localModelEngine === "activating" ? "loading"
        : localModelEngine === "deactivating" ? "unloading"
        : localModelEngine === "failed" ? "failed"
        : localModelSocket === "active" ? "standby" : "off"
    function refreshLocalModel() { if (!localModelProcess.running) localModelProcess.running = true; }
    Process {
        id: localModelProcess
        command: ["sh", "-c", "systemctl --user is-active tintero-qwen4.socket tintero-qwen4-engine.service; "
                  + "systemctl --user is-enabled tintero-qwen4.socket"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.localModelSocket = lines[0] || "inactive";
                root.localModelEngine = lines[1] || "inactive";
                root.localModelEnabled = lines[2] === "enabled";
            }
        }
    }
    Timer {
        interval: 3000; running: root.hasLocalModel; repeat: true; triggeredOnStart: true
        onTriggered: root.refreshLocalModel()
    }
    // Off: nobody can wake it (socket disabled and stopped, engine unloaded).
    // On: the socket listens again; the model loads on the first request.
    function setLocalModelEnabled(enabled) {
        localModelEnabled = enabled;
        localModelActionProcess.command = enabled
            ? ["systemctl", "--user", "enable", "--now", "tintero-qwen4.socket"]
            : ["sh", "-c", "systemctl --user disable --now tintero-qwen4.socket; "
               + "systemctl --user stop tintero-qwen4.service tintero-qwen4-engine.service"];
        localModelActionProcess.running = true;
    }
    // Frees the VRAM now instead of after the 10-minute idle timeout. The
    // socket keeps listening, so the next request loads it again.
    function unloadLocalModel() {
        localModelActionProcess.command = ["systemctl", "--user", "stop",
            "tintero-qwen4.service", "tintero-qwen4-engine.service"];
        localModelActionProcess.running = true;
    }
    Process {
        id: localModelActionProcess
        onExited: root.refreshLocalModel()
    }
}
