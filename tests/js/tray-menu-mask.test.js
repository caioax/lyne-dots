// The tray menu's input mask must not follow the animated card: an item
// region is mapped through the card's open scale and isn't rebuilt when the
// scale animates, so the bottom rows (Quit) ended up outside the mask.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const shell = process.env.LYNE_TEST_SHELL ?? path.join(__dirname, "../../quickshell/.config/quickshell");

test("TrayMenu mask is the card's unscaled rect", () => {
    const qml = fs.readFileSync(path.join(shell, "components/TrayMenu.qml"), "utf8");
    const mask = qml.match(/mask: Region \{([^}]*)\}/);
    assert.ok(mask, "TrayMenu has a mask Region");
    assert.doesNotMatch(mask[1], /\bitem:/);
    assert.match(mask[1], /height: card\.height/);
});
