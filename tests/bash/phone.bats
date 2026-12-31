#!/usr/bin/env bats
# scripts/phone.py: KDE Connect's devices for the shell. The busctl stand-in
# is a KDE Connect with one phone, "abc"

load helpers

setup() {
    lyne_setup
    PHONE="$REPO/quickshell/.config/quickshell/scripts/phone.py"
    FILES="$BATS_TEST_TMPDIR/files"
    ZIPS="$HOME/.cache/lyne/phone"
    mkdir -p "$FILES"
}

phone() { python3 "$PHONE" "$@"; }

@test "list: name, reach, plugins, battery and signal" {
    run phone list
    assert_success
    run jq -c '.[0] | [.id, .name, .reachable, .plugins[0], .battery, .charging, .network, .signal]' <<<"$output"
    assert_output '["abc","Test Phone",true,"share",41,true,"5G",3]'
}

@test "list: an offline device stays, without a battery level" {
    FAKE_PHONE=offline run phone list
    run jq -c '.[0] | [.name, .reachable, .battery]' <<<"$output"
    assert_output '["Test Phone",false,-1]'
}

@test "send: files and web links in one call, names kept escaped" {
    : >"$FILES/a b#1.txt"
    run phone send abc "file://$FILES/a%20b%231.txt" "https://example.com/x?y=1"
    assert_success
    assert_output '{"state": "done", "sent": 2, "skipped": []}'
    run cat "$STUB_LOG"
    assert_output --partial "shareUrls as 2 file://$FILES/a%20b%231.txt https://example.com/x?y=1"
}

@test "send: what is missing, or would block, is skipped by name" {
    : >"$FILES/ok.txt"
    mkfifo "$FILES/pipe"
    run phone send abc "file://$FILES/ok.txt" "file://$FILES/gone%20one.txt" "file://$FILES/pipe"
    assert_success
    assert_output '{"state": "done", "sent": 1, "skipped": ["gone one.txt", "pipe"]}'
}

@test "send: nothing readable fails and sends nothing" {
    run phone send abc "file://$FILES/gone.txt"
    assert_failure
    assert_output '{"state": "failed", "error": "unreadable"}'
    run cat "$STUB_LOG"
    refute_output --partial shareUrl
}

@test "send: an offline device is never handed anything" {
    : >"$FILES/ok.txt"
    FAKE_PHONE=offline run phone send abc "file://$FILES/ok.txt"
    assert_failure
    assert_output '{"state": "failed", "error": "offline"}'
    run cat "$STUB_LOG"
    refute_output --partial shareUrl
}

@test "send: a folder goes as a zip with everything in it, but pipes" {
    mkdir -p "$FILES/My trip/day 1" "$FILES/My trip/empty"
    echo hello >"$FILES/My trip/day 1/note.txt"
    mkfifo "$FILES/My trip/pipe"
    run phone send abc "file://$FILES/My%20trip/"
    assert_success
    assert_line '{"state": "zipping", "name": "My trip"}'
    local zips=("$ZIPS"/*/"My trip.zip")
    run python3 -m zipfile -l "${zips[0]}"
    assert_output --partial "My trip/day 1/note.txt"
    assert_output --partial "My trip/empty/"
    refute_output --partial pipe
    run cat "$STUB_LOG"
    assert_output --regexp "shareUrls as 1 file://$ZIPS/[^/]+/My%20trip.zip"
}

@test "send: zips older than a day are deleted, newer ones stay" {
    mkdir -p "$ZIPS/old" "$ZIPS/new"
    touch -d '25 hours ago' "$ZIPS/old"
    : >"$FILES/ok.txt"
    run phone send abc "file://$FILES/ok.txt"
    assert_success
    assert [ ! -e "$ZIPS/old" ]
    assert [ -e "$ZIPS/new" ]
}

@test "browse: opens the phone's own storage, not the SD card or one folder" {
    run phone browse abc
    assert_success
    sleep 0.3 # xdg-open is left running on its own
    run cat "$STUB_LOG"
    assert_line "xdg-open /run/abc/storage/emulated/0"
}

@test "browse: a phone that refuses says so and opens nothing" {
    FAKE_PHONE=locked run phone browse abc
    assert_failure
    assert_output '{"state": "failed", "error": "mount"}'
    run cat "$STUB_LOG"
    refute_output --partial xdg-open
}

@test "ring and clipboard reach their plugins" {
    run phone ring abc
    assert_output '{"state": "done"}'
    run phone clipboard abc
    assert_output '{"state": "done"}'
    run cat "$STUB_LOG"
    assert_output --partial "/findmyphone org.kde.kdeconnect.device.findmyphone ring"
    assert_output --partial "/clipboard org.kde.kdeconnect.device.clipboard sendClipboard"
}

@test "pins: a mounted device joins the bookmarks and leaves with its mount" {
    local marks="$HOME/.config/gtk-3.0/bookmarks" pin="file:///run/abc/storage/emulated/0 Test Phone"
    mkdir -p "${marks%/*}"
    printf 'file:///home/me/Downloads Downloads\nfile:///run/abc/storage/emulated/0/DCIM Photos\n' >"$marks"
    chmod 600 "$marks"
    cp "$marks" "$BATS_TEST_TMPDIR/before"

    FAKE_MOUNTED=true run phone list --pin
    assert_success
    FAKE_MOUNTED=true run phone list --pin
    run cat "$marks"
    assert_output "$(cat "$BATS_TEST_TMPDIR/before")
$pin"
    assert_equal "$(stat -c %a "$marks")" 600

    run phone list --pin
    run diff "$BATS_TEST_TMPDIR/before" "$marks"
    assert_success
}

@test "pins: one the user made of the same folder is theirs, and stays" {
    local marks="$HOME/.config/gtk-3.0/bookmarks"
    mkdir -p "${marks%/*}"
    echo 'file:///run/abc/storage/emulated/0 My phone' >"$marks"
    FAKE_MOUNTED=true run phone list --pin
    run phone unpin
    assert_success
    run cat "$marks"
    assert_output 'file:///run/abc/storage/emulated/0 My phone'
}

@test "pins: a bookmarks file that is a link stays one" {
    mkdir -p "$HOME/.config/gtk-3.0" "$HOME/dots"
    : >"$HOME/dots/bookmarks"
    ln -s "$HOME/dots/bookmarks" "$HOME/.config/gtk-3.0/bookmarks"
    FAKE_MOUNTED=true run phone list --pin
    assert [ -L "$HOME/.config/gtk-3.0/bookmarks" ]
    run cat "$HOME/dots/bookmarks"
    assert_output "file:///run/abc/storage/emulated/0 Test Phone"
}

@test "pins: without --pin nothing is written" {
    FAKE_MOUNTED=true run phone list
    assert_success
    assert [ ! -e "$HOME/.config/gtk-3.0/bookmarks" ]
}

@test "install: KDE Connect and sshfs under each distro's names" {
    ln -s "$REPO" "$DOTS_DIR"
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    run "$REPO/quickshell/.config/quickshell/scripts/phone-install.sh"
    assert_success
    run cat "$STUB_LOG"
    assert_output --partial "dnf install -y kde-connect fuse-sshfs"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
    run "$REPO/quickshell/.config/quickshell/scripts/phone-install.sh"
    run cat "$STUB_LOG"
    assert_output --partial "pacman -S --needed --noconfirm kdeconnect sshfs"
}
