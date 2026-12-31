#!/usr/bin/env bats
# scripts/hyprpm-plugins.sh: rebuilding hyprpm plugins after a Hyprland update

load helpers

SCRIPT="$REPO/quickshell/.config/quickshell/scripts/hyprpm-plugins.sh"

setup() {
    lyne_setup
    export LYNE_HYPRPM_DIR="$BATS_TEST_TMPDIR/hyprpm"
    STUBS="$BATS_TEST_TMPDIR/stubs"
    mkdir -p "$STUBS"
    export PATH="$STUBS:$PATH"
}

# stub NAME BODY: a stand-in for this test only
stub() {
    printf '#!/bin/bash\necho "%s $*" >>"$STUB_LOG"\n%s\n' "$1" "$2" >"$STUBS/$1"
    chmod +x "$STUBS/$1"
}

@test "check: stale only with plugins whose headers don't match" {
    stub hyprpm 'echo "✖ headers are not up-to-date, please run hyprpm update."; exit 1'
    run "$SCRIPT" check
    assert_output ok
    mkdir -p "$LYNE_HYPRPM_DIR/headersRoot"
    run "$SCRIPT" check
    assert_output stale
    stub hyprpm 'echo "✔ Loaded dynamic-cursors"'
    run "$SCRIPT" check
    assert_output ok
}

@test "rebuild: hyprpm update, then load them; a failure shows" {
    stub hyprpm 'exit 0'
    stub hyprctl 'exit 0'
    run "$SCRIPT" rebuild </dev/null
    assert_success
    run grep -E "^hypr" "$STUB_LOG"
    assert_output $'hyprpm update\nhyprpm reload -n\nhyprctl reload'
    stub hyprpm 'exit 1'
    run "$SCRIPT" rebuild </dev/null
    assert_failure
    assert_output --partial "The plugin rebuild failed"
}
