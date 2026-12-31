pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../../quickSettings/"
import "../../../components/"

// Volume of the default output and input, then which devices those are
Item {
    id: root

    signal backRequested

    Layout.fillWidth: true
    implicitHeight: main.implicitHeight

    ColumnLayout {
        id: main
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Config.spacing

        PageHeader {
            Layout.bottomMargin: Config.padding
            icon: AudioService.systemIcon
            title: I18n.tr("Sound")
            subtitle: AudioService.deviceName(AudioService.sink)
            onBackClicked: root.backRequested()
        }

        Card {
            Layout.fillWidth: true

            CardHeader {
                icon: "\u{f057e}" // md-volume-high
                title: I18n.tr("Volume")
            }

            VolumeSliders {}
        }

        DeviceSection {
            icon: "󰓃"
            title: I18n.tr("Output")
            devices: AudioService.sinks
            current: AudioService.sink
            isSink: true
        }

        DeviceSection {
            icon: "󰍬"
            title: I18n.tr("Input")
            devices: AudioService.sources
            current: AudioService.source
            isSink: false
        }
    }

    component DeviceSection: Card {
        id: section

        required property string icon
        required property string title
        required property var devices
        required property var current
        required property bool isSink

        Layout.fillWidth: true

        CardHeader {
            icon: section.icon
            title: section.title
            subtitle: I18n.trn("%n device", "%n devices", section.devices.length)
        }

        Text {
            visible: section.devices.length === 0
            text: I18n.tr("No devices")
            font.family: Config.font
            font.pixelSize: Config.fontSizeSmall
            color: Config.subtextColor
        }

        Repeater {
            model: section.devices

            DeviceRow {
                required property var modelData
                readonly property bool isCurrent: section.current !== null && modelData.id === section.current.id

                Layout.leftMargin: Config.padding
                Layout.rightMargin: Config.padding
                title: AudioService.deviceName(modelData)
                subtitle: isCurrent ? I18n.tr("In use") : ""
                icon: AudioService.deviceIcon(modelData, section.isSink)
                active: isCurrent
                onClicked: {
                    if (section.isSink)
                        AudioService.setDefaultSink(modelData);
                    else
                        AudioService.setDefaultSource(modelData);
                }
            }
        }
    }
}
