pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import "../rows/"
import "../../../components/"

ColumnLayout {
    id: root

    spacing: Config.spacing * 3

    SettingsGroup {
        title: I18n.tr("Style")

        TemplatePicker {
            label: I18n.tr("Template")
            description: I18n.tr("Other monitors show only the clock over the blurred wallpaper")
            path: "lock.style"
            options: [
                {
                    label: I18n.tr("Center"),
                    value: "center"
                },
                {
                    label: I18n.tr("Cards"),
                    value: "cards"
                },
                {
                    label: I18n.tr("Wallpaper"),
                    value: "wallpaper"
                }
            ]
            preview: Component {
                LockStylePreview {}
            }
        }

        ToggleRow {
            label: I18n.tr("Status")
            description: I18n.tr("Battery, weather and the number of new notifications (never their content)")
            path: "lock.showStatus"
        }

        ToggleRow {
            label: I18n.tr("Media player")
            description: I18n.tr("Cover with the cava ring, track and controls once something plays")
            path: "lock.showMedia"
        }

        ToggleRow {
            label: I18n.tr("Power buttons")
            description: I18n.tr("Suspend, reboot and shut down, with the power menu's countdown")
            path: "lock.showPower"
        }
    }

    SettingsGroup {
        title: I18n.tr("Behavior")

        ToggleRow {
            label: I18n.tr("Lock before sleep")
            description: I18n.tr("Lock when the computer suspends or hibernates, lid close included")
            path: "lock.beforeSleep"
        }

        SettingRow {
            label: I18n.tr("Lock now")
            description: I18n.tr("Also Super + Escape, or qs ipc call lock lock")

            ActionButton {
                icon: "\u{f033e}"
                text: I18n.tr("Lock")
                onClicked: {
                    SettingsService.close();
                    LockService.lock();
                }
            }
        }
    }

    // Face unlock: off by default, experimental (Howdy 3 is a beta). Its
    // rows follow the setup: not set up, set up but off, on but waiting for
    // a restart (Howdy's module loads at start), on
    SettingsGroup {
        title: I18n.tr("Face unlock (experimental)")

        // Not set up yet: what it is and a guided setup
        SettingRow {
            visible: LockService.howdyState !== "" && !LockService.howdyReady
            label: LockService.howdyState === "missing" ? I18n.tr("Howdy isn't installed") : I18n.tr("Howdy isn't set up for the lock")
            description: I18n.tr("Howdy unlocks with your face, like Windows Hello; an infrared camera works best. The setup installs it, saves your face and opens a terminal, as it asks for your password")

            ActionButton {
                icon: "\u{f0004}"
                text: LockService.howdySettingUp ? I18n.tr("Waiting…") : I18n.tr("Set up")
                opacity: LockService.howdySettingUp ? 0.6 : 1
                onClicked: LockService.setUpHowdy()
            }
        }

        ToggleRow {
            enabled: LockService.howdyReady
            label: I18n.tr("Face unlock with Howdy")
            description: I18n.tr("An \"Unlock with Howdy\" button under the password; the password always works. Howdy 3 is still a beta")
            path: "lock.howdy"
        }

        // Turned on in a running shell: Howdy's module loads at start
        // (scripts/start.sh), so the shell restarts once, no shortcut needed
        SettingRow {
            visible: LockService.howdyReady && LockService.howdyEnabled && !LockService.howdyPreloaded
            label: I18n.tr("Restart the shell")
            description: I18n.tr("Face unlock starts working after a restart (lyne reload)")

            ActionButton {
                icon: "\u{f0453}"
                text: I18n.tr("Restart")
                onClicked: Quickshell.execDetached(["lyne", "reload"])
            }
        }

        // Set up: save another face or pick another camera
        SettingRow {
            visible: LockService.howdyReady
            label: I18n.tr("Face and camera")
            description: I18n.tr("Runs the setup again: another camera, or save your face again")

            ActionButton {
                icon: "\u{f0004}"
                text: LockService.howdySettingUp ? I18n.tr("Waiting…") : I18n.tr("Set up again")
                opacity: LockService.howdySettingUp ? 0.6 : 1
                onClicked: LockService.setUpHowdy()
            }
        }

        TextFieldRow {
            visible: LockService.howdyReady && LockService.howdyEnabled
            label: I18n.tr("PAM service")
            description: I18n.tr("The file in /etc/pam.d the lock uses for a face: Howdy first, then the password")
            path: "lock.pamService"
            placeholder: "lyne-howdy"
        }
    }
}
