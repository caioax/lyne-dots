.pragma library

// Drives for the dashboard's Storage tab (StorageService), from
// `lsblk -J -b -o NAME,PATH,TYPE,TRAN,RM,MODEL,LABEL,FSTYPE,SIZE,FSSIZE,FSUSED,MOUNTPOINTS`.
// Mounts are whatever is mounted now: no list of disks to keep up to date.
//
// Returns [{ name, path, model, transport, removable, size, volumes }], the
// drive holding "/" first. Each volume is { name, path, label, fstype,
// mount, otherMounts, used, total, usage }: one per mounted filesystem, its
// btrfs subvolumes (several mountpoints, one device) folded into it. Drives
// with nothing mounted are left out unless removable (a live USB isn't
// mounted, and should still be ejectable); swap, loop and zram devices too.
// `label` is the disk's or its first partition's ("Fedora-45-…"), only on
// removable drives: on internal ones each volume row already names it.

// Boot partitions are mounted but nothing to look at
function _shown(mount) {
    return mount !== "/boot" && !mount.startsWith("/boot/") && mount !== "/efi";
}

function _volume(dev) {
    const mounts = (dev.mountpoints ?? []).filter(m => m && _shown(m));
    const total = Number(dev.fssize);
    if (!dev.fstype || dev.fstype === "swap" || mounts.length === 0 || !(total > 0))
        return null;
    // "/" over its subvolumes, else the shortest path
    mounts.sort((a, b) => (b === "/") - (a === "/") || a.length - b.length || a.localeCompare(b));
    const used = Number(dev.fsused) || 0;
    return {
        name: dev.name,
        path: dev.path,
        label: dev.label ?? "",
        fstype: dev.fstype,
        mount: mounts[0],
        otherMounts: mounts.slice(1),
        used,
        total,
        usage: Math.round(used / total * 100)
    };
}

// The disk itself (a stick formatted without partitions), its partitions,
// and what sits on them (LUKS, LVM). No flatMap: Qt's JS engine lacks it
function _volumes(dev) {
    const own = _volume(dev);
    const nested = (dev.children ?? []).reduce((all, c) => all.concat(_volumes(c)), []);
    return own ? [own, ...nested] : nested;
}

function parse(json) {
    let devices;
    try {
        devices = JSON.parse(json).blockdevices ?? [];
    } catch (e) {
        return [];
    }
    const drives = devices
        .filter(d => d.type === "disk" && !/^(zram|loop|ram)/.test(d.name))
        .map(d => ({
            name: d.name,
            path: d.path,
            model: (d.model ?? "").trim(),
            transport: d.tran ?? "",
            // Only real removable media: internal SATA ports can report
            // hotplug, and ejecting those is never wanted
            removable: d.rm === true || d.tran === "usb",
            size: Number(d.size) || 0,
            label: d.label ?? (d.children ?? []).map(c => c.label).find(l => l) ?? "",
            volumes: _volumes(d)
        }))
        // Size 0 = no media: a stick another app ejected (the USB device
        // stays until unplugged) or an empty card reader
        .filter(d => d.size > 0 && (d.volumes.length > 0 || d.removable))
        .map(d => Object.assign(d, { label: d.removable ? d.label : "" }));
    const hasRoot = d => d.volumes.some(v => v.mount === "/");
    return drives.sort((a, b) => hasRoot(b) - hasRoot(a) || a.removable - b.removable || a.name.localeCompare(b.name));
}

// "NVMe", "SATA", "USB"... ("" when lsblk doesn't know)
function transportLabel(tran) {
    const names = {
        nvme: "NVMe",
        sata: "SATA",
        ata: "ATA",
        usb: "USB",
        mmc: "SD",
        scsi: "SCSI",
        virtio: "VirtIO"
    };
    return names[tran] ?? (tran ?? "").toUpperCase();
}

// Bytes in GiB, or TiB from 1024 GiB: "117.0 GiB", "1.8 TiB"
function formatSize(bytes) {
    const gib = (Number(bytes) || 0) / 1073741824;
    return gib >= 1024 ? (gib / 1024).toFixed(1) + " TiB" : gib.toFixed(1) + " GiB";
}
