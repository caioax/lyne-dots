pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "distro.js" as Lib

// The distro family ("arch" or "fedora", distro.js) for pages that name
// packages or package tools. Arch until /etc/os-release is read
Singleton {
    id: root

    property string family: "arch"
    readonly property bool fedora: family === "fedora"

    function packageHint(key: string, archPkg: string): string {
        return Lib.packageHint(family, key, archPkg);
    }

    FileView {
        path: "/etc/os-release"
        onLoaded: root.family = Lib.family(Lib.parseOsRelease(text()))
    }
}
