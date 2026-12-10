pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../../components/"

Card {
    id: root

    readonly property var primary: SystemMonitorService.disks[0] ?? null

    // Every drive is on the Storage tab: a click opens it, unless the tab
    // is hidden in Settings
    readonly property bool opensTab: DashboardService.hasTab("storage")

    color: hover.hovered ? Config.cardHoverColor : Config.cardColor

    Behavior on color {
        enabled: !Config.themeTransitioning
        ColorAnimation {
            duration: Config.animDurationShort
        }
    }

    HoverHandler {
        id: hover
        enabled: root.opensTab
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        enabled: root.opensTab
        onTapped: DashboardService.tab = "storage"
    }

    CardHeader {
        icon: "󰋊"
        title: I18n.tr("Storage")
        subtitle: root.primary?.mount ?? ""
        iconColor: SystemMonitorService.usageColor(root.primary?.usage ?? 0)
    }

    UsageArc {
        value: root.primary?.usage ?? 0
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: SystemMonitorService.disks

            Text {
                id: diskText
                required property var modelData
                required property int index

                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: (index > 0 ? modelData.mount + "  " : "") + SystemMonitorService.formatGiB(modelData.used) + " / " + SystemMonitorService.formatGiB(modelData.total) + " GiB"
                font.family: Config.font
                font.pixelSize: Config.fontSizeSmall
                font.bold: index === 0
                color: index === 0 ? Config.textColor : Config.subtextColor
            }
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            visible: SystemMonitorService.disks.length === 1
            text: I18n.tr("%1 GiB free", SystemMonitorService.formatGiB(root.primary?.total - root.primary?.used))
            font.family: Config.font
            font.pixelSize: Config.fontSizeSmall
            color: Config.subtextColor
        }
    }
}
