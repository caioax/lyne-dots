#!/usr/bin/env bash
# Face unlock with Howdy for LockService (Settings › Lock screen), from
# lyne's howdy.sh lib.
#
#   howdy.sh state SERVICE   missing, nopam or ready (see the lib)
#   howdy.sh setup           the guided setup, in a terminal (sudo)

set -uo pipefail

SELF="$(realpath "${BASH_SOURCE[0]}")"
DOTS_DIR="$(cd "$(dirname "$SELF")/../../../.." && pwd)"

source "$DOTS_DIR/.data/lyne-cli/lib/state.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/distro.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/howdy.sh"

case "${1:-}" in
    state) howdy_state "${2:-$HOWDY_SERVICE}" ;;
    setup) howdy_setup ;;
    *)
        echo "Usage: howdy.sh state SERVICE|setup" >&2
        exit 1
        ;;
esac
