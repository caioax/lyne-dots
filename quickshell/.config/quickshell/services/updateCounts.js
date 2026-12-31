.pragma library

// What scripts/system-updates.sh count printed (SystemUpdateService).

const SOURCES = ["system", "aur", "flatpak"];

// text  "system=3\naur=0\nflatpak=failed\nkeys=Terra 45"
// last  the previous result: a source that failed keeps its count, so being
//       offline doesn't look like having nothing to update
// -> { system, aur, flatpak, keys, failed: [source] }
function parse(text, last) {
    const lines = {};
    for (const line of text.split("\n")) {
        const i = line.indexOf("=");
        if (i > 0)
            lines[line.slice(0, i)] = line.slice(i + 1);
    }
    const result = { keys: lines.keys ?? "", failed: [] };
    for (const source of SOURCES) {
        const known = /^\d+$/.test(lines[source] ?? "");
        result[source] = known ? Number(lines[source]) : last[source];
        if (!known)
            result.failed.push(source);
    }
    return result;
}

function total(counts) {
    return SOURCES.reduce((sum, source) => sum + counts[source], 0);
}

// The count to remember as notified. It follows the total down (installing
// updates), but not after a failed check: that total may miss some, and the
// same updates would notify again
function notified(counts, before) {
    return counts.failed.length > 0 ? Math.max(before, total(counts)) : total(counts);
}
