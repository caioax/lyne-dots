# howdy.sh - Face unlock with Howdy for the lock screen (experimental)
#
# Howdy 3 is still a beta: Arch gets it from the AUR (howdy-git), Fedora from
# the starfish/howdy-beta COPR. The lock asks PAM for a face only through its
# own service file (lyne-howdy by default: Howdy, then the password), so
# login, sudo and the other PAM files are never touched.
#
#   howdy_module            path of pam_howdy.so, or nothing
#   howdy_state SERVICE     missing (no Howdy), nopam (SERVICE isn't a file
#                           in /etc/pam.d with pam_howdy.so) or ready
#   howdy_pam_text          the lyne-howdy PAM file
#   howdy_cameras           cameras that capture: "<stable path>\t<name>\t<ir>"
#                           (ir = 1 for an infrared, GREY, stream)
#   howdy_install           install Howdy with the system's package manager
#   howdy_setup             the guided setup Settings › Lock screen opens in a
#                           terminal: Howdy, the camera, your face, read
#                           access for the lock, the PAM file, then turn on
#
# LYNE_PAM_DIR and LYNE_PAM_MODULES (folders, space separated) replace
# /etc/pam.d and the module folders, LYNE_HOWDY_MANAGER (pacman, dnf or none)
# the package manager, LYNE_V4L (a /dev/v4l stand-in) and LYNE_V4L_FORMATS (a
# command printing a device's formats) the cameras, in tests. Needs state.sh (howdy_setup saves lock.*).

HOWDY_SERVICE="lyne-howdy"

howdy_module() {
    local dir
    for dir in ${LYNE_PAM_MODULES:-/usr/lib64/security /usr/lib/security}; do
        [[ -r "$dir/pam_howdy.so" ]] && { echo "$dir/pam_howdy.so"; return 0; }
    done
    return 1
}

howdy_state() {
    local service="$1" file
    file="${LYNE_PAM_DIR:-/etc/pam.d}/$service"
    if [[ -z "$(howdy_module)" ]]; then
        echo missing
    elif [[ "$service" =~ ^[A-Za-z0-9._-]+$ ]] &&
        grep -Eqs '^[[:space:]]*auth[[:space:]].*pam_howdy\.so' "$file"; then
        echo ready
    else
        echo nopam
    fi
}

howdy_pam_text() {
    cat <<'EOF'
# lyne's lock screen, face unlock (Settings › Lock screen): Howdy first,
# then the usual password. Only the lock uses this file.
auth        sufficient  pam_howdy.so
auth        include     login
EOF
}

howdy_cameras() {
    local v4l="${LYNE_V4L:-/dev/v4l}" formats="${LYNE_V4L_FORMATS:-_howdy_formats}"
    local link dev seen=" " fmt name ir
    # by-path names every port, by-id only cameras with a serial; one each
    for link in "$v4l"/by-path/*-video-index* "$v4l"/by-id/*-video-index*; do
        [[ -e "$link" ]] || continue
        dev="$(readlink -f "$link")"
        [[ "$seen" == *" $dev "* ]] && continue
        seen+="$dev "
        fmt="$("$formats" "$link")"
        # A metadata node captures nothing
        [[ -n "$fmt" ]] || continue
        name="$(cat "/sys/class/video4linux/${dev##*/}/name" 2>/dev/null)"
        ir=0
        [[ "$fmt" == *GREY* ]] && ir=1
        printf '%s\t%s\t%s\n' "$link" "${name:-${link##*/}}" "$ir"
    done
}

_howdy_formats() {
    v4l2-ctl --device="$1" --list-formats 2>/dev/null | grep -o "'[A-Z0-9]*'" | tr -d "'" | paste -sd' '
}

_howdy_manager() {
    if [[ -n "${LYNE_HOWDY_MANAGER:-}" ]]; then
        echo "$LYNE_HOWDY_MANAGER"
    elif command -v pacman &>/dev/null; then
        echo pacman
    elif command -v dnf &>/dev/null; then
        echo dnf
    fi
}

# The AUR helper chosen in Settings › Profile & Region, else yay or paru
_howdy_aur_helper() {
    local helper
    helper="$(jq -r '.system.aurHelper // empty' "$(lyne_state_file)" 2>/dev/null)"
    command -v "$helper" &>/dev/null || helper="$(command -v yay || command -v paru)"
    echo "${helper##*/}"
}

howdy_install() {
    case "$(_howdy_manager)" in
    pacman)
        local helper
        helper="$(_howdy_aur_helper)"
        [[ -n "$helper" ]] || {
            echo "   Howdy 3 is in the AUR: install yay or paru first (Settings › Profile & Region)"
            return 1
        }
        "$helper" -S --needed howdy-git
        ;;
    dnf)
        sudo dnf copr enable -y starfish/howdy-beta && sudo dnf install howdy
        ;;
    *)
        echo "   Install Howdy 3 from https://github.com/boltgolt/howdy, then run this again"
        return 1
        ;;
    esac
}

# _howdy_ask QUESTION: yes unless the answer starts with n
_howdy_ask() {
    local answer
    read -rp "$1 [Y/n] " answer
    [[ ! "$answer" =~ ^[Nn] ]]
}

howdy_setup() {
    local user config=/etc/howdy/config.ini
    user="$(id -un)"
    [[ "$(id -u)" != 0 ]] || { echo "Run this as your user, not as root"; return 1; }

    echo "Face unlock with Howdy (experimental)"
    echo ""
    echo "  Howdy 3 is still a beta, and a face is weaker than a password."
    echo "  Your password always works on the lock screen. Only the lock uses"
    echo "  face unlock: login and sudo stay as they are."
    echo ""
    _howdy_ask "Start?" || return 1
    sudo -v || return 1

    echo ""
    if [[ -z "$(howdy_module)" ]]; then
        echo "1/5 Install Howdy"
        howdy_install || return 1
        [[ -n "$(howdy_module)" ]] || { echo "   Howdy's PAM module (pam_howdy.so) is still missing"; return 1; }
    else
        echo "1/5 Howdy is installed"
    fi

    echo ""
    echo "2/5 Camera: an infrared (IR) one works best; a webcam needs good light"
    local cams=() names=() irs=() current choice i path name ir mark
    command -v v4l2-ctl &>/dev/null || {
        echo "   v4l2-ctl lists the cameras: $( [[ "$(_howdy_manager)" == dnf ]] && echo "sudo dnf install v4l-utils" || echo "sudo pacman -S v4l-utils")"
        return 1
    }
    while IFS=$'\t' read -r path name ir; do
        cams+=("$path") names+=("$name") irs+=("$ir")
    done < <(howdy_cameras)
    current="$(sed -n 's/^device_path *= *//p' "$config" 2>/dev/null)"
    ((${#cams[@]})) || { echo "   No camera found"; return 1; }
    for i in "${!cams[@]}"; do
        mark=""
        [[ "${irs[i]}" == 1 ]] && mark+="  infrared, recommended"
        [[ "$(readlink -f "${cams[i]}")" == "$(readlink -f "$current" 2>/dev/null)" ]] && mark+="  (current)"
        printf '   %d) %s%s\n' $((i + 1)) "${names[i]}" "$mark"
    done
    if [[ -n "$current" && "$current" != none ]]; then
        read -rp "   Number, or Enter to keep $current: " choice
    else
        read -rp "   Number: " choice
    fi
    if [[ "$choice" =~ ^[0-9]+$ ]] && ((choice >= 1 && choice <= ${#cams[@]})); then
        sudo howdy set device_path "${cams[choice - 1]}" >/dev/null || return 1
    elif [[ -z "$current" || "$current" == none ]]; then
        echo "   No camera chosen"
        return 1
    fi

    echo ""
    local model="/etc/howdy/models/$user.dat"
    if sudo test -s "$model" && _howdy_ask "3/5 A face is saved already. Keep it?"; then
        :
    else
        echo "3/5 Save your face: look at the camera"
        sudo howdy -U "$user" add || return 1
    fi

    echo ""
    echo "4/5 Let the lock screen read your face (your user only; no snapshots)"
    sudo setfacl -m "u:$user:x" /etc/howdy/models &&
        sudo setfacl -m "u:$user:r" "$model" || return 1
    sudo howdy set save_failed false >/dev/null
    sudo howdy set save_successful false >/dev/null

    echo ""
    local pam_file="${LYNE_PAM_DIR:-/etc/pam.d}/$HOWDY_SERVICE"
    if [[ -e "$pam_file" ]]; then
        echo "5/5 $pam_file is there already; left as it is"
    else
        echo "5/5 Add $pam_file (Howdy, then your password)"
        howdy_pam_text | sudo tee "$pam_file" >/dev/null || return 1
    fi

    # A service of your own that already works (lock.pamService) stays
    local service
    service="$(jq -r '.lock.pamService // empty' "$(lyne_state_file)" 2>/dev/null)"
    [[ -n "$service" && "$(howdy_state "$service")" == ready ]] || service="$HOWDY_SERVICE"
    lyne_state_set '.lock.howdy = true | .lock.pamService = $service' --arg service "$service" || return 1

    echo ""
    echo "Done. In Settings › Lock screen, click Restart, then lock the screen"
    echo "and click \"Unlock with Howdy\"."
}
