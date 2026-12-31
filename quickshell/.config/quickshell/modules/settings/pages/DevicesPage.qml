pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../rows/"
import "../../../components/"

ColumnLayout {
    id: root

    spacing: Config.spacing * 3

    SettingsGroup {
        title: "KDE Connect" // i18n-ignore

        SettingRow {
            visible: !PhoneService.installed
            label: I18n.tr("KDE Connect isn't installed")
            description: I18n.tr("Sends files to your phone and opens its files here; the phone needs the KDE Connect app too. Opens a terminal, as it asks for your password")

            ActionButton {
                icon: "\u{f01da}"
                text: PhoneService.installing ? I18n.tr("Waiting…") : I18n.tr("Install")
                opacity: PhoneService.installing ? 0.6 : 1
                onClicked: PhoneService.install()
            }
        }

        ToggleRow {
            enabled: PhoneService.installed
            label: I18n.tr("Use KDE Connect")
            description: I18n.tr("Shows your devices in lyne. Off, KDE Connect itself keeps running")
            path: "phone.enabled"
        }

        SettingRow {
            visible: PhoneService.active
            label: I18n.tr("Paired devices")
            description: PhoneService.devices.length > 0 ? PhoneService.devices.map(d => d.name).join(", ") : I18n.tr("None yet: pair one in KDE Connect")

            ActionButton {
                icon: "\u{f0493}"
                text: I18n.tr("Open KDE Connect")
                onClicked: PhoneService.openApp()
            }
        }
    }

    SettingsGroup {
        title: I18n.tr("Files")

        ToggleRow {
            enabled: PhoneService.active
            label: I18n.tr("Drop panel")
            description: I18n.tr("Drag files, folders or links to the middle of the bar to send them to a device")
            path: "phone.dropPanel"
        }

        ToggleRow {
            enabled: PhoneService.active
            label: I18n.tr("Show in the file manager")
            description: I18n.tr("Mounts a device's files when it connects and pins them in the sidebar of GTK file managers and dialogs. Dolphin shows them by itself")
            path: "phone.fileManager"
        }
    }
}
