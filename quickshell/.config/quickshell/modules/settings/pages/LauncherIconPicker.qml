pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import "../rows/"
import "../../../services/launcherIcons.js" as Icons

// Icon of the bar's launcher button, as a grid below the label: the lyne-dots
// logo and the detected distro with their names, then the distros and the
// generic icons, named on hover. The list is launcherIcons.js
SettingRow {
    id: root

    // The icon in use; a value the list doesn't have shows as the logo
    readonly property string current: Icons.resolve(StateService.get(path, "lyne"), []).id

    readonly property var genericNames: ({
            "tux": "Tux", // i18n-ignore
            "grid": I18n.tr("Apps grid"),
            "search": I18n.tr("Magnifier"),
            "rocket": I18n.tr("Rocket"),
            "star": I18n.tr("Star"),
            "menu": I18n.tr("Menu"),
            "hyprland": "Hyprland" // i18n-ignore
        })

    below: Column {
        width: parent.width
        spacing: Config.spacing

        Flow {
            width: parent.width
            spacing: Config.padding

            LauncherIconTile {
                value: "lyne"
                isCurrent: value === root.current
                baseColor: root.controlColor
                onClicked: StateService.set(root.path, value)
                name: "lyne-dots" // i18n-ignore
                named: true
            }

            LauncherIconTile {
                value: "distro"
                isCurrent: value === root.current
                baseColor: root.controlColor
                onClicked: StateService.set(root.path, value)
                name: I18n.tr("Auto")
                named: true
            }
        }

        Caption {
            text: I18n.tr("Distros")
        }

        Flow {
            width: parent.width
            spacing: Config.padding

            Repeater {
                model: Icons.distros

                LauncherIconTile {
                    required property var modelData

                    value: modelData.id
                    isCurrent: value === root.current
                    baseColor: root.controlColor
                    onClicked: StateService.set(root.path, value)
                    name: modelData.name
                }
            }
        }

        Caption {
            text: I18n.tr("Generic")
        }

        Flow {
            width: parent.width
            spacing: Config.padding

            Repeater {
                model: Icons.generic

                LauncherIconTile {
                    required property var modelData

                    value: modelData.id
                    isCurrent: value === root.current
                    baseColor: root.controlColor
                    onClicked: StateService.set(root.path, value)
                    name: root.genericNames[modelData.id] ?? modelData.id
                }
            }
        }
    }

    component Caption: Text {
        font.family: Config.font
        font.pixelSize: Config.fontSizeSmall
        color: Config.subtextColor
    }
}
