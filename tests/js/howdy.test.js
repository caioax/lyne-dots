const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const H = load("services/howdy.js");

test("a failed face scan gets its reason from pam_howdy's log", () => {
    // Covered camera: dark frames, then the timeout
    assert.equal(H.reason(["Face detection image too dark", "Failure, timeout reached"]).kind, "dark");
    assert.equal(H.reason(["Failure, image too dark"]).kind, "dark");
    assert.equal(H.reason(["Failed to read files from glob: 3", "Failure, timeout reached"]).kind, "timeout");
    assert.equal(H.reason(["Failure, no face model known"]).kind, "noModel");
    assert.equal(H.reason(["Failure, not possible to open camera at configured path"]).kind, "camera");
    assert.equal(H.reason(["Skipped authentication, Howdy is disabled"]).kind, "disabled");
});

test("an unknown failure keeps Howdy's words; no failure, no reason", () => {
    assert.deepEqual(H.reason(["Failure, general abort"]), { kind: "other", text: "Failure, general abort" });
    assert.equal(H.reason(["Login approved"]).kind, "");
    assert.equal(H.reason([]).kind, "");
    assert.equal(H.reason(undefined).kind, "");
});
