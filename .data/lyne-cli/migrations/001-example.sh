# 001-example.sh - Example migration
#
# This is a template showing how migrations work.
# Each migration runs once during "lyne update" and never again.
#
# You have access to $DOTS_DIR and can do anything here:
#   - mkdir -p "$HOME/.config/something"
#   - cp "$DOTS_DIR/.data/some-template" "$HOME/.config/something/"
#   - rm -rf "$HOME/.config/old-thing"
#
# Packages, by their Arch name, through lib/pkg.sh (never pacman or dnf
# directly): it installs only the missing ones, on Arch from the repos or the
# AUR (arch.map), on Fedora from the source in fedora.map (a key with no
# Fedora package only prints its hint). It returns 1 when an install failed:
#   - lyne_pkg_install some-package other-package ||
#         echo "   some-package didn't install: $(lyne_pkg_hint some-package)"
#   - command -v qs &>/dev/null && lyne_pkg_install some-shell-dep
#
# If the script returns non-zero (fails), the migration chain stops
# and it will retry next time you run "lyne update".

echo "     Example migration executed successfully"
