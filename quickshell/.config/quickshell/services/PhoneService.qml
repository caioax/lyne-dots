pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "phone.js" as Lib

// Phones, tablets and computers paired in KDE Connect: the dashboard's
// Devices tab, and the panel that opens under the bar while something is
// dragged over its center (modules/phone). scripts/phone.py talks to KDE
// Connect; without it installed nothing here runs or shows
Singleton {
    id: root

    readonly property string _script: Qt.resolvedUrl("../scripts/phone.py").toString().replace("file://", "")

    // Paired devices, last used first (scripts/phone.py list)
    readonly property var devices: Lib.byRecent(_devices, _recent)
    property var _devices: []
    readonly property bool installed: binaries.installed["kdeconnect-cli"] === true

    // Device id -> { action, state, text }: what an action on it is doing or
    // how it ended, for a few seconds. state: "busy", "done" or "failed"
    property var notes: ({})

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
    readonly property int _doneDelay: 2000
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
            text
        };
        notes = copy;
    }

    function _clearNote(id: string, note: var): void {
        if (notes[id] !== note)
            return;
        const copy = Object.assign({}, notes);
        delete copy[id];
        notes = copy;
    }

    function _finished(device: var, action: string, result: var): void {
        const done = result.state === "done";
        const text = done ? _doneText(device, action, result) : _errorText(device, result.error);
        const delay = done ? _doneDelay : _failedDelay;

        _note(device.id, action, done ? "done" : "failed", text);
        noteTimer.createObject(root, {
            deviceId: device.id,
            note: notes[device.id],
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

    // Never "sent": KDE Connect doesn't tell when, or whether, it got there
    function _doneText(device: var, action: string, result: var): string {
        if (action !== "send")
            return "";
        const handed = I18n.tr("Handed to %1", device.name);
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
            required property var note

            running: true
            onTriggered: {
                root._clearNote(deviceId, note);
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
        onTriggered: listProc.run(["python3", root._script, "list"])
    }

    QueuedProcess {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: root._devices = Lib.parseDevices(text)
        }
    }

    // Its first line says whether KDE Connect runs, which reads the list.
    // setpriv --pdeathsig ends it with the shell
    Process {
        id: monitorProc
        running: root.installed
        command: ["setpriv", "--pdeathsig", "TERM", "--", "gdbus", "monitor", "--session", "--dest", "org.kde.kdeconnect"]
        stdout: SplitParser {
            onRead: line => {
                if (Lib.changesDevices(line))
                    root.refresh();
            }
        }
        onExited: restartTimer.start()
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: monitorProc.running = root.installed
    }
}
