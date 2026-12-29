# pkg.sh - lyne's packages on each distro family
#
# A package is named by its Arch name (the key, as in .install/packages/*.sh);
# the maps in .data/lyne-cli/packages say what it is elsewhere:
#   arch.map     the Arch exceptions (AUR packages)
#   fedora.map   the Fedora names and where they come from (Fedora, a COPR,
#                RPM Fusion free, Flathub, a download lyne makes itself: the
#                Nerd Fonts, the cursor theme) or a hint when there's none
#
#   lyne_pkg_installed KEY...   0 when every KEY is installed (a key `none`
#                               or unmapped on Fedora counts as missing,
#                               `skip` as installed)
#   lyne_pkg_install KEY...     installs the missing ones: Arch with pacman,
#                               AUR keys with the helper from Settings ›
#                               Profile & Region; Fedora with dnf (enabling the
#                               COPR or RPM Fusion free a key needs, saying
#                               so) and Flathub apps for the user, each with a
#                               ~/.local/bin shim named like the Arch command.
#                               A key with no Fedora package prints its hint
#                               and isn't a failure; returns 1 when an install
#                               fails
#   lyne_pkg_missing KEY...     prints the keys lyne_pkg_install would
#                               install, one per line: missing, and on Fedora
#                               with a package (not none, skip or unmapped)
#   lyne_pkg_hint KEY...        the command (or hint) to tell the user, on one
#                               line
#   lyne_pkg_by_hand KEY...     on Fedora, the keys with no package there
#                               (none or unmapped) that rpm doesn't know as
#                               installed, one "KEY: hint" line each; nothing
#                               on Arch
#   lyne_pkg_updates            counts the pending updates, only reading: one
#                               "KEY=COUNT" line each for system (pacman's
#                               repos, or dnf), aur and flatpak, with "failed"
#                               as the count when it couldn't tell (offline).
#                               Then "keys=NAME, NAME" when dnf left repos out
#                               because their signing key isn't accepted yet
#   lyne_pkg_ask_keys           has dnf ask about those keys, in a terminal
#   lyne_pkg_upgrade            updates everything, each tool asking first:
#                               Topgrade when installed (it finds every
#                               package manager on its own), else pacman and the AUR helper, or dnf; then
#                               Flatpak. Returns 1 when one fails or is
#                               answered no
#
# Usage: source this file (it sources distro.sh). The AUR helper comes from
# lyne_state_file (state.sh) when that is loaded, else yay or paru.
# LYNE_PKG_MAPS points at another maps folder (tests).

# Where this file is, without dirname (tmux's popup may run it with a bare PATH)
_LYNE_PKG_LIB="${BASH_SOURCE[0]%/*}"
[[ "$_LYNE_PKG_LIB" != "${BASH_SOURCE[0]}" ]] || _LYNE_PKG_LIB=.
# shellcheck source=distro.sh
source "$_LYNE_PKG_LIB/distro.sh"

LYNE_PKG_FLATHUB_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
# The Nerd Fonts release lyne:nerd-font installs (a new one: they download
# again)
LYNE_PKG_NERD_FONTS_VERSION="v3.5.1"
LYNE_PKG_NERD_FONTS_URL="https://github.com/ryanoasis/nerd-fonts/releases/download"

_lyne_pkg_maps() {
    echo "${LYNE_PKG_MAPS:-$_LYNE_PKG_LIB/../packages}"
}

# _lyne_pkg_entry FAMILY KEY: the key's line in FAMILY.map without the key
# ("SOURCE WHAT..."), or nothing (returns 1) when it isn't there
_lyne_pkg_entry() {
    awk -v key="$2" '$1 == key { $1 = ""; sub(/^ +/, ""); print; found = 1; exit }
        END { exit !found }' "$(_lyne_pkg_maps)/$1.map" 2>/dev/null
}

_lyne_pkg_aur() {
    [[ "$(_lyne_pkg_entry arch "$1")" == aur ]]
}

# The AUR helper chosen in Settings › Profile & Region if it's installed,
# else yay or paru; nothing when there's none (or, with "hint", the chosen
# one or yay, to name in a hint)
_lyne_pkg_aur_helper() {
    local helper=""
    declare -F lyne_state_file >/dev/null &&
        helper="$(jq -r '.system.aurHelper // empty' "$(lyne_state_file)" 2>/dev/null)"
    if [[ "${1:-}" == hint ]]; then
        echo "${helper:-yay}"
        return
    fi
    command -v "$helper" &>/dev/null || helper="$(command -v yay || command -v paru)"
    echo "${helper##*/}"
}

# _lyne_pkg_rpm_installed NAME...: Fedora packages (or @groups) installed
_lyne_pkg_rpm_installed() {
    local n groups="" rpms=()
    for n in "$@"; do
        if [[ "$n" == @* ]]; then
            [[ -n "$groups" ]] || groups=" $(dnf -q group list --installed 2>/dev/null | awk '{print $1}' | tr '\n' ' ')"
            [[ "$groups" == *" ${n#@} "* ]] || return 1
        else
            rpms+=("$n")
        fi
    done
    ((${#rpms[@]} == 0)) || rpm -q "${rpms[@]}" &>/dev/null
}

lyne_pkg_installed() {
    local key entry src what
    if [[ "$(lyne_distro)" != fedora ]]; then
        # -T also knows provides and groups; no pacman = not installed
        pacman -T "$@" &>/dev/null
        return
    fi
    for key in "$@"; do
        entry="$(_lyne_pkg_entry fedora "$key")" || return 1
        read -r src what <<<"$entry"
        case "$src" in
        skip) ;;
        none) return 1 ;;
        flathub:*) flatpak info "$what" &>/dev/null || return 1 ;;
        lyne:*) _lyne_pkg_lyne installed "${src#lyne:}" "$what" || return 1 ;;
        *)
            # shellcheck disable=SC2086 # the names, split
            _lyne_pkg_rpm_installed $what || return 1
            ;;
        esac
    done
}

lyne_pkg_missing() {
    (($#)) || return 0
    if [[ "$(lyne_distro)" != fedora ]]; then
        pacman -T "$@" 2>/dev/null
        return 0
    fi
    local key entry
    for key in "$@"; do
        entry="$(_lyne_pkg_entry fedora "$key")" || continue
        case "${entry%% *}" in none | skip) continue ;; esac
        lyne_pkg_installed "$key" || echo "$key"
    done
}

lyne_pkg_by_hand() {
    [[ "$(lyne_distro)" == fedora ]] || return 0
    local key entry src what
    for key in "$@"; do
        entry="$(_lyne_pkg_entry fedora "$key")" ||
            entry="none no Fedora package known for it yet, try: sudo dnf install $key"
        read -r src what <<<"$entry"
        [[ "$src" == none ]] || continue
        # Installed by hand from another repo (unrar from RPM Fusion nonfree)
        rpm -q "$key" &>/dev/null && continue
        echo "$key: $what"
    done
}

lyne_pkg_hint() {
    local key entry src what parts=() dnf=() rpmfusion=() aur=() repo=()
    local -A copr=()
    if [[ "$(lyne_distro)" != fedora ]]; then
        for key in "$@"; do
            if _lyne_pkg_aur "$key"; then aur+=("$key"); else repo+=("$key"); fi
        done
        ((${#repo[@]})) && parts+=("sudo pacman -S ${repo[*]}")
        ((${#aur[@]})) && parts+=("$(_lyne_pkg_aur_helper hint) -S ${aur[*]}")
    else
        for key in "$@"; do
            entry="$(_lyne_pkg_entry fedora "$key")" || entry="fedora $key"
            read -r src what <<<"$entry"
            case "$src" in
            skip) ;;
            none) parts+=("$what") ;;
            fedora) dnf+=("$what") ;;
            fedora+rpmfusion-free) rpmfusion+=("$what") ;;
            copr:*) copr[${src#copr:}]+="${copr[${src#copr:}]:+ }$what" ;;
            flathub:*) parts+=("flatpak install flathub $what") ;;
            lyne:*) parts+=("$(_lyne_pkg_lyne hint "${src#lyne:}" "$what")") ;;
            esac
        done
        ((${#dnf[@]})) && parts=("sudo dnf install ${dnf[*]}" "${parts[@]}")
        local c
        for c in "${!copr[@]}"; do
            parts+=("sudo dnf copr enable $c && sudo dnf install ${copr[$c]}")
        done
        ((${#rpmfusion[@]})) &&
            parts+=("sudo dnf install ${rpmfusion[*]} (with RPM Fusion free: https://rpmfusion.org/Configuration)")
    fi
    local p out=""
    for p in "${parts[@]}"; do out+="${out:+; }$p"; done
    [[ -z "$out" ]] || echo "$out"
}

# Repos lyne may enable on Fedora by itself for a package (RPM Fusion
# nonfree only through lyne nvidia install, which shows it in its plan)
_lyne_pkg_repo_enabled() {
    dnf -q repolist --enabled 2>/dev/null | awk '{print $1}' | grep -qx -- "$1"
}

_lyne_pkg_copr_enable() {
    local owner=${1%/*} project=${1#*/}
    dnf -q repolist --enabled 2>/dev/null | awk '{print $1}' | grep -q -- ":$owner:$project\$" && return 0
    echo "   Enabling the COPR $1 (dnf copr enable)"
    sudo dnf copr enable -y "$1"
}

_lyne_pkg_rpmfusion_free_enable() {
    _lyne_pkg_repo_enabled rpmfusion-free && return 0
    echo "   Enabling RPM Fusion free (https://rpmfusion.org)"
    sudo dnf install -y "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm"
}

_lyne_pkg_flathub_enable() {
    command -v flatpak &>/dev/null || {
        echo "   Installing flatpak"
        sudo dnf install -y flatpak || return 1
    }
    flatpak --user remotes --columns=name 2>/dev/null | grep -qx flathub && return 0
    echo "   Adding Flathub to your user's Flatpak remotes"
    flatpak --user remote-add --if-not-exists flathub "$LYNE_PKG_FLATHUB_URL"
}

# _lyne_pkg_shim COMMAND APPID: ~/.local/bin/COMMAND runs the Flatpak app,
# unless that file is someone else's
_lyne_pkg_shim() {
    local shim="$HOME/.local/bin/$1"
    if [[ -e "$shim" ]] && ! grep -qs '^# Added by lyne' "$shim"; then
        echo "   $shim is already there: run the app with flatpak run $2"
        return 0
    fi
    mkdir -p "${shim%/*}" &&
        printf '#!/bin/sh\n# Added by lyne (lib/pkg.sh): the Flathub app %s\nexec flatpak run %s "$@"\n' "$2" "$2" >"$shim" &&
        chmod +x "$shim"
}

_lyne_pkg_install_arch() {
    local key rc=0 repo=() aur=() helper
    for key in "$@"; do
        lyne_pkg_installed "$key" && continue
        if _lyne_pkg_aur "$key"; then aur+=("$key"); else repo+=("$key"); fi
    done
    if ((${#repo[@]})); then
        echo "   Installing ${repo[*]}"
        sudo pacman -S --needed --noconfirm "${repo[@]}" || rc=1
    fi
    ((${#aur[@]})) || return $rc
    helper="$(_lyne_pkg_aur_helper)"
    if [[ -z "$helper" ]]; then
        echo "   ${aur[*]}: from the AUR, and there's no AUR helper: install yay or paru first (Settings › Profile & Region)"
        return 1
    fi
    # One at a time: the helper stops a batch at the first failed build
    for key in "${aur[@]}"; do
        echo "   Installing $key (AUR)"
        "$helper" -S --needed --noconfirm "$key" || rc=1
    done
    return $rc
}

_lyne_pkg_install_fedora() {
    local key entry src what rc=0 names=() flat=() order=() lyne=() n
    local -A coprs=() keys_of=()
    local rpmfusion_keys=""
    for key in "$@"; do
        if ! entry="$(_lyne_pkg_entry fedora "$key")"; then
            echo "   $key: no Fedora package known for it yet, try: sudo dnf install $key"
            continue
        fi
        read -r src what <<<"$entry"
        case "$src" in
        skip) continue ;;
        none)
            echo "   $key: $what"
            continue
            ;;
        flathub:*)
            flat+=("${src#flathub:} $what")
            continue
            ;;
        lyne:*)
            lyne+=("${src#lyne:} $what")
            continue
            ;;
        esac
        lyne_pkg_installed "$key" && continue
        case "$src" in
        fedora) ;;
        fedora+rpmfusion-free) rpmfusion_keys+="$key " ;;
        copr:*) coprs[${src#copr:}]+="$key " ;;
        *)
            echo "   $key: unknown source $src in fedora.map"
            rc=1
            continue
            ;;
        esac
        keys_of[$key]="$what"
        order+=("$key")
    done

    # The repos first: a key whose repo didn't enable is left out
    local c
    for c in "${!coprs[@]}"; do
        _lyne_pkg_copr_enable "$c" && continue
        echo "   The COPR $c didn't enable: not installing ${coprs[$c]% }"
        for key in ${coprs[$c]}; do unset "keys_of[$key]"; done
        rc=1
    done
    if [[ -n "$rpmfusion_keys" ]] && ! _lyne_pkg_rpmfusion_free_enable; then
        echo "   RPM Fusion free didn't enable: not installing ${rpmfusion_keys% }"
        for key in $rpmfusion_keys; do unset "keys_of[$key]"; done
        rc=1
    fi
    # In the order asked; keys whose repo failed are gone from keys_of
    for key in "${order[@]}"; do
        [[ -n "${keys_of[$key]:-}" ]] || continue
        for n in ${keys_of[$key]}; do
            [[ " ${names[*]} " == *" $n "* ]] || names+=("$n")
        done
    done
    if ((${#names[@]})); then
        echo "   Installing ${names[*]}"
        sudo dnf install -y "${names[@]}" || rc=1
    fi

    local app cmd
    for app in "${flat[@]}"; do
        read -r cmd app <<<"$app"
        if ! flatpak info "$app" &>/dev/null; then
            _lyne_pkg_flathub_enable || { rc=1; continue; }
            echo "   Installing $app (Flathub)"
            flatpak --user install -y --noninteractive flathub "$app" || { rc=1; continue; }
        fi
        _lyne_pkg_shim "$cmd" "$app" || rc=1
    done

    # Downloads, last: the dnf packages they need are in by now
    local type arg
    for entry in "${lyne[@]}"; do
        read -r type arg <<<"$entry"
        _lyne_pkg_lyne installed "$type" "$arg" && continue
        _lyne_pkg_lyne install "$type" "$arg" || rc=1
    done
    return $rc
}

# --- Downloads lyne makes itself (fedora.map source lyne:TYPE) ---

# _lyne_pkg_lyne installed|install|hint TYPE ARG
_lyne_pkg_lyne() {
    case "$2" in
    nerd-font) _lyne_pkg_nerd_font "$1" "$3" ;;
    cursor) _lyne_pkg_cursor "$1" "$3" ;;
    *)
        [[ "$1" == hint ]] && return 0
        echo "   unknown source lyne:$2 in fedora.map"
        return 1
        ;;
    esac
}

# _lyne_pkg_download URL FILE: what the dry run only reports
_lyne_pkg_download() {
    if [[ -n "${LYNE_DRY_RUN:-}" ]]; then
        echo "[dry-run] would download $1"
        return 0
    fi
    curl -fsSL --retry 2 -o "$2" "$1"
}

# _lyne_pkg_nerd_font installed|install|hint NAME: the release's NAME.tar.xz
# in ~/.local/share/fonts/NerdFonts/NAME, with the version in .lyne-version
_lyne_pkg_nerd_font() {
    local fonts="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/NerdFonts"
    local dir="$fonts/$2" url="$LYNE_PKG_NERD_FONTS_URL/$LYNE_PKG_NERD_FONTS_VERSION/$2.tar.xz"
    case "$1" in
    installed) [[ "$(cat "$dir/.lyne-version" 2>/dev/null)" == "$LYNE_PKG_NERD_FONTS_VERSION" ]] ;;
    hint) echo "unpack $url into ~/${dir#"$HOME"/}" ;;
    install)
        echo "   Installing the Nerd Font $2 $LYNE_PKG_NERD_FONTS_VERSION into ~/${dir#"$HOME"/}"
        [[ -z "${LYNE_DRY_RUN:-}" ]] || { _lyne_pkg_download "$url"; return 0; }
        local tmp ok=0
        # Next to it, so the font moves in with a rename once complete
        mkdir -p "$fonts" && tmp="$(mktemp -d "$fonts/.lyne-download.XXXXXX")" || return 1
        if _lyne_pkg_download "$url" "$tmp/font.tar.xz" &&
            mkdir "$tmp/font" && tar -xf "$tmp/font.tar.xz" -C "$tmp/font" &&
            echo "$LYNE_PKG_NERD_FONTS_VERSION" >"$tmp/font/.lyne-version"; then
            rm -rf "$dir" && mv "$tmp/font" "$dir" && ok=1
        fi
        rm -rf "$tmp"
        if ((!ok)); then
            echo "   $2 wasn't installed: couldn't download or unpack $url"
            return 1
        fi
        fc-cache -f "$dir" >/dev/null 2>&1 || true
        ;;
    esac
}

# _lyne_pkg_cursor installed|install|hint URL: the cursor theme in the
# archive (named like its theme), through lyne cursor install
_lyne_pkg_cursor() {
    local file="${2##*/}"
    local id="${file%%.tar*}"
    case "$1" in
    installed) (source "$_LYNE_PKG_LIB/cursor.sh" && cursor_has "$id") ;;
    hint) echo "download $2 and run lyne cursor install on it (needs bsdtar: $(lyne_pkg_hint libarchive))" ;;
    install)
        echo "   Installing the cursor theme $id"
        [[ -z "${LYNE_DRY_RUN:-}" ]] || { _lyne_pkg_download "$2"; return 0; }
        lyne_pkg_install libarchive || return 1
        local tmp rc=0
        tmp="$(mktemp -d)" || return 1
        if ! _lyne_pkg_download "$2" "$tmp/$file"; then
            echo "   $id wasn't installed: couldn't download $2"
            rc=1
        elif ! (source "$_LYNE_PKG_LIB/cursor.sh" && cursor_install "$tmp/$file" >/dev/null); then
            echo "   $id wasn't installed: lyne cursor install refused $file"
            rc=1
        fi
        rm -rf "$tmp"
        return $rc
        ;;
    esac
}

lyne_pkg_install() {
    (($#)) || return 0
    if [[ "$(lyne_distro)" == fedora ]]; then
        _lyne_pkg_install_fedora "$@"
    else
        _lyne_pkg_install_arch "$@"
    fi
}

# _lyne_pkg_lines TEXT: how many lines it has, without the empty ones
_lyne_pkg_lines() { grep -c . <<<"$1"; }

# The owners of the keys in dnf's import questions (stdin, in English), as
# "NAME, NAME"
_lyne_pkg_key_names() {
    sed -n 's/^ *UserID *: "\(.*\)"$/\1/p' | sed 's/ *<[^>]*>$//' | sort -u | paste -sd, | sed 's/,/, /g'
}

lyne_pkg_updates() {
    local system=failed aur_count=0 flatpak=0 keys="" helper out user_apps system_apps errors
    errors="$(mktemp)" || return 1
    if [[ "$(lyne_distro)" == fedora ]]; then
        if out="$(LC_ALL=C.UTF-8 dnf -q repoquery --upgrades --qf '%{name}\n' 2>"$errors")"; then
            # One line per package, though dnf lists each architecture
            system="$(_lyne_pkg_lines "$(sort -u <<<"$out")")"
        fi
        keys="$(_lyne_pkg_key_names <"$errors")"
    else
        # pacman-contrib's: it syncs a copy of the database, not pacman's own
        out="$(checkupdates 2>/dev/null)"
        case $? in
        0) system="$(_lyne_pkg_lines "$out")" ;;
        2) system=0 ;; # nothing to update
        esac
        helper="$(_lyne_pkg_aur_helper)"
        if [[ -n "$helper" ]]; then
            if out="$("$helper" -Qua 2>"$errors")"; then
                aur_count="$(_lyne_pkg_lines "$out")"
            # yay and paru also exit 1 with nothing to update: it's a failure
            # when the repos failed too, or the error names the AUR's address
            elif [[ "$system" == failed ]] || grep -qE 'https?://' "$errors"; then
                aur_count=failed
            fi
        fi
    fi
    rm -f "$errors"
    if command -v flatpak &>/dev/null; then
        if user_apps="$(flatpak remote-ls --user --updates --columns=application 2>/dev/null)" &&
            system_apps="$(flatpak remote-ls --system --updates --columns=application 2>/dev/null)"; then
            flatpak="$(_lyne_pkg_lines "$user_apps"$'\n'"$system_apps")"
        else
            flatpak=failed
        fi
    fi
    printf 'system=%s\naur=%s\nflatpak=%s\n' "$system" "$aur_count" "$flatpak"
    [[ -z "$keys" ]] || echo "keys=$keys"
    # No stdin: nobody sees a question here, and dnf asking about a key would
    # wait forever, holding the lock every other dnf needs. It takes the
    # default no and skips the repo; the keys line tells the user
} </dev/null

lyne_pkg_ask_keys() {
    [[ "$(lyne_distro)" == fedora ]] || return 0
    local names
    names="$(LC_ALL=C.UTF-8 dnf -q repoquery --upgrades 2>&1 >/dev/null </dev/null | _lyne_pkg_key_names)"
    [[ -n "$names" ]] || return 0
    echo -e "\e[1;33m:: Not in the update count: $names\e[0m"
    echo "   dnf needs your OK for the signing key first. Check the fingerprint on the repo's website"
    # The key goes to this user's dnf cache, which only the count reads
    dnf -q repoquery --upgrades >/dev/null
    echo
}

lyne_pkg_upgrade() {
    if command -v topgrade &>/dev/null; then
        # Not its Git step: it pulls the repo ~/.zshrc links to, ~/.lyne-dots,
        # which only lyne update may move (its channel, the migrations)
        topgrade --disable git_repos
        return
    fi
    local status=0 helper
    if [[ "$(lyne_distro)" == fedora ]]; then
        echo -e "\e[1;34m:: Updating system packages (dnf)...\e[0m"
        # defaultyes: Enter means yes, as in pacman and Flatpak
        sudo dnf upgrade --refresh --setopt=defaultyes=True || status=1
    else
        echo -e "\e[1;34m:: Updating system packages (pacman)...\e[0m"
        sudo pacman -Syu || status=1
        helper="$(_lyne_pkg_aur_helper)"
        if [[ -n "$helper" ]]; then
            echo -e "\e[1;34m:: Updating AUR packages ($helper)...\e[0m"
            "$helper" -Syu || status=1
        fi
    fi
    if command -v flatpak &>/dev/null; then
        echo -e "\e[1;34m:: Updating Flatpak packages...\e[0m"
        flatpak update || status=1
    fi
    return "$status"
}
