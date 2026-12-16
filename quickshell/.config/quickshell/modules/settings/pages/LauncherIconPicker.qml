pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import "../rows/"
import "../../../services/launcherIcons.js" as Icons

// Icon of the bar's launcher button, as a grid below the label: the icons that
// move first (they show how on hover and click), then the distros' logos. The list is
// launcherIcons.js
SettingRow {
    id: root

    readonly property string current: Icons.choice(StateService.get(path, "lyne"), DistroService.ids)

    readonly property var drawnNames: ({
            "grid": I18n.tr("Apps grid"),
            "star": I18n.tr("Star"),
            "menu": I18n.tr("Menu"),
            "search": I18n.tr("Magnifier"),
            "rocket": I18n.tr("Rocket"),
            "hyprland": "Hyprland" // i18n-ignore
        })

    // The icons light up one by one; the row itself isn't a button
    color: Config.cardColor

    below: Column {
        width: parent.width
        spacing: Config.spacing * 1.5

        LauncherIconBlock {
            current: root.current
            onPicked: value => StateService.set(root.path, value)
            title: I18n.tr("Animated")
            choices: [
                {
                    id: "lyne",
                    name: "lyne-dots" // i18n-ignore
                }
            ].concat(Icons.drawn.map(id => ({
                        id: id,
                        name: root.drawnNames[id] ?? id
                    })))
        }

        LauncherIconBlock {
            current: root.current
            onPicked: value => StateService.set(root.path, value)
            title: I18n.tr("Distros")
            choices: Icons.distros.concat([
                {
                    id: "tux",
                    name: "Tux" // i18n-ignore
                }
            ])
        }
    }
}
