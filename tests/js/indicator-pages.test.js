// In the pages mode a click on a bar indicator opens its Quick Settings page
// (QsIndicatorsModel pages): every indicator it names must exist, and every
// page it opens must be one the Quick Settings window has ("" = the main
// one), or the click opens nothing. The mode is opt-in: off in the defaults,
// with its toggle in Settings › Bar.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const shell = process.env.LYNE_TEST_SHELL ?? path.join(__dirname, "../../quickshell/.config/quickshell");
const read = file => fs.readFileSync(path.join(shell, file), "utf8");

test("indicator pages name real indicators and real Quick Settings pages", () => {
    const model = read("components/quickSettings/QsIndicatorsModel.qml");
    const window = read("modules/quickSettings/QuickSettingsWindow.qml");
    const pages = model.match(/readonly property var pages: \(\{([^}]*)\}\)/);
    assert.ok(pages, "QsIndicatorsModel has a pages map");
    const entries = [...pages[1].matchAll(/"(\w+)": "(\w*)"/g)].map(m => [m[1], m[2]]);
    assert.ok(entries.length > 0);
    const order = JSON.parse(model.match(/readonly property var order: (\[[^\]]*\])/)[1]);
    const pageIds = new Set([...window.matchAll(/pageId: "(\w+)"/g)].map(m => m[1]));
    for (const [indicator, page] of entries) {
        assert.ok(order.includes(indicator), `${indicator} is an indicator`);
        assert.ok(page === "" || pageIds.has(page), `${page} is a Quick Settings page`);
    }
});

test("the pages mode is off by default and has its Settings toggle", () => {
    const defaults = JSON.parse(fs.readFileSync(path.join(shell, "../../../.data/quickshell/defaults.json"), "utf8"));
    assert.equal(defaults.bar.quickSettings.pages, false);
    assert.match(read("config/Config.qml"), /barQsPages: getState\("bar\.quickSettings\.pages", false\)/);
    assert.match(read("modules/settings/pages/BarPage.qml"), /path: "bar\.quickSettings\.pages"/);
    // Clicks open pages only in the mode
    assert.match(read("components/quickSettings/IndicatorSlot.qml"), /enabled: [^\n]*root\.model\.pageMode/);
});
