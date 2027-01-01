#!/usr/bin/env bats
# scripts/phone-transfers.py: how KDE Connect's transfers are announced. On a
# bus of its own, with fixtures/phone-transfers-client.py as KDE Connect and
# the notification server

load helpers

setup() {
    lyne_setup
    /usr/bin/python3 -c 'import dbus, gi' 2>/dev/null || skip "needs python-dbus and python-gobject"
    command -v dbus-run-session >/dev/null || skip "needs dbus-run-session"
}

transfer() {
    run timeout 20 dbus-run-session -- /usr/bin/python3 "$FIXTURES/phone-transfers-client.py" \
        "$REPO/quickshell/.config/quickshell/scripts/phone-transfers.py" "$1"
    assert_success
}

@test "received: says so, with its name escaped, and opens it" {
    transfer received
    assert_output "kdeconnect | Received from Phone | a &amp; b%.txt | default,folder"
}

@test "received: several files are one notification" {
    transfer received-several
    assert_output "kdeconnect | Received from Phone | 2 files | default,folder"
}

@test "received: one cut short ends without an error, but isn't a success" {
    transfer cut-short
    assert_output "dialog-error | Couldn't receive from Phone | a.txt | "
}

@test "received: a failure gives the reason" {
    transfer failed
    assert_output "dialog-error | Couldn't receive from Phone | a.txt / No space left | "
}

@test "received: progress can be cancelled, which isn't a failure" {
    transfer cancelled
    assert_output "kdeconnect | Receiving from Phone | a.txt | cancel
closed"
}

@test "sent: silent when quick, announced when it took a moment" {
    transfer sent
    assert_output ""
    transfer sent-slowly
    assert_output "kdeconnect | Sending to Phone | a.txt | cancel
kdeconnect | Sent | a.txt | "
}

@test "sent: cut short is a failure" {
    transfer send-cut-short
    assert_output "dialog-error | Couldn't send | a.txt | "
}

@test "other KDE apps keep their own progress window" {
    transfer other-app
    assert_output "False
True"
}
