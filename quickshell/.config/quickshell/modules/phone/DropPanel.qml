pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../../components/"

// Panel under the bar clock while something is dragged: one target per
// device. One per bar; shows itself while PhoneService.dropScreen names its
// screen
QsPopupWindow {
    id: root

    readonly property bool wanted: PhoneService.dropScreen !== "" && PhoneService.dropScreen === (screen?.name ?? "")
    readonly property int targetWidth: Config.fontSizeNormal * 13
    readonly property int targetHeight: Config.fontSizeNormal * 9
    readonly property int targetCount: Math.max(1, PhoneService.dropTargets.length)

    moduleName: "PhoneDrop"
    passive: true
    visible: false
    popupWidth: targetWidth * targetCount + Config.spacing * (targetCount - 1) + contentMargin * 2
    contentImplicitHeight: targetHeight
    popupMaxHeight: targetHeight + contentMargin * 2

    // Later: showing the window sets its screen, which `wanted` reads
    onWantedChanged: Qt.callLater(_sync)

    function _sync(): void {
        if (wanted)
            reopen();
        else
            closeWindow();
    }

    // Closed by something else (a shortcut opening another popup)
    onClosing: {
        if (wanted)
            PhoneService.closeDrop();
    }

    // The gaps between the targets: the panel stays open over them
    DragArea {
        anchors.fill: parent
        anchors.margins: -root.contentMargin
        onDropped: drop => drop.accepted = false
    }

    RowLayout {
        anchors.fill: parent
        spacing: Config.spacing

        Repeater {
            model: PhoneService.dropTargets

            DropTarget {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}
