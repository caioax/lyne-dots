pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import "btBattery.js" as BtBattery

Singleton {
    id: root

    // Gets the system's default adapter. Can be null if there is no bluetooth.
    property var adapter: Bluetooth?.defaultAdapter

    // Reactive properties (return false if there is no adapter)
    readonly property bool isPowered: (adapter && adapter.enabled) === true
    readonly property bool isDiscovering: (adapter && adapter.discovering) === true

    // Property to know if we are visible to others (useful for the UI)
    readonly property bool isDiscoverable: (adapter && adapter.discoverable) === true

    // Icon for the current bluetooth status
    readonly property string systemIcon: {
        if (!isPowered)
            return "󰂲";

        if (devicesList.some(dev => dev.connected))
            return "󰂱";

        return "";
    }

    // List of connected devices only
    readonly property var connectedDevices: {
        return devicesList.filter(dev => dev.connected);
    }

    // Count (For use in the UI)
    readonly property int connectedDevicesCount: connectedDevices.length

    // Lowest settled battery of the connected devices for the bar:
    // { percentage (-1 = none), tone, alert } (btBattery.js)
    readonly property var batterySummary: BtBattery.summary(Object.values(_levels))

    // Settled battery levels by device address
    property var _levels: ({})

    function _setLevel(address: string, level: int) {
        const levels = Object.assign({}, _levels);
        if (level < 0)
            delete levels[address];
        else
            levels[address] = level;
        _levels = levels;
    }

    // Per device: connect/disconnect notifications and the settled battery.
    // A device can report a placeholder level on connect (Xbox controllers
    // send 50%, the real level ~4 s later): a level counts once it changes
    // after the first report, or 8 s after connecting. The model is the
    // ObjectModel itself, not `.values`: a new array on every device found
    // while scanning would rebuild every delegate.
    Instantiator {
        model: root.adapter?.devices ?? null

        delegate: QtObject {
            id: watch

            required property BluetoothDevice modelData
            readonly property bool connected: modelData.connected
            readonly property bool hasBattery: modelData.batteryAvailable
            readonly property int level: Math.round(modelData.battery * 100)
            property bool settled: false
            property int firstLevel: -1
            property string notifId: ""
            // Set once created: the first `connected` is the state, not a change
            property bool ready: false
            readonly property int shownLevel: connected && settled && hasBattery ? level : -1

            onShownLevelChanged: root._setLevel(modelData.address, shownLevel)
            onLevelChanged: seen()
            onHasBatteryChanged: seen()
            onConnectedChanged: {
                if (!ready)
                    return;
                if (connected) {
                    settled = false;
                    firstLevel = -1;
                    notifId = "";
                    settleTimer.restart();
                    notifyProc.command = watch.notifyCommand(I18n.tr("Connected"), ["-p"]);
                    notifyProc.running = true;
                    seen();
                } else {
                    settleTimer.stop();
                    Quickshell.execDetached(notifyCommand(I18n.tr("Disconnected"), []));
                }
            }
            // Already connected when the shell starts: the level is real
            Component.onCompleted: {
                settled = connected;
                ready = true;
            }
            Component.onDestruction: root._setLevel(modelData.address, -1)

            function seen() {
                if (!connected || settled || !hasBattery)
                    return;
                if (firstLevel < 0)
                    firstLevel = level;
                else if (level !== firstLevel)
                    settle();
            }

            function settle() {
                if (settled)
                    return;
                settleTimer.stop();
                settled = true;
                if (hasBattery)
                    Quickshell.execDetached(notifyCommand(I18n.tr("Connected · %1% battery", level), []));
            }

            // Replaces the connect notification when its id is known
            function notifyCommand(body: string, extra: var): var {
                const replace = notifId ? ["-r", notifId] : [];
                return ["notify-send", "-e", "-a", I18n.tr("Bluetooth"), "-i", modelData.icon || "bluetooth", ...extra, ...replace, root.deviceName(modelData), body];
            }

            readonly property Timer settleTimer: Timer {
                interval: 8000
                onTriggered: watch.settle()
            }

            readonly property Process notifyProc: Process {
                stdout: StdioCollector {
                    onStreamFinished: watch.notifId = text.trim()
                }
            }
        }
    }

    // Smart text (For the Dashboard sublabel)
    readonly property string statusText: {
        if (!isPowered)
            return I18n.tr("Off");

        const count = connectedDevices.length;

        if (count === 0)
            return I18n.tr("On");

        if (count === 1)
            return deviceName(connectedDevices[0]);

        // If there is more than 1, return the count
        return count + " devices";
    }

    // The smart device list
    readonly property var devicesList: {
        if (!adapter || !adapter.devices)
            return [];

        // Quickshell's 'values' is not a pure JS Array, so we convert it
        // to ensure that .sort() works without errors.
        let list = Array.from(adapter.devices.values);

        // Sorting function
        return list.sort((a, b) => {
            // Connected devices appear first at the top
            if (a.connected && !b.connected)
                return -1;
            if (!a.connected && b.connected)
                return 1;

            // Known devices (Paired or Trusted) appear before new ones
            const aKnown = a.paired || a.trusted;
            const bKnown = b.paired || b.trusted;
            if (aKnown && !bKnown)
                return -1;
            if (!aKnown && bKnown)
                return 1;

            // Finally, alphabetical order by name
            const nameA = root.deviceName(a).toLowerCase();
            const nameB = root.deviceName(b).toLowerCase();
            return nameA.localeCompare(nameB);
        });
    }

    // --- ACTIONS ---

    // Toggle Power (On/Off). Off is an rfkill block: systemd-rfkill restores
    // it at boot, while BlueZ powers every adapter on when it starts
    // (AutoEnable), so a plain power off didn't survive a reboot
    function togglePower() {
        if (!adapter)
            return;
        if (adapter.enabled) {
            Quickshell.execDetached(["rfkill", "block", "bluetooth"]);
        } else if (adapter.state === BluetoothAdapterState.Blocked) {
            _powerOnPending = true;
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]);
        } else {
            adapter.enabled = true;
        }
    }

    // Unblocked: power the adapter on (BlueZ may leave it off)
    property bool _powerOnPending: false

    Connections {
        target: root.adapter
        enabled: root._powerOnPending

        function onStateChanged() {
            if (root.adapter.state === BluetoothAdapterState.Blocked)
                return;
            root._powerOnPending = false;
            if (!root.adapter.enabled)
                root.adapter.enabled = true;
        }
    }

    // Toggle Search (Scan)
    function toggleScan() {
        if (!adapter)
            return;

        if (adapter.discovering) {
            // If the user clicked to stop manually
            adapter.discovering = false;
            scanTimer.stop();
        } else {
            // If the user clicked to start
            adapter.discovering = true;
            scanTimer.restart();
        }
    }

    // Timer to automatically stop the Scan
    Timer {
        id: scanTimer
        interval: 10000 // 10 Seconds
        repeat: false
        onTriggered: {
            if (root.adapter && root.adapter.discovering) {
                root.adapter.discovering = false;
            }
        }
    }

    // Connect/Disconnect
    function toggleConnection(device) {
        if (!device)
            return;

        if (device.connected) {
            device.disconnect();
            return;
        }

        if (device.state === BluetoothDeviceState.Connecting) {
            console.log("Please wait, device is already connecting...");
        }

        // Try to mark as trusted before connecting.
        // Vital for headphones on Linux without a visual PIN agent.
        try {
            device.trusted = true;
        } catch (e) {
            console.warn("Could not set trusted automatically." + e);
        }

        if (!device.paired) {
            try {
                device.pair();
            } catch (e) {
                console.error("Error pairing: " + e);
            }
            return;
        }

        device.connect();
    }

    // Make visible/invisible to other devices
    function toggleDiscoverable() {
        adapter.discoverable = !adapter.discoverable;
    }

    // Function to check if the device is trying to connect
    function getIsConnecting(device) {
        return device.state === BluetoothDeviceState.Connecting;
    }

    // Forget device
    function forgetDevice(device) {
        if (device) {
            device.forget();
        }
    }

    // Device kind from the BlueZ icon property or, failing that, its name
    function deviceKind(device): var {
        const iconProp = (device?.icon || "").toLowerCase();
        const name = (device?.name || device?.deviceName || "").toLowerCase();
        const has = keys => keys.some(k => iconProp.includes(k) || name.includes(k));

        if (has(["headset", "headphone", "audio", "airpod", "buds", "wh-", "wf-", "jbl", "soundcore", "speaker"]))
            return {
                "icon": "",
                "label": I18n.tr("Audio")
            };
        if (has(["mouse"]))
            return {
                "icon": "󰍽",
                "label": I18n.tr("Mouse")
            };
        if (has(["keyboard"]))
            return {
                "icon": "",
                "label": I18n.tr("Keyboard")
            };
        if (has(["phone", "android", "iphone", "redmi", "galaxy", "pixel"]))
            return {
                "icon": "",
                "label": I18n.tr("Phone")
            };
        if (has(["gamepad", "joystick", "controller"]))
            return {
                "icon": "",
                "label": I18n.tr("Controller")
            };
        if (has(["computer", "laptop"]))
            return {
                "icon": "󰌢",
                "label": I18n.tr("Computer")
            };
        if (has(["tv"]))
            return {
                "icon": "󰔂",
                "label": "TV"
            };
        return {
            "icon": "",
            "label": I18n.tr("Device")
        };
    }

    function getDeviceIcon(device) {
        return deviceKind(device).icon;
    }

    function deviceName(device): string {
        return device?.name || device?.deviceName || device?.address || I18n.tr("Unknown");
    }

    function isKnown(device): bool {
        return device.paired || device.trusted;
    }

}
