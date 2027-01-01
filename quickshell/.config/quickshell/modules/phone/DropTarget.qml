pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

// One device in the drop panel: lights up under the drag, sends what is
// dropped on it, and says how that went
Rectangle {
    id: root

    required property var modelData

    readonly property bool available: modelData.reachable && modelData.plugins.includes("share")
    readonly property var note: PhoneService.notes[modelData.id] ?? null
    readonly property bool failed: note?.state === "failed"
    readonly property color accent: failed ? Config.errorColor : Config.accentColor
    readonly property bool lit: area.containsDrag || note !== null

    radius: Config.radius
    color: lit ? Qt.alpha(accent, 0.18) : Config.cardColor
    border.width: 2
    border.color: lit ? accent : Config.surface2Color
    opacity: available ? 1 : 0.5

    Behavior on color {
        enabled: !Config.themeTransitioning
        ColorAnimation {
            duration: Config.animDurationShort
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Config.spacing
        spacing: Config.padding

        Item {
            Layout.fillHeight: true
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.failed ? "\u{f0026}" : root.note?.state === "done" ? "\u{f012c}" : PhoneService.deviceIcon(root.modelData.type)
            font.family: Config.font
            font.pixelSize: Config.fontSizeIconLarge
            color: root.lit ? root.accent : Config.textColor
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.modelData.name
            elide: Text.ElideRight
            font.family: Config.font
            font.pixelSize: Config.fontSizeNormal
            font.bold: true
            color: Config.textColor
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.note?.text || (root.available ? I18n.tr("Drop to send") : root.modelData.reachable ? I18n.tr("Doesn't take files") : I18n.tr("Offline"))
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.family: Config.font
            font.pixelSize: Config.fontSizeSmall
            color: Config.subtextColor
        }

        Item {
            Layout.fillHeight: true
        }
    }

    DragArea {
        id: area
        anchors.fill: parent
        enabled: root.available
        onDropped: drop => {
            if (PhoneService.sendDropped(root.modelData, drop.getDataAsString("text/uri-list")))
                drop.accept(Qt.CopyAction);
            else
                drop.accepted = false;
        }
    }
}
