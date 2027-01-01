const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const P = load("services/phone.js");
const device = (id, name, reachable) => ({ id, name, reachable });

test("sendableUris: files and links as sent, not comments or other schemes", () => {
    const list = "# copied\r\nfile:///home/a%20b%231.txt\r\nhttps://example.com/?q=1\r\nfish://host/x\r\n\r\n";
    assert.deepStrictEqual(P.sendableUris(list), ["file:///home/a%20b%231.txt", "https://example.com/?q=1"]);
});

test("byRecent: last used first, the others by name", () => {
    const devices = [device("1", "Tablet", true), device("2", "Laptop", true), device("3", "Pixel", true)];
    assert.deepStrictEqual(P.byRecent(devices, ["3", "gone"]).map(d => d.name), ["Pixel", "Laptop", "Tablet"]);
});

test("dropTargets: only the ones in reach, up to the limit", () => {
    const devices = [device("1", "A", false), device("2", "B", true), device("3", "C", true), device("4", "D", true)];
    assert.deepStrictEqual(P.dropTargets(devices, 2).map(d => d.id), ["2", "3"]);
});

test("reachChanges: came or left, not KDE Connect starting, stopping or pairing", () => {
    const before = [device("1", "A", false), device("2", "B", true), device("3", "C", true)];
    const after = [device("1", "A", true), device("2", "B", false), device("3", "C", true), device("4", "New", true)];
    assert.deepStrictEqual(P.reachChanges(before, after).map(d => [d.id, d.reachable]), [["1", true], ["2", false]]);
    assert.deepStrictEqual(P.reachChanges([], after), []);
    assert.deepStrictEqual(P.reachChanges(before, []), []);
});

test("dropTargets: the offline ones when none is in reach", () => {
    assert.deepStrictEqual(P.dropTargets([device("1", "A", false)], 3).map(d => d.id), ["1"]);
});

test("changesDevices: battery, reach and the service itself, not playback", () => {
    const path = "/modules/kdeconnect/devices/abc";
    assert.ok(P.changesDevices(`${path}/battery: org.freedesktop.DBus.Properties.PropertiesChanged ('org.kde.kdeconnect.device.battery', {'charge': <40>}, @as [])`));
    assert.ok(P.changesDevices(`${path}: org.kde.kdeconnect.device.reachableChanged (true,)`));
    assert.ok(P.changesDevices(`${path}/sftp: org.kde.kdeconnect.device.sftp.mounted ()`));
    assert.ok(P.changesDevices("The name org.kde.kdeconnect is owned by :1.46"));
    assert.ok(P.changesDevices("The name org.kde.kdeconnect does not have an owner"));
    assert.ok(!P.changesDevices(`${path}/mprisremote: org.freedesktop.DBus.Properties.PropertiesChanged ('org.kde.kdeconnect.device.mprisremote', {'position': <1>}, @as [])`));
});
