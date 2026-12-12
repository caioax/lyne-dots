// The volume keys, OSD scroll and Quick Settings slider share one step,
// read from audio.volumeStep (a percent, 5 by default) and set in
// Settings › OSD › Volume.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const shell = process.env.LYNE_TEST_SHELL ?? path.join(__dirname, "../../quickshell/.config/quickshell");
const read = file => fs.readFileSync(path.join(shell, file), "utf8");

test("the volume step comes from audio.volumeStep, 5% by default", () => {
    const defaults = JSON.parse(fs.readFileSync(path.join(__dirname, "../../.data/quickshell/defaults.json"), "utf8"));
    assert.equal(defaults.audio.volumeStep, 5);
    assert.match(read("config/Config.qml"), /audioVolumeStep: getState\("audio\.volumeStep", 5\) \/ 100/);
    assert.match(read("services/AudioService.qml"), /volumeStep: Config\.audioVolumeStep/);
});

test("Settings › OSD sets the volume step from 1% to 10%", () => {
    const row = read("modules/settings/pages/OsdPage.qml").match(/StepperRow \{[^}]*"audio\.volumeStep"[^}]*\}/);
    assert.ok(row, "OsdPage has a StepperRow for audio.volumeStep");
    assert.match(row[0], /from: 1\b/);
    assert.match(row[0], /to: 10\b/);
});
