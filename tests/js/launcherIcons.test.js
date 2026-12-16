const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const assert = require("node:assert/strict");
const { load, SHELL } = require("./load");

const I = load("services/launcherIcons.js");
const D = load("services/distro.js");

// Everything Settings offers, the logo first
const choices = ["lyne", "tux", ...I.distros.map(d => d.id), ...I.drawn];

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

test("only the logo and the drawn icons move", () => {
    assert.deepEqual(choices.filter(value => I.resolve(value, ["arch"]).animated), ["lyne", ...I.drawn]);
});

test("every choice has its own icon and no id repeats", () => {
    assert.equal(new Set(choices).size, choices.length);
    for (const value of choices)
        assert.equal(I.resolve(value, []).id, value);
    for (const value of choices.filter(value => !I.resolve(value, []).animated))
        assert.match(I.resolve(value, []).glyph ?? "", /^\p{Co}$/u, value);
});

test("LauncherShape draws every icon without a glyph, and Animate describes each one", () => {
    const read = file => fs.readFileSync(path.join(SHELL, file), "utf8");
    const shapes = read("components/LauncherShape.qml").match(/sourceComponent: \(\{([^}]*)\}/)[1];
    assert.deepEqual([...shapes.matchAll(/"(\w+)": /g)].map(m => m[1]), I.drawn);
    const animate = read("modules/settings/pages/BarPage.qml").match(/label: I18n\.tr\("Animate"\)\s+description: \(\{([^}]*)\}/)[1];
    assert.deepEqual([...animate.matchAll(/"(\w+)": I18n/g)].map(m => m[1]), I.drawn);
});

test("a distro picked by hand ignores the detected one", () => {
    assert.equal(I.resolve("fedora", ["arch"]).glyph, I.distroGlyphs.fedora);
});

test("the picker names every drawn icon", () => {
    const qml = fs.readFileSync(path.join(SHELL, "modules/settings/pages/LauncherIconPicker.qml"), "utf8");
    const names = qml.match(/drawnNames: \(\{([^}]*)\}/)[1];
    assert.deepEqual([...names.matchAll(/"([^"]+)": /g)].map(m => m[1]), I.drawn);
});

test("each distro has a single Nerd Font character", () => {
    for (const [id, glyph] of Object.entries(I.distroGlyphs))
        assert.match(glyph, /^\p{Co}$/u, id);
});

test("the detected distro marks its own icon in Settings", () => {
    assert.equal(I.choice("distro", ["cachyos", "arch"]), "cachyos");
    assert.equal(I.choice("distro", ["something"]), "tux");
    assert.equal(I.choice("fedora", ["arch"]), "fedora");
    assert.equal(I.choice("nope", ["arch"]), "lyne");
});
