# distro.sh - The distro family
#
# Arch is lyne's own family and the fallback; Fedora is the second one. The
# packages on each family (install, hints): pkg.sh.
#
#   lyne_distro                 "fedora" (ID or ID_LIKE in os-release), else "arch"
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
