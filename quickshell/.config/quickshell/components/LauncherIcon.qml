pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import "../services/launcherIcons.js" as Icons

// The icon of the bar's launcher button with its motion: the bar and the
// picker in Settings draw this same one. `icon` is a bar.launcher.icon value.
// With `animate` the drawn icons (the logo and LauncherShape's) follow
// `hovered`, `pressed` and `active` (the launcher is open); a glyph stays still
Item {
    id: root

    property string icon
    property bool animate: false
    property bool hovered: false
    property bool pressed: false
    property bool active: false
    // The logo draws itself when created (the bar starting)
    property bool drawIn: false
    // Height of the logo, and of every other icon
    property int logoSize: Config.fontSizeNormal
    property int iconSize: Config.fontSizeLarge
    // Color of every icon but the logo, which has its own pair
    property color color: Config.accentColor

    // { id, glyph, animated }: what `icon` draws
    readonly property var shown: Icons.resolve(icon, DistroService.ids)
    readonly property string shownId: shown.id
    readonly property bool isLogo: shownId === "lyne"

    implicitWidth: isLogo ? logo.implicitWidth : shown.glyph !== "" ? glyph.implicitWidth : shape.implicitWidth
    implicitHeight: logoSize

    // Squeezed while pressed, around the center
    scale: 1 - press * 0.15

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

    readonly property bool motionOn: animate && shown.animated

    Behavior on press {
        NumberAnimation {
            duration: root.pressed ? Config.animDurationShort : Config.animDuration
            easing.type: root.pressed ? Easing.OutQuad : Easing.OutBack
            easing.overshoot: 4
        }
    }

    onHoveredChanged: {
        if (!motionOn)
            return;
        if (!isLogo) {
            // Out the way it came in, from wherever it is
            const to = hovered ? 1 : 0;
            shapeHoverAnim.stop();
            shapeHoverAnim.to = to;
            shapeHoverAnim.duration = shape.hoverDuration * Math.abs(to - shapeHover);
            shapeHoverAnim.start();
        } else if (hovered && !travelAnim.running)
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
        if (!drawIn || !motionOn || !isLogo)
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

    LyneLogo {
        id: logo
        anchors.centerIn: parent
        height: root.logoSize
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
        font.pixelSize: root.iconSize
        color: root.color
    }

    LauncherShape {
        id: shape
        anchors.centerIn: parent
        height: root.iconSize
        visible: !root.isLogo && root.shown.glyph === ""
        shape: root.shownId
        color: root.color
        hover: root.shapeHover
        open: root.shapeOpen
    }
}
