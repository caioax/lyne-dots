#!/usr/bin/env bats
# lib/distro.sh: the distro family, and the plain install hint pkg.sh gives
# from it (the maps: pkg.bats)

load helpers

setup() {
    lyne_setup
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
}

@test "Fedora (ID or ID_LIKE) hints dnf" {
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    run in_lyne pkg -- 'lyne_distro; lyne_pkg_hint neovim tmux'
    assert_success
    assert_output $'fedora\nsudo dnf install neovim tmux'
    printf 'ID=nobara\nID_LIKE="rhel fedora"\n' >"$LYNE_OS_RELEASE"
    run in_lyne pkg -- 'lyne_distro'
    assert_output fedora
}

@test "Arch, its relatives and an unreadable os-release hint pacman" {
    printf 'ID=cachyos\nID_LIKE=arch\n' >"$LYNE_OS_RELEASE"
    run in_lyne pkg -- 'lyne_pkg_hint chromium'
    assert_output "sudo pacman -S chromium"
    rm -f "$LYNE_OS_RELEASE"
    run in_lyne pkg -- 'lyne_distro'
    assert_output arch
}

# tmux's prefix + G popup command, run as the popup would with no lazygit
# in PATH (only sh and awk, which the package map needs) and the repo at
# LYNE_DOTS
lazygit_popup() {
    local cmd
    cmd="$(sed -n "s/^bind -N \"Lazygit in the pane's folder (popup)\" G display-popup .* '\(.*\)'\$/\1/p" "$REPO/tmux/.tmux.conf")"
    [[ -n "$cmd" ]] || return 1
    mkdir -p "$BATS_TEST_TMPDIR/sh-only"
    ln -sf "$(command -v sh)" "$BATS_TEST_TMPDIR/sh-only/sh"
    ln -sf "$(command -v awk)" "$BATS_TEST_TMPDIR/sh-only/awk"
    env -i HOME="$HOME" PATH="$BATS_TEST_TMPDIR/sh-only" LYNE_DOTS="$REPO" \
        LYNE_OS_RELEASE="$LYNE_OS_RELEASE" "$(command -v sh)" -c "$cmd" </dev/null
}

@test "tmux's lazygit popup hints the family's install command" {
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    run lazygit_popup
    assert_output "lazygit is not installed: sudo dnf install lazygit"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
    run lazygit_popup
    assert_output "lazygit is not installed: sudo pacman -S lazygit"
}
