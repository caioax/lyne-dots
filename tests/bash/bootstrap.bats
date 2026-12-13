#!/usr/bin/env bats
# bootstrap.sh (curl ... | bash): clones a throwaway origin.git into the fake
# HOME, at its newest release, and runs that release's install.sh (here a
# stand-in that logs where it ran and with what)

load helpers

setup() {
    lyne_setup
    export LYNE_STATE_FILE="$HOME/state.json"
    echo '{}' >"$LYNE_STATE_FILE"
    ORIGIN="$BATS_TEST_TMPDIR/origin.git"
    WORK="$BATS_TEST_TMPDIR/work"
    INSTALL_LOG="$BATS_TEST_TMPDIR/install.log"
    export LYNE_BOOTSTRAP_REPO="$ORIGIN" INSTALL_LOG
    # LYNE_TEST_BOOTSTRAP points the tests at another copy of the script
    BOOTSTRAP="${LYNE_TEST_BOOTSTRAP:-$REPO/bootstrap.sh}"
    git init -q --bare -b main "$ORIGIN"
    git clone -q "$ORIGIN" "$WORK" 2>/dev/null
    # Arch unless a test says otherwise, whatever this machine runs
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    os_release ID=arch
}

# os_release LINE...: the system's os-release
os_release() { printf '%s\n' "$@" >"$LYNE_OS_RELEASE"; }

# no_git: git leaves PATH (it comes back when a package manager installs it)
no_git() {
    local real
    real="$(command -v git)"
    path_without git
    export FAKE_LINKS="$BATS_TEST_TMPDIR/links"
    echo "git $PATH_DIR/git $real" >"$FAKE_LINKS"
}

# publish NAME [TAG]: a commit whose install.sh logs NAME, pushed (tagged)
publish() {
    printf '#!/bin/bash\necho "%s|$(git rev-parse --abbrev-ref HEAD)|$*" >>"$INSTALL_LOG"\n' "$1" >"$WORK/install.sh"
    chmod +x "$WORK/install.sh"
    git -C "$WORK" add -A
    git -C "$WORK" commit -qm "$1"
    [[ -n "${2:-}" ]] && git -C "$WORK" tag -a "$2" -m "Release $2"
    git -C "$WORK" push -q --follow-tags origin HEAD 2>/dev/null
}

# The way the README runs it: the script on stdin
bootstrap() { bash -s -- "$@" <"$BOOTSTRAP"; }

@test "installs the latest release: main at the tag, still tracking origin/main" {
    publish one v1.0.0
    publish two v1.1.0
    publish three
    publish four
    run bootstrap --dry-run --answers a
    assert_success
    assert_output --partial "Installing lyne-dots v1.1.0 (the latest release)"
    # The release's install.sh ran, on main, with the arguments
    run cat "$INSTALL_LOG"
    assert_output "two|main|--dry-run --answers a"
    assert_equal "$(git -C "$DOTS_DIR" rev-parse HEAD)" "$(git -C "$WORK" rev-parse 'v1.1.0^{commit}')"
    assert_equal "$(git -C "$DOTS_DIR" rev-parse --abbrev-ref '@{u}')" "origin/main"
    assert_equal "$(git -C "$DOTS_DIR" status --porcelain)" ""
    # lyne update from there: stable is at its release, latest two behind
    run in_lyne channel -- 'channel_resolve stable; echo "$CH_TARGET_NAME|$CH_BEHIND"; channel_resolve latest; echo "$CH_TARGET_NAME|$CH_BEHIND"; channel_version'
    assert_output $'v1.1.0|0\norigin/main|2\nv1.1.0'
}

@test "the newest release by version, only on main, no pre-releases" {
    publish one v1.9.0
    publish two v1.10.0
    publish three v2.0.0-rc1
    git -C "$WORK" switch -q -c side
    publish side v3.0.0
    run bootstrap
    assert_success
    assert_output --partial "Installing lyne-dots v1.10.0"
    run cat "$INSTALL_LOG"
    assert_output "two|main|"
}

@test "no release yet: the tip of main" {
    publish one
    publish two
    run bootstrap
    assert_success
    assert_output --partial "No release yet"
    run cat "$INSTALL_LOG"
    assert_output "two|main|"
}

@test "an existing ~/.lyne-dots is left alone and nothing is installed" {
    publish one v1.0.0
    mkdir -p "$DOTS_DIR"
    echo mine >"$DOTS_DIR/file"
    run bootstrap
    assert_failure
    assert_output --partial "\`lyne update\` updates it"
    assert_equal "$(ls -A "$DOTS_DIR")" "file"
    [[ ! -e "$INSTALL_LOG" ]]
    # An empty one (git would clone into it) and a dangling link count too
    rm -rf "$DOTS_DIR"
    mkdir "$DOTS_DIR"
    run bootstrap
    assert_failure
    assert_output --partial "\`lyne update\` updates it"
    assert_equal "$(ls -A "$DOTS_DIR")" ""
    rmdir "$DOTS_DIR"
    ln -s "$BATS_TEST_TMPDIR/nowhere" "$DOTS_DIR"
    run bootstrap
    assert_failure
    assert_output --partial "\`lyne update\` updates it"
    [[ ! -e "$INSTALL_LOG" ]]
}

@test "a failed clone stops before the installer" {
    LYNE_BOOTSTRAP_REPO="$BATS_TEST_TMPDIR/missing.git" run bootstrap
    assert_failure
    assert_output --partial "couldn't clone"
    [[ ! -e "$DOTS_DIR" && ! -e "$INSTALL_LOG" ]]
}

@test "a script cut short runs nothing" {
    publish one v1.0.0
    # Everything but the last line (the call to main)
    run bash -s < <(sed '$d' "$BOOTSTRAP")
    assert_success
    [[ ! -e "$DOTS_DIR" && ! -e "$INSTALL_LOG" ]]
}

@test "no git on Arch: pacman installs it, then the release is installed" {
    publish one v1.0.0
    no_git
    run bootstrap
    assert_success
    assert_output --partial "Installing git"
    assert_output --partial "Installing lyne-dots v1.0.0"
    run cat "$STUB_LOG"
    assert_line "sudo pacman -S --needed --noconfirm git"
    refute_line --partial "dnf"
    run cat "$INSTALL_LOG"
    assert_output "one|main|"
}

@test "no git on Fedora: dnf installs it (ID or ID_LIKE)" {
    publish one v1.0.0
    no_git
    os_release ID=fedora
    run bootstrap
    assert_success
    run cat "$STUB_LOG"
    assert_line "sudo dnf install -y git"
    refute_line --partial "pacman"
    run cat "$INSTALL_LOG"
    assert_output "one|main|"
    # A Fedora spin by ID_LIKE
    rm -rf "$DOTS_DIR" "$INSTALL_LOG" "$PATH_DIR/git"
    : >"$STUB_LOG"
    os_release ID=nobara 'ID_LIKE="rhel centos fedora"'
    run bootstrap
    assert_success
    run cat "$STUB_LOG"
    assert_line "sudo dnf install -y git"
}

@test "git already there: nothing installed" {
    publish one v1.0.0
    run bootstrap
    assert_success
    refute_output --partial "Installing git"
    run cat "$STUB_LOG"
    assert_output ""
}

@test "a git that doesn't install stops before cloning" {
    publish one v1.0.0
    no_git
    FAKE_PACMAN_FAIL=-S run bootstrap
    assert_failure
    assert_output --partial "couldn't install git"
    [[ ! -e "$DOTS_DIR" && ! -e "$INSTALL_LOG" ]]
    # Installed, but still no git command
    : >"$FAKE_LINKS"
    run bootstrap
    assert_failure
    assert_output --partial "couldn't install git"
    [[ ! -e "$DOTS_DIR" ]]
}

@test "no package manager of the family: refused before cloning, with git or without" {
    publish one v1.0.0
    # Fedora without dnf (git is there: still refused, no folder left)
    path_without dnf
    os_release ID=fedora
    run bootstrap
    assert_failure
    assert_output --partial "lyne-dots supports Arch Linux and Fedora: dnf not found"
    [[ ! -e "$DOTS_DIR" && ! -e "$INSTALL_LOG" ]]
    # Ubuntu (the Arch family by the rule) has no pacman
    path_without pacman dnf
    os_release ID=ubuntu ID_LIKE=debian
    run bootstrap
    assert_failure
    assert_output --partial "lyne-dots supports Arch Linux and Fedora: pacman not found"
    [[ ! -e "$DOTS_DIR" && ! -e "$INSTALL_LOG" ]]
    run cat "$STUB_LOG"
    assert_output ""
}

@test "LYNE_BOOTSTRAP_REF=dev: that branch's tip, not the release, and lyne update follows it" {
    publish one v1.0.0
    git -C "$WORK" switch -q -c dev
    publish two
    publish three
    git -C "$WORK" push -q -u origin dev 2>/dev/null
    LYNE_BOOTSTRAP_REF=dev run bootstrap --dry-run
    assert_success
    assert_output --partial "Installing lyne-dots at dev (not a release)"
    refute_output --partial "latest release"
    run cat "$INSTALL_LOG"
    assert_output "three|dev|--dry-run"
    assert_equal "$(git -C "$DOTS_DIR" rev-parse HEAD)" "$(git -C "$WORK" rev-parse dev)"
    assert_equal "$(git -C "$DOTS_DIR" rev-parse --abbrev-ref '@{u}')" "origin/dev"
    run in_lyne channel -- 'channel_resolve latest; echo "$CH_FOLLOWS|$CH_TARGET_NAME|$CH_BEHIND"'
    assert_output "branch|origin/dev|0"
}

@test "LYNE_BOOTSTRAP_REF that doesn't exist: no folder, no installer" {
    publish one v1.0.0
    LYNE_BOOTSTRAP_REF=nope run bootstrap
    assert_failure
    assert_output --partial "couldn't clone nope"
    [[ ! -e "$DOTS_DIR" && ! -e "$INSTALL_LOG" ]]
}
