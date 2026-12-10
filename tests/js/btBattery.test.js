const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const B = load("services/btBattery.js");

test("no settled level shows no percentage", () => {
    assert.equal(B.summary([]).percentage, -1);
    assert.equal(B.summary([]).alert, false);
});

test("the lowest device wins", () => {
    assert.deepEqual(B.summary([95, 40]), { percentage: 40, tone: "normal", alert: false });
});

test("low levels warn, nearly empty is an error", () => {
    assert.deepEqual(B.summary([19]), { percentage: 19, tone: "warning", alert: true });
    assert.equal(B.summary([9]).tone, "error");
});
