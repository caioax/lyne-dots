const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const D = load("services/distro.js");

test("Fedora and its relatives are fedora; Arch and the unknown are arch", () => {
    assert.equal(D.family(D.parseOsRelease('NAME="Fedora Linux"\nID=fedora\n')), "fedora");
    assert.equal(D.family(D.parseOsRelease('ID="nobara"\nID_LIKE="rhel centos fedora"')), "fedora");
    assert.equal(D.family(D.parseOsRelease("ID=cachyos\nID_LIKE=arch")), "arch");
    assert.equal(D.family(D.parseOsRelease("")), "arch");
});

test("package hints: Fedora's where known, Arch's untouched", () => {
    assert.equal(D.packageHint("fedora", "spotify", "spotify (AUR)"), "com.spotify.Client (Flathub)");
    assert.equal(D.packageHint("fedora", "whatsapp-web", "chromium"), "chromium");
    assert.equal(D.packageHint("fedora", "scratchpad", ""), "");
    assert.equal(D.packageHint("arch", "spotify", "spotify (AUR)"), "spotify (AUR)");
});

test("ids: ID, then ID_LIKE in order, without empty ones", () => {
    assert.deepEqual(D.ids(D.parseOsRelease('ID="nobara"\nID_LIKE="rhel centos fedora"')), ["nobara", "rhel", "centos", "fedora"]);
    assert.deepEqual(D.ids(D.parseOsRelease("ID=arch")), ["arch"]);
    assert.deepEqual(D.ids(D.parseOsRelease("")), []);
});
