pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../../components/"

// Every mounted drive, one card each with a bar per filesystem. The list is
// whatever lsblk reports (StorageService), so plugged-in drives show up on
// their own. Removable drives get an Eject button that asks first
ColumnLayout {
    id: root

    // Shown to the user (the dashboard is open on this tab)
    property bool active: false

    // Path of the drive whose Eject waits for the second click ("" = none)
    property string confirming: ""

    // Taller lists scroll instead of growing the dashboard
    readonly property int maxListHeight: Config.fontSizeNormal * 30

    onActiveChanged: {
        if (!active)
            confirming = "";
    }

    Watcher {
        service: StorageService
        active: root.active
    }

    Timer {
        id: confirmTimer
        interval: 4000
        onTriggered: root.confirming = ""
    }

    spacing: Config.spacing

    Text {
        Layout.fillWidth: true
        Layout.topMargin: Config.spacing * 2
        Layout.bottomMargin: Config.spacing * 2
        visible: StorageService.drives.length === 0
        horizontalAlignment: Text.AlignHCenter
        text: StorageService.ready ? I18n.tr("No drives mounted") : I18n.tr("Collecting data…")
        font.family: Config.font
        font.pixelSize: Config.fontSizeSmall
        color: Config.subtextColor
    }

    Flickable {
        id: flick

        visible: StorageService.drives.length > 0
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
                model: StorageService.drives

                DriveCard {}
            }
        }
    }

    component DriveCard: Card {
        id: drive

        required property var modelData

        readonly property bool confirming: root.confirming === modelData.path
        readonly property bool ejecting: StorageService.ejecting === modelData.path
        // Nothing to unmount (a live installer nobody opened): the button
        // only powers the drive off, and says so
        readonly property bool mounted: modelData.volumes.length > 0

        Layout.fillWidth: true

        CardHeader {
            icon: drive.modelData.removable ? "\u{f0553}" : "\u{f02ca}"
            title: drive.modelData.model || drive.modelData.name
            subtitle: [drive.modelData.label, StorageService.transportLabel(drive.modelData.transport), StorageService.formatSize(drive.modelData.size), drive.modelData.removable ? I18n.tr("removable") : ""].filter(s => s !== "").join(" · ")

            ActionButton {
                visible: drive.modelData.removable
                icon: "\u{f01ea}"
                text: drive.ejecting ? I18n.tr("Ejecting…") : drive.confirming ? (drive.mounted ? I18n.tr("Unmount and eject?") : I18n.tr("Power off the drive?")) : (drive.mounted ? I18n.tr("Eject") : I18n.tr("Power off"))
                size: Config.fontSizeSmall * 2 + Config.padding
                iconSize: Config.fontSizeNormal
                baseColor: drive.confirming ? Config.errorColor : Config.surface1Color
                hoverColor: drive.confirming ? Qt.lighter(Config.errorColor, 1.1) : Config.surface2Color
                textColor: drive.confirming ? Config.textReverseColor : Config.textColor
                onClicked: {
                    if (drive.ejecting)
                        return;
                    if (!drive.confirming) {
                        root.confirming = drive.modelData.path;
                        confirmTimer.restart();
                        return;
                    }
                    root.confirming = "";
                    StorageService.eject(drive.modelData);
                }
            }
        }

        Repeater {
            model: drive.modelData.volumes

            VolumeRow {}
        }

        // A live installer or a stick nothing mounted yet
        Text {
            visible: drive.modelData.volumes.length === 0
            text: I18n.tr("Not mounted")
            font.family: Config.font
            font.pixelSize: Config.fontSizeSmall
            color: Config.subtextColor
        }
    }

    // Mountpoint and filesystem over a usage bar, used / total on the right
    component VolumeRow: ColumnLayout {
        id: volume

        required property var modelData

        readonly property color barColor: SystemMonitorService.usageColor(modelData.usage)

        Layout.fillWidth: true
        spacing: Config.spacing / 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.spacing

            Text {
                text: volume.modelData.mount
                font.family: Config.font
                font.pixelSize: Config.fontSizeNormal
                font.bold: true
                color: Config.textColor
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: [volume.modelData.label, volume.modelData.fstype, ...volume.modelData.otherMounts].filter(s => s !== "").join(" · ")
                font.family: Config.font
                font.pixelSize: Config.fontSizeSmall
                color: Config.subtextColor
            }

            Text {
                text: StorageService.formatSize(volume.modelData.used) + " / " + StorageService.formatSize(volume.modelData.total)
                font.family: Config.font
                font.pixelSize: Config.fontSizeSmall
                color: Config.textColor
            }

            Text {
                Layout.preferredWidth: Config.fontSizeSmall * 3
                horizontalAlignment: Text.AlignRight
                text: volume.modelData.usage + "%"
                font.family: Config.font
                font.pixelSize: Config.fontSizeSmall
                font.bold: true
                color: volume.barColor
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Config.padding
            radius: height / 2
            color: Config.surface1Color

            Rectangle {
                width: parent.width * Math.min(1, volume.modelData.usage / 100)
                height: parent.height
                radius: parent.radius
                color: volume.barColor

                Behavior on width {
                    NumberAnimation {
                        duration: Config.animDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }
}
