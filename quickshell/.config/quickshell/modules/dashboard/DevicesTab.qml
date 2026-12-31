pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../../components/"

// The devices paired in KDE Connect, one card each: battery, signal and what
// can be done with it. Offline ones stay, dimmed. Pairing and the rest are
// in KDE Connect's own app
ColumnLayout {
    id: root

    // Taller lists scroll instead of growing the dashboard
    readonly property int maxListHeight: Config.fontSizeNormal * 30

    spacing: Config.spacing

    Flickable {
        id: flick

        Layout.fillWidth: true
        implicitHeight: Math.min(column.implicitHeight, root.maxListHeight)
        contentWidth: width
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        QsScrollBar.vertical: QsScrollBar {
            autoHide: true
        }

        ColumnLayout {
            id: column
            width: flick.width
            spacing: Config.spacing

            Repeater {
                model: PhoneService.devices

                DeviceCard {}
            }
        }
    }

    ActionButton {
        Layout.alignment: Qt.AlignRight
        icon: "\u{f0493}"
        text: I18n.tr("Open KDE Connect")
        size: Config.fontSizeSmall * 2 + Config.padding
        iconSize: Config.fontSizeNormal
        onClicked: {
            PhoneService.openApp();
            DashboardService.close();
        }
    }

    component DeviceCard: Card {
        id: card

        required property var modelData

        readonly property var note: PhoneService.notes[modelData.id] ?? null

        Layout.fillWidth: true
        opacity: modelData.reachable ? 1 : 0.5

        CardHeader {
            icon: PhoneService.deviceIcon(card.modelData.type)
            title: card.modelData.name
            subtitle: card.note?.text || (card.modelData.reachable ? I18n.tr("Connected") : I18n.tr("Offline"))

            StatChip {
                visible: card.modelData.signal >= 0
                icon: PhoneService.signalIcon(card.modelData.signal)
                text: card.modelData.network
            }

            StatChip {
                visible: card.modelData.battery >= 0
                icon: PhoneService.batteryIcon(card.modelData.charging)
                text: card.modelData.battery + "%"
                accent: card.modelData.charging ? Config.successColor : card.modelData.battery <= 20 ? Config.errorColor : Config.subtextColor
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: card.modelData.reachable
            spacing: Config.spacing

            DeviceButton {
                device: card.modelData
                plugin: "share"
                action: "send"
                icon: "\u{f048a}"
                label: I18n.tr("Send file")
                onClicked: PhoneService.pickFiles(card.modelData)
            }

            DeviceButton {
                device: card.modelData
                plugin: "sftp"
                action: "browse"
                icon: "\u{f024b}"
                label: I18n.tr("Browse files")
                busyLabel: I18n.tr("Opening…")
                onClicked: PhoneService.browse(card.modelData)
            }

            DeviceButton {
                device: card.modelData
                plugin: "clipboard"
                action: "clipboard"
                icon: "\u{f0147}"
                label: I18n.tr("Send clipboard")
                doneLabel: I18n.tr("Handed over")
                onClicked: PhoneService.sendClipboard(card.modelData)
            }

            DeviceButton {
                device: card.modelData
                plugin: "findmyphone"
                action: "ring"
                icon: "\u{f009a}"
                label: I18n.tr("Ring")
                doneLabel: I18n.tr("Ringing")
                onClicked: PhoneService.ring(card.modelData)
            }

            Item {
                Layout.fillWidth: true
            }

            DeviceButton {
                visible: card.modelData.mounted
                device: card.modelData
                plugin: "sftp"
                action: "unmount"
                icon: "\u{f01ea}"
                label: I18n.tr("Unmount")
                onClicked: PhoneService.unmount(card.modelData)
            }
        }
    }

    // Shown when the device has the plugin; tells how its action went
    component DeviceButton: ActionButton {
        required property var device
        required property string plugin
        required property string action
        required property string label
        property string busyLabel: label
        property string doneLabel: label

        readonly property var note: PhoneService.notes[device.id] ?? null
        readonly property string noteState: note?.action === action ? note.state : ""

        visible: device.plugins.includes(plugin)
        enabled: noteState !== "busy"
        text: noteState === "busy" ? busyLabel : noteState === "done" ? doneLabel : label
        textColor: noteState === "done" ? Config.accentColor : noteState === "failed" ? Config.errorColor : Config.textColor
        iconSize: Config.fontSizeNormal
    }
}
