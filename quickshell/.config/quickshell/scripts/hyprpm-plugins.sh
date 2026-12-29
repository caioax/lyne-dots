#!/usr/bin/env bash
# hyprpm plugins after a Hyprland update, for HyprpmService: Hyprland refuses
# the ones built for another version of it or its libraries.
#
#   hyprpm-plugins.sh check     "stale" when they need a rebuild, else "ok"
#   hyprpm-plugins.sh rebuild   hyprpm update (asks for the password), then
#                               load them and wait for a key: runs in the
#                               floating terminal

set -uo pipefail

# hyprpm's state; it's there once a plugin was added. LYNE_HYPRPM_DIR for the
# tests
HYPRPM_DIR="${LYNE_HYPRPM_DIR:-/var/cache/hyprpm/$(id -un)}"

case "${1:-}" in
    check)
        out=""
        # reload also loads them when they're fine. Its output, not its
        # status: it fails for other reasons too
        command -v hyprpm &>/dev/null && [[ -d "$HYPRPM_DIR/headersRoot" ]] &&
            out="$(hyprpm reload -n 2>&1)"
        if grep -qiE "not up-to-date|mismatch" <<<"$out"; then echo stale; else echo ok; fi
        ;;
    rebuild)
        echo -e "\e[1;34m:: Hyprland was updated: rebuilding your hyprpm plugins for it\e[0m"
        hyprpm update && hyprpm reload -n && hyprctl reload >/dev/null
        status=$?
        echo
        if ((status == 0)); then
            echo -e "\e[1;32m:: Plugins rebuilt and loaded\e[0m"
        else
            echo -e "\e[1;31m:: The plugin rebuild failed: scroll up to see why\e[0m"
        fi
        [[ -t 0 ]] && read -rsn1 -p "Press any key to close"
        exit "$status"
        ;;
    *)
        echo "Usage: hyprpm-plugins.sh check | rebuild" >&2
        exit 1
        ;;
esac
