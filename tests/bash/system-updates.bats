#!/usr/bin/env bats
# lib/pkg.sh's updates through scripts/system-updates.sh: the bar's update
# count, its update button and all-update, on Arch and Fedora
# shellcheck disable=SC2030,SC2031 # each @test runs in a subshell of its own

load helpers

SCRIPT="$REPO/quickshell/.config/quickshell/scripts/system-updates.sh"

setup() {
    lyne_setup
    # Arch unless a test says otherwise, not the os-release of the machine running the tests
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
    STUBS="$BATS_TEST_TMPDIR/stubs"
    mkdir -p "$STUBS"
    export PATH="$STUBS:$PATH"
}

# stub NAME BODY: a stand-in for this test only
stub() {
    printf '#!/bin/bash\necho "%s $*" >>"$STUB_LOG"\n%s\n' "$1" "$2" >"$STUBS/$1"
    chmod +x "$STUBS/$1"
}

fedora() { printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"; }

@test "Arch counts the repos (checkupdates), the AUR helper and Flatpak" {
    stub checkupdates 'printf "linux 1 -> 2\nmesa 1 -> 2\n"'
    stub yay '[[ $1 == -Qua ]] && echo "zen-browser-bin 1 -> 2"'
    stub flatpak '[[ $* == *--user* ]] && echo org.app.One; [[ $* == *--system* ]] && echo org.app.Two; exit 0'
    run "$SCRIPT" count
    assert_success
    assert_output $'system=2\naur=1\nflatpak=2'
}

@test "nothing to update: checkupdates exits 2 and the AUR helper 1, with a warning" {
    stub checkupdates 'exit 2'
    stub yay 'echo " -> Missing AUR Packages: lyne-local" >&2; exit 1'
    path_without flatpak
    run "$SCRIPT" count
    assert_output $'system=0\naur=0\nflatpak=0'
}

@test "Arch offline: failed, not 0" {
    stub checkupdates 'exit 1'
    stub yay 'exit 1'
    stub flatpak 'exit 1'
    run "$SCRIPT" count
    assert_output $'system=failed\naur=failed\nflatpak=failed'
}

@test "only the AUR down: only its count fails" {
    stub checkupdates 'exit 2'
    stub yay 'echo "Get \"https://aur.archlinux.org/rpc\": no route to host" >&2; exit 1'
    stub flatpak 'exit 0'
    run "$SCRIPT" count
    assert_output $'system=0\naur=failed\nflatpak=0'
}

@test "Fedora offline: failed, not 0" {
    fedora
    stub dnf 'echo "Failed to download metadata" >&2; exit 1'
    stub flatpak '[[ $* == *--system* ]] && exit 1; exit 0'
    run "$SCRIPT" count
    assert_output $'system=failed\naur=0\nflatpak=failed'
}

@test "Fedora counts dnf once per package, and never runs pacman or the AUR helper" {
    fedora
    stub dnf 'printf "kernel\nkernel\nmesa-libGL\n"'
    stub flatpak 'exit 0'
    run "$SCRIPT" count
    assert_output $'system=2\naur=0\nflatpak=0'
    run grep -E "^(pacman|yay|checkupdates)" "$STUB_LOG"
    assert_failure
}

@test "the count never waits for an answer (dnf asks to import a repo's signing key)" {
    fedora
    stub dnf 'read -r answer; echo mesa-libGL'
    stub flatpak 'exit 0'
    # The shell's stdin: a pipe that stays open and never sends anything
    mkfifo "$BATS_TEST_TMPDIR/stdin"
    exec 4<>"$BATS_TEST_TMPDIR/stdin"
    run timeout 5 "$SCRIPT" count <&4
    exec 4>&-
    assert_success
    assert_output $'system=1\naur=0\nflatpak=0'
}

# A dnf that asks about Terra's key until it gets a yes (key-ok, like its cache)
dnf_asks() {
    export KEY_OK="$BATS_TEST_TMPDIR/key-ok"
    # shellcheck disable=SC2016 # expands in the stub
    stub dnf 'if [[ $1 == -q && ! -e $KEY_OK ]]; then
    printf "Importing OpenPGP key 0xC1C23D8C:\n UserID     : \"Terra 45 <security@example.com>\"\nIs this ok [y/N]: " >&2
    read -r answer; [[ $answer == y ]] && touch "$KEY_OK"
fi
echo mesa-libGL'
}

@test "the count names the repos dnf skipped over their signing key" {
    fedora
    dnf_asks
    stub flatpak 'exit 0'
    run "$SCRIPT" count
    assert_output $'system=1\naur=0\nflatpak=0\nkeys=Terra 45'
}

@test "update in a terminal shows a skipped repo's key and asks; a yes counts it" {
    command -v python3 >/dev/null || skip "needs python3 (a pseudo-terminal)"
    fedora
    dnf_asks
    stub flatpak 'exit 0'
    stub topgrade 'exit 0'
    # y to the key, then a key to close
    run python3 -c 'import os, pty, sys; sys.exit(os.waitstatus_to_exitcode(pty.spawn(sys.argv[1:])))' \
        "$SCRIPT" run --wait < <(sleep 1; echo y; sleep 1; echo x)
    assert_success
    assert_output --partial "Not in the update count: Terra 45"
    assert_output --partial "Is this ok"
    run "$SCRIPT" count
    refute_output --partial "keys="
}

@test "update on Arch: pacman, the AUR helper and Flatpak, each asking first" {
    stub yay 'exit 0'
    path_without topgrade
    run "$SCRIPT" run
    assert_success
    assert_output --partial "All updates complete"
    run cat "$STUB_LOG"
    assert_line "sudo pacman -Syu"
    assert_line "yay -Syu"
    assert_line "flatpak update"
}

@test "update on Fedora: dnf asks with yes as the default, no pacman or AUR helper" {
    fedora
    path_without topgrade
    run "$SCRIPT" run
    assert_success
    run cat "$STUB_LOG"
    assert_line "sudo dnf upgrade --refresh --setopt=defaultyes=True"
    refute_line --regexp "pacman|yay"
}

@test "update: one that fails or is answered no doesn't stop the others, and shows" {
    stub yay 'exit 0'
    stub sudo 'exit 1'
    path_without topgrade
    run "$SCRIPT" run
    assert_failure
    assert_output --partial "Not everything was updated"
    run cat "$STUB_LOG"
    assert_line "yay -Syu"
    assert_line "flatpak update"
}

@test "all-update in zsh runs the same update" {
    command -v zsh >/dev/null || skip "needs zsh"
    fedora
    path_without topgrade
    # Only the function: the rest of .zshrc needs Oh My Zsh
    sed -n '/^all-update()/,/^}/p' "$REPO/zsh/.zshrc" >"$BATS_TEST_TMPDIR/all-update.zsh"
    LYNE_DOTS="$REPO" run zsh -fc "source '$BATS_TEST_TMPDIR/all-update.zsh'; all-update"
    assert_success
    run cat "$STUB_LOG"
    assert_line --partial "sudo dnf upgrade"
}

@test "migration 052 installs checkupdates where the shell is, on Arch only" {
    stub qs 'exit 0'
    local migration='(source "$DOTS_DIR/.data/lyne-cli/migrations/052-pacman-contrib.sh")'
    mkdir -p "$HOME" && ln -s "$REPO" "$DOTS_DIR"
    run in_lyne pkg -- "$migration"
    assert_success
    run grep -c "^sudo pacman -S .*pacman-contrib" "$STUB_LOG"
    assert_output 1
    : >"$STUB_LOG"
    fedora
    run in_lyne pkg -- "$migration"
    assert_success
    run grep -E "dnf|pacman -S" "$STUB_LOG"
    assert_failure
}

@test "update with Topgrade: only Topgrade, without its Git step, and its exit status" {
    stub topgrade 'exit 0'
    run "$SCRIPT" run
    assert_success
    run cat "$STUB_LOG"
    assert_output "topgrade --disable git_repos"
    stub topgrade 'exit 3'
    run "$SCRIPT" run
    assert_failure 3
}

@test "install-topgrade: the COPR on Fedora, the AUR helper on Arch" {
    fedora
    path_without topgrade
    run "$SCRIPT" install-topgrade </dev/null
    # The stand-ins put no topgrade on PATH
    assert_failure
    assert_output --partial "Topgrade wasn't installed"
    run cat "$STUB_LOG"
    assert_line --partial "copr enable -y lilay/topgrade"
    : >"$STUB_LOG"
    : >"$FAKE_PKGS"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
    run "$SCRIPT" install-topgrade </dev/null
    run cat "$STUB_LOG"
    assert_line "yay -S --needed --noconfirm topgrade"
}
