"""KDE Connect and the notification server, as phone-transfers.py meets them.

  phone-transfers-client.py SCRIPT CASE

Runs SCRIPT on the session bus, plays CASE as KDE Connect would, and prints
each notification: icon | title | text | actions.
"""

import subprocess
import sys
import time

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

NOTIFICATIONS = "org.freedesktop.Notifications"
SHARE = "org.kde.kdeconnect.device.share"
FOLDER = "/downloads"


class Desktop(dbus.service.Object):
    @dbus.service.method(NOTIFICATIONS, in_signature="susssasa{sv}i", out_signature="u")
    def Notify(self, _app, _replaces, icon, summary, body, actions, _hints, _timeout):
        print(icon, summary, body.replace("\n", " / "), ",".join(actions[::2]), sep=" | ", flush=True)
        return 1

    @dbus.service.method(NOTIFICATIONS, in_signature="u")
    def CloseNotification(self, _shown):
        print("closed", flush=True)

    @dbus.service.signal(NOTIFICATIONS, signature="us")
    def ActionInvoked(self, shown, action):
        pass


class Share(dbus.service.Object):
    @dbus.service.signal(SHARE, signature="s")
    def shareReceived(self, url):
        pass


def wait(seconds):
    loop = GLib.MainLoop()
    GLib.timeout_add(int(seconds * 1000), loop.quit)
    loop.run()


def call(path, interface, method, signature, *args, service="org.kde.JobViewServer", bus=None):
    """Keeps answering notifications while it waits."""
    loop, result = GLib.MainLoop(), []
    (bus or dbus.SessionBus()).call_async(service, path, interface, method, signature, args,
                                          lambda *values: (result.extend(values), loop.quit()),
                                          lambda error: (result.append(error), loop.quit()))
    loop.run()
    return result[0] if result else None


def receive(*names):
    view = call("/JobViewServer", "org.kde.JobViewServerV2", "requestView", "sia{sv}",
                "org.kde.kdeconnect.daemon", 1, {"destUrl": f"file://{FOLDER}"})
    for name in names:
        call(view, "org.kde.JobViewV3", "update", "a{sv}",
             {"descriptionValue1": "Phone", "descriptionValue2": f"{FOLDER}/{name}",
              "totalFiles": dbus.UInt64(len(names))})
    return view


def send(done, total):
    view = call("/JobViewServer", "org.kde.JobViewServerV2", "requestView", "sia{sv}",
                "org.kde.kdeconnect.daemon", 1, {"destUrl": ""})
    call(view, "org.kde.JobViewV3", "update", "a{sv}",
         {"title": "Sending to Phone", "descriptionValue1": "a.txt",
          "processedBytes": dbus.UInt64(done), "totalBytes": dbus.UInt64(total)})
    return view


def end(view, code=0, message=""):
    call(view, "org.kde.JobViewV3", "terminate", "usa{sv}", dbus.UInt32(code), message,
         dbus.Dictionary({}, signature="sv"))


def play(case, desktop, share):
    match case:
        case "received":
            view = receive("a & b%.txt")
            share.shareReceived(f"file://{FOLDER}/a & b%25.txt")
            end(view)
        case "received-several":
            view = receive("1.txt", "2.txt")
            share.shareReceived(f"file://{FOLDER}/1.txt")
            share.shareReceived(f"file://{FOLDER}/2.txt")
            end(view)
        case "cut-short":
            end(receive("a.txt"))
        case "failed":
            end(receive("a.txt"), 3, "No space left")
        case "cancelled":
            view = receive("a.txt")
            wait(1.3)
            desktop.ActionInvoked(1, "cancel")
            wait(0.2)
            end(view, 1)
        case "sent":
            end(send(9, 9))
        case "sent-slowly":
            view = send(9, 9)
            wait(1.3)
            end(view)
        case "send-cut-short":
            end(send(4, 9))
        case "other-app":
            other = dbus.bus.BusConnection(dbus.bus.BusConnection.TYPE_SESSION)
            for bus in (dbus.SessionBus(), other):
                print(bool(call("/JobViewServer", "org.kde.kuiserver", "requiresJobTracker", "",
                                service="org.kde.kuiserver", bus=bus)))
    wait(0.3)


def main(script, case):
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    names = [dbus.service.BusName(name, bus) for name in (NOTIFICATIONS, "org.kde.kdeconnect")]
    desktop = Desktop(bus, "/org/freedesktop/Notifications")
    share = Share(bus, "/modules/kdeconnect/devices/abc/share")
    service = subprocess.Popen([sys.executable, script])
    try:
        deadline = time.monotonic() + 10
        while not bus.name_has_owner("org.kde.kuiserver"):
            if time.monotonic() > deadline or service.poll() is not None:
                sys.exit("phone-transfers.py didn't start")
            time.sleep(0.05)
        play(case, desktop, share)
    finally:
        service.terminate()
        service.wait()
        del names


main(*sys.argv[1:])
