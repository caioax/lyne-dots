#!/usr/bin/env python3
"""Notifications for KDE Connect's file transfers (PhoneService runs it).

KDE Connect tells how a transfer goes, and whether it failed, only to KDE's
job view service: Plasma has one, other desktops don't. This is that service,
for KDE Connect alone: any other KDE app that asks is told to keep showing its
own progress window.

  receiving   progress once it takes a moment, then how it ended
  sending     the same, but a quick one that went well stays silent: the
              drop panel already answered

A transfer cut short by a device that went away ends without an error, so
"received" takes KDE Connect's shareReceived signal for every file, and "sent"
all the bytes.

KDE Connect only looks for the service once its sftp plugin is loaded, which a
phone or tablet does: files from a computer may go unannounced.

The texts come translated in $LYNE_T_*, see PhoneService.
"""

import os
import subprocess
import sys
from html import escape
from pathlib import Path
from urllib.parse import unquote, urlsplit

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

KDECONNECT = "org.kde.kdeconnect"
SERVER_PATH = "/JobViewServer"
NOTIFICATIONS = "org.freedesktop.Notifications"
# Most transfers end sooner: those only get their result
PROGRESS_DELAY_MS = 1000


def text(name, fallback, *values):
    """A translated text, with %1, %2… filled in."""
    filled = os.environ.get(f"LYNE_T_{name}") or fallback
    for number, value in enumerate(values, 1):
        filled = filled.replace(f"%{number}", str(value))
    return filled


class Notifier:
    """The desktop's notifications, and who to tell about a click on one."""

    def __init__(self, bus):
        self.bus = bus
        self.transfers = {}
        # Paths of the files that arrived whole
        self.received = set()
        bus.add_signal_receiver(self.on_received, "shareReceived", f"{KDECONNECT}.device.share", KDECONNECT)
        bus.add_signal_receiver(self.on_action, "ActionInvoked", NOTIFICATIONS)
        bus.add_signal_receiver(self.on_closed, "NotificationClosed", NOTIFICATIONS)

    def show(self, transfer, replaces, icon, summary, body, actions, hints):
        server = dbus.Interface(self.bus.get_object(NOTIFICATIONS, "/org/freedesktop/Notifications"),
                                NOTIFICATIONS)
        shown = int(server.Notify("KDE Connect", dbus.UInt32(replaces), icon, summary, escape(body),
                                  dbus.Array(actions, signature="s"),
                                  dbus.Dictionary(hints, signature="sv"), -1))
        self.transfers[shown] = transfer
        return shown

    def on_received(self, url):
        # As KDE Connect writes it: not escaped, except for a %
        if url.startswith("file://"):
            self.received.add(unquote(url.removeprefix("file://")))

    def on_action(self, shown, action):
        if transfer := self.transfers.get(int(shown)):
            transfer.on_action(action)

    def on_closed(self, shown, _reason):
        if transfer := self.transfers.pop(int(shown), None):
            transfer.on_closed()


class Transfer(dbus.service.Object):
    """One transfer, which may be several files (org.kde.JobViewV3)."""

    def __init__(self, bus, path, notifier, state):
        super().__init__(bus, path)
        self.notifier = notifier
        self.state = {}
        self.files = []
        self.shown = 0
        self.dismissed = False
        self.ended = False
        self.cancelled = False
        self.merge(state)
        GLib.timeout_add(PROGRESS_DELAY_MS, self.start_progress)

    # --- what KDE Connect says ---

    @dbus.service.method("org.kde.JobViewV3", in_signature="a{sv}")
    def update(self, changes):
        self.merge(changes)
        if self.shown:
            self.show_progress()

    @dbus.service.method("org.kde.JobViewV3", in_signature="usa{sv}")
    def terminate(self, code, message, _hints):
        self.ended = True
        if self.cancelled:
            self.close()
        elif code or not self.complete():
            self.show_failure(str(message))
        elif self.receiving or self.shown:
            self.show_success()
        self.remove_from_connection()

    @dbus.service.signal("org.kde.JobViewV3")
    def cancelRequested(self):
        pass

    def merge(self, changes):
        self.state.update(changes)
        # The file it's at: its path when receiving, its name when sending
        current = str(self.state.get("descriptionValue2" if self.receiving else "descriptionValue1", ""))
        if current and current not in self.files:
            self.files.append(current)

    # --- what it means ---

    @property
    def receiving(self):
        """Only these have a folder to go to. The title says it too, but
        translated."""
        return bool(self.state.get("destUrl"))

    def complete(self):
        if self.receiving:
            return bool(self.files) and self.notifier.received.issuperset(self.files)
        return int(self.state.get("processedBytes", 0)) >= int(self.state.get("totalBytes", 0))

    def device(self):
        return str(self.state.get("descriptionValue1", "")) or "KDE Connect"

    def file_names(self):
        """The file's name, or how many they are."""
        count = max(int(self.state.get("totalFiles", 0)), len(self.files))
        if count > 1:
            return text("FILES", "%1 files", count)
        return Path(self.files[0]).name if self.files else ""

    def folder(self):
        return unquote(urlsplit(str(self.state["destUrl"])).path)

    # --- what it shows ---

    def start_progress(self):
        if not self.ended:
            self.show_progress()
        return GLib.SOURCE_REMOVE

    def show_progress(self):
        if self.dismissed:
            return
        if self.receiving:
            summary = text("RECEIVING", "Receiving from %1", self.device())
        else:
            summary = str(self.state.get("title", "KDE Connect"))
        percent = int(self.state.get("percent", 0))
        # Transient: only the result stays in the history
        self.show("kdeconnect", summary, self.file_names(), ["cancel", text("CANCEL", "Cancel")],
                  {"value": dbus.Int32(percent), "transient": True})

    def show_success(self):
        if not self.receiving:
            self.show("kdeconnect", text("SENT", "Sent"), self.file_names(), [], {})
            return
        self.show("kdeconnect", text("RECEIVED", "Received from %1", self.device()), self.file_names(),
                  ["default", text("OPEN", "Open"), "folder", text("FOLDER", "Open folder")], {})

    def show_failure(self, reason):
        if self.receiving:
            summary = text("NOT_RECEIVED", "Couldn't receive from %1", self.device())
        else:
            summary = text("NOT_SENT", "Couldn't send")
        self.show("dialog-error", summary, "\n".join(filter(None, [self.file_names(), reason])), [], {})

    def show(self, icon, summary, body, actions, hints):
        self.shown = self.notifier.show(self, self.shown, icon, summary, body, actions, hints)

    def close(self):
        if self.shown:
            self.notifier.bus.call_async(NOTIFICATIONS, "/org/freedesktop/Notifications", NOTIFICATIONS,
                                         "CloseNotification", "u", [self.shown], None, None)

    # --- clicks on it ---

    def on_action(self, action):
        if action == "cancel":
            self.cancelled = True
            self.cancelRequested()
        elif action == "default" and len(self.files) == 1:
            open_path(self.files[0])
        else:
            open_path(self.folder())

    def on_closed(self):
        self.shown = 0
        self.dismissed = True


def open_path(path):
    subprocess.Popen(["xdg-open", path], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class JobViewServer(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, SERVER_PATH)
        self.bus = bus
        self.notifier = Notifier(bus)
        self.count = 0

    def is_kdeconnect(self, sender):
        return self.bus.name_has_owner(KDECONNECT) and self.bus.get_name_owner(KDECONNECT) == sender

    @dbus.service.method("org.kde.kuiserver", out_signature="b", sender_keyword="sender")
    def requiresJobTracker(self, sender):
        """True: the app shows its transfers itself."""
        return not self.is_kdeconnect(sender)

    @dbus.service.method("org.kde.JobViewServerV2", in_signature="sia{sv}", out_signature="o",
                         sender_keyword="sender")
    def requestView(self, _desktop_entry, _capabilities, state, sender):
        if not self.is_kdeconnect(sender):
            raise dbus.DBusException("Only for KDE Connect", name="org.freedesktop.DBus.Error.AccessDenied")
        self.count += 1
        path = f"{SERVER_PATH}/JobView_{self.count}"
        Transfer(self.bus, path, self.notifier, state)
        return dbus.ObjectPath(path)


def main():
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    server = JobViewServer(bus)
    try:
        # KDE Connect looks again when kuiserver appears: that one last.
        # Replaceable, as a reloaded shell starts its own before this one ends
        names = [dbus.service.BusName(name, bus, allow_replacement=True, replace_existing=True, do_not_queue=True)
                 for name in ("org.kde.JobViewServer", "org.kde.kuiserver")]
    except dbus.exceptions.NameExistsException:
        sys.exit("This desktop already shows KDE's transfers")
    GLib.MainLoop().run()
    del names, server


if __name__ == "__main__":
    main()
