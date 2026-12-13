#!/usr/bin/env bats
# lib/howdy.sh: whether face unlock is set up, the lock's PAM file, and where
# Howdy 3 comes from on each distro

load helpers

setup() {
    lyne_setup
    export LYNE_PAM_DIR="$BATS_TEST_TMPDIR/pam.d" LYNE_PAM_MODULES="$BATS_TEST_TMPDIR/security"
    mkdir -p "$LYNE_PAM_DIR" "$LYNE_PAM_MODULES"
}

@test "state: missing without pam_howdy.so, nopam without a stack using it, then ready" {
    run in_lyne howdy -- 'howdy_state lyne-howdy'
    assert_output missing
    : >"$LYNE_PAM_MODULES/pam_howdy.so"
    run in_lyne howdy -- 'howdy_state lyne-howdy'
    assert_output nopam
    echo 'auth include login' >"$LYNE_PAM_DIR/lyne-howdy"
    run in_lyne howdy -- 'howdy_state lyne-howdy'
    assert_output nopam
    run in_lyne howdy -- 'howdy_pam_text >"$LYNE_PAM_DIR/lyne-howdy"; howdy_state lyne-howdy'
    assert_output ready
    # A path is never a service name
    run in_lyne howdy -- 'howdy_state ../pam.d/lyne-howdy'
    assert_output nopam
}

@test "the lock's PAM file: Howdy first, then the usual password" {
    run in_lyne howdy -- 'howdy_pam_text | grep "^auth"'
    assert_line --index 0 --regexp '^auth +sufficient +pam_howdy\.so$'
    assert_line --index 1 --regexp '^auth +include +login$'
}

@test "install: the AUR helper on Arch, the scottnelson/howdy COPR on Fedora" {
    # The family from lib/distro.sh (through pkg.sh) picks the manager, though both are in PATH
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
    run in_lyne pkg howdy -- 'howdy_install'
    assert_success
    printf 'ID=nobara\nID_LIKE="rhel fedora"\n' >"$LYNE_OS_RELEASE"
    run in_lyne pkg howdy -- 'howdy_install'
    assert_success
    run cat "$STUB_LOG"
    assert_line "yay -S --needed howdy"
    assert_line "sudo dnf copr enable -y scottnelson/howdy"
    assert_line "sudo dnf install howdy"
}

@test "install: neither pacman nor dnf points to Howdy's page" {
    LYNE_HOWDY_MANAGER=none run in_lyne pkg howdy -- 'howdy_install'
    assert_failure
    assert_output --partial "https://github.com/boltgolt/howdy"
}

@test "cameras: one stable path per device, metadata nodes left out, infrared marked" {
    local v4l="$BATS_TEST_TMPDIR/v4l" dev="$BATS_TEST_TMPDIR/dev"
    mkdir -p "$v4l/by-path" "$v4l/by-id" "$dev"
    touch "$dev/video0" "$dev/video1" "$dev/video4"
    ln -s "$dev/video0" "$v4l/by-path/usb-3.1-video-index0"
    ln -s "$dev/video1" "$v4l/by-path/usb-3.1-video-index1"
    ln -s "$dev/video4" "$v4l/by-path/usb-3.2-video-index0"
    # The same webcam again, by its serial
    ln -s "$dev/video0" "$v4l/by-id/usb-Webcam-video-index0"
    printf '#!/bin/bash\ncase "$(readlink -f "$1")" in */video0) echo "MJPG YUYV" ;; */video4) echo GREY ;; esac\n' >"$BATS_TEST_TMPDIR/formats"
    chmod +x "$BATS_TEST_TMPDIR/formats"
    LYNE_V4L="$v4l" LYNE_V4L_FORMATS="$BATS_TEST_TMPDIR/formats" run in_lyne howdy -- 'howdy_cameras | cut -f1,3'
    assert_output "$(printf '%s\t0\n%s\t1' "$v4l/by-path/usb-3.1-video-index0" "$v4l/by-path/usb-3.2-video-index0")"
}
