#!/usr/bin/env bash
# Login screen sync for SddmService (Settings › Theme › Login screen), from
# lyne's sddm.sh lib (.data/lyne-cli/lib/sddm.sh).
#
#   sddm.sh state       ok, absent, missing or foreign <owner> (see the lib)
#   sddm.sh layouts     "<id> <thumbnail or empty>" per layout of the theme
#   sddm.sh apply       copy the palette, wallpaper, avatar and layout (or
#                       reset to the theme's defaults with the sync off)
#
# Options come in LYNE_SDDM_OPTIONS (state.json is saved a moment later).
# Arch only, like lyne sddm: on Fedora the state is absent (the page hides
# the group) and nothing is written.

set -uo pipefail

SELF="$(realpath "${BASH_SOURCE[0]}")"
DOTS_DIR="$(cd "$(dirname "$SELF")/../../../.." && pwd)"

source "$DOTS_DIR/.data/lyne-cli/lib/sddm.sh"

if [[ "$(lyne_distro)" == fedora ]]; then
    [[ "${1:-}" == state ]] && echo absent
    [[ "${1:-}" == apply ]] && exit 1
    exit 0
fi

case "${1:-}" in
    state) sddm_state ;;
    layouts) sddm_layouts ;;
    apply) sddm_apply ;;
    *)
        echo "Usage: sddm.sh state|layouts|apply" >&2
        exit 1
        ;;
esac
