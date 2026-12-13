# distro.sh - The distro family
#
# Arch is lyne's own family and the fallback; Fedora is the second one. The
# packages on each family (install, hints): pkg.sh.
#
#   lyne_distro                 "fedora" (ID or ID_LIKE in os-release), else "arch"
#   lyne_arch_only WHAT [NOTE...]
#                               on Fedora: says WHAT is Arch only for now, then
#                               each NOTE on its own line (stderr), returns 1;
#                               0 on Arch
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

lyne_arch_only() {
    [[ "$(lyne_distro)" == fedora ]] || return 0
    echo "$1 is Arch only for now: there's no Fedora version of it yet" >&2
    local note
    for note in "${@:2}"; do
        echo "$note" >&2
    done
    return 1
}
