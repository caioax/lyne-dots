pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// Launcher button icons drawn in QML so their parts can move (like LyneLogo):
// "grid", "star", "menu", "search", "rocket" or "hyprland" (anything else
// draws nothing). Size it by height; at rest it's a plain icon.
// The button drives the motion with two linear numbers:
//   hover — 1 while the pointer is over it, and back to 0 the same way
//           grid: a wave crosses the squares; star: a quarter turn;
//           menu: the middle line shrinks; search: turns to the other side;
//           rocket: lifts off; hyprland: the drop fills halfway
//   open  — 1 while the launcher is open (may overshoot)
//           grid: turns into a diamond; star: a small star shows up;
//           menu: the lines cross into an X; search: the lens fills;
//           rocket: flies at an angle; hyprland: the drop fills up
Item {
    id: root

    property string shape
    property color color: Config.accentColor
    property real hover: 0
    property real open: 0

    // The drawings are made on a 24 unit square
    readonly property real unit: height / 24
    // `hover` with a soft start and end
    readonly property real eased: hover * hover * (3 - 2 * hover)
    // `open` without the overshoot
    readonly property real opened: Math.max(0, Math.min(1, open))
    // How long `hover` should take from 0 to 1: the wave and the full turn
    // need time, the rest just gets there
    readonly property int hoverDuration: ["grid", "star"].includes(shape) ? Config.animDuration * 3 : Config.animDuration * 1.5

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
                "menu": menu,
                "search": search,
                "rocket": rocket,
                "hyprland": hyprland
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

    component Star: LauncherDrawing {
        fill: root.color
        path: "M12 2 Q13.6 10.4 22 12 Q13.6 13.6 12 22 Q10.4 13.6 2 12 Q10.4 10.4 12 2 Z"
    }

    Component {
        id: star

        Item {
            Star {
                x: parent.width / 2 - 12 - 2 * root.unit * root.open
                y: parent.height / 2 - 12 + 2 * root.unit * root.open
                scale: root.unit * (1 - 0.15 * root.open)
                // Four equal points: a quarter turn ends where it started
                rotation: 90 * root.eased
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
                    opacity: place === 0 ? 1 - Math.min(1, root.opened * 2) : 1
                    transform: Scale {
                        origin.x: bar.width / 2
                        xScale: bar.place === 0 ? 1 - 0.5 * root.eased : 1
                    }
                }
            }
        }
    }

    Component {
        id: search

        Item {
            Item {
                anchors.centerIn: parent
                width: 24
                height: 24
                scale: root.unit * (1 + 0.1 * root.open)
                rotation: 90 * root.eased

                // The glass
                LauncherDrawing {
                    path: "M9.71 4.4 A5.31 5.31 0 1 1 9.7 4.4 Z"
                    fill: Qt.alpha(root.color, 0.5 * root.opened)
                }

                LauncherDrawing {
                    fill: root.color
                    path: "M9.71 3Q11.49 3 13.04 3.89Q14.58 4.79 15.47 6.33Q16.37 7.87 16.37 9.71Q16.37 12.17 14.77 14.05L15.06 14.34H15.88L21 19.46L19.46 21L14.34 15.88V15.06L14.05 14.77Q12.17 16.37 9.71 16.37Q7.87 16.37 6.33 15.47Q4.79 14.58 3.89 13.04Q3 11.49 3 9.68Q3 7.87 3.89 6.33Q4.79 4.79 6.33 3.89Q7.87 3 9.71 3ZM9.71 5.08Q7.78 5.08 6.43 6.43Q5.08 7.78 5.08 9.71Q5.08 11.64 6.43 12.99Q7.78 14.34 9.71 14.34Q11.64 14.34 12.99 12.99Q14.34 11.64 14.34 9.71Q14.34 7.78 12.99 6.43Q11.64 5.08 9.71 5.08Z"
                }
            }
        }
    }

    Component {
        id: rocket

        Item {
            Item {
                // Engine on: hovered, flying, or going from one to the other
                readonly property real thrust: Math.max(root.eased, root.opened)

                anchors.centerIn: parent
                width: 24
                height: 24
                // Smaller in flight, so the flame fits
                scale: root.unit * (1 - 0.15 * thrust)
                rotation: 45 * root.open

                LauncherDrawing {
                    fill: root.color
                    y: -3 * parent.thrust
                    path: "M20.43 22.5 16.34 20.87Q17.42 18.51 17.96 15.94ZM7.66 20.87 3.57 22.5 6.04 15.94Q6.58 18.51 7.66 20.87ZM12 1.5Q12.3 1.65 12.54 1.75Q13.23 2.19 13.87 2.78Q14.71 3.57 15.4 4.65Q16.24 5.99 16.73 7.66Q17.27 9.63 17.27 12Q17.27 16.24 15.5 20.23Q15.25 20.82 14.74 21.14Q14.22 21.46 13.58 21.46H10.42Q9.78 21.46 9.26 21.14Q8.75 20.82 8.5 20.23Q6.73 16.24 6.73 12Q6.73 8.25 8.11 5.54Q9.09 3.57 10.62 2.34Q11.41 1.7 12 1.5ZM12 12Q12.89 12 13.5 11.38Q14.12 10.77 14.12 9.9Q14.12 9.04 13.5 8.43Q12.89 7.81 12 7.81Q11.11 7.81 10.5 8.43Q9.88 9.04 9.88 9.9Q9.88 10.77 10.5 11.38Q11.11 12 12 12Z"
                }

                // The flame, growing down from the nozzle
                LauncherDrawing {
                    fill: root.color
                    visible: parent.thrust > 0
                    path: "M9.4 20 H14.6 Q14.6 23.5 12 27 Q9.4 23.5 9.4 20 Z"
                    transform: Scale {
                        origin.x: 12
                        origin.y: 20
                        xScale: root.eased > root.opened ? root.eased : root.opened
                        yScale: xScale
                    }
                }
            }
        }
    }

    Component {
        id: hyprland

        Item {
            Item {
                anchors.centerIn: parent
                width: 24
                height: 24
                scale: root.unit

                LauncherDrawing {
                    fill: root.color
                    path: "M11.1 1V4.44Q10.67 5.12 8.97 7.25Q7.27 9.38 6.44 11.01Q5.6 12.64 5.34 14.71Q5.34 17.46 7.29 19.41Q9.25 21.37 12.02 21.37Q14.79 21.37 16.75 19.41Q18.7 17.46 18.7 14.71Q18.36 12.69 17.44 10.97Q16.51 9.25 15.01 7.32Q13.5 5.38 12.9 4.44V1Q13.63 2.33 15.05 4.14Q16.47 5.94 17.48 7.25Q18.49 8.56 19.35 10.56Q20.21 12.56 20.29 14.71Q20.29 18.14 17.87 20.57Q15.44 23 12 23Q8.56 23 6.13 20.57Q3.71 18.14 3.71 14.71Q3.75 12.56 4.61 10.56Q5.47 8.56 6.5 7.27Q7.53 5.98 8.93 4.16Q10.32 2.33 11.1 1Z"
                }

                // The same drop, solid, seen up to the level
                Item {
                    readonly property real level: Math.max(0.5 * root.eased, root.opened)

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 23 * level
                    visible: level > 0
                    clip: true

                    LauncherDrawing {
                        fill: root.color
                        anchors.bottom: parent.bottom
                        path: "M11.1 1 H12.9 Q13.63 2.33 15.05 4.14Q16.47 5.94 17.48 7.25Q18.49 8.56 19.35 10.56Q20.21 12.56 20.29 14.71Q20.29 18.14 17.87 20.57Q15.44 23 12 23Q8.56 23 6.13 20.57Q3.71 18.14 3.71 14.71Q3.75 12.56 4.61 10.56Q5.47 8.56 6.5 7.27Q7.53 5.98 8.93 4.16Q10.32 2.33 11.1 1Z"
                    }
                }
            }
        }
    }
}
