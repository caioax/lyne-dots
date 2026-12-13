#!/usr/bin/env bats
# lib/hyprland-version.sh: the installed Hyprland against the floor in
# .data/lyne-cli/hyprland-min, here or at a git ref

load helpers

setup() {
    lyne_setup
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
    mkdir -p "$DOTS_DIR/.data/lyne-cli"
    git -C "$DOTS_DIR" init -q -b main
}

# floor VERSION: the floor file at VERSION, committed
floor() {
    printf '# A comment\n\n%s\n' "$1" >"$DOTS_DIR/.data/lyne-cli/hyprland-min"
    git -C "$DOTS_DIR" add -A
    git -C "$DOTS_DIR" commit -qm "floor $1"
}

@test "the repo's floor is a plain version" {
    run env DOTS_DIR="$REPO" bash -c 'source "$1/hyprland-version.sh"; hypr_min_version' _ "$LIB"
    assert_output --regexp '^[0-9]+\.[0-9]+\.[0-9]+$'
}

@test "the installed version from Hyprland --version; nothing without Hyprland" {
    FAKE_HYPRLAND_VERSION=0.57.2 run in_lyne hyprland-version -- 'hypr_version'
    assert_output 0.57.2
    run in_lyne hyprland-version -- 'hypr_version'
    assert_success
    assert_output ""
}

@test "too old only below the floor, here or at a ref; unknown is never too old" {
    floor 0.57.0
    floor 0.60.0
    FAKE_HYPRLAND_VERSION=0.57.2 run in_lyne hyprland-version -- 'hypr_too_old'
    assert_success
    assert_output "0.57.2 0.60.0"
    FAKE_HYPRLAND_VERSION=0.57.2 run in_lyne hyprland-version -- 'hypr_too_old HEAD~1'
    assert_failure
    # Equal, newer (0.100 after 0.60), no Hyprland, a ref from before the file
    FAKE_HYPRLAND_VERSION=0.60.0 run in_lyne hyprland-version -- 'hypr_too_old'
    assert_failure
    FAKE_HYPRLAND_VERSION=0.100.1 run in_lyne hyprland-version -- 'hypr_too_old'
    assert_failure
    run in_lyne hyprland-version -- 'hypr_too_old'
    assert_failure
    git -C "$DOTS_DIR" rm -q .data/lyne-cli/hyprland-min
    git -C "$DOTS_DIR" commit -qm "no floor"
    FAKE_HYPRLAND_VERSION=0.40.0 run in_lyne hyprland-version -- 'hypr_too_old HEAD'
    assert_failure
    assert_output ""
}

@test "the upgrade command follows the family" {
    run in_lyne pkg hyprland-version -- 'hypr_upgrade_hint'
    assert_output "sudo pacman -Syu"
    printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"
    run in_lyne pkg hyprland-version -- 'hypr_upgrade_hint'
    assert_output "sudo dnf upgrade --refresh hyprland"
}
