pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "storage.js" as Lib

// Every mounted drive for the dashboard's Storage tab, read from lsblk while
// something holds it (acquire()/release(), a Watcher), so a plugged-in stick
// shows up without a restart. Removable drives can be ejected: unmounted,
// then powered off through UDisks
Singleton {
    id: root

    property var drives: [] // storage.js parse()
    property bool ready: false
    // Path of the drive being ejected ("" = none)
    property string ejecting: ""

    property int _watchers: 0

    function acquire(): void {
        _watchers++;
        refresh();
    }

    function release(): void {
        _watchers = Math.max(0, _watchers - 1);
    }

    function refresh(): void {
        if (!listProc.running)
            listProc.running = true;
    }

    function transportLabel(tran: string): string {
        return Lib.transportLabel(tran);
    }

    function formatSize(bytes: real): string {
        return Lib.formatSize(bytes);
    }

    // Only removable drives: the page asks for confirmation first
    function eject(drive: var): void {
        if (!drive?.removable || ejectProc.running)
            return;
        ejecting = drive.path;
        ejectProc.driveName = drive.model || drive.name;
        ejectProc.command = ["bash", "-c", `
            for v in "\${@:2}"; do
                udisksctl unmount --no-user-interaction -b "$v" >/dev/null || exit 1
            done
            udisksctl power-off --no-user-interaction -b "$1"
        `, "eject", drive.path, ...drive.volumes.map(v => v.path)];
        ejectProc.running = true;
    }

    Timer {
        interval: 10000
        running: root._watchers > 0
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: listProc
        command: ["lsblk", "-J", "-b", "-o", "NAME,PATH,TYPE,TRAN,RM,MODEL,LABEL,FSTYPE,SIZE,FSSIZE,FSUSED,MOUNTPOINTS"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.drives = Lib.parse(text);
                root.ready = true;
            }
        }
    }

    Process {
        id: ejectProc

        property string driveName: ""

        stderr: StdioCollector {
            id: ejectErr
        }
        onExited: code => {
            root.ejecting = "";
            root.refresh();
            const body = code === 0 ? I18n.tr("%1 can be unplugged", driveName) : (ejectErr.text.trim() || I18n.tr("%1 is still in use", driveName));
            Quickshell.execDetached(["notify-send", "-a", I18n.tr("Storage"), "-i", code === 0 ? "media-eject" : "dialog-error", code === 0 ? I18n.tr("Drive ejected") : I18n.tr("Could not eject the drive"), body]);
        }
    }
}
