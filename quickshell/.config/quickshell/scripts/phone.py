#!/usr/bin/env python3
"""KDE Connect devices for the shell (PhoneService), over its D-Bus service.

  phone.py list                 paired devices, one JSON array
  phone.py send ID URI...       files, folders (zipped first) and web links
  phone.py ring|clipboard ID    ring it, or send it this clipboard
  phone.py browse ID            mount its files, open them in the file app
  phone.py unmount ID

send, ring, clipboard, browse and unmount print one JSON object per line; the
last one has "state" "done" or "failed" (with "error", a code PhoneService
turns into text).

KDE Connect's share call returns nothing, not even for a file it can't read,
and never says when a transfer ends. So what can't be sent is left out here,
"done" only means handed over, and zipped folders stay in the cache for a day.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path
from urllib.parse import unquote, urlsplit

BUS = "org.kde.kdeconnect"
ROOT = "/modules/kdeconnect"
ZIP_KEEP_SECONDS = 24 * 3600
# Room left on the disk after zipping
DISK_RESERVE = 512 * 1024 * 1024
# The phone may ask its owner, or need a moment to start its file server
MOUNT_TIMEOUT = 45


class PhoneError(Exception):
    """Its text is the error code printed for the shell."""


def say(**fields):
    print(json.dumps(fields), flush=True)


def call(path, interface, method, *args, start=False, timeout=5):
    """A D-Bus call's first return value (None when it has none)."""
    command = ["busctl", "--user", "--json=short", f"--timeout={timeout}",
               f"--auto-start={'yes' if start else 'no'}",
               "call", BUS, path, interface, method, *args]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0:
        raise PhoneError("unavailable")
    values = json.loads(result.stdout or "{}").get("data") or [None]
    return values[0]


def device_path(device, plugin=""):
    return f"{ROOT}/devices/{device}" + (f"/{plugin}" if plugin else "")


def device_call(device, plugin, method, *args, timeout=5):
    return call(device_path(device, plugin), f"{BUS}.device.{plugin}", method, *args,
                start=True, timeout=timeout)


def properties(path, interface):
    """An object's properties, {} when the device doesn't have that plugin."""
    try:
        values = call(path, "org.freedesktop.DBus.Properties", "GetAll", "s", interface)
    except PhoneError:
        return {}
    return {name: value["data"] for name, value in values.items()}


# --- list ---------------------------------------------------------------------

def is_mounted(device):
    try:
        return call(device_path(device, "sftp"), f"{BUS}.device.sftp", "isMounted") is True
    except PhoneError:
        return False


def read_device(device):
    info = properties(device_path(device), f"{BUS}.device")
    reachable = info.get("isReachable", False)
    battery = properties(device_path(device, "battery"), f"{BUS}.device.battery") if reachable else {}
    signal = properties(device_path(device, "connectivity_report"),
                        f"{BUS}.device.connectivity_report") if reachable else {}
    return {
        "id": device,
        "name": info.get("name", device),
        "type": info.get("type", "phone"),
        "reachable": reachable,
        "plugins": [p.removeprefix("kdeconnect_") for p in info.get("supportedPlugins", [])],
        "battery": battery.get("charge", -1) if battery.get("hasBattery", True) else -1,
        "charging": battery.get("isCharging", False),
        "network": signal.get("cellularNetworkType", ""),
        "signal": signal.get("cellularNetworkStrength", -1),
        "mounted": reachable and is_mounted(device),
    }


def list_devices():
    try:
        only_reachable, only_paired = "false", "true"
        devices = call(ROOT, f"{BUS}.daemon", "devices", "bb", only_reachable, only_paired)
    except PhoneError:
        devices = []
    print(json.dumps([read_device(device) for device in devices]))


# --- send ---------------------------------------------------------------------

def zip_dir():
    cache = os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache"
    return Path(cache) / "lyne" / "phone"


def prune_zips():
    """Drops the zips old enough that no transfer can still be reading them."""
    if not zip_dir().is_dir():
        return
    for folder in zip_dir().iterdir():
        if time.time() - folder.stat().st_mtime > ZIP_KEEP_SECONDS:
            shutil.rmtree(folder, ignore_errors=True)


def folder_entries(folder):
    """Every folder and regular file under `folder`. Pipes and sockets are
    left out: reading one would wait forever."""
    for parent, _, names in os.walk(folder):
        yield Path(parent)
        for name in names:
            path = Path(parent, name)
            if path.is_file():
                yield path


def zip_folder(folder):
    entries = list(folder_entries(folder))
    size = sum(path.stat().st_size for path in entries if path.is_file())
    zip_dir().mkdir(parents=True, exist_ok=True)
    if size + DISK_RESERVE > shutil.disk_usage(zip_dir()).free:
        raise PhoneError("space")
    # A folder of its own, so two folders with one name don't collide
    target_dir = Path(tempfile.mkdtemp(dir=zip_dir()))
    target = target_dir / f"{folder.name or 'files'}.zip"
    try:
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=1,
                             strict_timestamps=False) as archive:
            for path in entries:
                archive.write(path, path.relative_to(folder.parent))
    except OSError as error:
        shutil.rmtree(target_dir, ignore_errors=True)
        raise PhoneError("zip") from error
    return target


def sendable(uri):
    """The URI to hand over for a dropped one, None when it can't be sent."""
    parts = urlsplit(uri)
    if parts.scheme in ("http", "https"):
        return uri
    if parts.scheme != "file":
        return None
    path = Path(unquote(parts.path))
    if not os.access(path, os.R_OK):
        return None
    if path.is_dir():
        say(state="zipping", name=path.name)
        return zip_folder(path).as_uri()
    return uri if path.is_file() else None


def send(device, uris):
    prune_zips()
    ready, skipped = [], []
    for uri in uris:
        target = sendable(uri)
        if target:
            ready.append(target)
        else:
            skipped.append(unquote(uri.rstrip("/").rsplit("/", 1)[-1]))
    if not ready:
        raise PhoneError("unreadable")
    if not properties(device_path(device), f"{BUS}.device").get("isReachable"):
        raise PhoneError("offline")
    device_call(device, "share", "shareUrls", "as", str(len(ready)), *ready)
    say(state="done", sent=len(ready), skipped=skipped)


# --- the other actions --------------------------------------------------------

def browse_folder(folders):
    """Where to open: the phone's own storage before an SD card, and the
    whole of it before one folder in it."""
    return min(folders, key=lambda path: ("/emulated/0" not in path, len(path)))


def browse(device):
    mounted = device_call(device, "sftp", "mountAndWait", timeout=MOUNT_TIMEOUT)
    if not mounted:
        raise PhoneError("mount")
    folders = list(device_call(device, "sftp", "getDirectories"))
    folder = browse_folder(folders or [device_call(device, "sftp", "mountPoint")])
    subprocess.Popen(["xdg-open", folder], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    say(state="done")


def act(device, plugin, method):
    device_call(device, plugin, method)
    say(state="done")


def main(args):
    match args:
        case ["list"]:
            list_devices()
        case ["send", device, *uris] if uris:
            send(device, uris)
        case ["ring", device]:
            act(device, "findmyphone", "ring")
        case ["clipboard", device]:
            act(device, "clipboard", "sendClipboard")
        case ["browse", device]:
            browse(device)
        case ["unmount", device]:
            act(device, "sftp", "unmount")
        case _:
            sys.exit(__doc__)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except PhoneError as error:
        say(state="failed", error=str(error))
        sys.exit(1)
