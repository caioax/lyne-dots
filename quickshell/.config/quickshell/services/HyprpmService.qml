pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// After a Hyprland update and a reboot, hyprpm plugins built for the old one
// don't load. hyprpm builds against the running Hyprland, so they can't be
// rebuilt during the update: a minute after the shell starts this checks them
// (scripts/hyprpm-plugins.sh) and rebuilds the stale ones in the floating
// terminal, since hyprpm update asks for the password. Nothing happens
// without plugins
Singleton {
    id: root

    readonly property string script: Quickshell.shellDir + "/scripts/hyprpm-plugins.sh"
    readonly property bool rebuilding: rebuildProc.running

    Timer {
        running: true
        interval: 60 * 1000
        onTriggered: checkProc.running = true
    }

    Process {
        id: checkProc
        command: ["bash", root.script, "check"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "stale")
                    rebuildProc.running = true;
            }
        }
    }

    Process {
        id: rebuildProc
        command: AppsService.floatingTerminalArgv(["bash", root.script, "rebuild"])
    }
}
