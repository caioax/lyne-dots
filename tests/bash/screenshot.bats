#!/usr/bin/env bats
# scripts/screenshot.sh, what the overlay runs after a capture: here the
# Edit action without satty (Fedora has no package of it)

load helpers

SCRIPT="$REPO/quickshell/.config/quickshell/scripts/screenshot.sh"

setup() {
    lyne_setup
    SHOTS="$BATS_TEST_TMPDIR/shots"
    SRC="$BATS_TEST_TMPDIR/monitor.png"
    magick -size 40x30 xc:navy "$SRC"
}

@test "Edit without satty: the capture is saved as it is, and a notification names the editor" {
    path_without satty
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    LYNE_T_NO_EDITOR="Sem editor" run "$SCRIPT" edit "$SRC" 20x10+5+5 "$SHOTS" shot
    assert_success
    # Saved (before: dropped without a word)
    assert_equal "$(magick identify -format '%wx%h' "$SHOTS/shot.png")" 20x10
    run grep "^notify-send" "$STUB_LOG"
    assert_line --regexp "^notify-send -a Screenshot -i org\.xfce\.screenshooter Sem editor The screenshot is kept as it is\. The editor is satty: satty isn.t packaged for Fedora"
    assert_line --regexp "^notify-send -p -a Screenshot .* Screenshot saved "
}

@test "the notification's Edit without satty keeps the file and says why" {
    path_without satty
    export FAKE_NOTIFY_ACTIONS="$BATS_TEST_TMPDIR/actions"
    printf 'edit\n' >"$FAKE_NOTIFY_ACTIONS"
    run "$SCRIPT" save "$SRC" 20x10+5+5 "$SHOTS" shot
    assert_success
    [[ -f "$SHOTS/shot.png" ]]
    run grep -c "^notify-send -a Screenshot -i org.xfce.screenshooter No screenshot editor The screenshot is kept as it is" "$STUB_LOG"
    assert_output 1
    # Shown again after it, and closed then
    run grep -c "^notify-send -p .* Screenshot saved " "$STUB_LOG"
    assert_output 2
}
