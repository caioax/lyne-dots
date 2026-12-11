# distro.sh - The distro family and its package commands
#
# Arch is lyne's own family and the fallback; Fedora is the second one.
#
#   lyne_distro                 "fedora" (ID or ID_LIKE in os-release), else "arch"
#   lyne_pkg_hint PKG...        the install command to tell the user
#
# Usage: source this file. LYNE_OS_RELEASE points it at another os-release

lyne_distro() {
    local ID="" ID_LIKE=""
    # shellcheck disable=SC1090
    . "${LYNE_OS_RELEASE:-/etc/os-release}" 2>/dev/null
    case " $ID $ID_LIKE " in
    *" fedora "*) echo fedora ;;
    *) echo arch ;;
    esac
}

lyne_pkg_hint() {
    if [[ "$(lyne_distro)" == fedora ]]; then
        echo "sudo dnf install $*"
    else
        echo "sudo pacman -S $*"
    fi
}
