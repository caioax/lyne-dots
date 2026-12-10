// The calculator result is copied after the launcher closes (runDelay), and
// hide() clears calcResult first: the run must copy the value it captured,
// not read root.calcResult again, and pass "--" so "-5" isn't a wl-copy flag.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const shell = process.env.LYNE_TEST_SHELL ?? path.join(__dirname, "../../quickshell/.config/quickshell");

test("the calculator result copies the captured value after the launcher closes", () => {
    const qml = fs.readFileSync(path.join(shell, "services/LauncherService.qml"), "utf8");
    const calcItems = qml.match(/readonly property var calcItems: \{([\s\S]*?)\n {4}\}/);
    assert.ok(calcItems, "LauncherService has calcItems");
    const run = calcItems[1].match(/run: \(\) => (.*)/);
    assert.ok(run, "the calc item has a run");
    assert.doesNotMatch(run[1], /root\.calcResult/);
    assert.match(run[1], /\["wl-copy", "--", /);
});
