const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const assert = require("node:assert/strict");
const { load, SHELL } = require("./load");

const I = load("services/launcherIcons.js");
const D = load("services/distro.js");

// Everything Settings offers, the logo first
const choices = ["lyne", "distro", ...I.distros.map(d => d.id), ...I.generic.map(g => g.id)];

const detect = osRelease => I.resolve("distro", D.ids(D.parseOsRelease(osRelease))).glyph;

test("the detected distro: ID first, then ID_LIKE in order, else Tux", () => {
    assert.equal(detect("ID=arch\n"), I.distroGlyphs.arch);
    assert.equal(detect("ID=cachyos\nID_LIKE=arch"), I.distroGlyphs.cachyos);
    assert.equal(detect('ID=something\nID_LIKE="ubuntu debian"'), I.distroGlyphs.ubuntu);
    assert.equal(detect("ID=something"), I.tux);
    assert.equal(detect("ID=constructor"), I.tux);
    assert.equal(I.resolve("distro", []).glyph, I.tux);
});

test("an unknown value is the lyne-dots logo", () => {
    const lyne = { id: "lyne", glyph: "", animated: true };
    for (const value of ["lyne", "nope", "", "constructor", undefined, null])
        assert.deepEqual(I.resolve(value, ["arch"]), lyne);
});

test("glyphs stay still, the logo moves", () => {
    assert.equal(I.resolve("lyne", []).animated, true);
    for (const value of choices.slice(1))
        assert.equal(I.resolve(value, ["arch"]).animated, false, value);
});

test("every choice has its own icon and no id repeats", () => {
    assert.equal(new Set(choices).size, choices.length);
    for (const value of choices)
        assert.equal(I.resolve(value, []).id, value);
    for (const value of choices.slice(1))
        assert.match(I.resolve(value, []).glyph ?? "", /^\p{Co}$/u, value);
});

test("a distro picked by hand ignores the detected one", () => {
    assert.equal(I.resolve("fedora", ["arch"]).glyph, I.distroGlyphs.fedora);
});

test("the picker names every generic icon", () => {
    const qml = fs.readFileSync(path.join(SHELL, "modules/settings/pages/LauncherIconPicker.qml"), "utf8");
    const names = qml.match(/genericNames: \(\{([^}]*)\}/)[1];
    assert.deepEqual([...names.matchAll(/"([^"]+)": /g)].map(m => m[1]), I.generic.map(g => g.id));
});

test("each distro has a single Nerd Font character", () => {
    for (const [id, glyph] of Object.entries(I.distroGlyphs))
        assert.match(glyph, /^\p{Co}$/u, id);
});
