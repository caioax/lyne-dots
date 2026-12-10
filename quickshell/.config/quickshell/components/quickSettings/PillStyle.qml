pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config

// Glyphs for the status indicators; the battery drawn with its level in a
// tinted capsule of its own
RowLayout {
    id: root

    required property QsIndicatorsModel model
    // Tone "normal" (the button tints it while Quick Settings is open)
    property color iconColor: Config.textColor

    // The slots carry the gaps
    spacing: 0

    Repeater {
        model: root.model.order

        IndicatorSlot {
            id: slot

            required property string modelData

            model: root.model
            indicatorId: modelData

            Loader {
                sourceComponent: slot.modelData === "battery" ? capsule : slot.modelData === "bluetooth" ? bluetooth : glyph

                Component {
                    id: glyph
                    IndicatorGlyph {
                        model: root.model
                        indicatorId: slot.modelData
                        iconColor: root.iconColor
                    }
                }

                Component {
                    id: capsule
                    Capsule {}
                }

                // Its battery after the glyph, like the capsule's
                Component {
                    id: bluetooth
                    RowLayout {
                        spacing: Math.round(Config.spacing / 3)

                        IndicatorGlyph {
                            model: root.model
                            indicatorId: "bluetooth"
                            iconColor: root.iconColor
                        }

                        Text {
                            readonly property var indicator: root.model.indicators.bluetooth
                            visible: root.model.showsPercent("bluetooth")
                            text: (indicator.percentage ?? 0) + "%"
                            font.family: Config.font
                            font.pixelSize: Config.fontSizeSmall
                            font.bold: true
                            color: root.model.toneColor(indicator.tone, root.iconColor)
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }
        }
    }

    component Capsule: Rectangle {
        id: capsuleRect

        readonly property var battery: root.model.indicators.battery
        readonly property color levelColor: root.model.toneColor(battery.tone, root.iconColor)

        implicitHeight: Config.barButtonHeight - Config.padding
        implicitWidth: content.implicitWidth + Math.round(Config.padding * 1.5) * 2
        radius: height / 2
        color: Qt.alpha(levelColor, 0.14)

        Behavior on color {
            enabled: !Config.themeTransitioning
            ColorAnimation {
                duration: Config.animDuration
            }
        }

        RowLayout {
            id: content
            anchors.centerIn: parent
            spacing: Math.round(Config.spacing / 2)

            BatteryGauge {
                percentage: capsuleRect.battery.percentage
                charging: capsuleRect.battery.charging
                frameColor: root.iconColor
                fillColor: capsuleRect.levelColor
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                visible: root.model.batteryPercent
                text: capsuleRect.battery.percentage + "%"
                font.family: Config.font
                font.pixelSize: Config.fontSizeSmall
                font.bold: true
                color: capsuleRect.levelColor
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }
}
