.pragma library

// Which distro family the shell runs on, from /etc/os-release, and what that
// family calls its packages. Arch is lyne's own family and the fallback, so
// an unknown distro sees what it always did. Fedora is the second family:
// dnf instead of pacman, Flathub or a third-party repo instead of the AUR.

// os-release text -> { ID, ID_LIKE, ... } (quotes removed)
function parseOsRelease(text) {
    const fields = {};
    for (const line of (text ?? "").split("\n")) {
        const eq = line.indexOf("=");
        if (eq > 0)
            fields[line.slice(0, eq)] = line.slice(eq + 1).trim().replace(/^["']|["']$/g, "");
    }
    return fields;
}

// The distro's ID, then the ones it derives from (ID_LIKE), closest first
function ids(fields) {
    return [fields.ID ?? ""].concat((fields.ID_LIKE ?? "").split(/\s+/)).filter(id => id !== "");
}

// "fedora" for Fedora and its relatives (ID or ID_LIKE), else "arch"
function family(fields) {
    return ids(fields).includes("fedora") ? "fedora" : "arch";
}

// Package hints of the Specials presets on Fedora, keyed by preset key; an
// Arch hint ("spotify (AUR)") has no meaning there. Absent = same name
const fedoraPackages = {
    "zapzap": "com.rtosta.zapzap (Flathub)",
    "telegram": "telegram-desktop (RPM Fusion)",
    "vesktop": "dev.vencord.Vesktop (Flathub)",
    "spotify": "com.spotify.Client (Flathub)",
    "spotube": "com.github.KRTirtho.Spotube (Flathub)",
    "youtube-music": "pear-desktop (GitHub release RPM)",
    "feishin": "org.jeffvli.feishin (Flathub)",
    "tidal": "com.mastermindzh.tidal-hifi (Flathub)"
};

// The "package" hint of a preset for this family
function packageHint(fam, key, archPkg) {
    if (fam !== "fedora" || !archPkg)
        return archPkg;
    return fedoraPackages[key] ?? archPkg;
}
