import QtQuick
import qs.config
import qs.services

// The center of the bar, wider than the clock so it's easy to reach: a drag
// that stays on it opens the drop panel. It takes nothing itself, the
// devices in the panel do
DragArea {
    id: root

    required property string screenName

    readonly property int hoverDelay: 150

    width: Math.min(400, parent.width)
    height: Config.barReservedHeight
    enabled: PhoneService.dropEnabled

    // Hyprland reports a drag entering a surface at its middle, wherever it
    // is; its next move is right and leaves the zone before this fires
    Timer {
        interval: root.hoverDelay
        running: root.containsDrag && PhoneService.dropScreen !== root.screenName
        onTriggered: PhoneService.openDrop(root.screenName)
    }

    onDropped: drop => drop.accepted = false
}
