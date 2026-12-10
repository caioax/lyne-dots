const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

// The Settings page lists the dashboard tabs by hand (a toggle each, and the
// "Opens on" choices), and DashboardWindow maps each id to its component: a
// tab added to DashboardService.allTabs but missing there can't be hidden or
// picked, or shows nothing (the Storage tab first came without its row).
const SHELL = process.env.LYNE_TEST_SHELL || path.resolve(__dirname, "../../quickshell/.config/quickshell");
const read = file => fs.readFileSync(path.join(SHELL, file), "utf8");

function tabIds() {
    const service = read("services/DashboardService.qml");
    const all = service.match(/readonly property var allTabs: \[([\s\S]*?)\n {4}\]/);
    assert.ok(all, "DashboardService has allTabs");
    return [...all[1].matchAll(/\bid: "([^"]+)"/g)].map(m => m[1]);
}

test("allTabs is read", () => {
    assert.ok(tabIds().length >= 5);
});

test("every dashboard tab has its Settings toggle and Opens on choice", () => {
    const page = read("modules/settings/pages/DashboardPage.qml");
    const rows = [...page.matchAll(/TabRow \{\s*tabId: "([^"]+)"/g)].map(m => m[1]);
    const choices = [...page.matchAll(/value: "([^"]+)"/g)].map(m => m[1]);
    for (const id of tabIds()) {
        assert.ok(rows.includes(id), `no TabRow for the ${id} tab`);
        assert.ok(choices.includes(id), `no Opens on choice for the ${id} tab`);
    }
});

test("every dashboard tab has a component in DashboardWindow", () => {
    const window = read("modules/dashboard/DashboardWindow.qml");
    for (const id of tabIds())
        assert.match(window, new RegExp(`\\b${id}: \\w+Component\\b`), `no component for the ${id} tab`);
});
