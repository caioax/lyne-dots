# hyprland-version.sh - The Hyprland version lyne-dots needs
#
# The floor is in .data/lyne-cli/hyprland-min (its first line that isn't a
# comment), so lyne update can read it from the version it would move to.
#
#   hypr_version              the installed Hyprland (X.Y.Z), or nothing
#   hypr_min_version [REF]    the floor in $DOTS_DIR's files, or at REF; nothing
#                             when there's none (versions before the file)
#   hypr_too_old [REF]        prints "INSTALLED FLOOR" and returns 0 when the
#                             installed Hyprland is older than the floor (of
#                             REF); 1 when it's new enough, unknown or absent
#   hypr_upgrade_hint         the command that updates Hyprland on this family
#
# Usage: source this file with $DOTS_DIR set; needs pkg.sh (lyne_distro) for
# the hint.

HYPR_MIN_FILE=".data/lyne-cli/hyprland-min"

hypr_version() {
    command -v Hyprland &>/dev/null || return 0
    timeout 5 Hyprland --version 2>/dev/null |
        sed -n '1s/^Hyprland v\{0,1\}\([0-9][0-9.]*[0-9]\).*/\1/p'
}

hypr_min_version() {
    local text
    if [[ -n "${1:-}" ]]; then
        text="$(git -C "$DOTS_DIR" show "$1:$HYPR_MIN_FILE" 2>/dev/null)" || return 0
    else
        text="$(cat "$DOTS_DIR/$HYPR_MIN_FILE" 2>/dev/null)" || return 0
    fi
    grep -v '^[[:space:]]*\(#\|$\)' <<<"$text" | head -n1 | tr -d '[:space:]'
}

# _hypr_older A B: A is an older version than B
_hypr_older() {
    [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" == "$1" ]]
}

hypr_too_old() {
    local have need
    have="$(hypr_version)"
    need="$(hypr_min_version "${1:-}")"
    [[ -n "$have" && -n "$need" ]] && _hypr_older "$have" "$need" || return 1
    echo "$have $need"
}

hypr_upgrade_hint() {
    if [[ "$(lyne_distro)" == fedora ]]; then
        echo "sudo dnf upgrade --refresh hyprland"
    else
        echo "sudo pacman -Syu"
    fi
}
