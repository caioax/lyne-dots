pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import "../../../components/"
import "../../../services/launcherIcons.js" as Icons

// One icon of the LauncherIconPicker: `value` is its bar.launcher.icon
Rectangle {
    id: tile

    property string value
    property string name
    // Name beside the icon instead of in a tooltip
    property bool named: false
    property bool isCurrent: false
    // Background at rest (SettingRow.controlColor)
    property color baseColor: Config.surface1Color
    readonly property var shown: Icons.resolve(value, DistroService.ids)
    readonly property string glyph: shown.glyph

    signal clicked

    implicitHeight: Config.fontSizeIcon + Config.padding * 3
    implicitWidth: named ? content.implicitWidth + Config.padding * 4 : implicitHeight
    radius: Config.radius
    color: isCurrent ? Qt.alpha(Config.accentColor, 0.14) : tileMouse.containsMouse ? Config.surface2Color : tile.baseColor
    border.width: 1
    border.color: Qt.alpha(Config.accentColor, isCurrent ? 0.6 : 0)
    scale: tileMouse.pressed ? 0.97 : 1

    Behavior on scale {
        NumberAnimation {
            duration: Config.animDurationShort
        }
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: Config.spacing

        LyneLogo {
            anchors.verticalCenter: parent.verticalCenter
            visible: tile.shown.id === "lyne"
            height: Config.fontSizeLarge
        }

        LauncherShape {
            anchors.verticalCenter: parent.verticalCenter
            visible: tile.glyph === "" && tile.shown.id !== "lyne"
            shape: tile.shown.id
            height: Config.fontSizeIcon
            color: tile.isCurrent ? Config.accentColor : Config.textColor
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: tile.glyph !== ""
            text: tile.glyph
            font.family: Config.font
            font.pixelSize: Config.fontSizeIcon
            color: tile.isCurrent ? Config.accentColor : Config.textColor
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: tile.named
            text: tile.name
            font.family: Config.font
            font.pixelSize: Config.fontSizeSmall
            font.bold: tile.isCurrent
            color: tile.isCurrent ? Config.accentColor : Config.textColor
        }
    }

    MouseArea {
        id: tileMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: tile.isCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: tile.clicked()
    }

    QsToolTip {
        text: tile.named ? "" : tile.name
        shown: tileMouse.containsMouse
    }
}
