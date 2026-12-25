#!/bin/bash
# =============================================================================
#
#   █   █▄█ █▄ █ █▀▀ ▄▄ █▀▄ █▀█ ▀█▀ █▀
#   █▄▄  █  █ ▀█ ██▄    █▄▀ █▄█  █  ▄█
#
#   Installation Script
#   https://github.com/caioax/lyne-dots
#
# =============================================================================
# Every question comes first (.install/lib/ask.sh); after the review screen
# and the sudo password the install runs on its own, showing its progress
# (.install/lib/run.sh) and writing everything to ~/.cache/lyne/install-*.log
# =============================================================================

# =============================================================================
# Configuration
# =============================================================================
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_DIR="$DOTFILES_DIR/.install/packages"
SETUP_DIR="$DOTFILES_DIR/.install/setup"
LIB_DIR="$DOTFILES_DIR/.install/lib"

source "$LIB_DIR/log.sh"
source "$LIB_DIR/ui.sh"
source "$LIB_DIR/ask.sh"
source "$LIB_DIR/run.sh"
# lyne_state_set, also used by gpu-order.sh
source "$DOTFILES_DIR/.data/lyne-cli/lib/state.sh"
# The oldest Hyprland this config works with (hypr_too_old) and the family's
# upgrade command
source "$DOTFILES_DIR/.data/lyne-cli/lib/distro.sh"
# On Fedora the packages go through lyne_pkg_install (the Arch names, mapped)
source "$DOTFILES_DIR/.data/lyne-cli/lib/pkg.sh"
source "$DOTFILES_DIR/.data/lyne-cli/lib/hyprland-version.sh"

# Categories offered in the questionnaire (value|label|description|default).
# nvidia.sh has no packages yet: its environment files are a question of
# their own, and `--packages nvidia` still installs the list
CATEGORY_OPTIONS=(
    "core|core|Hyprland, UWSM, portals, Kitty (essential)|1"
    "terminal|terminal|Zsh, Tmux, Fastfetch, the Kitty config|1"
    "editor|editor|Neovim + development tools|1"
    "apps|apps|Dolphin, Zen Browser, Spotify, Chromium, mpv|1"
    "utils|utils|Clipboard, audio, bluetooth, brightness|1"
    "fonts|fonts|Nerd Fonts, Noto fonts and emoji|1"
    "quickshell|quickshell|QuickShell bar/shell|1"
    "theming|theming|Qt/GTK theming, Bibata cursor, Tela icons, matugen|1"
)

REBOOT_SECONDS=10

# =============================================================================
# Initial checks
# =============================================================================
# Arch (and its derivatives, with pacman) or Fedora (with dnf): the families
# lyne_distro knows. Called before the dry run's stand-ins join PATH
check_supported() {
    local manager=pacman
    is_fedora && manager=dnf
    if ! command -v "$manager" &>/dev/null; then
        log_error "lyne-dots supports Arch Linux and Fedora: $manager not found"
        exit 1
    fi
}

# makepkg refuses to run as root, and the files belong in the user's HOME
check_not_root() {
    if [[ $EUID -eq 0 ]]; then
        log_error "Run the installer as your user, not as root (it asks for sudo)."
        exit 1
    fi
}

is_fedora() {
    [[ "$(lyne_distro)" == fedora ]]
}

has_category() {
    [[ " ${CATEGORIES[*]} " == *" $1 "* ]]
}

# =============================================================================
# Package installation
# =============================================================================
install_packages() {
    local CATEGORY=$1
    local PACKAGES_FILE="$PACKAGES_DIR/${CATEGORY}.sh"

    if [[ ! -f "$PACKAGES_FILE" ]]; then
        log_error "Package file not found: $PACKAGES_FILE"
        return 1
    fi

    # Load package arrays
    source "$PACKAGES_FILE"

    local ARRAY_NAME="${CATEGORY^^}_PACKAGES"
    local AUR_ARRAY_NAME="${CATEGORY^^}_AUR_PACKAGES"

    # Convert to array using nameref
    local -n PACKAGES_REF="$ARRAY_NAME" 2>/dev/null || true
    local -n AUR_PACKAGES_REF="$AUR_ARRAY_NAME" 2>/dev/null || true

    # Fedora: the Arch names (AUR ones too) through fedora.map, the repos a
    # package needs enabled on the way; a failure warns, like on Arch. dnf in
    # English (sudo keeps LC_ALL on Fedora): the progress bar counts its
    # "Installing" lines
    if is_fedora; then
        log_step "Installing $CATEGORY packages..."
        LC_ALL=C lyne_pkg_install "${PACKAGES_REF[@]}" "${AUR_PACKAGES_REF[@]}" ||
            log_warn "Some $CATEGORY packages weren't installed; the output is in the log"
        return 0
    fi

    # Only what's missing (pacman -T also knows provides: an older install's
    # qt5ct-kde stands for qt5ct, which --needed alone would try to install
    # over it, and the conflict would stop the whole transaction)
    local repo_missing=() aur_missing=()
    ((${#PACKAGES_REF[@]})) && mapfile -t repo_missing < <(pacman -T "${PACKAGES_REF[@]}")
    ((${#AUR_PACKAGES_REF[@]})) && mapfile -t aur_missing < <(pacman -T "${AUR_PACKAGES_REF[@]}")

    # Install official packages
    if [[ ${#repo_missing[@]} -gt 0 ]]; then
        log_step "Installing official packages ($CATEGORY)..."
        sudo pacman -S --needed --noconfirm "${repo_missing[@]}" || {
            log_warn "Some packages may not be available"
        }
    fi

    # Install AUR packages one at a time: the helper stops a batch at the
    # first build that fails, and the others (even unrelated ones) are left
    # out with it
    local pkg failed=()
    for pkg in "${aur_missing[@]}"; do
        log_step "Installing $pkg from the AUR ($CATEGORY)..."
        $AUR_HELPER -S --needed --noconfirm "$pkg" || failed+=("$pkg")
    done
    if [[ ${#failed[@]} -gt 0 ]]; then
        log_warn "Not installed from the AUR: ${failed[*]}; the build output is in the log"
    fi
}

# Prints "<missing official> <missing AUR>" for a category: the packages its
# step still has to install (pacman -T also knows provides and groups; on
# Fedora all of them are official, those with no Fedora package left out)
missing_packages() {
    (
        source "$PACKAGES_DIR/$1.sh"
        # shellcheck disable=SC2178 # namerefs to the category's arrays
        local -n official="${1^^}_PACKAGES" aur="${1^^}_AUR_PACKAGES"
        local a=0 b=0
        if is_fedora; then
            a=$(lyne_pkg_missing "${official[@]}" "${aur[@]}" | wc -l)
            echo "$a 0"
            return
        fi
        ((${#official[@]})) && a=$(pacman -T "${official[@]}" 2>/dev/null | wc -l)
        ((${#aur[@]})) && b=$(pacman -T "${aur[@]}" 2>/dev/null | wc -l)
        echo "$a $b"
    )
}

# The packages of a category Fedora has none of and that aren't installed,
# "KEY: hint" each (nothing on Arch)
by_hand_packages() {
    (
        source "$PACKAGES_DIR/$1.sh"
        # shellcheck disable=SC2178 # namerefs to the category's arrays
        local -n official="${1^^}_PACKAGES" aur="${1^^}_AUR_PACKAGES"
        lyne_pkg_by_hand "${official[@]}" "${aur[@]}"
    )
}

# =============================================================================
# Install steps (each runs unattended, its output in the log file)
# =============================================================================
step_connection() {
    log_step "Checking internet connection..."
    if ! ping -c 1 -W 5 google.com &>/dev/null; then
        log_error "No internet connection!"
        return 1
    fi
    log_info "Connection OK"
}

step_aur_helper() {
    local helper
    if command -v yay &>/dev/null; then
        helper=yay
    elif command -v paru &>/dev/null; then
        helper=paru
    else
        log_warn "No AUR helper found (yay/paru), installing yay"
        install_yay || return 1
        helper=yay
    fi
    step_export AUR_HELPER "$helper"
    log_info "AUR helper: $helper"
}

install_yay() {
    sudo pacman -S --needed --noconfirm git base-devel || return 1
    local TEMP_DIR
    TEMP_DIR=$(mktemp -d)
    # The AUR (aur.archlinux.org) has been down for days at a time (DDoS),
    # and git would wait for it forever: a minute, then the same PKGBUILD
    # from the AUR's official GitHub mirror (one branch per package). No
    # credential prompt either: it would sit behind the progress screen
    if ! GIT_TERMINAL_PROMPT=0 timeout 60 git clone --progress --depth 1 \
        https://aur.archlinux.org/yay.git "$TEMP_DIR/yay"; then
        log_warn "The AUR isn't answering: yay comes from its GitHub mirror"
        rm -rf "$TEMP_DIR/yay"
        GIT_TERMINAL_PROMPT=0 timeout 300 git clone --progress --depth 1 --single-branch \
            --branch yay https://github.com/archlinux/aur.git "$TEMP_DIR/yay" || return 1
    fi
    (cd "$TEMP_DIR/yay" && makepkg -si --noconfirm) || return 1
    rm -rf "$TEMP_DIR"
}

# jq: the installer's state.json changes and the lyne CLI need it
step_base() {
    log_step "Installing GNU Stow, git and jq..."
    if is_fedora; then
        LC_ALL=C lyne_pkg_install stow git jq
    else
        sudo pacman -S --needed --noconfirm stow git jq
    fi
}

# step_nvidia <multilib 0|1>
step_nvidia() {
    source "$DOTFILES_DIR/.data/lyne-cli/lib/gpus.sh"
    source "$DOTFILES_DIR/.data/lyne-cli/lib/nvidia.sh"
    gpu_detect
    nvidia_plan "${1:-0}"
    nvidia_plan_lines | sed 's/^/[>>] Plan: /'
    nvidia_apply
}

# step_gpus <order spec>: /dev/dri links by PCI (udev) and the order
# Hyprland uses them in (local/gpus.lua, state.json)
step_gpus() {
    source "$DOTFILES_DIR/.data/lyne-cli/lib/gpus.sh"
    source "$DOTFILES_DIR/.data/lyne-cli/lib/gpu-order.sh"
    gpu_detect
    gpu_links
    gpu_rules_install
    [[ $? -eq 2 ]] && return 1
    local dup order=()
    for dup in $(gpu_rules_duplicates); do
        log_step "Removing $dup (makes the same links)"
        sudo rm -f "$dup"
    done
    local resolved
    resolved="$(gpu_order_resolve "${1:-auto}")" || return 1
    [[ -n "$resolved" ]] && mapfile -t order <<<"$resolved"
    gpu_order_write "${order[@]}" || return 1
    log_info "GPU order: ${order[*]:-automatic} (local/gpus.lua)"
}

# Only the packages of the categories chosen (stow_packages)
step_stow() {
    source "$SETUP_DIR/stow.sh"
    local -a packages
    mapfile -t packages < <(stow_packages "${CATEGORIES[@]}")
    run_stow_main "${packages[@]}"
}

# The lyne-dots logo as a system icon (used by lyne update notifications)
step_icons() {
    log_step "Installing the lyne-dots icon..."
    local DOTS_DIR="$DOTFILES_DIR"
    source "$DOTFILES_DIR/.data/lyne-cli/lib/install-icons.sh"
}

# "INSTALLED FLOOR" when the installed Hyprland is older than this config needs
hyprland_too_old() {
    local DOTS_DIR="$DOTFILES_DIR"
    hypr_too_old
}

step_hyprland() {
    source "$SETUP_DIR/hyprland.sh"
    run_hyprland_main || return
    # Only a warning: the summary repeats it with the command
    local old
    if old="$(hyprland_too_old)"; then
        log_warn "Hyprland ${old% *} is older than this config needs (${old#* } or newer)"
    fi
    return 0
}

step_state_aur_helper() {
    local STATE_FILE="$HOME/.config/quickshell/state.json"

    if [[ ! -f "$STATE_FILE" ]]; then
        log_warn "state.json not found. Skipping AUR helper configuration."
        return 0
    fi

    if ! command -v jq &>/dev/null; then
        log_warn "jq not found. Skipping AUR helper configuration."
        return 0
    fi

    # No AUR on Fedora: Settings keeps its default
    if [[ -n "${AUR_HELPER:-}" ]]; then
        log_step "Setting AUR helper in state.json..."
        LYNE_STATE_FILE="$STATE_FILE" lyne_state_set '.system.aurHelper = $helper' --arg helper "$AUR_HELPER"
        log_info "AUR helper set to: $AUR_HELPER"
    fi

    # The packages linked, so lyne update and the migrations leave the others
    # alone
    local stowed
    stowed="$(source "$SETUP_DIR/stow.sh" && stow_packages "${CATEGORIES[@]}")"
    LYNE_STATE_FILE="$STATE_FILE" lyne_state_set '.system.stow = ($pkgs | split("\n"))' --arg pkgs "$stowed"
    log_info "Linked packages: ${stowed//$'\n'/ }"
}

step_mimetypes() {
    # Folders, links and text files open with the default apps of
    # Settings > System > Apps (Dolphin, Zen Browser and Neovim at first),
    # and Dolphin's "Open terminal here" uses the default terminal
    log_step "Setting the default apps for xdg-open..."
    "$DOTFILES_DIR/quickshell/.config/quickshell/scripts/default-apps.sh" apply-all

    # Update KDE services database
    if command -v kbuildsycoca6 &>/dev/null; then
        log_step "Updating KDE services cache..."
        kbuildsycoca6 >/dev/null 2>&1
    fi
}

step_tela_icons() {
    source "$PACKAGES_DIR/theming.sh"
    install_tela_icons
}

step_zsh() {
    # Change default shell to zsh (sudo: the install can't stop for chsh's
    # password prompt)
    if [[ "$SHELL" != *"zsh"* ]]; then
        log_step "Changing default shell to Zsh..."
        sudo chsh -s "$(command -v zsh)" "$USER" || return 1
        log_info "Shell changed to Zsh. Log out/in to apply."
    else
        log_info "Zsh is already the default shell."
    fi

    # Install Oh-My-Zsh
    local ZSH_DIR="$HOME/.oh-my-zsh"
    if [[ ! -d "$ZSH_DIR" ]]; then
        log_step "Installing Oh-My-Zsh..."
        git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$ZSH_DIR" || return 1
        log_info "Oh-My-Zsh installed."
    else
        log_info "Oh-My-Zsh is already installed."
    fi

    # Install plugins and themes
    local ZSH_CUSTOM_DIR="$ZSH_DIR/custom"
    local ZSH_DEPS=(
        "https://github.com/zsh-users/zsh-autosuggestions|plugins/zsh-autosuggestions"
        "https://github.com/zsh-users/zsh-syntax-highlighting|plugins/zsh-syntax-highlighting"
        "https://github.com/jeffreytse/zsh-vi-mode|plugins/zsh-vi-mode"
        "https://github.com/romkatv/powerlevel10k|themes/powerlevel10k"
    )

    local item
    for item in "${ZSH_DEPS[@]}"; do
        local URL="${item%%|*}"
        local DEST="${item##*|}"
        local NAME
        NAME=$(basename "$DEST")

        if [[ ! -d "$ZSH_CUSTOM_DIR/$DEST" ]]; then
            log_step "Installing $NAME..."
            if git clone --depth=1 "$URL" "$ZSH_CUSTOM_DIR/$DEST"; then
                log_info "$NAME installed."
            else
                log_warn "Could not install $NAME"
            fi
        else
            log_info "$NAME is already installed."
        fi
    done
}

step_tmux() {
    # Install TPM (Tmux Plugin Manager)
    local TPM_DIR="$HOME/.tmux/plugins/tpm"
    if [[ ! -d "$TPM_DIR" ]]; then
        log_step "Installing TPM (Tmux Plugin Manager)..."
        git clone https://github.com/tmux-plugins/tpm "$TPM_DIR" || return 1
        log_info "TPM installed. Use prefix + I inside tmux to install plugins."
    else
        log_info "TPM is already installed."
    fi
}

# Neovim's QML language server (qmlls) finds Quickshell's modules through a
# .qmlls.ini next to shell.qml: Quickshell fills an empty one in (with a link
# to the folder it generates) each time it starts. Gitignored, so it's made
# here
step_qml_tooling() {
    local file="$HOME/.config/quickshell/.qmlls.ini"
    if [[ -e "$file" || -L "$file" ]]; then
        log_info "QML language server already set up."
    elif [[ -d "$HOME/.config/quickshell" ]]; then
        : >"$file" || return 1
        log_info "QML language server: Quickshell fills ~/.config/quickshell/.qmlls.ini when it starts"
    fi
}

step_services() {
    # Bluetooth
    if systemctl list-unit-files | grep -q "bluetooth.service"; then
        log_step "Enabling Bluetooth..."
        sudo systemctl enable --now bluetooth.service || log_warn "Could not enable Bluetooth"
    fi

    # NetworkManager
    if systemctl list-unit-files | grep -q "NetworkManager.service"; then
        log_step "Enabling NetworkManager..."
        sudo systemctl enable --now NetworkManager.service || log_warn "Could not enable NetworkManager"
    fi

    # i2c-dev: ddcutil reaches external monitors through /dev/i2c-* (brightness)
    if [[ ! -f /etc/modules-load.d/i2c-dev.conf ]]; then
        log_step "Loading i2c-dev at boot..."
        echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf >/dev/null
        sudo modprobe i2c-dev
    fi
    # ddcutil's udev rule gives the user access to nodes that already exist
    sudo udevadm trigger --subsystem-match=i2c-dev
}

# Power profiles (Quick Settings, Settings › System › Power profiles): on
# laptops with nothing else managing power, power-profiles-daemon
step_power_profiles() {
    source "$DOTFILES_DIR/.data/lyne-cli/lib/power-profiles.sh"
    log_step "Checking power profiles..."
    pp_auto_install
}

step_wallpaper() {
    local CURRENT_FILE="$HOME/.local/wallpapers/.current"
    local WALLPAPER="" STATE_FILE="$HOME/.config/quickshell/state.json"
    if [[ -f "$CURRENT_FILE" ]]; then
        WALLPAPER="$(head -n 1 "$CURRENT_FILE")"
    fi
    # Missing or gone: the state's wallpaper (the default theme's on a fresh
    # install), written to .current, which wallpaper-boot.sh shows at login
    if [[ -z "$WALLPAPER" || ! -f "$WALLPAPER" ]]; then
        WALLPAPER="$(jq -r '.wallpaper.current // empty' "$STATE_FILE" 2>/dev/null)"
        WALLPAPER="${WALLPAPER/#\~/$HOME}"
        [[ -f "$WALLPAPER" ]] || WALLPAPER="$HOME/.local/wallpapers/themes/tokyonight/lyne-tokyonight-contour.jpg"
        if [[ -f "$WALLPAPER" ]]; then
            mkdir -p "${CURRENT_FILE%/*}"
            printf '%s\n' "$WALLPAPER" >"$CURRENT_FILE"
            log_info "Wallpaper for the first login: ${WALLPAPER/#$HOME/\~}"
        fi
    fi

    # A video wallpaper plays from the next login (wallpaper-boot.sh); awww
    # shows its poster now
    case "${WALLPAPER,,}" in
        *.mp4 | *.webm | *.mkv)
            WALLPAPER="$("$DOTFILES_DIR/quickshell/.config/quickshell/scripts/wallpaper-poster.sh" "$WALLPAPER" 2>/dev/null)" || WALLPAPER=""
            ;;
    esac

    # Check if awww is installed
    if ! command -v awww &>/dev/null; then
        log_warn "awww is not installed. Skipping wallpaper configuration."
        return 0
    fi

    # Check if the wallpaper exists
    if [[ ! -f "$WALLPAPER" ]]; then
        log_warn "Wallpaper not found: $WALLPAPER"
        return 0
    fi

    # Only inside Hyprland: awww can't draw in another desktop (GNOME, KDE)
    if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        log_info "Not in Hyprland: the wallpaper is applied when Hyprland starts."
        return 0
    fi

    log_step "Starting awww daemon..."
    # Start daemon if not running
    if ! pgrep -f "awww-daemon" &>/dev/null; then
        awww-daemon >/dev/null 2>&1 &
    fi
    sleep 3

    # Check if daemon started
    if ! pgrep -f "awww-daemon" &>/dev/null; then
        log_warn "Could not start awww daemon."
        return 0
    fi

    log_step "Applying wallpaper"
    if awww img "$WALLPAPER" --transition-type grow --transition-duration 2 2>/dev/null; then
        log_info "Wallpaper configured successfully!"
    else
        log_warn "Failed to apply wallpaper."
    fi
}

step_theming() {
    source "$PACKAGES_DIR/theming.sh"
    setup_theming
}

# The lyne-sddm login screen: built with makepkg, on Fedora its install.sh
# (lib/sddm.sh). The shell
# syncs it on its first start
step_sddm() {
    source "$DOTFILES_DIR/.data/lyne-cli/lib/sddm.sh"
    log_step "Installing the lyne-sddm login screen..."
    # The update channel picks the version (stable: lyne-sddm's newest release)
    local channel
    channel="$(jq -r '.update.channel // "stable"' "$HOME/.config/quickshell/state.json" 2>/dev/null)"
    # Never a prompt behind the progress screen (tty 0)
    if ! sddm_install "${channel:-stable}" 0; then
        log_warn "lyne-sddm wasn't installed: run 'lyne sddm install' later"
        return 0
    fi
    log_info "Login screen: lyne-sddm (shows on the next login)"
}

step_migrations() {
    local MIGRATIONS_DIR="$DOTFILES_DIR/.data/lyne-cli/migrations"
    local DONE_FILE="$HOME/.local/share/lyne/migrations-done"

    mkdir -p "$(dirname "$DONE_FILE")"
    touch "$DONE_FILE"

    # Mark all current migrations as done (fresh installs don't need them)
    local count=0 migration name
    for migration in "$MIGRATIONS_DIR"/*.sh; do
        [[ -f "$migration" ]] || continue
        name="$(basename "$migration")"
        if ! grep -qxF "$name" "$DONE_FILE" 2>/dev/null; then
            echo "$name" >>"$DONE_FILE"
            count=$((count + 1))
        fi
    done

    log_info "Marked $count migrations as done (fresh install)"
}

# The steps for the answers, in install order
plan_steps() {
    step_add step_connection "Checking the internet connection" 1 0 1
    is_fedora || step_add step_aur_helper "AUR helper (yay or paru)" 2 0 1
    step_add step_base "GNU Stow, git and jq" 1 3 1

    local category missing official aur
    for category in "${CATEGORIES[@]}"; do
        read -r official aur <<<"$(missing_packages "$category")"
        # AUR packages are built here: they weigh more
        step_add "install_packages $category" "Packages $G_DOT $category" \
            $((1 + official + aur * 4)) $((official + aur))
    done

    if [[ "${ANSWERS[nvidia]}" == driver* ]]; then
        # DKMS builds the module for every kernel: a long step
        local multilib=0
        [[ "${ANSWERS[nvidia]}" == driver+multilib ]] && multilib=1
        nvidia_plan "$multilib"
        local count
        count=$(_nv_missing "${NV_REPO[@]}" "${NV_AUR[@]}" | wc -l)
        step_add "step_nvidia $multilib" "NVIDIA driver" $((2 + count * 2)) "$count"
    fi

    step_add step_stow "Linking the dotfiles (stow)" 1
    step_add step_icons "lyne-dots icon"
    step_add step_hyprland "Hyprland local files"
    gpu_multi && step_add "step_gpus ${ANSWERS[gpu_order]:-auto}" "GPU links and order"
    step_add step_state_aur_helper "Quickshell settings"
    step_add step_mimetypes "Default apps"
    has_category theming && step_add step_tela_icons "Tela icon theme" 2
    if has_category terminal; then
        step_add step_zsh "Zsh and Oh My Zsh" 2
        step_add step_tmux "Tmux plugin manager"
    fi
    has_category editor && step_add step_qml_tooling "QML language server (Neovim)"
    has_category utils && step_add step_services "Services (Bluetooth, network, i2c)"
    has_category utils && step_add step_power_profiles "Power profiles (laptops)"
    has_category core && step_add step_wallpaper "Wallpaper"
    has_category theming && step_add step_theming "GTK theme and matugen"
    [[ "${ANSWERS[sddm]:-no}" == yes ]] && step_add step_sddm "Login screen (lyne-sddm)" 2
    step_add step_migrations "Lyne CLI"
}

# =============================================================================
# Questionnaire
# =============================================================================
q_categories() {
    ask_multi categories "What should be installed?" \
        "The shell's own files are always linked; terminal, editor and theming also link their configs (the review lists what goes to the backup)." \
        "${CATEGORY_OPTIONS[@]}"
}

# The GPUs found (gpus.sh), then what to do about NVIDIA: the driver
# (nvidia.sh) and the environment variables, only the variables, or nothing
_graphics_rows() {
    local i name_w=$((UI_WIDTH - 2 - 8 - 22 - 12))
    ((name_w > 34)) && name_w=34
    # (none found: the text above already says it)
    for ((i = 0; i < GPU_COUNT; i++)); do
        local outputs
        outputs="$(gpu_connected "$i")"
        ui_add "  $C_BOLD$(ui_pad "${GPU_BRAND[i]}" 8)$C_RESET$(ui_pad "${GPU_NAME[i]}" "$name_w") $C_DIM$(ui_pad "$(gpu_kind_label "$i")" 21)$(ui_fit "$outputs" 11)$C_RESET"
        if [[ -n "${GPU_FAMILY[i]}" ]]; then
            ui_add "          $C_DIM$(ui_fit "$(gpu_driver_note "${GPU_FAMILY[i]}")" $((UI_WIDTH - 10)))$C_RESET"
        fi
    done
    UI_LINES+=("")
    ui_add "$_GRAPHICS_ASK"
}

# 0 when the NVIDIA GPU runs on NVIDIA's own driver
_nvidia_driver_bound() {
    ((NV_GPU >= 0)) && [[ "${GPU_DRIVER[NV_GPU]}" == nvidia ]]
}

# The package that installs the driver for this GPU
_nvidia_driver_pkg() {
    if is_fedora; then
        [[ "$NV_FAMILY" == open ]] && echo "akmod-nvidia (RPM Fusion)" || echo "akmod-nvidia-580xx (RPM Fusion)"
    else
        [[ "$NV_FAMILY" == open ]] && echo nvidia-open-dkms || echo "nvidia-580xx-dkms (AUR)"
    fi
}

# What comes with the driver, for the summary
_nvidia_driver_extras() {
    if is_fedora; then
        local extras="built by akmods"
        ((NV_MOK)) && extras+=", Secure Boot key for MOK Manager"
        echo "$extras"
    else
        echo "kernel headers, initramfs drop-in"
    fi
}

q_graphics() {
    # shellcheck disable=SC2034 # ASK_EXTRA is read by the ask_* functions this calls
    local ASK_EXTRA=_graphics_rows setup options=()
    setup="$(gpu_setup_label)"
    case "$NV_ACTION" in
    install | replace | ok)
        local driver
        case "$NV_ACTION" in
        install) driver="install $(_nvidia_driver_pkg)" ;;
        replace) driver="switch to $(_nvidia_driver_pkg)" ;;
        ok) driver="$NV_CURRENT is installed: check it" ;;
        esac
        _GRAPHICS_ASK="NVIDIA driver and environment variables for Hyprland and UWSM?"
        options+=("driver|Driver + environment|$driver|1")
        if ! nv_multilib_on; then
            if is_fedora; then
                options+=("driver+multilib|Driver + 32-bit|also the i686 libraries (Steam, Wine)")
            else
                options+=("driver+multilib|Driver + 32-bit|also enables multilib (Steam, Wine)")
            fi
        fi
        options+=("env|Environment only|the driver is set up another way" "none|Nothing|")
        ;;
    unsupported)
        _GRAPHICS_ASK="NVIDIA environment variables for Hyprland and UWSM?"
        options+=("none|No|nouveau drives this GPU|1" "env|Yes|only with a driver you set up yourself")
        ;;
    atomic)
        # Fedora Atomic: the driver comes with the image, lyne only sets the variables
        _GRAPHICS_ASK="NVIDIA environment variables for Hyprland and UWSM?"
        if _nvidia_driver_bound; then
            options+=("env|Yes|the NVIDIA driver is loaded|1" "none|No|")
        else
            options+=("none|No|use your image's NVIDIA variant first|1" "env|Yes|only once the NVIDIA driver is set up")
        fi
        ;;
    *)
        _GRAPHICS_ASK="NVIDIA environment variables for Hyprland and UWSM?"
        options+=("env|Yes|for an NVIDIA GPU not listed here" "none|No|no NVIDIA GPU was found|1")
        ;;
    esac
    ask_single nvidia "Graphics" "${setup^}." "${options[@]}"
}

# "Intel renders, then NVIDIA"
_gpu_order_label() {
    local spec=$1 pci i names=()
    [[ "$spec" == auto ]] && { echo "automatic"; return; }
    while read -r pci; do
        i="$(_gpu_index_of_pci "$pci")" && names+=("${GPU_BRAND[i]}")
    done < <(gpu_order_resolve "$spec" 2>/dev/null)
    local label="${names[0]} renders"
    ((${#names[@]} > 1)) && label+=", then ${names[*]:1}"
    echo "$label"
}

# Only where SDDM is the display manager: it would not show otherwise, and
# switching display managers is left to the user (lyne sddm install later)
_sddm_offered() {
    [[ "$(sddm_dm)" == sddm ]]
}

# How lyne-sddm gets installed here (lib/sddm.sh)
_sddm_how() {
    if [[ "$(lyne_distro)" == fedora ]]; then
        echo "lyne-sddm's install.sh from GitHub"
    else
        echo "built from GitHub with makepkg"
    fi
}

q_sddm() {
    _sddm_offered || return 3
    ask_single sddm "Login screen" \
        "SDDM starts your session. lyne-sddm is a login screen in the same style as the lock screen, following the theme." \
        "yes|Install lyne-sddm|$(_sddm_how), selected for the next login|1" \
        "no|Keep the current one|lyne sddm install adds it later"
}

q_reboot() {
    ask_single reboot "Reboot when it's done?" \
        "Hyprland needs a new session. The reboot waits $REBOOT_SECONDS seconds (any key cancels it) and never happens after a failure." \
        "yes|Reboot|after a $REBOOT_SECONDS second countdown|1" \
        "no|Don't reboot|reboot or log out yourself later"
}

# The packages linked for the categories chosen, one per line
review_stow_packages() {
    local -a chosen
    read -ra chosen <<<"${ANSWERS[categories]}"
    (source "$SETUP_DIR/stow.sh" && stow_packages "${chosen[@]}")
}

# Every target that goes to the backup, then where to:
# "~/.zshrc, ~/.config/nvim\nto ~/.lyne-dots-backup/<date>"
backup_summary() {
    local -a paths=() packages
    local target
    mapfile -t packages < <(review_stow_packages)
    while IFS= read -r target; do
        [[ -n "$target" ]] && paths+=("${target/#$HOME/\~}")
    done < <(source "$SETUP_DIR/stow.sh" && stow_existing_targets "${packages[@]}")
    ((${#paths[@]} == 0)) && return
    local shown
    shown="$(printf '%s, ' "${paths[@]}")"
    printf '%s\nto %s' "${shown%, }" "${LYNE_BACKUP_DIR/#$HOME/\~}"
}

# The review screen's rows ("Key|value"), also written to the log
REVIEW_ROWS=()
review_rows() {
    local -a rows=() packages
    local categories=${ANSWERS[categories]}
    rows+=("Packages|${categories:-none, only the dotfiles}")
    mapfile -t packages < <(review_stow_packages)
    local links
    links="$(printf '%s, ' "${packages[@]}")"
    rows+=("Links|${links%, }")
    local backup
    backup="$(backup_summary)"
    rows+=("Backup|${backup:-nothing to move}")
    rows+=("Graphics|$(gpu_summary)")
    case "${ANSWERS[nvidia]}" in
    driver*)
        local driver="$(_nvidia_driver_pkg), $(_nvidia_driver_extras)"
        [[ "$NV_ACTION" == replace ]] && driver="replaces $NV_CURRENT with $driver"
        [[ "$NV_ACTION" == ok ]] && driver="check $NV_CURRENT ($(_nvidia_driver_extras))"
        if [[ "${ANSWERS[nvidia]}" == driver+multilib ]]; then
            is_fedora && driver+=", 32-bit" || driver+=", multilib"
        fi
        rows+=("NVIDIA|$driver; environment")
        ;;
    env) rows+=("NVIDIA|environment variables only") ;;
    *) rows+=("NVIDIA|no") ;;
    esac
    if gpu_multi; then
        rows+=("GPU order|$(_gpu_order_label "${ANSWERS[gpu_order]:-auto}") (/dev/dri links by PCI)")
    fi
    if [[ " $categories " == *" terminal "* && "$SHELL" != *zsh* ]]; then
        rows+=("Shell|Zsh becomes the default shell")
    fi
    [[ "${ANSWERS[sddm]:-no}" == yes ]] && rows+=("Login screen|lyne-sddm, $([[ "$(lyne_distro)" == fedora ]] && echo "its install.sh" || echo "built with makepkg")")
    if [[ "${ANSWERS[reboot]}" == yes ]]; then
        rows+=("Reboot|after a $REBOOT_SECONDS second countdown")
    else
        rows+=("Reboot|no")
    fi
    local log="${XDG_CACHE_HOME:-$HOME/.cache}/lyne/install-$STAMP.log"
    rows+=("Log|${log/#$HOME/\~}")
    [[ -n "${LYNE_DRY_RUN:-}" ]] && rows+=("Dry run|HOME is ${LYNE_DRY_HOME}")
    REVIEW_ROWS=("${rows[@]}")
}

q_review() {
    review_rows
    ask_review "Ready to install" \
        "Nothing else is asked after this: the sudo password comes next, then everything runs on its own." \
        "${REVIEW_ROWS[@]}"
}

QUESTIONS=(q_categories q_graphics q_sddm q_reboot q_review)

# Answers not in an --answers file
answer_defaults() {
    if [[ ! -v "ANSWERS[categories]" ]]; then
        local opt
        ANSWERS[categories]=""
        for opt in "${CATEGORY_OPTIONS[@]}"; do
            ANSWERS[categories]+="${opt%%|*} "
        done
    fi
    # nvidia=driver|driver+multilib|env|none; nvidia_env=yes|no (the step 2
    # answer) still means env or none; multilib=yes adds it to the driver
    if [[ ! -v "ANSWERS[nvidia]" ]]; then
        if [[ -v "ANSWERS[nvidia_env]" ]]; then
            [[ "${ANSWERS[nvidia_env]}" == yes ]] && ANSWERS[nvidia]="env" || ANSWERS[nvidia]=none
        else
            case "$NV_ACTION" in
            install | replace | ok) ANSWERS[nvidia]=driver ;;
            atomic)
                ANSWERS[nvidia]=none
                _nvidia_driver_bound && ANSWERS[nvidia]="env"
                ;;
            *) ANSWERS[nvidia]=none ;;
            esac
        fi
    fi
    if [[ "${ANSWERS[nvidia]}" == driver && "${ANSWERS[multilib]:-}" == yes ]]; then
        ANSWERS[nvidia]="driver+multilib"
    fi
    # GPU order: automatic (the GPU with the built-in screen renders) unless
    # an answers file sets one. Not asked: NVIDIA first on a laptop leaves it
    # without a desktop away from the external monitor (Hyprland 0.57);
    # Settings › Graphics and lyne gpu order change it later
    [[ -v "ANSWERS[gpu_order]" ]] || ANSWERS[gpu_order]=auto
    # Only a GPU with a driver can get one
    if [[ "${ANSWERS[nvidia]}" == driver* ]]; then
        case "$NV_ACTION" in
        install | replace | ok) ;;
        *) ANSWERS[nvidia]=none ;;
        esac
    fi
    [[ -v "ANSWERS[reboot]" ]] || ANSWERS[reboot]=no
    # lyne-sddm only where it's offered, unless a file says no
    if _sddm_offered; then
        [[ -v "ANSWERS[sddm]" ]] || ANSWERS[sddm]=yes
    else
        ANSWERS[sddm]=no
    fi
}

# =============================================================================
# Summary and reboot
# =============================================================================
show_summary() {
    local i mark
    echo ""
    if ((RUN_CANCELLED)); then
        log_warn "Installation cancelled."
    elif ((RUN_ABORTED)); then
        log_header "Installation stopped"
    elif run_ok; then
        log_header "Installation Complete!"
    else
        log_header "Installation finished with problems"
    fi

    for i in "${!STEP_FNS[@]}"; do
        # shellcheck disable=SC2153 # the G_* glyphs come from .install/lib/ui.sh
        case ${STEP_STATUS[i]} in
        ok) mark="$C_OK$G_OK" ;;
        warn) mark="$C_WARN$G_WARN" ;;
        fail) mark="$C_FAIL$G_FAIL" ;;
        *) mark="$C_DIM$G_SKIP" ;;
        esac
        printf '  %s%s %s' "$mark" "$C_RESET" "${STEP_LABELS[i]}"
        [[ -n "${STEP_NOTES[i]}" ]] && printf '  %s%s%s' "$C_DIM" "${STEP_NOTES[i]}" "$C_RESET"
        printf '\n'
    done
    echo ""
    echo "  Took $(_run_clock "$RUN_SECONDS"). Full output: ${LOG_FILE/#$HOME/\~}"
    if [[ -d "$LYNE_BACKUP_DIR" ]]; then
        echo "  Your previous files are in ${LYNE_BACKUP_DIR/#$HOME/\~}"
    fi
    [[ -n "${LYNE_DRY_RUN:-}" ]] && echo "  Dry run: the files written are in $LYNE_DRY_HOME"

    if ((RUN_CANCELLED || RUN_ABORTED)); then
        echo ""
        echo "  The steps marked $G_SKIP didn't run. Run ./install.sh again to finish."
        echo ""
        return
    fi

    echo ""
    echo -e "${C_WARN}Next steps:${C_RESET}"
    echo "  1. Log out and select 'Hyprland (uwsm)' in your display manager"
    echo "  2. Or start manually with: uwsm start hyprland-uwsm.desktop"
    echo ""
    echo "  3. Set up your monitors in Settings › Hyprland › Monitors"
    echo "  4. Each monitor gets its own workspaces automatically"
    echo ""

    if has_category terminal; then
        echo "  5. In tmux, use prefix + I to install plugins"
    fi

    local hypr_old
    if hypr_old="$(hyprland_too_old)"; then
        echo ""
        echo -e "${C_WARN}Hyprland:${C_RESET}"
        echo "  - ${hypr_old% *} is installed, this config needs ${hypr_old#* } or newer:"
        echo "    update it before logging in ($(hypr_upgrade_hint))"
    fi

    # Packages Fedora has none of (none in fedora.map): their hints, the
    # install still ok
    local by_hand category
    by_hand="$(for category in "${CATEGORIES[@]}"; do by_hand_packages "$category"; done)"
    if [[ -n "$by_hand" ]]; then
        echo ""
        echo -e "${C_WARN}Install by hand:${C_RESET}"
        local line
        while IFS= read -r line; do echo "  - $line"; done <<<"$by_hand"
    fi

    if gpu_multi; then
        echo ""
        echo -e "${C_WARN}GPUs:${C_RESET}"
        echo "  - Links and order: lyne gpu (lyne gpu order changes which GPU renders)"
    fi

    if [[ "$LYNE_NVIDIA_ENV" == yes ]]; then
        echo ""
        echo -e "${C_WARN}NVIDIA:${C_RESET}"
        if [[ "${ANSWERS[nvidia]}" == driver* ]]; then
            local steps
            steps="$(nvidia_reboot_steps)"
            if [[ -n "$steps" ]]; then
                while IFS= read -r line; do echo "  $line"; done <<<"$steps"
            else
                echo "  - After the reboot, check the driver with: lyne nvidia"
            fi
        fi
        echo "  - Review ~/.config/hypr/local/extra_environment.lua"
    fi

    echo ""
    log_info "Enjoy your new setup!"
    echo ""
}

# The reboot chosen in the questionnaire: a countdown any key cancels, and
# only after a clean install
reboot_countdown() {
    [[ "${ANSWERS[reboot]}" == yes ]] || {
        log_info "Remember to reboot the system to apply all changes."
        return
    }
    if ! run_ok; then
        log_warn "Not rebooting: some steps failed (see the log). Reboot when they're fixed."
        return
    fi

    local left key
    # Keys pressed during the install would cancel it at once
    while IFS= read -rsn1 -t 0.01 key </dev/tty 2>/dev/null; do :; done
    for ((left = REBOOT_SECONDS; left > 0; left--)); do
        printf '\r%sRebooting in %2d s%s %s press any key to cancel ' "$C_WARN" "$left" "$C_RESET" "$G_DOT"
        if IFS= read -rsn1 -t 1 key </dev/tty 2>/dev/null; then
            printf '\n'
            log_info "Reboot cancelled. Remember to reboot to apply all changes."
            return
        fi
    done
    printf '\n'
    log_info "Rebooting..."
    sudo reboot
}

# =============================================================================
# Main
# =============================================================================
cleanup() {
    ui_leave
    run_sudo_stop
    [[ -n "${RUN_STATE:-}" ]] && rm -f "$RUN_STATE"
}

main() {
    check_not_root

    STAMP="$(date +%Y%m%d-%H%M%S)"
    export LYNE_BACKUP_DIR="$HOME/.lyne-dots-backup/$STAMP"
    # The GPUs, for the Graphics question and the log
    source "$DOTFILES_DIR/.data/lyne-cli/lib/gpus.sh"
    source "$DOTFILES_DIR/.data/lyne-cli/lib/nvidia.sh"
    source "$DOTFILES_DIR/.data/lyne-cli/lib/gpu-order.sh"
    gpu_detect
    gpu_links
    nvidia_plan 0
    # sddm_dm, for the Login screen question
    source "$DOTFILES_DIR/.data/lyne-cli/lib/sddm.sh"

    ui_setup
    # Plain summary when the output goes to a file
    [[ -t 1 ]] || C_RESET="" C_DIM="" C_OK="" C_WARN="" C_FAIL=""
    trap cleanup EXIT

    # FIRST: every question (nothing is installed before the review)
    if [[ -n "$ANSWERS_FILE" ]]; then
        ask_load "$ANSWERS_FILE"
        answer_defaults
    else
        if [[ ! -t 0 || ! -t 1 ]]; then
            log_error "The installer needs a terminal (or answers from a file: --answers FILE)."
            exit 1
        fi
        trap 'ui_leave; echo; log_info "Installation cancelled."; exit 130' INT TERM
        ui_enter
        if ! ask_run "${QUESTIONS[@]}"; then
            ui_leave
            log_info "Installation cancelled."
            exit 0
        fi
        ui_leave
    fi

    read -ra CATEGORIES <<<"${ANSWERS[categories]}"
    LYNE_NVIDIA_ENV=no
    [[ "${ANSWERS[nvidia]}" == none ]] || LYNE_NVIDIA_ENV=yes
    export LYNE_NVIDIA_ENV

    # sudo once, kept alive until the end
    log_step "The installation needs your sudo password (asked only now)."
    if ! run_sudo_start; then
        log_error "sudo failed; nothing was installed."
        exit 1
    fi

    run_log_init "$STAMP"
    {
        echo "lyne-dots install $(date -Iseconds)"
        echo "dotfiles: $DOTFILES_DIR ($(git -C "$DOTFILES_DIR" rev-parse --short HEAD 2>/dev/null))"
        local key
        for key in "${!ANSWERS[@]}"; do echo "answer $key=${ANSWERS[$key]}"; done
        [[ -n "${LYNE_DRY_RUN:-}" ]] && echo "dry run, HOME=$HOME"
        echo ""
        local row
        review_rows
        for row in "${REVIEW_ROWS[@]}"; do
            echo "review ${row%%|*}: ${row#*|}" | sed '2,$s/^/  /'
        done
        echo ""
        gpu_status
    } >>"$LOG_FILE"

    plan_steps

    trap run_cancel INT TERM
    if [[ -t 1 ]]; then
        ui_enter
        ui_keys_off
        run_steps
        ui_leave
    else
        RUN_PLAIN=1 run_steps
    fi
    trap - INT TERM

    show_summary
    ((RUN_CANCELLED)) && exit 130
    ((RUN_ABORTED)) && exit 1
    reboot_countdown
    run_ok
}

usage() {
    echo "Usage: ./install.sh [options]"
    echo ""
    echo "Options:"
    echo "  --help, -h        Show this help"
    echo "  --stow-only       Only link the dotfiles again: the packages linked before"
    echo "                    (existing files go to a backup)"
    echo "  --setup-only      Only run Hyprland setup"
    echo "  --packages PKG    Install only the specified category"
    echo "  --answers FILE    Take the answers from FILE (id=value lines) instead of"
    echo "                    asking: categories=core terminal ...,"
    echo "                    nvidia=driver|env|none (default: the driver when the GPU"
    echo "                    found has one), multilib=yes (lib32 driver),"
    echo "                    gpu_order=igpu|dgpu|auto (hybrid machines), reboot=yes|no"
    echo "  --dry-run         Change nothing: a throwaway HOME and stand-ins for sudo,"
    echo "                    pacman -S, yay, dnf install, flatpak, stow, systemctl..."
    echo "                    (LYNE_DRY_HOME=dir reuses one)"
    echo ""
    echo "Available categories:"
    echo "  core, terminal, editor, apps, utils, fonts, quickshell, theming, nvidia"
}

# =============================================================================
# Command line arguments
# =============================================================================
MODE=install
ANSWERS_FILE=""
PACKAGE_CATEGORY=""
while (($#)); do
    case "$1" in
    --help | -h)
        usage
        exit 0
        ;;
    --stow-only) MODE=stow ;;
    --setup-only) MODE=setup ;;
    --packages)
        MODE=packages
        PACKAGE_CATEGORY="${2:-}"
        [[ $# -gt 1 ]] && shift
        ;;
    --answers)
        ANSWERS_FILE="${2:-}"
        if [[ ! -f "$ANSWERS_FILE" ]]; then
            log_error "Answers file not found: $ANSWERS_FILE"
            exit 1
        fi
        ANSWERS_FILE="$(realpath "$ANSWERS_FILE")"
        shift
        ;;
    --dry-run) DRY_RUN=1 ;;
    *)
        log_error "Unknown option: $1"
        usage
        exit 1
        ;;
    esac
    shift
done

check_supported
[[ -n "${DRY_RUN:-}" ]] && run_dry_setup

case "$MODE" in
stow)
    if is_fedora; then
        lyne_pkg_install stow || exit 1
    else
        sudo pacman -S --needed --noconfirm stow
    fi
    source "$SETUP_DIR/stow.sh"
    # The packages linked before (lyne link adds others)
    mapfile -t STOW_LIST < <(stow_default_packages)
    run_stow_main "${STOW_LIST[@]}" || exit 1
    stow_record "${STOW_LIST[@]}" || true
    ;;
setup)
    source "$SETUP_DIR/hyprland.sh"
    run_hyprland_main
    ;;
packages)
    if [[ -z "$PACKAGE_CATEGORY" ]]; then
        log_error "Please specify a category!"
        exit 1
    fi
    RUN_STATE="$(mktemp)"
    step_connection || exit 1
    is_fedora || step_aur_helper || exit 1
    source "$RUN_STATE"
    rm -f "$RUN_STATE"
    if [[ "$PACKAGE_CATEGORY" == nvidia ]]; then
        # The driver for the GPU found (like lyne nvidia install, no questions)
        sudo -v || exit 1
        step_nvidia 0
    else
        install_packages "$PACKAGE_CATEGORY"
    fi
    ;;
*)
    main
    ;;
esac
