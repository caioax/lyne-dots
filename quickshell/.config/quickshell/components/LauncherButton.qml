pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.services

// Bar button that opens the launcher. Shows the lyne-dots logo (or another
// icon, launcherIcons.js) in one of three styles:
//   logo    — no background at rest, a pill the size of the logo on hover
//   pill    — a soft accent pill that is always there
//   compact — a round button
// The icon and its motion are LauncherIcon. Right and middle click run the
// configured actions
BarButton {
    id: root

    property string style: Config.barLauncherStyle
    property string icon: Config.barLauncherIcon
    property bool animate: Config.barLauncherAnimate
    // Previews in Settings draw a static button (no service, no input)
    property bool live: true
    // Draws the hover background without the pointer (previews)
    property bool showLit: false

    readonly property bool lit: hovered || active || showLit

    // 0–1 progress of the hover/open background, animated as a number so the
    // colors themselves still switch at once on theme changes
    property real litProgress: lit ? 1 : 0
    Behavior on litProgress {
        NumberAnimation {
            duration: Config.animDuration
            easing.type: Easing.OutCubic
        }
    }

    // Only on the bar of the screen the launcher opened on: the open motion
    // runs for seconds and keeps the bar's window rendering at the refresh rate
    readonly property string screenName: QsWindow.window?.screen?.name ?? ""
    active: live && LauncherService.visible && (LauncherService.screenName === "" || LauncherService.screenName === screenName)
    enabled: live
    contentItem: content
    animateColor: false
    implicitWidth: style === "compact" ? implicitHeight : content.implicitWidth + Config.padding * 3
    color: {
        if (style === "pill")
            return Qt.alpha(Config.accentColor, 0.14 + 0.12 * litProgress);
        return Qt.alpha(Config.surface1Color, litProgress);
    }

    onClicked: LauncherService.toggle()
    onRightClicked: run(Config.barLauncherRightClick)
    onMiddleClicked: run(Config.barLauncherMiddleClick)

    function run(action: string) {
        switch (action) {
        case "actions":
        case "clipboard":
            LauncherService.toggleMode(action);
            break;
        case "settings":
            SettingsService.toggle();
            break;
        case "power":
            PowerService.toggle();
            break;
        }
    }

    LauncherIcon {
        id: content

        anchors.centerIn: parent
        icon: root.icon
        animate: root.live && root.animate
        hovered: root.hovered
        pressed: root.pressed
        active: root.active
        drawIn: true
        // A low bar has buttons smaller than the font
        iconSize: Math.min(Config.fontSizeLarge, Config.barButtonHeight)
    }
}
