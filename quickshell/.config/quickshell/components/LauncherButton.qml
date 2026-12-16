pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.services
import "../services/launcherIcons.js" as Icons

// Bar button that opens the launcher. Shows the lyne-dots logo (or another
// icon, launcherIcons.js) in one of three styles:
//   logo    — no background at rest, a pill the size of the logo on hover
//   pill    — a soft accent pill that is always there
//   compact — a round button
// With `bar.launcher.animate` the drawn icons (the logo and LauncherShape's)
// come alive (see MOTION); a glyph stays still. Right and middle click run the configured actions
BarButton {
    id: root

    property string style: Config.barLauncherStyle
    property string icon: Config.barLauncherIcon
    property bool animate: Config.barLauncherAnimate
    // Previews in Settings draw a static button (no service, no input)
    property bool live: true
    // Draws the hover background without the pointer (previews)
    property bool showLit: false

    // { id, glyph, animated }: what `icon` draws
    readonly property var shown: Icons.resolve(icon, DistroService.ids)

    readonly property string shownId: shown.id
    readonly property bool isLogo: shownId === "lyne"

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

    // --- MOTION ---
    // Driven as numbers, the logo maps them to its shape:
    //   hover  — the dot bounces: squashes, leaps stretched, lands flat, rebounds
    //   open   — the dot rides the whole line as a comet and comes home bigger;
    //            closing rides it back
    //   open   — then it breathes slowly twice and rests, grown, until the
    //            launcher closes (a looping animation would keep every
    //            window rendering at the refresh rate)
    //   press  — the logo squeezes and pops back on release
    //   start  — the line draws itself once and the dot pops in
    // LauncherShape has its own hover and open motions, one number each, and
    // the same press
    property real lift: 0
    property real stretch: 0
    property real travel: 0
    property bool travelReverse: false
    property real grow: 0
    property real breath: 0
    property real press: motionOn && pressed ? 1 : 0
    property real draw: 1
    property real pop: 1
    property real shapeHover: 0
    property real shapeOpen: 0

    readonly property bool motionOn: live && animate && shown.animated

    Behavior on press {
        NumberAnimation {
            duration: root.pressed ? Config.animDurationShort : Config.animDuration
            easing.type: root.pressed ? Easing.OutQuad : Easing.OutBack
            easing.overshoot: 4
        }
    }

    onHoveredChanged: {
        if (!hovered || !motionOn)
            return;
        if (!isLogo)
            shapeHoverAnim.start();
        else if (!travelAnim.running)
            bounceAnim.restart();
    }

    onActiveChanged: {
        if (!motionOn)
            return;
        if (!isLogo) {
            shapeOpenAnim.to = active ? 1 : 0;
            shapeOpenAnim.restart();
            return;
        }
        bounceAnim.stop();
        lift = 0;
        stretch = 0;
        travelAnim.stop();
        travelReverse = !active;
        travelAnim.from = active ? 0 : 1;
        travelAnim.to = active ? 1 : 0;
        // A close that interrupts the ride starts from where the dot is
        if (!active && travel > 0)
            travelAnim.from = travel;
        travelAnim.duration = Config.animDurationLong * (active ? 2 : 1.5);
        travelAnim.start();
        growAnim.to = active ? 1 : 0;
        growAnim.restart();
    }

    onMotionOnChanged: {
        if (!motionOn)
            rest();
    }
    onShownIdChanged: rest()

    // Stops every motion, with the logo whole even if it was still drawing
    function rest() {
        startDelay.stop();
        startAnim.stop();
        bounceAnim.stop();
        travelAnim.stop();
        growAnim.stop();
        draw = 1;
        pop = 1;
        lift = 0;
        stretch = 0;
        travel = 0;
        grow = 0;
        shapeHoverAnim.stop();
        shapeOpenAnim.stop();
        shapeHover = 0;
        shapeOpen = 0;
    }

    NumberAnimation {
        id: shapeHoverAnim
        target: root
        property: "shapeHover"
        from: 0
        to: 1
        duration: Config.animDuration * 3
    }

    NumberAnimation {
        id: shapeOpenAnim
        target: root
        property: "shapeOpen"
        duration: Config.animDurationLong
        easing.type: Easing.OutBack
    }

    NumberAnimation {
        id: travelAnim
        target: root
        property: "travel"
        easing.type: Easing.InOutCubic
        onStopped: root.travel = root.travel >= 1 ? 0 : root.travel
    }

    // The dot grows once it is home (the ride takes the first part)
    SequentialAnimation {
        id: growAnim

        property real to: 0

        PauseAnimation {
            duration: root.active ? Config.animDurationLong * 2 : 0
        }
        NumberAnimation {
            target: root
            property: "grow"
            to: growAnim.to
            duration: Config.animDuration
            easing.type: Easing.OutBack
            easing.overshoot: 4
        }
    }

    SequentialAnimation {
        running: root.motionOn && root.isLogo && root.active && root.grow === 1
        loops: 2
        onRunningChanged: {
            if (!running)
                root.breath = 0;
        }

        NumberAnimation {
            target: root
            property: "breath"
            to: 1
            duration: Config.animDurationLong * 3
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: root
            property: "breath"
            to: 0
            duration: Config.animDurationLong * 3
            easing.type: Easing.InOutSine
        }
    }

    component Step: NumberAnimation {
        target: root
        duration: Config.animDurationShort
    }

    SequentialAnimation {
        id: bounceAnim

        // Anticipation: crouch
        Step {
            property: "stretch"
            to: -0.25
            easing.type: Easing.OutQuad
        }
        // Leap, stretched, easing into the apex
        ParallelAnimation {
            Step {
                property: "lift"
                to: 0.4
                duration: Config.animDuration
                easing.type: Easing.OutQuad
            }
            SequentialAnimation {
                Step {
                    property: "stretch"
                    to: 0.3
                    easing.type: Easing.OutQuad
                }
                Step {
                    property: "stretch"
                    to: 0
                    easing.type: Easing.InOutQuad
                }
            }
        }
        // Fall, stretching again
        ParallelAnimation {
            Step {
                property: "lift"
                to: 0
                duration: Config.animDuration
                easing.type: Easing.InQuad
            }
            Step {
                property: "stretch"
                to: 0.2
                duration: Config.animDuration
                easing.type: Easing.InQuad
            }
        }
        // Impact
        Step {
            property: "stretch"
            to: -0.35
            duration: Config.animDurationShort / 2
            easing.type: Easing.OutQuad
        }
        // Small rebound
        ParallelAnimation {
            Step {
                property: "lift"
                to: 0.1
                easing.type: Easing.OutQuad
            }
            Step {
                property: "stretch"
                to: 0.1
                easing.type: Easing.OutQuad
            }
        }
        Step {
            property: "lift"
            to: 0
            easing.type: Easing.InQuad
        }
        Step {
            property: "stretch"
            to: -0.12
            duration: Config.animDurationShort / 2
        }
        Step {
            property: "stretch"
            to: 0
            duration: Config.animDuration
            easing.type: Easing.OutBack
        }
    }

    // Line draws itself when the bar starts, then the dot pops in
    SequentialAnimation {
        id: startAnim

        Step {
            property: "draw"
            from: 0
            to: 1
            duration: Config.animDurationLong * 3
            easing.type: Easing.InOutCubic
        }
        Step {
            property: "pop"
            from: 0
            to: 1
            duration: Config.animDurationLong
            easing.type: Easing.OutBack
            easing.overshoot: 3
        }
    }

    Component.onCompleted: {
        if (!motionOn || !isLogo)
            return;
        draw = 0;
        pop = 0;
        startDelay.start();
    }

    // The bar is built before it shows up (the shell is still loading), so
    // the drawing waits a moment to be seen
    Timer {
        id: startDelay
        interval: Config.animDurationLong * 2
        onTriggered: startAnim.start()
    }

    Item {
        id: content

        anchors.centerIn: parent
        implicitWidth: root.isLogo ? logo.implicitWidth : root.shown.glyph !== "" ? glyph.implicitWidth : shape.implicitWidth
        implicitHeight: Config.fontSizeNormal

        // A low bar has buttons smaller than the font
        readonly property int iconSize: Math.min(Config.fontSizeLarge, Config.barButtonHeight)

        // Squeezed while pressed, around the center
        scale: 1 - root.press * 0.15

        LyneLogo {
            id: logo
            anchors.centerIn: parent
            height: Config.fontSizeNormal
            visible: root.isLogo
            dotLift: root.lift
            dotStretch: root.stretch
            dotScale: (1 + root.grow * (0.25 + root.breath * 0.12)) * root.pop
            lineDraw: root.draw
            travel: root.travel
            travelReverse: root.travelReverse
        }

        Text {
            id: glyph
            anchors.centerIn: parent
            visible: text !== ""
            text: root.shown.glyph
            font.family: Config.font
            font.pixelSize: content.iconSize
            color: Config.accentColor
        }

        LauncherShape {
            id: shape
            anchors.centerIn: parent
            height: content.iconSize
            visible: !root.isLogo && root.shown.glyph === ""
            shape: root.shownId
            hover: root.shapeHover
            open: root.shapeOpen
        }
    }
}
