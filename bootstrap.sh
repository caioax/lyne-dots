#!/bin/bash
# =============================================================================
#
#   █   █▄█ █▄ █ █▀▀ ▄▄ █▀▄ █▀█ ▀█▀ █▀
#   █▄▄  █  █ ▀█ ██▄    █▄▀ █▄█  █  ▄█
#
#   Bootstrap: installs the latest release
#   curl -fsSL https://caioax.github.io/lyne-dots/install | bash
#
# =============================================================================
# Clones the repo into ~/.lyne-dots, moves main back to the newest release tag
# (vMAJOR.MINOR.PATCH, what the stable channel follows) and runs that
# release's install.sh. main keeps tracking origin's main, so lyne update
# works from there on either channel. Arguments go to install.sh
# (`| bash -s -- --dry-run`). Runs on Arch (and its derivatives, with
# pacman) and Fedora (with dnf), the families lyne_distro knows.
#   LYNE_BOOTSTRAP_REPO  clones another repo
#   LYNE_BOOTSTRAP_REF   installs that branch (dev, to try what's coming)
#                        instead of the newest release; lyne update then
#                        follows it
#   LYNE_OS_RELEASE      another os-release (tests)
# =============================================================================

REPO_URL="${LYNE_BOOTSTRAP_REPO:-https://github.com/caioax/lyne-dots.git}"
DOTS_DIR="$HOME/.lyne-dots"
TAG_RE='^v[0-9]+\.[0-9]+\.[0-9]+$'

step() { echo -e "\e[1;34m:: $1\e[0m"; }
fail() {
    echo -e "\e[1;31merror:\e[0m $1" >&2
    exit 1
}

# The family as lyne_distro (.data/lyne-cli/lib/distro.sh) sees it, which
# isn't cloned yet: "fedora" when ID or ID_LIKE says so, else "arch"
distro() {
    local ID="" ID_LIKE=""
    # shellcheck disable=SC1090
    . "${LYNE_OS_RELEASE:-/etc/os-release}" 2>/dev/null
    case " $ID $ID_LIKE " in
    *" fedora "*) echo fedora ;;
    *) echo arch ;;
    esac
}

# In a function called on the last line: a download cut short runs nothing
main() {
    if [[ -e "$DOTS_DIR" || -L "$DOTS_DIR" ]]; then
        fail "$DOTS_DIR already exists. If lyne-dots is installed, \`lyne update\` updates it; otherwise move that folder away and run this again"
    fi

    # Before cloning: an unsupported system keeps no folder that would stop
    # the next try
    local manager=pacman
    [[ "$(distro)" == fedora ]] && manager=dnf
    command -v "$manager" &>/dev/null || fail "lyne-dots supports Arch Linux and Fedora: $manager not found"

    if ! command -v git &>/dev/null; then
        step "Installing git..."
        if [[ "$manager" == dnf ]]; then
            sudo dnf install -y git
        else
            sudo pacman -S --needed --noconfirm git
        fi || fail "couldn't install git"
        hash -r
        command -v git &>/dev/null || fail "couldn't install git"
    fi

    local ref="${LYNE_BOOTSTRAP_REF:-}"
    if [[ -n "$ref" ]]; then
        step "Cloning lyne-dots at $ref..."
        git clone --branch "$ref" "$REPO_URL" "$DOTS_DIR" || fail "couldn't clone $ref from $REPO_URL"
        cd "$DOTS_DIR" || fail "couldn't enter $DOTS_DIR"
        step "Installing lyne-dots at $ref (not a release)..."
        run_installer "$@"
    fi

    step "Cloning lyne-dots..."
    git clone --branch main "$REPO_URL" "$DOTS_DIR" || fail "couldn't clone $REPO_URL"

    local tag
    tag="$(git -C "$DOTS_DIR" tag --merged origin/main --list 'v*' --sort=-v:refname | grep -E -m1 "$TAG_RE")"
    if [[ -n "$tag" ]]; then
        step "Installing lyne-dots $tag (the latest release)..."
        git -C "$DOTS_DIR" reset --quiet --hard "$tag" || fail "couldn't check out $tag"
    else
        step "No release yet: installing the tip of main..."
    fi

    cd "$DOTS_DIR" || fail "couldn't enter $DOTS_DIR"
    run_installer "$@"
}

# The clone's install.sh, in $DOTS_DIR, in place of this script
run_installer() {
    # Piped into bash, stdin is this script: the installer's questions read
    # the terminal
    if [[ ! -t 0 ]] && { : </dev/tty; } 2>/dev/null; then
        exec </dev/tty
    fi
    exec ./install.sh "$@"
}

main "$@"
