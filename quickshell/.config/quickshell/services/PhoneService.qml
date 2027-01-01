pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "phone.js" as Lib

// Phones, tablets and computers paired in KDE Connect: the dashboard's
// Devices tab, and the panel that opens under the bar while something is
// dragged over its center (modules/phone). scripts/phone.py talks to KDE
// Connect; without it installed, or turned off in Settings › Devices, nothing
// here runs or shows
Singleton {
    id: root

    readonly property string _script: Qt.resolvedUrl("../scripts/phone.py").toString().replace("file://", "")

    // Paired devices, last used first (scripts/phone.py list)
    readonly property var devices: Lib.byRecent(_devices, _recent)
    property var _devices: []
    readonly property bool installed: binaries.installed["kdeconnect-cli"] === true
    readonly property bool active: installed && !StateService.isLoading && StateService.get("phone.enabled", true)

    // Device id -> { action, state, text, serial }: what an action on it is doing or
    // how it ended, for a few seconds. state: "busy", "done" or "failed"
    property var notes: ({})
    // Tells a timer whether its note is still the one shown
    property int _noteSerial: 0

    function deviceIcon(type: string): string {
        return Lib.deviceIcon(type);
    }

    function batteryIcon(charging: bool): string {
        return Lib.batteryIcon(charging);
    }

    function signalIcon(strength: int): string {
        return Lib.signalIcon(strength);
    }

    // ========================================================================
    // DROP PANEL
    // ========================================================================

    readonly property bool dropEnabled: StateService.get("phone.dropPanel", true) && devices.length > 0
    // More would leave each one too narrow to aim at
    readonly property int maxTargets: 3
    readonly property var dropTargets: Lib.dropTargets(devices, maxTargets)

    // Screen the panel is open on ("" = closed)
    property string dropScreen: ""

    // Areas the drag is over right now. It leaves the bar before it enters
    // the panel, so the panel waits a moment before it closes
    property int _holds: 0
    readonly property int _leaveDelay: 300
    readonly property int _doneDelay: 1200
    readonly property int _failedDelay: 6000
    // Zipping a big folder takes longer: the result is a notification then
    readonly property int _busyDelay: 4000

    function openDrop(screenName: string): void {
        dropScreen = screenName;
    }

    function closeDrop(): void {
        closeTimer.stop();
        dropScreen = "";
    }

    function holdDrop(over: bool): void {
        _holds = Math.max(0, _holds + (over ? 1 : -1));
        if (_holds > 0)
            closeTimer.stop();
        else if (!closeTimer.running)
            _closeDropIn(_leaveDelay);
    }

    function _closeDropIn(delay: int): void {
        if (dropScreen === "" || _holds > 0)
            return;
        closeTimer.interval = delay;
        closeTimer.restart();
    }

    Timer {
        id: closeTimer
        onTriggered: root.closeDrop()
    }

    // A text/uri-list dropped on a device. False, said on the device, when
    // nothing in it can go
    function sendDropped(device: var, uriList: string): bool {
        const uris = Lib.sendableUris(uriList);
        if (uris.length === 0) {
            _finished(device, "send", {
                state: "failed",
                error: "unreadable"
            });
            return false;
        }
        send(device, uris);
        closeTimer.interval = _busyDelay;
        closeTimer.restart();
        return true;
    }

    // ========================================================================
    // ACTIONS
    // ========================================================================

    function send(device: var, uris: var): void {
        _recent = [device.id, ..._recent.filter(id => id !== device.id)];
        recentFile.setText(JSON.stringify(_recent) + "\n");
        _run(device, "send", uris);
    }

    function ring(device: var): void {
        _run(device, "ring", []);
    }

    function sendClipboard(device: var): void {
        _run(device, "clipboard", []);
    }

    // Mounts its files and opens them in the default file app
    function browse(device: var): void {
        _run(device, "browse", []);
    }

    function unmount(device: var): void {
        _run(device, "unmount", []);
    }

    function pickFiles(device: var): void {
        if (picker.running)
            return;
        picker.device = device;
        picker.running = true;
    }

    function openApp(): void {
        Quickshell.execDetached(["kdeconnect-app"]);
    }

    function _run(device: var, action: string, args: var): void {
        _note(device.id, action, "busy", action === "send" ? I18n.tr("Sending…") : "");
        actionProcess.createObject(root, {
            device: device,
            action: action,
            command: ["python3", _script, action, device.id, ...args]
        });
    }

    function _note(id: string, action: string, state: string, text: string): void {
        // A new object: reassigning the same one doesn't notify bindings
        const copy = Object.assign({}, notes);
        copy[id] = {
            action,
            state,
            text,
            serial: ++_noteSerial
        };
        notes = copy;
    }

    function _clearNote(id: string, serial: int): void {
        if (notes[id]?.serial !== serial)
            return;
        const copy = Object.assign({}, notes);
        delete copy[id];
        notes = copy;
    }

    function _finished(device: var, action: string, result: var): void {
        const done = result.state === "done";
        const text = done ? _doneText(action, result) : _errorText(device, result.error);
        // Names of skipped files take longer to read
        const delay = done && !(result.skipped?.length > 0) ? _doneDelay : _failedDelay;

        _note(device.id, action, done ? "done" : "failed", text);
        noteTimer.createObject(root, {
            deviceId: device.id,
            serial: notes[device.id].serial,
            interval: delay
        });

        const shown = dropScreen !== "" || (DashboardService.visible && DashboardService.tab === "devices");
        if (!shown && (action === "send" || !done))
            Quickshell.execDetached(["notify-send", "-a", "KDE Connect", "-i", done ? "kdeconnect" : "dialog-error", device.name, text]);
        if (action === "send")
            _closeDropIn(delay);
        if (action === "browse" && done)
            DashboardService.close();
        refresh();
    }

    // Never "sent": it only starts here. A slow or failed transfer gets a
    // notification (scripts/phone-transfers.py)
    function _doneText(action: string, result: var): string {
        if (action !== "send")
            return "";
        const handed = I18n.tr("Handed over");
        if (result.skipped.length === 0)
            return handed;
        return handed + " · " + I18n.tr("Skipped: %1", result.skipped.join(", "));
    }

    function _errorText(device: var, error: string): string {
        switch (error) {
        case "offline":
            return I18n.tr("%1 is offline", device.name);
        case "unreadable":
            return I18n.tr("None of these files can be read");
        case "space":
            return I18n.tr("Not enough disk space to zip the folder");
        case "zip":
            return I18n.tr("Couldn't zip the folder");
        case "mount":
            return I18n.tr("Couldn't open its files: check the file permission in KDE Connect on the device");
        default:
            return I18n.tr("KDE Connect didn't answer");
        }
    }

    Component {
        id: actionProcess

        Process {
            id: proc

            required property var device
            required property string action
            property var result: ({
                    state: "failed",
                    error: ""
                })

            running: true
            stdout: SplitParser {
                onRead: line => {
                    proc.result = JSON.parse(line);
                    if (proc.result.state === "zipping")
                        root._note(proc.device.id, proc.action, "busy", I18n.tr("Zipping %1…", proc.result.name));
                }
            }
            onExited: {
                root._finished(proc.device, proc.action, proc.result);
                proc.destroy();
            }
        }
    }

    Component {
        id: noteTimer

        Timer {
            id: timer

            required property string deviceId
            required property int serial

            running: true
            onTriggered: {
                root._clearNote(deviceId, serial);
                timer.destroy();
            }
        }
    }

    // One path per line; python turns each into a file:// URI, escapes included
    Process {
        id: picker

        property var device: null

        command: ["bash", "-c", `
            set -o pipefail
            zenity --file-selection --multiple --separator=$'\\n' --title="$1" 2>/dev/null |
                python3 -c 'import pathlib, sys; [print(pathlib.Path(p).as_uri()) for p in sys.stdin.read().splitlines()]'
        `, "bash", I18n.tr("Send to %1", device?.name ?? "")]
        stdout: StdioCollector {
            onStreamFinished: {
                const uris = Lib.sendableUris(text);
                if (uris.length > 0)
                    root.send(picker.device, uris);
            }
        }
    }

    // ========================================================================
    // TRANSFERS
    // ========================================================================

    // Notifies of files received, and of transfers that take long or fail.
    // Ends by itself on a desktop that already shows them (Plasma's service).
    // The system's python: python-dbus and python-gobject are installed there
    Process {
        readonly property var texts: ({
                FILES: I18n.tr("%1 files"),
                RECEIVING: I18n.tr("Receiving from %1"),
                RECEIVED: I18n.tr("Received from %1"),
                NOT_RECEIVED: I18n.tr("Couldn't receive from %1"),
                SENT: I18n.tr("Sent"),
                NOT_SENT: I18n.tr("Couldn't send"),
                CANCEL: I18n.tr("Cancel"),
                OPEN: I18n.tr("Open"),
                FOLDER: I18n.tr("Open folder")
            })

        running: root.active
        command: ["setpriv", "--pdeathsig", "TERM", "--", "env", ...Object.keys(texts).map(k => "LYNE_T_" + k + "=" + texts[k]), "/usr/bin/python3", Qt.resolvedUrl("../scripts/phone-transfers.py").toString().replace("file://", "")]
        stderr: SplitParser {
            onRead: line => console.warn("[PhoneTransfers] " + line)
        }
    }

    // ========================================================================
    // FILE MANAGER
    // ========================================================================

    // Keeps the devices mounted while they're in reach, and pinned in the
    // file manager's sidebar (phone.py list --pin)
    readonly property bool inFileManager: StateService.get("phone.fileManager", false)
    onInFileManagerChanged: {
        if (active)
            refresh();
    }

    // Ids mounted since they came in reach: once each, so one unmounted by
    // hand stays that way until it reconnects
    property var _mounted: []

    function _mountNew(): void {
        const inReach = _devices.filter(d => d.reachable && d.plugins.includes("sftp"));
        for (const device of inReach) {
            if (!device.mounted && !_mounted.includes(device.id))
                Quickshell.execDetached(["python3", _script, "mount", device.id]);
        }
        _mounted = inReach.map(d => d.id);
    }

    // ========================================================================
    // INSTALLING
    // ========================================================================

    property bool installing: false

    // In a terminal, as it asks for sudo; then KDE Connect's app, to pair
    function install(): void {
        if (installing)
            return;
        installing = true;
        _openOnceInstalled = true;
        const script = Qt.resolvedUrl("../scripts/phone-install.sh").toString().replace("file://", "");
        installProc.command = AppsService.floatingTerminalArgv(["bash", "-c", `"$0"; echo; read -rsn1 -p "Press any key to close"`, script]);
        installProc.running = true;
    }

    Process {
        id: installProc
        onExited: {
            root.installing = false;
            binaries.check(["kdeconnect-cli"]);
        }
    }

    // Set by install(), so finding it at the start opens nothing
    property bool _openOnceInstalled: false
    onInstalledChanged: {
        if (installed && _openOnceInstalled)
            openApp();
        _openOnceInstalled = false;
    }

    // ========================================================================
    // KEEPING UP WITH KDE CONNECT
    // ========================================================================

    // Ids of the devices last sent to, newest first. Not in state.json:
    // it's about this machine, not a setting
    property var _recent: []

    FileView {
        id: recentFile
        path: Quickshell.statePath("phone-recent.json")
        printErrors: false
        onLoaded: root._recent = Lib.parseDevices(text())
    }

    BinaryCheck {
        id: binaries
        Component.onCompleted: check(["kdeconnect-cli"])
    }

    function refresh(): void {
        refreshTimer.restart();
    }

    // One change sends several signals
    Timer {
        id: refreshTimer
        interval: 300
        onTriggered: {
            if (root.active)
                listProc.run(["python3", root._script, "list", ...(root.inFileManager ? ["--pin"] : [])]);
        }
    }

    QueuedProcess {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.active)
                    return;
                const listed = Lib.parseDevices(text);
                for (const device of Lib.reachChanges(root._devices, listed))
                    OsdService.showPhone(device.name, root.deviceIcon(device.type), device.reachable);
                root._devices = listed;
                if (root.inFileManager)
                    root._mountNew();
                else
                    root._mounted = [];
            }
        }
    }

    onActiveChanged: {
        monitorProc.running = active;
        if (active)
            return;
        closeDrop();
        _devices = [];
        _mounted = [];
        Quickshell.execDetached(["python3", _script, "unpin"]);
    }

    // Its first line says whether KDE Connect runs, which reads the list.
    // setpriv --pdeathsig ends it with the shell
    Process {
        id: monitorProc
        command: ["setpriv", "--pdeathsig", "TERM", "--", "gdbus", "monitor", "--session", "--dest", "org.kde.kdeconnect"]
        stdout: SplitParser {
            onRead: line => {
                if (Lib.changesDevices(line))
                    root.refresh();
            }
        }
        onExited: {
            if (root.active)
                restartTimer.start();
        }
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: monitorProc.running = root.active
    }
}
