import QtQuick
import qs.services

// A DropArea for files, folders and links that keeps the drop panel open
// while the drag is over it
DropArea {
    id: root

    property bool _holding: false

    function _hold(over: bool): void {
        if (over === _holding)
            return;
        _holding = over;
        PhoneService.holdDrop(over);
    }

    // Always a copy: the files are only read, and Hyprland may offer "move"
    // alone, after which the source could delete them
    onEntered: drag => {
        if (drag.hasUrls)
            drag.accept(Qt.CopyAction);
        else
            drag.accepted = false;
    }
    onContainsDragChanged: _hold(containsDrag)
    // A device going away takes its area with it, mid-drag too
    Component.onDestruction: _hold(false)
}
