const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./load");

const S = load("services/storage.js");

const part = (name, fields) => ({ name, path: "/dev/" + name, type: "part", fstype: "btrfs", label: null, fssize: 1000, fsused: 250, mountpoints: [], ...fields });
const disk = (name, fields, children) => ({ name, path: "/dev/" + name, type: "disk", tran: "nvme", rm: false, model: "Disk " + name, size: 2000, mountpoints: [], fstype: null, children, ...fields });
const parse = devices => S.parse(JSON.stringify({ blockdevices: devices }));

test("subvolumes fold into one volume named after /, boot mounts hidden", () => {
    const [d] = parse([disk("nvme1n1", {}, [
        part("nvme1n1p1", { fstype: "vfat", mountpoints: ["/boot/efi"] }),
        part("nvme1n1p2", { mountpoints: ["/boot", "/", "/home"] })
    ])]);
    assert.equal(d.volumes.length, 1);
    assert.equal(d.volumes[0].mount, "/");
    assert.deepEqual(d.volumes[0].otherMounts, ["/home"]);
    assert.equal(d.volumes[0].usage, 25);
});

test("unmounted, swap and zram are left out; the root drive comes first", () => {
    const drives = parse([
        disk("sda", { tran: "sata" }, [part("sda1", { mountpoints: ["/mnt/data"] }), part("sda2")]),
        disk("zram0", { fstype: "swap", mountpoints: ["[SWAP]"] }),
        disk("sdb", {}, [part("sdb1", { fstype: "swap", mountpoints: ["[SWAP]"] })]),
        disk("nvme0n1", {}, [part("nvme0n1p1", { mountpoints: ["/"] })])
    ]);
    assert.deepEqual(drives.map(d => d.name), ["nvme0n1", "sda"]);
    assert.equal(drives[0].label, ""); // internal: the rows name it
    assert.equal(drives[1].volumes.length, 1);
});

test("USB and rm drives are removable, a hotplug SATA port is not", () => {
    const drives = parse([
        disk("sdc", { tran: "usb", fstype: "exfat", fssize: 64, fsused: 8, mountpoints: ["/run/media/m/STICK"] }),
        disk("sdd", { tran: "sata", hotplug: true }, [part("sdd1", { mountpoints: ["/mnt/x"] })])
    ]);
    const byName = Object.fromEntries(drives.map(d => [d.name, d]));
    assert.equal(byName.sdc.removable, true);
    assert.equal(byName.sdc.volumes[0].path, "/dev/sdc"); // no partition table
    assert.equal(byName.sdd.removable, false);
});

test("an unmounted live USB is listed with its label, an unmounted internal disk is not", () => {
    const drives = parse([
        disk("sdc", { tran: "usb", rm: true, model: "TransMemory", fstype: "iso9660", label: null }, [
            part("sdc1", { fstype: "iso9660", label: "Fedora-45-Silverblue-x86_64", fssize: null }),
            part("sdc2", { fstype: "vfat", fssize: null })
        ]),
        disk("sde", { tran: "sata" }, [part("sde1")])
    ]);
    assert.deepEqual(drives.map(d => d.name), ["sdc"]);
    assert.equal(drives[0].label, "Fedora-45-Silverblue-x86_64");
    assert.deepEqual(drives[0].volumes, []);
});

test("a stick ejected elsewhere (size 0, no partitions) is hidden", () => {
    assert.deepEqual(parse([disk("sdc", { tran: "usb", rm: true, size: 0 })]), []);
});

test("bad lsblk output gives no drives; sizes switch to TiB", () => {
    assert.deepEqual(S.parse("not json"), []);
    assert.equal(S.formatSize(125625585664), "117.0 GiB");
    assert.equal(S.formatSize(2 * 1024 ** 4), "2.0 TiB");
    assert.equal(S.transportLabel("nvme"), "NVMe");
});
