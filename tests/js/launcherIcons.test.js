const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const I = load("services/launcherIcons.js");
const D = load("services/distro.js");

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
    assert.equal(I.resolve("distro", ["arch"]).animated, false);
});

test("each distro has a single Nerd Font character", () => {
    for (const [id, glyph] of Object.entries(I.distroGlyphs))
        assert.match(glyph, /^\p{Co}$/u, id);
});
