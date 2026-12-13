#!/usr/bin/env bats
# lyne whatsapp: WhatsApp Web as a Chromium app, with Chromium under the name
# each distro gives its command (a stand-in that logs how it was started)

load helpers

setup() {
    lyne_setup
    export LYNE_DOTS="$REPO"
    BIN="$BATS_TEST_TMPDIR/bin"
    mkdir -p "$BIN"
}

# browser NAME: a Chromium stand-in called NAME on PATH, nothing else of it
browser() {
    printf '#!/bin/bash\necho "%s $*" >>"$STUB_LOG"\n' "$1" >"$BIN/$1"
    chmod +x "$BIN/$1"
    path_without chromium chromium-browser
    export PATH="$BIN:$PATH"
}

whatsapp() { "$REPO/local/.local/bin/lyne" whatsapp "$@"; }

@test "Arch's chromium and Fedora's chromium-browser both open WhatsApp Web" {
    local name
    for name in chromium chromium-browser; do
        rm -f "${BIN:?}"/*
        : >"$STUB_LOG"
        browser "$name"
        run whatsapp --incognito
        assert_success
        run grep "^$name " "$STUB_LOG"
        assert_output --regexp "^$name --app=https://web\.whatsapp\.com --user-data-dir=$HOME/\.local/share/lyne/whatsapp .* --incognito$"
    done
}

@test "no Chromium: says so with the family's package, notifies, returns 1" {
    path_without chromium chromium-browser
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    run whatsapp
    assert_failure
    assert_output "lyne whatsapp: chromium isn't installed (sudo dnf install chromium)"
    grep -q "^notify-send .*Chromium isn't installed" "$STUB_LOG"
}
