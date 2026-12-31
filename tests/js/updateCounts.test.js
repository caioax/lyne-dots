const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const U = load("services/updateCounts.js");
const none = { system: 0, aur: 0, flatpak: 0, keys: "", failed: [] };

test("counts each source, and names the repos dnf skipped", () => {
    const c = U.parse("system=3\naur=1\nflatpak=2\nkeys=Terra 45, Other\n", none);
    assert.deepEqual(c, { system: 3, aur: 1, flatpak: 2, keys: "Terra 45, Other", failed: [] });
    assert.equal(U.total(c), 6);
});

test("a source that failed keeps its last count", () => {
    const last = { ...none, system: 5, flatpak: 1 };
    const c = U.parse("system=failed\naur=0\nflatpak=0\n", last);
    assert.equal(c.system, 5);
    assert.equal(c.flatpak, 0);
    assert.deepEqual(c.failed, ["system"]);
});

test("no output (the script died) is a failed check, not 0 updates", () => {
    const c = U.parse("", { ...none, system: 5 });
    assert.equal(U.total(c), 5);
    assert.deepEqual(c.failed, ["system", "aur", "flatpak"]);
});

test("the notified count follows the total down, but not after a failed check", () => {
    assert.equal(U.notified({ ...none, system: 2 }, 5), 2);
    assert.equal(U.notified({ ...none, system: 8 }, 5), 8);
    // Just started and offline: nothing known yet, the 5 were notified before
    assert.equal(U.notified({ ...none, failed: ["system"] }, 5), 5);
});
