pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Contention Box: the security-audit sandboxes
// run by torboxd (root, /run/torboxd/torboxd.sock). One long-lived
// `GET /v1/events` stream feeds every snapshot (machines, trash, storage), so
// nothing here polls; actions are one curl each and the stream reports the
// result. Only shown where torboxd.service is installed (theseus).
Singleton {
    id: box

    readonly property string socket: "/run/torboxd/torboxd.sock"
    readonly property string project: "/home/sergio/.t3/projects/contention-box"
    readonly property string storage: "/srv/contention"

    property bool installed: false
    property bool reachable: false
    property var machines: []
    property var trash: []
    property var disk: null           // {totalBytes, freeBytes} of /srv/contention
    property string lastError: ""

    readonly property int runningCount: machines.filter(m => m.state === "running").length
    readonly property bool busy: machines.some(m => m.state === "starting" || m.state === "stopping")
    readonly property bool failing: machines.some(m => m.state === "error")

    Process {
        running: true
        command: ["test", "-e", "/etc/systemd/system/torboxd.service"]
        onExited: code => box.installed = code === 0
    }

    // ---- The event stream: SSE lines, one `data:` per snapshot ----
    Process {
        id: stream
        running: box.installed
        command: ["curl", "-sSN", "--unix-socket", box.socket, "http://torboxd/v1/events"]
        stdout: SplitParser {
            onRead: line => {
                if (!line.startsWith("data: ")) return;
                try {
                    const snap = JSON.parse(line.slice(6));
                    box.machines = snap.machines || [];
                    box.trash = snap.trash || [];
                    box.disk = (snap.storage || {}).disk || null;
                    box.reachable = true;
                } catch (e) {}
            }
        }
        onExited: {
            box.reachable = false;
            reconnect.restart();
        }
    }
    // A missing socket costs nothing to retry; torboxd restarts in seconds.
    Timer { id: reconnect; interval: 5000; onTriggered: if (box.installed) stream.running = true }

    // ---- Requests: curl prints the body, then the status on its own line ----
    Component {
        id: requestComponent
        Process {
            id: request
            property var done: null
            stdout: StdioCollector {
                id: collected
                onStreamFinished: {
                    const text = collected.text;
                    const cut = text.lastIndexOf("\n");
                    const status = parseInt(text.slice(cut + 1)) || 0;
                    let body = null;
                    try { body = JSON.parse(text.slice(0, cut)); } catch (e) {}
                    const ok = status >= 200 && status < 300;
                    if (!ok) box.lastError = body && body.error ? body.error
                        : status === 0 ? "torboxd not reachable" : "HTTP " + status;
                    if (request.done) request.done(ok, body);
                    request.destroy();
                }
            }
        }
    }

    function call(method, path, body, done) {
        const args = ["curl", "-sS", "--unix-socket", socket, "-X", method,
                      "-w", "\n%{http_code}", "http://torboxd" + path];
        if (body !== undefined && body !== null)
            args.push("-H", "Content-Type: application/json", "--data-binary", JSON.stringify(body));
        lastError = "";
        const proc = requestComponent.createObject(box, { "command": args, "done": done || null });
        proc.running = true;
    }

    function enc(name) { return encodeURIComponent(name); }
    function start(name) { call("POST", "/v1/machines/" + enc(name) + "/start"); }
    function stop(name) { call("POST", "/v1/machines/" + enc(name) + "/stop"); }
    function create(name, done) { call("POST", "/v1/machines", { "name": name }, done); }
    function trashMachine(name) { call("DELETE", "/v1/machines/" + enc(name)); }
    function restore(id) { call("POST", "/v1/trash/" + enc(id) + "/restore"); }
    function purge(id, name) { call("DELETE", "/v1/trash/" + enc(id), { "confirmName": name }); }
    function allowlist(name, done) { call("GET", "/v1/machines/" + enc(name) + "/allowlist", null, done); }
    function saveAllowlist(name, text, done) {
        call("PUT", "/v1/machines/" + enc(name) + "/allowlist", { "text": text }, done);
    }

    // Joins the machine's tmux session (Pi in the first window), as `make attach` does.
    function attach(name) {
        Quickshell.execDetached(["kitty", "--title", "contention · " + name,
                                 "make", "-C", project, "attach", "NAME=" + name]);
    }
    function openExchange(name) {
        Quickshell.execDetached(["xdg-open", storage + "/instances/" + name + "/exchange"]);
    }

    function bytes(n) {
        if (n === null || n === undefined) return "–";
        const gib = n / 1073741824;
        if (gib >= 10) return gib.toFixed(0) + " GB";
        if (gib >= 1) return gib.toFixed(1) + " GB";
        return (n / 1048576).toFixed(0) + " MB";
    }
}
