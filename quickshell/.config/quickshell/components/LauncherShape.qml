pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.config

// Launcher button icons drawn in QML so their parts can move (like LyneLogo):
// "grid", "star" or "menu" (anything else draws nothing). Size it by height; at rest it's a plain icon.
// The button drives the motion with two numbers:
//   hover — 0 to 1 once, linear; 0 and 1 look the same
//           grid: a wave crosses the squares; star: a quarter turn;
//           menu: the middle line shrinks and comes back
//   open  — 0 at rest, 1 while the launcher is open (may overshoot)
//           grid: turns into a diamond; star: a small star shows up;
//           menu: the lines cross into an X
Item {
    id: root

    property string shape
    property color color: Config.accentColor
    property real hover: 0
    property real open: 0

    // The drawings are made on a 24 unit square
    readonly property real unit: height / 24

    implicitHeight: Config.fontSizeLarge
    implicitWidth: height

    // Scale of a square `t` (0–1) into its turn of the wave
    function waveScale(t: real): real {
        if (t <= 0 || t >= 1)
            return 1;
        const ease = (from, to, k) => from + (to - from) * k * k * (3 - 2 * k);
        if (t < 0.35)
            return ease(1, 0.55, t / 0.35);
        if (t < 0.7)
            return ease(0.55, 1.15, (t - 0.35) / 0.35);
        return ease(1.15, 1, (t - 0.7) / 0.3);
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({
                "grid": grid,
                "star": star,
                "menu": menu
            })[root.shape] ?? null
    }

    Component {
        id: grid

        Item {
            id: squares

            // Whole pixels, so the squares are sharp at rest
            readonly property int side: Math.round(root.height / 3)
            readonly property int gap: Math.max(1, Math.round(root.height / 8))
            readonly property real reach: (side + gap) / 2

            rotation: 45 * root.open

            Repeater {
                model: 4

                Rectangle {
                    required property int index

                    readonly property int column: index % 2
                    readonly property int line: Math.floor(index / 2)
                    readonly property real spread: squares.reach - squares.gap / 4 * root.open

                    x: squares.width / 2 + (column * 2 - 1) * spread - width / 2
                    y: squares.height / 2 + (line * 2 - 1) * spread - height / 2
                    width: squares.side
                    height: width
                    radius: width / 4
                    antialiasing: true
                    color: root.color
                    // From the top left corner to the bottom right one
                    scale: root.waveScale((root.hover - (column + line) * 0.125) / 0.75)
                }
            }
        }
    }

    component Star: Shape {
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0

            PathSvg {
                path: "M12 2 Q13.6 10.4 22 12 Q13.6 13.6 12 22 Q10.4 13.6 2 12 Q10.4 10.4 12 2 Z"
            }
        }
    }

    Component {
        id: star

        Item {
            Star {
                x: parent.width / 2 - 12 - 2 * root.unit * root.open
                y: parent.height / 2 - 12 + 2 * root.unit * root.open
                scale: root.unit * (1 - 0.15 * root.open)
                // Four equal points: a quarter turn ends where it started
                rotation: 90 * root.hover * root.hover * (3 - 2 * root.hover)
            }

            Star {
                x: parent.width / 2 - 12 + 8 * root.unit
                y: parent.height / 2 - 12 - 8 * root.unit
                visible: root.open > 0
                scale: root.unit * 0.42 * Math.max(0, root.open)
            }
        }
    }

    Component {
        id: menu

        Item {
            id: lines

            readonly property int thickness: Math.max(1, Math.round(root.height / 8))
            readonly property int gap: Math.round(root.height / 4)

            Repeater {
                model: 3

                Rectangle {
                    id: bar

                    required property int index

                    // -1 top, 0 middle, 1 bottom
                    readonly property int place: index - 1

                    x: (lines.width - width) / 2
                    y: (lines.height - height) / 2 + place * lines.gap * (1 - root.open)
                    width: Math.round(root.height * 0.75)
                    height: lines.thickness
                    radius: height / 2
                    antialiasing: true
                    color: root.color
                    rotation: -45 * place * root.open
                    opacity: place === 0 ? 1 - Math.max(0, Math.min(1, root.open * 2)) : 1
                    transform: Scale {
                        origin.x: bar.width / 2
                        xScale: bar.place === 0 ? 1 - 0.5 * Math.sin(Math.PI * root.hover) : 1
                    }
                }
            }
        }
    }
}
