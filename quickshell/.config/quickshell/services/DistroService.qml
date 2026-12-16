pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "distro.js" as Lib

// The distro family ("arch" or "fedora", distro.js) for pages that name
// packages or package tools, and its IDs for the launcher button's icon. Arch,
// with no IDs, until /etc/os-release is read
Singleton {
    id: root

    property string family: "arch"
    // ID, then ID_LIKE
    property var ids: []
    readonly property bool fedora: family === "fedora"

    function packageHint(key: string, archPkg: string): string {
        return Lib.packageHint(family, key, archPkg);
    }

    FileView {
        path: "/etc/os-release"
        onLoaded: {
            const fields = Lib.parseOsRelease(text());
            root.family = Lib.family(fields);
            root.ids = Lib.ids(fields);
        }
    }
}
