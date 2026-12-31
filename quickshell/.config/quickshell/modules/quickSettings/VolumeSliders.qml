pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "../../components/"

// Volume of the default output and input, for the main page and the Sound page
ColumnLayout {
    Layout.fillWidth: true
    spacing: Config.spacing

    QsSlider {
        icon: AudioService.systemIcon
        value: AudioService.volume
        to: AudioService.maxVolume
        stepSize: AudioService.volumeStep
        fillColor: AudioService.muted ? Config.surface3Color : Config.accentColor
        onMoved: val => AudioService.setVolume(val)
        onIconClicked: AudioService.toggleMute()
    }

    QsSlider {
        visible: AudioService.sourceReady
        icon: AudioService.sourceIcon
        value: AudioService.sourceVolume
        fillColor: AudioService.sourceMuted ? Config.surface3Color : Config.accentColor
        onMoved: val => AudioService.setSourceVolume(val)
        onIconClicked: AudioService.toggleSourceMute()
    }
}
