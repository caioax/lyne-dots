pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "updateCounts.js" as UpdateCounts

// System and app updates (pacman and the AUR, or dnf; Flatpak), off until
// systemUpdates.check turns it on (Settings › About › System updates).
// Counted ten seconds after the shell starts and every few hours
// (scripts/system-updates.sh count), shown by the bar's update button, and
// notified when the count goes up. A source that can't be checked (offline)
// keeps its last count: failedText names it.
// Updating runs scripts/system-updates.sh run in the floating terminal, where
// each package manager asks first, and counts again when it closes.
// dnf skips a repo whose signing key the user hasn't accepted: skippedKeys
// names them, and updating asks about them first.
// With Topgrade installed the update goes through it; Settings › About
// installs it when it's missing (hasTopgrade)
Singleton {
    id: root

    readonly property string script: Quickshell.shellDir + "/scripts/system-updates.sh"
    readonly property bool enabled: StateService.get("systemUpdates.check", false)
    readonly property int intervalHours: StateService.get("systemUpdates.intervalHours", 6)

    readonly property var _none: ({
            system: 0,
            aur: 0,
            flatpak: 0,
            keys: "",
            failed: []
        })
    property var counts: _none
    readonly property int total: UpdateCounts.total(counts)
    readonly property string skippedKeys: counts.keys
    readonly property string skippedText: skippedKeys === "" ? "" : I18n.tr("Not counted: %1. Click to check its signing key", skippedKeys)
    readonly property string failedText: {
        const names = {
            system: DistroService.fedora ? "dnf" : "pacman",
            aur: "AUR",
            flatpak: "Flatpak"
        };
        return counts.failed.length === 0 ? "" : I18n.tr("Couldn't check for updates: %1", counts.failed.map(source => names[source]).join(", "));
    }

    property bool hasTopgrade: false
    readonly property bool checking: countProc.running
    readonly property bool running: runProc.running

    // Ten seconds in: soon back after a reload. A login without network yet is
    // counted again by retryTimer
    property bool _started: false
    property bool _retried: false

    function check() {
        if (enabled && !runProc.running)
            countProc.running = true;
    }

    function _runInTerminal(args) {
        if (runProc.running)
            return;
        runProc.command = AppsService.floatingTerminalArgv(["bash", script, ...args]);
        runProc.running = true;
    }

    function runUpdate() {
        _runInTerminal(["run", "--wait"]);
    }

    function installTopgrade() {
        _runInTerminal(["install-topgrade"]);
    }

    function _counted(text) {
        // Turned off while it counted
        if (!enabled)
            return;
        counts = UpdateCounts.parse(text, counts);
        _maybeNotify();
        // Once: a laptop that was still offline, not a repo that's gone
        if (counts.failed.length === 0)
            _retried = false;
        else if (!_retried) {
            _retried = true;
            retryTimer.start();
        }
    }

    function _maybeNotify() {
        const before = StateService.get("systemUpdates.notified", 0);
        const more = total > before;
        const newKeys = skippedKeys !== "" && skippedKeys !== StateService.get("systemUpdates.notifiedKeys", "");
        StateService.set("systemUpdates.notified", UpdateCounts.notified(counts, before));
        if (!counts.failed.includes("system"))
            StateService.set("systemUpdates.notifiedKeys", skippedKeys);
        if (!more && !newKeys)
            return;
        const parts = [];
        if (counts.system > 0)
            parts.push(I18n.tr("System: %1", counts.system));
        if (counts.aur > 0)
            parts.push(I18n.tr("AUR: %1", counts.aur));
        if (counts.flatpak > 0)
            parts.push(I18n.tr("Flatpak: %1", counts.flatpak));
        const title = total > 0 ? I18n.trn("%n update available", "%n updates available", total) : I18n.tr("Some updates aren't counted");
        const body = [parts.join(" · "), skippedText].filter(line => line !== "").join("\n");
        notifier.createObject(root, {
            command: ["timeout", "12h", "notify-send", "-a", I18n.tr("Updates"), "-i", "system-software-update", "-A", "default=" + I18n.tr("Update"), "-A", "update=" + I18n.tr("Update"), title, body]
        });
    }

    // Also when state.json loads at the start: the first count waits for
    // startTimer then
    onEnabledChanged: {
        if (!enabled)
            counts = _none;
        else if (_started)
            check();
    }

    Timer {
        id: startTimer
        running: true
        interval: 10 * 1000
        onTriggered: {
            root._started = true;
            root.check();
        }
    }

    Timer {
        running: root.enabled
        repeat: true
        interval: Math.max(1, root.intervalHours) * 60 * 60 * 1000
        onTriggered: root.check()
    }

    Timer {
        id: retryTimer
        interval: 10 * 60 * 1000
        onTriggered: root.check()
    }

    Process {
        id: countProc
        command: ["bash", root.script, "count"]

        stdout: StdioCollector {
            onStreamFinished: root._counted(text)
        }
    }

    // The terminal closes when the update is done: count again
    Process {
        id: runProc
        onExited: {
            topgradeProc.running = true;
            root.check();
        }
    }

    Process {
        id: topgradeProc
        running: true
        command: ["sh", "-c", "command -v topgrade"]
        onExited: code => root.hasTopgrade = code === 0
    }

    // notify-send prints the chosen action; it waits while the notification
    // lives (also in the history), up to 12 hours. One process each: a
    // waiting one must not swallow the next notification
    Component {
        id: notifier

        Process {
            id: notifyProc
            running: true

            stdout: StdioCollector {
                onStreamFinished: {
                    const action = text.trim();
                    if (action === "update" || action === "default")
                        root.runUpdate();
                    notifyProc.destroy();
                }
            }
        }
    }

    IpcHandler {
        target: "systemupdates"

        function check(): void {
            root.check();
        }

        function update(): void {
            root.runUpdate();
        }
    }
}
