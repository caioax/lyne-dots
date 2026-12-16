pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import "../../../components/"

// One icon of the LauncherIconPicker: `value` is its bar.launcher.icon. It
// moves like in the bar, unless Animate is off: on hover, and on click as if
// the launcher opened and closed
Rectangle {
    id: tile

    property string value
    property string name
    property bool isCurrent: false

    signal clicked

    implicitHeight: Config.fontSizeIcon + Config.padding * 3
    implicitWidth: implicitHeight
    radius: Config.radius
    color: isCurrent ? Qt.alpha(Config.accentColor, 0.14) : Qt.alpha(Config.surface2Color, tileMouse.containsMouse ? 1 : 0)
    border.width: 1
    border.color: Qt.alpha(Config.accentColor, isCurrent ? 0.6 : 0)

    Behavior on color {
        enabled: !Config.themeTransitioning
        ColorAnimation {
            duration: Config.animDurationShort
        }
    }

    LauncherIcon {
        anchors.centerIn: parent
        icon: tile.value
        animate: Config.barLauncherAnimate
        hovered: tileMouse.containsMouse
        pressed: tileMouse.pressed
        active: openTimer.running
        logoSize: Config.fontSizeLarge
        iconSize: Config.fontSizeIcon
        color: tile.isCurrent ? Config.accentColor : Config.textColor
    }

    // How long the click shows the icon as open: the logo's ride and a moment
    Timer {
        id: openTimer
        interval: Config.animDurationLong * 4
    }

    MouseArea {
        id: tileMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            openTimer.restart();
            tile.clicked();
        }
    }

    QsToolTip {
        text: tile.name
        shown: tileMouse.containsMouse
    }
}
