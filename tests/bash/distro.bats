#!/usr/bin/env bats
# lib/distro.sh: the distro family and the install hint it gives

load helpers

setup() {
    lyne_setup
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
}

@test "Fedora (ID or ID_LIKE) hints dnf" {
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    run in_lyne distro -- 'lyne_distro; lyne_pkg_hint neovim tmux'
    assert_success
    assert_output $'fedora\nsudo dnf install neovim tmux'
    printf 'ID=nobara\nID_LIKE="rhel fedora"\n' >"$LYNE_OS_RELEASE"
    run in_lyne distro -- 'lyne_distro'
    assert_output fedora
}

@test "Arch, its relatives and an unreadable os-release hint pacman" {
    printf 'ID=cachyos\nID_LIKE=arch\n' >"$LYNE_OS_RELEASE"
    run in_lyne distro -- 'lyne_pkg_hint chromium'
    assert_output "sudo pacman -S chromium"
    rm -f "$LYNE_OS_RELEASE"
    run in_lyne distro -- 'lyne_distro'
    assert_output arch
}
