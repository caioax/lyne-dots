.pragma library

// KDE Connect devices for PhoneService: scripts/phone.py's list, what a drag
// carries, and the order and icons devices are shown with

function parseDevices(json) {
    try {
        return JSON.parse(json) || [];
    } catch (e) {
        return [];
    }
}

// The files, folders and web links of a dragged text/uri-list. Read as sent,
// not through Qt's url type, which decodes part of the escapes
function sendableUris(uriList) {
    return uriList.split(/\r?\n/).map(line => line.trim()).filter(line => /^(file|https?):\/\//i.test(line));
}

// Last used first, then by name. `recent`: ids, newest first
function byRecent(devices, recent) {
    const rank = device => {
        const i = recent.indexOf(device.id);
        return i < 0 ? recent.length : i;
    };
    return devices.slice().sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name));
}

// The devices the drop panel splits into: the ones in reach, or the offline
// ones when none is, to say why nothing can be sent
function dropTargets(devices, max) {
    const reachable = devices.filter(d => d.reachable);
    return (reachable.length > 0 ? reachable : devices).slice(0, max);
}

// The devices that came in reach or left since the last list. One missing from
// either list doesn't count: KDE Connect just started, stopped or paired it
function reachChanges(before, after) {
    return after.filter(device => {
        const earlier = before.find(d => d.id === device.id);
        return earlier !== undefined && earlier.reachable !== device.reachable;
    });
}

function deviceIcon(type) {
    const icons = {
        phone: "\u{f011c}",
        smartphone: "\u{f011c}",
        tablet: "\u{f04f6}",
        laptop: "\u{f0322}",
        tv: "\u{f0502}"
    };
    return icons[type] ?? "\u{f0379}"; // a monitor: desktops
}

function batteryIcon(charging) {
    return charging ? "\u{f0084}" : "\u{f0079}";
}

// KDE Connect's strength goes from 0 to 4
function signalIcon(strength) {
    const icons = ["\u{f08bf}", "\u{f08bc}", "\u{f08bd}", "\u{f08be}", "\u{f08be}"];
    return icons[Math.max(0, Math.min(4, strength))];
}

// Whether a line of `gdbus monitor` can change what the list shows. Playback
// and notifications on the phone send far more signals than these
function changesDevices(line) {
    return /\/(battery|connectivity_report|sftp):|isReachable|isPaired|reachableChanged|pairStateChanged|nameChanged|pluginsChanged|\.daemon\.device|is owned by|does not have an owner/.test(line);
}
