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
    *)
        echo "Usage: system-updates.sh count | run [--wait]" >&2
        exit 1
        ;;
esac
