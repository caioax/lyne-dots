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

// The icons drawn by LauncherShape.qml, in the order Settings shows them
// (their names are translated there: LauncherIconPicker.qml). Like the logo,
// and unlike the glyphs, they move
const drawn = ["grid", "star", "menu", "search", "rocket", "hyprland"];

// The first distro that has a glyph, in the order of `ids` (ID, then ID_LIKE:
// distro.js), else Tux
// (no Object.hasOwn: the QML engine lacks it)
function detected(ids) {
    return (ids ?? []).find(i => Object.prototype.hasOwnProperty.call(distroGlyphs, i)) ?? "tux";
}

// bar.launcher.icon -> { id, glyph, animated }. An empty glyph means the
// icon is drawn in QML (LyneLogo, LauncherShape); only those move, a glyph
// can't split into parts. "distro" is the detected one (older setups have it;
// Settings only offers distros by name); an unknown value is the logo
function resolve(icon, ids) {
    if (icon === "distro")
        return { id: icon, glyph: distroGlyphs[detected(ids)] ?? tux, animated: false };
    if (distros.some(d => d.id === icon))
        return { id: icon, glyph: distroGlyphs[icon], animated: false };
    if (icon === "tux")
        return { id: icon, glyph: tux, animated: false };
    if (drawn.includes(icon))
        return { id: icon, glyph: "", animated: true };
    return { id: "lyne", glyph: "", animated: true };
}

// The icon Settings marks as in use: "distro" is the detected one, if listed
function choice(icon, ids) {
    const id = resolve(icon, ids).id;
    return id === "distro" ? detected(ids) : id;
}
