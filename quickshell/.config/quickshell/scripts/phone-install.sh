#!/usr/bin/env bash
# Installs KDE Connect for PhoneService (Settings › Devices), in a terminal:
# the package manager asks for sudo. sshfs is what it mounts a phone with

set -uo pipefail

SELF="$(realpath "${BASH_SOURCE[0]}")"
DOTS_DIR="$(cd "$(dirname "$SELF")/../../../.." && pwd)"

source "$DOTS_DIR/.data/lyne-cli/lib/state.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/pkg.sh"

echo "Installing KDE Connect"
lyne_pkg_install kdeconnect sshfs || {
    echo "It didn't install. By hand: $(lyne_pkg_hint kdeconnect sshfs)"
    exit 1
}
echo ""
echo "Done. Install KDE Connect on your phone too, then pair them in the window"
echo "that opens. Not listed there? Same network, and ports 1714 to 1764 (TCP and"
echo "UDP) open in your firewall."
