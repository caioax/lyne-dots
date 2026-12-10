// Square power buttons (lock screen, power strip) show only the icon, so they
// name their action in a tooltip; the other variants already show the label.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const shell = process.env.LYNE_TEST_SHELL ?? path.join(__dirname, "../../quickshell/.config/quickshell");

test("icon-only power buttons have a tooltip with the action's label", () => {
    const qml = fs.readFileSync(path.join(shell, "modules/power/PowerButton.qml"), "utf8");
    const tip = qml.match(/QsToolTip \{([^}]*)\}/);
    assert.ok(tip, "PowerButton has a QsToolTip");
    assert.match(tip[1], /text: root\.action\.label/);
    assert.match(tip[1], /root\.variant === "square"/);
});
