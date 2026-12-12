import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    property bool sessionLocked: false
    property bool waitingForSleepValue: false
    // Two independent, persisted choices (settings.json beside this file):
    //   stayAwake — screens never blank.
    //   autoLock  — lock the session after 5 min idle.
    // Locking before sleep is not optional and ignores both.
    property bool stayAwake: false
    property bool autoLock: true
    property bool settingsLoaded: false
    // An app holds an org.freedesktop.ScreenSaver inhibit (Steam, SDL/Proton
    // games, Electron…), relayed by screensaver-bridge.service. Blocks the idle
    // blank and the auto-lock like a Wayland inhibitor would.
    property bool appInhibit: false
    property bool forcedBlank: false
    property bool idleBlank: false
    // Screens are meant to be dark (idle blank or Stream Deck blank).
    readonly property bool screensBlanked: forcedBlank || idleBlank

    // hl.dsp.dpms() toggles regardless of its arguments, so every DPMS change
    // goes through a helper that reads the current state first.
    readonly property string dpmsScript: "/home/sergio/.config/quickshell-idle/dpms.sh"

    function lockSession() {
        Quickshell.execDetached([
            "quickshell", "--daemonize", "--no-duplicate", "--path",
            "/home/sergio/.config/quickshell-lock"
        ]);
    }

    function handleLoginLine(line) {
        if (line.includes("member=PrepareForSleep")) {
            waitingForSleepValue = true;
        } else if (waitingForSleepValue && line.includes("boolean true")) {
            waitingForSleepValue = false;
            lockSession();
        } else if (waitingForSleepValue && line.includes("boolean false")) {
            waitingForSleepValue = false;
            if (!sessionLocked && !sleepInhibitor.running) sleepInhibitor.running = true;
        }
    }

    IpcHandler {
        target: "idle"

        function lockSecure(): void {
            root.sessionLocked = true;
            sleepInhibitor.running = false;
        }

        function lockReleased(): void {
            root.sessionLocked = false;
            if (!sleepInhibitor.running) sleepInhibitor.running = true;
        }

        function setStayAwake(value: bool): void {
            root.stayAwake = value;
            if (value)
                Quickshell.execDetached([root.dpmsScript, "on"]);
            root.saveSettings();
        }

        // Called by the owner's screensaver-bridge on every change.
        function setAppInhibit(value: bool): void {
            root.appInhibit = value;
        }

        function setAutoLock(value: bool): void {
            root.autoLock = value;
            root.saveSettings();
        }

        // Bedtime (Stream Deck: hold the moon key): screens off now; the next
        // keyboard/mouse input turns them on again (and repaints the desk
        // RGB, which the deck turned off). Hyprland's *_enables_dpms are off,
        // so blankWake below does the waking.
        function blankScreens(): void {
            blankWake.seenIdle = false;
            root.forcedBlank = true;
            Quickshell.execDetached([root.dpmsScript, "off"]);
        }

        function wakeScreens(): void {
            root.forcedBlank = false;
            Quickshell.execDetached([root.dpmsScript, "on"]);
        }

        // {"stayAwake": bool, "autoLock": bool} for the main shell's toggles.
        function state(): string {
            return JSON.stringify({ stayAwake: root.stayAwake, autoLock: root.autoLock, appInhibit: root.appInhibit });
        }
    }

    Process {
        id: sleepInhibitor
        command: [
            "systemd-inhibit",
            "--what=sleep",
            "--mode=delay",
            "--who=Hyperion Quickshell",
            "--why=Secure the session before sleep",
            "sleep", "infinity"
        ]
        running: true
    }

    Process {
        command: [
            "dbus-monitor", "--system",
            "type='signal',interface='org.freedesktop.login1.Manager',member='PrepareForSleep'"
        ]
        running: true

        stdout: SplitParser {
            onRead: data => root.handleLoginLine(data)
        }
    }

    // usage-tracker: stop counting app time after
    // 5 min without input. Inhibitors respected, so a playing video stays "active".
    // Keep the timeout equal to IDLE_TIMEOUT in usage_tracker.py.
    IdleMonitor {
        timeout: 300
        respectInhibitors: true
        onIsIdleChanged: Quickshell.execDetached(isIdle
            ? ["touch", Quickshell.env("XDG_RUNTIME_DIR") + "/usage-tracker.idle"]
            : ["rm", "-f", Quickshell.env("XDG_RUNTIME_DIR") + "/usage-tracker.idle"])
    }

    IdleMonitor {
        timeout: 300
        enabled: root.autoLock && !root.appInhibit
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle) root.lockSession();
        }
    }

    IdleMonitor {
        timeout: 360
        enabled: !root.stayAwake && !root.appInhibit
        respectInhibitors: true
        onIsIdleChanged: {
            root.idleBlank = isIdle;
            Quickshell.execDetached([root.dpmsScript, isIdle ? "off" : "on"]);
        }
        onEnabledChanged: {
            if (enabled || !root.idleBlank) return;
            root.idleBlank = false;
            Quickshell.execDetached([root.dpmsScript, "on"]);
        }
    }

    // Wakes the screens after blankScreens(): becomes idle 1 s after the
    // blank, then any input ends the idle.
    IdleMonitor {
        id: blankWake
        property bool seenIdle: false
        timeout: 1
        enabled: root.forcedBlank
        respectInhibitors: false
        onIsIdleChanged: {
            if (!root.forcedBlank) return;
            if (isIdle) {
                seenIdle = true;
            } else if (seenIdle) {
                root.forcedBlank = false;
                Quickshell.execDetached([root.dpmsScript, "on"]);
                Quickshell.execDetached(["sh", "-c", "[ -x /home/sergio/.local/bin/theme-lights ] && exec /home/sergio/.local/bin/theme-lights --rgb-only"]);
            }
        }
    }

    // Some monitors (the Acer EK240Y on DP-1) drop off the bus a while after
    // DPMS off and reconnect; Hyprland treats that as a new monitor and lights
    // it up, so one screen stays on all night. Re-blank when a monitor appears
    // while the screens should be dark.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "monitoradded" && root.screensBlanked) reblankTimer.restart();
        }
    }

    Timer {
        id: reblankTimer
        interval: 2000
        onTriggered: if (root.screensBlanked) Quickshell.execDetached([root.dpmsScript, "off"])
    }

    // Idle suspend, laptops only: after 10 min idle, lock and suspend when
    // the machine runs on its own battery. Only a *system* battery counts
    // (type Battery and scope not "Device"): a wireless mouse or headset
    // exposes a Battery power_supply too, and on theseus (desktop, no system
    // battery) that used to suspend the machine. On AC nothing suspends.
    property bool hasSystemBattery: false
    property bool acOnline: true

    Process {
        id: powerProcess
        command: ["sh", "-c",
            "ac=0; bat=0; for dir in /sys/class/power_supply/*; do [ -d \"$dir\" ] || continue; " +
            "type=$(cat \"$dir/type\" 2>/dev/null); scope=$(cat \"$dir/scope\" 2>/dev/null); " +
            "if [ \"$type\" = Battery ]; then [ \"$scope\" = Device ] || bat=1; continue; fi; " +
            "[ \"$(cat \"$dir/online\" 2>/dev/null)\" = 1 ] && ac=1; done; printf '%s %s\\n' \"$bat\" \"$ac\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(" ");
                root.hasSystemBattery = parts[0] === "1";
                root.acOnline = parts[1] === "1";
            }
        }
    }

    Timer {
        interval: 5000
        running: root.hasSystemBattery
        repeat: true
        onTriggered: if (!powerProcess.running) powerProcess.running = true
    }

    IdleMonitor {
        timeout: 600
        enabled: root.hasSystemBattery && !root.stayAwake && !root.appInhibit
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle && !root.acOnline) {
                root.lockSession();
                suspendTimer.restart();
            }
        }
    }

    Timer {
        id: suspendTimer
        interval: 750
        onTriggered: if (root.hasSystemBattery && !root.acOnline)
            Quickshell.execDetached(["systemctl", "suspend"])
    }

    function saveSettings() {
        if (!settingsLoaded) return;
        settingsFile.setText(JSON.stringify({
            stayAwake: stayAwake,
            autoLock: autoLock
        }, null, 2) + "\n");
    }

    // screensaver-bridge's state, read once at start (the bridge pushes later
    // changes over IPC) so a restart of this shell keeps a running inhibit.
    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/screensaver-inhibit.json"
        printErrors: false
        blockWrites: true
        onLoaded: {
            try {
                root.appInhibit = JSON.parse(text()).inhibited === true;
            } catch (error) {}
        }
    }

    // Hand-editable JSON; missing file means the defaults above.
    FileView {
        id: settingsFile
        path: "/home/sergio/.config/quickshell-idle/settings.json"
        printErrors: false
        blockWrites: true
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (typeof saved.stayAwake === "boolean") root.stayAwake = saved.stayAwake;
                if (typeof saved.autoLock === "boolean") root.autoLock = saved.autoLock;
            } catch (error) {}
            root.settingsLoaded = true;
        }
        onLoadFailed: root.settingsLoaded = true
    }
}
