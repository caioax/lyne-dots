.pragma library

// The icons of the bar's launcher button (bar.launcher.icon): what each value
// draws and which ones move. The button and Settings read it from here.

const tux = "\u{f31a}";

// Nerd Font glyph per distro, keyed by its ID in /etc/os-release
const distroGlyphs = {
    "almalinux": "\u{f31d}",
    "alpine": "\u{f300}",
    "arch": "\u{f303}",
    "archcraft": "\u{f345}",
    "arcolinux": "\u{f346}",
    "artix": "\u{f31f}",
    "cachyos": "\u{f385}",
    "centos": "\u{f304}",
    "debian": "\u{f306}",
    "deepin": "\u{f321}",
    "devuan": "\u{f307}",
    "elementary": "\u{f309}",
    "endeavouros": "\u{f322}",
    "fedora": "\u{f30a}",
    "garuda": "\u{f337}",
    "gentoo": "\u{f30d}",
    "kali": "\u{f327}",
    "linuxmint": "\u{f30e}",
    "manjaro": "\u{f312}",
    "mx": "\u{f33f}",
    "nixos": "\u{f313}",
    "nobara": "\u{f380}",
    "opensuse": "\u{f314}",
    "opensuse-leap": "\u{f37e}",
    "opensuse-tumbleweed": "\u{f37d}",
    "pop": "\u{f32a}",
    "rhel": "\u{f316}",
    "rocky": "\u{f32b}",
    "slackware": "\u{f318}",
    "solus": "\u{f32d}",
    "suse": "\u{f314}",
    "ubuntu": "\u{f31b}",
    "void": "\u{f32e}",
    "zorin": "\u{f32f}"
};

// The distros Settings offers by hand, in order; the rest of the glyphs only
// show when detected
const distros = [
    { id: "arch", name: "Arch" },
    { id: "cachyos", name: "CachyOS" },
    { id: "endeavouros", name: "EndeavourOS" },
    { id: "manjaro", name: "Manjaro" },
    { id: "fedora", name: "Fedora" },
    { id: "nobara", name: "Nobara" },
    { id: "nixos", name: "NixOS" },
    { id: "debian", name: "Debian" },
    { id: "ubuntu", name: "Ubuntu" },
    { id: "linuxmint", name: "Linux Mint" },
    { id: "opensuse", name: "openSUSE" },
    { id: "gentoo", name: "Gentoo" }
];

// Icons of no distro, in the order Settings shows them (their names are
// translated there: LauncherIconPicker.qml). The ones without a glyph are
// drawn by LauncherShape.qml
const generic = [
    { id: "tux", glyph: tux },
    { id: "grid", glyph: "" },
    { id: "search", glyph: "\u{f0349}" }, // md-magnify
    { id: "rocket", glyph: "\u{f0463}" }, // md-rocket
    { id: "star", glyph: "" },
    { id: "menu", glyph: "" },
    { id: "hyprland", glyph: "\u{f359}" }
];

// Glyph of the first distro that has one, in the order of `ids` (ID, then
// ID_LIKE: distro.js), else Tux
// (no Object.hasOwn: the QML engine lacks it)
function distroGlyph(ids) {
    const id = (ids ?? []).find(i => Object.prototype.hasOwnProperty.call(distroGlyphs, i));
    return id !== undefined ? distroGlyphs[id] : tux;
}

// bar.launcher.icon -> { id, glyph, animated }. An empty glyph means the
// icon is drawn in QML (LyneLogo, LauncherShape). "distro" follows `ids`; a value Settings doesn't
// offer is the lyne-dots logo. Only drawn icons move: a glyph can't split
// into parts
function resolve(icon, ids) {
    if (icon === "distro")
        return { id: icon, glyph: distroGlyph(ids), animated: false };
    if (distros.some(d => d.id === icon))
        return { id: icon, glyph: distroGlyphs[icon], animated: false };
    const shape = generic.find(g => g.id === icon);
    if (shape)
        return { id: icon, glyph: shape.glyph, animated: shape.glyph === "" };
    return { id: "lyne", glyph: "", animated: true };
}
