#!/usr/bin/env bash
# System and app updates, through lyne's pkg.sh lib: for SystemUpdateService
# (the bar's update button) and the shell's all-update.
#
#   system-updates.sh count   the pending updates (lyne_pkg_updates' lines)
#   system-updates.sh run [--wait]
#                             update everything, each package manager asking
#                             first, then say how it went. --wait: for the
#                             bar's floating terminal, asks about the signing
#                             keys the count is missing first, and waits for a
#                             key before the window closes
#   system-updates.sh install-topgrade
#                             install Topgrade (the AUR on Arch, the
#                             lilay/topgrade COPR on Fedora), then wait for a
#                             key: Settings › About, in the floating terminal

set -uo pipefail

SELF="$(realpath "${BASH_SOURCE[0]}")"
DOTS_DIR="$(cd "$(dirname "$SELF")/../../../.." && pwd)"

source "$DOTS_DIR/.data/lyne-cli/lib/state.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/pkg.sh"

case "${1:-}" in
    count) lyne_pkg_updates ;;
    run)
        [[ "${2:-}" == --wait ]] && lyne_pkg_ask_keys
        lyne_pkg_upgrade
        status=$?
        echo
        if ((status == 0)); then
            echo -e "\e[1;32m:: All updates complete!\e[0m"
        else
            echo -e "\e[1;31m:: Not everything was updated: scroll up to see why\e[0m"
        fi
        [[ "${2:-}" == --wait ]] && read -rsn1 -p "Press any key to close"
        exit "$status"
        ;;
    install-topgrade)
        lyne_pkg_install topgrade && command -v topgrade &>/dev/null
        status=$?
        echo
        if ((status == 0)); then
            echo -e "\e[1;32m:: Topgrade installed\e[0m"
        else
            echo -e "\e[1;31m:: Topgrade wasn't installed: scroll up to see why\e[0m"
        fi
        [[ -t 0 ]] && read -rsn1 -p "Press any key to close"
        exit "$status"
        ;;
    *)
        echo "Usage: system-updates.sh count | run [--wait] | install-topgrade" >&2
        exit 1
        ;;
esac
