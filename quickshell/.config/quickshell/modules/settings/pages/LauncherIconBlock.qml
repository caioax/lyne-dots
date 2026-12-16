pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// A titled block of icons in the LauncherIconPicker
Column {
    id: block

    property string title
    // { id, name }
    property var choices: []
    // The value in use
    property string current

    signal picked(string value)

    width: parent.width
    spacing: Config.padding

    Text {
        text: block.title
        font.family: Config.font
        font.pixelSize: Config.fontSizeSmall
        color: Config.subtextColor
    }

    Flow {
        width: parent.width
        spacing: Math.round(Config.padding / 2)

        Repeater {
            model: block.choices

            LauncherIconTile {
                required property var modelData

                value: modelData.id
                name: modelData.name
                isCurrent: value === block.current
                onClicked: block.picked(value)
            }
        }
    }
}
