#!/usr/bin/env bats
# Where the lyne CLI and the session find the repo: the CLI from its own path
# (~/.local/bin/lyne links into the repo), uwsm/env's LYNE_DOTS from its own
# link; neither needs the repo at ~/.lyne-dots nor the project's zsh

bats_require_minimum_version 1.5.0

load helpers

setup() {
    lyne_setup
    # A clone somewhere else, with a migration of its own to tell it apart
    CLONE="$BATS_TEST_TMPDIR/elsewhere/dots"
    mkdir -p "$CLONE/local/.local/bin" "$CLONE/.data/lyne-cli/migrations"
    # LYNE_TEST_CLI: a copy of the CLI (to sabotage it)
    cp "${LYNE_TEST_CLI:-$REPO/local/.local/bin/lyne}" "$CLONE/local/.local/bin/lyne"
    ln -s "$REPO/.data/lyne-cli/commands" "$REPO/.data/lyne-cli/lib" "$CLONE/.data/lyne-cli/"
    ln -s "$REPO/.install" "$CLONE/"
    : >"$CLONE/.data/lyne-cli/migrations/001-only-in-the-clone.sh"
    mkdir -p "$HOME/.local/bin"
    ln -s "$CLONE/local/.local/bin/lyne" "$HOME/.local/bin/lyne"
}

# A plain bash login-less environment: no zsh, no LYNE_DOTS, only ~/.local/bin
plain() {
    env -i HOME="$HOME" PATH="$HOME/.local/bin:/usr/bin:/bin" bash -c "$1"
}

@test "the CLI finds the clone it's in, through the link, from plain bash" {
    run plain 'lyne migrate list'
    assert_success
    assert_line --partial "001-only-in-the-clone.sh"
    refute_line --partial "038-record-stowed-packages.sh"
    run plain 'lyne help'
    assert_success
    assert_line --partial "Usage: lyne <command>"
}

@test "LYNE_DOTS wins over the CLI's own path" {
    run env -i HOME="$HOME" PATH="$HOME/.local/bin:/usr/bin:/bin" LYNE_DOTS="$REPO" bash -c 'lyne migrate list'
    assert_success
    assert_line --partial "038-record-stowed-packages.sh"
}

# uwsm sources the file with sh
uwsm_env() {
    env -i HOME="$HOME" PATH=/usr/bin:/bin sh -c '. "$HOME/.config/uwsm/env" && printf "%s\n" "$LYNE_DOTS"'
}

@test "uwsm/env: LYNE_DOTS is the repo its link reaches, else ~/.lyne-dots" {
    mkdir -p "$HOME/.config/uwsm"
    ln -s "$REPO/hyprland/.config/uwsm/env" "$HOME/.config/uwsm/env"
    run uwsm_env
    assert_success
    assert_output "$(realpath "$REPO")"

    # A clone elsewhere, linked the same way
    mkdir -p "$CLONE/hyprland/.config/uwsm"
    cp "$REPO/hyprland/.config/uwsm/env" "$CLONE/hyprland/.config/uwsm/"
    ln -sfn "$CLONE/hyprland/.config/uwsm/env" "$HOME/.config/uwsm/env"
    run uwsm_env
    assert_output "$(realpath "$CLONE")"

    # Copied, not linked
    rm "$HOME/.config/uwsm/env"
    cp "$REPO/hyprland/.config/uwsm/env" "$HOME/.config/uwsm/env"
    run uwsm_env
    assert_output "$HOME/.lyne-dots"
}

@test "lyne reload and the autostart start Quickshell the same way (scripts/start.sh, 2 jemalloc arenas)" {
    # Stand-ins for this test only: the real pkill would hit the user's shell
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/bash\necho "quickshell $* MALLOC_CONF=${MALLOC_CONF:-}" >>"$STUB_LOG"\n' >"$BATS_TEST_TMPDIR/bin/quickshell"
    printf '#!/bin/bash\necho "pkill $*" >>"$STUB_LOG"\nexit 1\n' >"$BATS_TEST_TMPDIR/bin/pkill"
    chmod +x "$BATS_TEST_TMPDIR/bin/"*
    run env PATH="$BATS_TEST_TMPDIR/bin:$PATH" LYNE_DOTS="$REPO" "$REPO/local/.local/bin/lyne" reload
    assert_success
    # setsid starts it in the background
    for _ in {1..50}; do grep -q '^quickshell  MALLOC' "$STUB_LOG" && break; sleep 0.1; done
    run cat "$STUB_LOG"
    assert_line "quickshell kill MALLOC_CONF="
    assert_line "pkill -KILL -x quickshell"
    assert_line "quickshell  MALLOC_CONF=narenas:2"

    run grep -F 'name = "Quickshell",        command = QS_SCRIPTS .. "/start.sh"' "$REPO/hyprland/.config/hypr/conf/autostart.lua"
    assert_success
    run grep -F 'scripts/start.sh"' "$REPO/.data/lyne-cli/commands/reload.sh"
    assert_success
}

@test "apps started by the shell don't inherit its LD_PRELOAD/MALLOC_CONF" {
    run grep -F 'shellEnv: "unset LD_PRELOAD MALLOC_CONF; ' "$REPO/quickshell/.config/quickshell/services/CursorService.qml"
    assert_success
}

# scripts/start.sh with a fake quickshell, PAM folder and module folder
start_env() {
    mkdir -p "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/pam.d" "$BATS_TEST_TMPDIR/security" "$HOME/.config/quickshell"
    printf '#!/bin/bash\necho "LD_PRELOAD=${LD_PRELOAD:-}"\n' >"$BATS_TEST_TMPDIR/bin/quickshell"
    chmod +x "$BATS_TEST_TMPDIR/bin/quickshell"
    printf 'auth sufficient pam_howdy.so\nauth include login\n' >"$BATS_TEST_TMPDIR/pam.d/lyne-howdy"
    : >"$BATS_TEST_TMPDIR/security/pam_howdy.so"
}

start_qs() {
    env -u LD_PRELOAD PATH="$BATS_TEST_TMPDIR/bin:$PATH" LYNE_PAM_DIR="$BATS_TEST_TMPDIR/pam.d" \
        LYNE_PAM_MODULES="$BATS_TEST_TMPDIR/security" "$REPO/quickshell/.config/quickshell/scripts/start.sh" 2>/dev/null
}

@test "start.sh preloads Howdy's PAM module only with face unlock on and its stack using it" {
    start_env
    # Off (the default): nothing preloaded
    echo '{"lock": {"howdy": false}}' >"$HOME/.config/quickshell/state.json"
    run start_qs
    assert_output "LD_PRELOAD="
    # On, with the default service (lyne-howdy)
    echo '{"lock": {"howdy": true}}' >"$HOME/.config/quickshell/state.json"
    run start_qs
    assert_output "LD_PRELOAD=$BATS_TEST_TMPDIR/security/pam_howdy.so"
    # On, but the stack has no pam_howdy.so, or the file is missing
    echo 'auth include login' >"$BATS_TEST_TMPDIR/pam.d/lyne-howdy"
    run start_qs
    assert_output "LD_PRELOAD="
    echo '{"lock": {"howdy": true, "pamService": "missing"}}' >"$HOME/.config/quickshell/state.json"
    run start_qs
    assert_output "LD_PRELOAD="
}

@test "start.sh drops the old shell's Howdy preload (a restart from Settings) and keeps the rest" {
    start_env
    echo '{"lock": {"howdy": false}}' >"$HOME/.config/quickshell/state.json"
    run --separate-stderr env LD_PRELOAD="/opt/a.so:/usr/lib64/security/pam_howdy.so" PATH="$BATS_TEST_TMPDIR/bin:$PATH" \
        LYNE_PAM_DIR="$BATS_TEST_TMPDIR/pam.d" LYNE_PAM_MODULES="$BATS_TEST_TMPDIR/security" \
        "$REPO/quickshell/.config/quickshell/scripts/start.sh" 2>/dev/null
    assert_output "LD_PRELOAD=/opt/a.so"
    echo '{"lock": {"howdy": true}}' >"$HOME/.config/quickshell/state.json"
    run --separate-stderr env LD_PRELOAD="$BATS_TEST_TMPDIR/security/pam_howdy.so" PATH="$BATS_TEST_TMPDIR/bin:$PATH" \
        LYNE_PAM_DIR="$BATS_TEST_TMPDIR/pam.d" LYNE_PAM_MODULES="$BATS_TEST_TMPDIR/security" \
        "$REPO/quickshell/.config/quickshell/scripts/start.sh" 2>/dev/null
    assert_output "LD_PRELOAD=$BATS_TEST_TMPDIR/security/pam_howdy.so"
}
