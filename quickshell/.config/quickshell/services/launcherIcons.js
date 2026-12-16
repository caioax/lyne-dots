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

// Glyph of the first distro that has one, in the order of `ids` (ID, then
// ID_LIKE: distro.js), else Tux
// (no Object.hasOwn: the QML engine lacks it)
function distroGlyph(ids) {
    const id = (ids ?? []).find(i => Object.prototype.hasOwnProperty.call(distroGlyphs, i));
    return id !== undefined ? distroGlyphs[id] : tux;
}

// bar.launcher.icon -> { id, glyph, animated }. An empty glyph means the
// icon is drawn in QML. "distro" follows `ids`; an unknown value is the
// lyne-dots logo. Only drawn icons move: a glyph can't split into parts
function resolve(icon, ids) {
    if (icon === "distro")
        return { id: icon, glyph: distroGlyph(ids), animated: false };
    return { id: "lyne", glyph: "", animated: true };
}
