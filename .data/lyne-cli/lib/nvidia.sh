#!/bin/bash
# =============================================================================
# nvidia.sh - NVIDIA driver: what's installed, what should be, and applying it
# =============================================================================
# Follows the Arch wiki (NVIDIA, NVIDIA/Tips and tricks) as of the 590+
# drivers:
#   Turing and newer    nvidia-open-dkms + nvidia-utils (extra)
#   Maxwell to Volta    nvidia-580xx-dkms + nvidia-580xx-utils (AUR)
#   Kepler and older    nothing: nouveau (no driver worth using on Wayland)
# plus the headers of every installed kernel (DKMS builds for each),
# libva-nvidia-driver, nvidia-prime on hybrid machines and, with multilib,
# the lib32 utils. modeset and fbdev are on by default. The 595+ drivers keep
# video memory across suspend with kernel notifiers, so the
# nvidia-suspend/hibernate/resume services are only enabled for 580xx.
#
# The initramfs gets a drop-in (/etc/mkinitcpio.conf.d/lyne-nvidia.conf)
# instead of edits to mkinitcpio.conf: it drops the kms hook, which would put
# nouveau in the initramfs, and loads the integrated GPU's driver early in
# its place. The NVIDIA modules are NOT loaded early: that breaks
# hibernation. Deleting the file and running `mkinitcpio -P` undoes it.
#
#   nvidia_plan [multilib]  fills the NV_* values below (multilib: 1 = enable
#                           the repo for the lib32 packages when it's off)
#   nvidia_plan_lines       the changes, one per line (review, lyne nvidia)
#   nvidia_apply            makes them (needs sudo; AUR_HELPER for 580xx)
#   nvidia_status           readable state with what's off (lyne nvidia)
#   nvidia_reboot_steps     what to do after apply, numbered (Fedora: the
#                           MOK Manager screens when a key waits for them)
#
# Fedora (distro.sh) follows RPM Fusion's NVIDIA howto instead:
#   Turing and newer    akmod-nvidia (it builds the open modules there)
#   Maxwell to Volta    akmod-nvidia-580xx
#   Kepler and older    nothing: nouveau
# plus xorg-x11-drv-nvidia-cuda (nvidia-smi, CUDA), libva-nvidia-driver and,
# for 32-bit (Steam, Wine), the .i686 libraries: no repo to turn on. RPM
# Fusion free and nonfree get enabled (the driver is nonfree), the packages
# blacklist nouveau and rebuild the initramfs themselves (no drop-in), and
# their suspend services stay as RPM Fusion sets them. akmods builds the
# module; lyne waits for it, since a reboot before it's built leaves nouveau.
# With Secure Boot on, akmods signs it with its own key, which MOK Manager
# enrolls at the next boot (password NV_MOK_PASSWORD). Flatpak apps get the
# GL extension of the installed driver's version, and hybrid machines a
# ~/.local/bin/prime-run (Fedora has no nvidia-prime). Fedora Atomic
# (rpm-ostree) is left alone: NV_ACTION=atomic.
#
# LYNE_PACMAN_CONF, LYNE_MKINITCPIO_CONF, LYNE_MKINITCPIO_DIR,
# LYNE_MODULES_DIR, LYNE_AKMODS_KEY, LYNE_PROC_CMDLINE,
# LYNE_OSTREE_BOOTED and LYNE_PRIME_PATH point it at test files.
# Usage: source gpus.sh and log.sh, then this file
# =============================================================================

# Where this file is, without dirname
_LYNE_NV_LIB="${BASH_SOURCE[0]%/*}"
[[ "$_LYNE_NV_LIB" != "${BASH_SOURCE[0]}" ]] || _LYNE_NV_LIB=.
# shellcheck source=pkg.sh
source "$_LYNE_NV_LIB/pkg.sh"

NV_PACMAN_CONF="${LYNE_PACMAN_CONF:-/etc/pacman.conf}"
NV_MKINITCPIO_CONF="${LYNE_MKINITCPIO_CONF:-/etc/mkinitcpio.conf}"
NV_MKINITCPIO_DIR="${LYNE_MKINITCPIO_DIR:-/etc/mkinitcpio.conf.d}"
NV_DROPIN="$NV_MKINITCPIO_DIR/lyne-nvidia.conf"
NV_MODULES_DIR="${LYNE_MODULES_DIR:-/usr/lib/modules}"

# Kernel module packages of each branch (old names included: they're what an
# older install may have)
NV_MODULE_PKGS=(nvidia-open-dkms nvidia-open nvidia-open-lts nvidia-dkms nvidia nvidia-lts
    nvidia-580xx-dkms nvidia-470xx-dkms nvidia-390xx-dkms)
NV_SUSPEND_UNITS=(nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service)

# Fedora: the akmod of each branch, the akmods key, the boot
NV_FEDORA_AKMODS=(akmod-nvidia akmod-nvidia-open akmod-nvidia-580xx akmod-nvidia-470xx akmod-nvidia-390xx)
NV_AKMODS_KEY="${LYNE_AKMODS_KEY:-/etc/pki/akmods/certs/public_key.der}"
NV_PROC_CMDLINE="${LYNE_PROC_CMDLINE:-/proc/cmdline}"
NV_OSTREE_BOOTED="${LYNE_OSTREE_BOOTED:-/run/ostree-booted}"
# The one-time password MOK Manager asks for at the next boot to enroll the
# akmods key. Not a secret: it only confirms, at the machine's keyboard, an
# enrollment root already asked for
NV_MOK_PASSWORD="lyne-dots"

_nv_fedora() { [[ "$(lyne_distro)" == fedora ]]; }

_nv_branch_of() {
    case "$1" in
    *580xx*) echo 580xx ;;
    *470xx*) echo 470xx ;;
    *390xx*) echo 390xx ;;
    *) echo open ;;
    esac
}

# Everything of a branch that goes when switching to another one
_nv_branch_pkgs() {
    case "$1" in
    open) echo "${NV_MODULE_PKGS[*]:0:6} nvidia-utils lib32-nvidia-utils opencl-nvidia lib32-opencl-nvidia nvidia-settings" ;;
    *) echo "nvidia-$1-dkms nvidia-$1-utils lib32-nvidia-$1-utils opencl-nvidia-$1 lib32-opencl-nvidia-$1 nvidia-$1-settings" ;;
    esac
}

_nv_installed() {
    if _nv_fedora; then rpm -q "$1" &>/dev/null; else pacman -Qq "$1" &>/dev/null; fi
}

_nv_version() {
    if _nv_fedora; then
        rpm -q --qf '%{VERSION}-%{RELEASE}' "$1" 2>/dev/null
    else
        pacman -Q "$1" 2>/dev/null | awk '{ print $2 }'
    fi
}

# Fedora names: "" for the current branch, -580xx for the legacy ones
_nv_fedora_suffix() { [[ "$1" == open ]] || echo "-$1"; }

# Everything of a Fedora branch that goes when switching to another one
_nv_fedora_branch_pkgs() {
    local s
    s="$(_nv_fedora_suffix "$1")"
    [[ "$1" == open ]] && echo akmod-nvidia-open
    echo "akmod-nvidia$s xorg-x11-drv-nvidia$s xorg-x11-drv-nvidia$s-libs xorg-x11-drv-nvidia$s-cuda xorg-x11-drv-nvidia$s-cuda-libs nvidia-settings$s"
}

# Fedora kernels (the folders with a vmlinuz), oldest first
_nv_fedora_kernels() {
    local f
    for f in "$NV_MODULES_DIR"/*/vmlinuz; do
        [[ -e "$f" ]] || continue
        f=${f%/vmlinuz}
        echo "${f##*/}"
    done | sort -V
}

# 0 when akmods built the driver for that kernel
_nv_kernel_has_module() { compgen -G "$NV_MODULES_DIR/$1/extra/nvidia/nvidia.ko*" >/dev/null; }

# Secure Boot from its EFI variable (the last byte is 1 when on): no mokutil
# needed, which a fresh system may not have yet
_nv_secure_boot() {
    local var
    var="$(compgen -G "$GPU_SYSFS/firmware/efi/efivars/SecureBoot-*" | head -n1)"
    [[ -n "$var" ]] && [[ "$(od -An -tu1 "$var" 2>/dev/null | awk '{ print $NF }')" == 1 ]]
}

# 0 when an akmods key waits for MOK Manager (asked for, not rebooted yet)
_nv_mok_pending() { mokutil --list-new 2>/dev/null | grep -q 'akmods@'; }

# A prime-run already on the PATH (the user's own): lyne adds none.
# LYNE_PRIME_PATH replaces the PATH it's looked up in (tests: an Arch host
# with nvidia-prime has /usr/bin/prime-run)
_nv_has_prime_run() {
    local PATH="${LYNE_PRIME_PATH:-$PATH}"
    command -v prime-run &>/dev/null
}

_nv_loaded() { [[ -r "$GPU_SYSFS/module/nvidia/version" ]] && cat "$GPU_SYSFS/module/nvidia/version"; }

# The Flatpak GL extension for the installed driver (Fedora), from the RPM's
# version: what runs may still be the older one until the reboot
_nv_flatpak_ext() {
    local v
    v="$(rpm -q --qf '%{VERSION}' "xorg-x11-drv-nvidia$(_nv_fedora_suffix "$NV_FAMILY")-libs.x86_64" 2>/dev/null)" || return 1
    [[ "$v" =~ ^[0-9]+(\.[0-9]+)+$ ]] || return 1
    echo "org.freedesktop.Platform.GL.nvidia-${v//./-}//1.4"
}

# Presets that pass their own config (-c) make mkinitcpio skip the drop-ins
nv_presets_skipping_dropins() {
    grep -lE '^[[:space:]]*[A-Za-z_]*_config=' "${LYNE_MKINITCPIO_PRESETS:-/etc/mkinitcpio.d}"/*.preset 2>/dev/null
}

# 32-bit: the multilib repo on Arch, the .i686 libraries of a branch on
# Fedora (no repo to turn on there)
nv_multilib_on() {
    if _nv_fedora; then
        local s
        for s in "" -580xx -470xx -390xx; do
            rpm -q "xorg-x11-drv-nvidia$s-libs.i686" &>/dev/null && return 0
        done
        return 1
    fi
    grep -qE '^\[multilib\]' "$NV_PACMAN_CONF" 2>/dev/null
}

# Kernel packages, from the pkgbase file each one installs
nv_kernels() {
    local f
    for f in "$NV_MODULES_DIR"/*/pkgbase; do
        [[ -r "$f" ]] && cat "$f"
    done | sort -u
}

# The drop-in for the initramfs (igpu module or "")
_nv_dropin_content() {
    cat <<'EOF'
# NVIDIA driver, managed by lyne-dots (lyne nvidia). Deleting this file and
# running `sudo mkinitcpio -P` undoes it.

# Without the kms hook the initramfs doesn't carry nouveau
_lyne_hooks=()
for _lyne_hook in "${HOOKS[@]}"; do
    [[ "$_lyne_hook" == kms ]] || _lyne_hooks+=("$_lyne_hook")
done
HOOKS=("${_lyne_hooks[@]}")
unset _lyne_hooks _lyne_hook
EOF
    if [[ -n "$1" ]]; then
        printf '\n# The integrated GPU still starts early (the kms hook did that). The\n'
        printf '# NVIDIA modules are left out on purpose: loading them early breaks\n'
        printf '# hibernation\nMODULES+=(%s)\n' "$1"
    fi
}

nvidia_plan() {
    local want_multilib=${1:-0} i
    NV_ACTION=none NV_GPU=-1 NV_FAMILY="" NV_ARCH="" NV_CURRENT="" NV_CURRENT_BRANCH=""
    NV_REMOVE=() NV_REPO=() NV_AUR=() NV_HEADERS=() NV_SERVICES=()
    NV_MULTILIB=0 NV_ENABLE_MULTILIB=0 NV_IGPU_MODULE="" NV_DROPIN_CHANGE=0
    NV_RPMFUSION=0 NV_MOK=0 NV_BUILD=0 NV_FLATPAK=0 NV_PRIME=0

    ((GPU_NVIDIA >= 0)) || return 0
    NV_GPU=$GPU_NVIDIA
    NV_FAMILY=${GPU_FAMILY[NV_GPU]} NV_ARCH=${GPU_ARCH[NV_GPU]}
    if _nv_fedora; then
        _nv_plan_fedora "$want_multilib"
        return 0
    fi

    local pkg
    for pkg in "${NV_MODULE_PKGS[@]}"; do
        if _nv_installed "$pkg"; then
            NV_CURRENT=$pkg NV_CURRENT_BRANCH="$(_nv_branch_of "$pkg")"
            break
        fi
    done

    case "$NV_FAMILY" in
    open | 580xx) ;;
    *)
        NV_ACTION=unsupported
        return 0
        ;;
    esac

    if [[ -z "$NV_CURRENT" ]]; then
        NV_ACTION=install
    elif [[ "$NV_CURRENT_BRANCH" == "$NV_FAMILY" ]]; then
        NV_ACTION=ok
    else
        NV_ACTION=replace
        for pkg in $(_nv_branch_pkgs "$NV_CURRENT_BRANCH"); do
            _nv_installed "$pkg" && NV_REMOVE+=("$pkg")
        done
    fi

    nv_multilib_on && NV_MULTILIB=1
    if ((!NV_MULTILIB && want_multilib)); then
        NV_ENABLE_MULTILIB=1 NV_MULTILIB=1
    fi

    local kernel
    while read -r kernel; do
        [[ -n "$kernel" ]] && NV_HEADERS+=("$kernel-headers")
    done < <(nv_kernels)

    NV_REPO=("${NV_HEADERS[@]}")
    if [[ "$NV_FAMILY" == open ]]; then
        NV_REPO+=(nvidia-open-dkms nvidia-utils)
        ((NV_MULTILIB)) && NV_REPO+=(lib32-nvidia-utils)
    else
        # dkms first: the AUR helper builds against the headers above
        NV_REPO+=(dkms)
        NV_AUR=(nvidia-580xx-dkms nvidia-580xx-utils)
        ((NV_MULTILIB)) && NV_AUR+=(lib32-nvidia-580xx-utils)
        NV_SERVICES=("${NV_SUSPEND_UNITS[@]}")
    fi
    NV_REPO+=(libva-nvidia-driver)
    ((GPU_HYBRID)) && NV_REPO+=(nvidia-prime)

    # The integrated GPU's driver (the one bound now, or its usual one)
    for ((i = 0; i < GPU_COUNT; i++)); do
        [[ "${GPU_KIND[i]}" == integrated ]] || continue
        NV_IGPU_MODULE=${GPU_DRIVER[i]}
        case "$NV_IGPU_MODULE" in
        i915 | xe | amdgpu | radeon) ;;
        *) [[ "${GPU_VENDOR[i]}" == amd ]] && NV_IGPU_MODULE=amdgpu || NV_IGPU_MODULE=i915 ;;
        esac
        break
    done
    if [[ "$(cat "$NV_DROPIN" 2>/dev/null)" != "$(_nv_dropin_content "$NV_IGPU_MODULE")" ]]; then
        NV_DROPIN_CHANGE=1
    fi
    return 0
}

_nv_plan_fedora() {
    local pkg s kernel ext
    if [[ -e "$NV_OSTREE_BOOTED" ]]; then
        NV_ACTION=atomic
        return 0
    fi
    for pkg in "${NV_FEDORA_AKMODS[@]}"; do
        if _nv_installed "$pkg"; then
            NV_CURRENT=$pkg NV_CURRENT_BRANCH="$(_nv_branch_of "$pkg")"
            break
        fi
    done
    case "$NV_FAMILY" in
    open | 580xx) ;;
    *)
        NV_ACTION=unsupported
        return 0
        ;;
    esac

    if [[ -z "$NV_CURRENT" ]]; then
        NV_ACTION=install
    elif [[ "$NV_CURRENT_BRANCH" == "$NV_FAMILY" ]]; then
        NV_ACTION=ok
    else
        NV_ACTION=replace
        for pkg in $(_nv_fedora_branch_pkgs "$NV_CURRENT_BRANCH"); do
            _nv_installed "$pkg" && NV_REMOVE+=("$pkg")
        done
    fi

    nv_multilib_on && NV_MULTILIB=1
    (($1)) && NV_MULTILIB=1
    s="$(_nv_fedora_suffix "$NV_FAMILY")"
    NV_REPO=("akmod-nvidia$s" "xorg-x11-drv-nvidia$s-cuda" libva-nvidia-driver)
    ((NV_MULTILIB)) && NV_REPO+=("xorg-x11-drv-nvidia$s-libs.i686" vulkan-loader.i686)
    _lyne_pkg_repo_enabled rpmfusion-nonfree || NV_RPMFUSION=1

    # Secure Boot: a loaded driver proves its key is enrolled; otherwise apply
    # checks the key (that needs root) unless one already waits for MOK Manager
    if _nv_secure_boot && [[ -z "$(_nv_loaded)" ]] && ! _nv_mok_pending; then
        NV_MOK=1
    fi
    # The newest kernel (the next boot's) without the driver, or a branch switch
    kernel="$(_nv_fedora_kernels | tail -n1)"
    if ((${#NV_REMOVE[@]})) || { [[ -n "$kernel" ]] && ! _nv_kernel_has_module "$kernel"; }; then
        NV_BUILD=1
    fi
    if command -v flatpak &>/dev/null; then
        if ((${#NV_REMOVE[@]})) || ! ext="$(_nv_flatpak_ext)" || ! flatpak info "$ext" &>/dev/null; then
            NV_FLATPAK=1
        fi
    fi
    ((GPU_HYBRID)) && ! _nv_has_prime_run && [[ ! -x "$HOME/.local/bin/prime-run" ]] && NV_PRIME=1
    return 0
}

# Packages of a list that aren't installed yet
_nv_missing() {
    local pkg
    for pkg in "$@"; do
        _nv_installed "$pkg" || echo "$pkg"
    done
}

nvidia_plan_lines() {
    local missing
    case "$NV_ACTION" in
    none)
        echo "No NVIDIA GPU."
        return
        ;;
    unsupported)
        echo "${GPU_NAME[NV_GPU]} ($NV_ARCH): $(gpu_driver_note "$NV_FAMILY")."
        return
        ;;
    atomic)
        echo "Fedora Atomic (rpm-ostree): lyne doesn't layer the driver. Use your image's NVIDIA variant, or rpmfusion.org/Howto/NVIDIA."
        return
        ;;
    esac
    ((NV_ENABLE_MULTILIB)) && echo "Enable the multilib repository in $NV_PACMAN_CONF (full sync: pacman -Syu)"
    ((NV_RPMFUSION)) && echo "Enable RPM Fusion free and nonfree (rpmfusion.org): the NVIDIA driver is nonfree"
    ((${#NV_REMOVE[@]})) && echo "Remove the $NV_CURRENT_BRANCH driver: ${NV_REMOVE[*]}"
    missing="$(_nv_missing "${NV_REPO[@]}" | xargs)"
    [[ -n "$missing" ]] && echo "Install: $missing"
    missing="$(_nv_missing "${NV_AUR[@]}" | xargs)"
    [[ -n "$missing" ]] && echo "Install from the AUR: $missing"
    ((NV_DROPIN_CHANGE)) && echo "Write $NV_DROPIN (no kms hook${NV_IGPU_MODULE:+, $NV_IGPU_MODULE early}) and rebuild the initramfs"
    ((${#NV_SERVICES[@]})) && echo "Enable ${NV_SERVICES[*]}"
    ((NV_MOK)) && echo "Secure Boot: enroll the akmods signing key unless it already is (at the next boot MOK Manager asks for the password $NV_MOK_PASSWORD)"
    ((NV_BUILD)) && echo "Build the driver with akmods and wait for it (a few minutes)"
    ((NV_FLATPAK)) && echo "Install the Flatpak graphics extension that matches the driver (Flathub)"
    ((NV_PRIME)) && echo "Add ~/.local/bin/prime-run: it starts one app on NVIDIA"
    if [[ "$NV_ACTION" == ok ]] && ! nvidia_plan_lines_changes; then
        echo "Nothing to change: $NV_CURRENT is set up."
    fi
}

# 0 when applying would change something
nvidia_plan_lines_changes() {
    ((NV_ENABLE_MULTILIB || ${#NV_REMOVE[@]} || NV_DROPIN_CHANGE)) && return 0
    ((NV_RPMFUSION || NV_MOK || NV_BUILD || NV_FLATPAK || NV_PRIME)) && return 0
    [[ -n "$(_nv_missing "${NV_REPO[@]}" "${NV_AUR[@]}")" ]] && return 0
    local unit
    for unit in "${NV_SERVICES[@]}"; do
        [[ "$(systemctl is-enabled "$unit" 2>/dev/null)" == enabled ]] || return 0
    done
    return 1
}

nvidia_apply() {
    case "$NV_ACTION" in
    none | unsupported)
        log_info "$(nvidia_plan_lines)"
        return 0
        ;;
    atomic)
        log_error "$(nvidia_plan_lines)"
        return 1
        ;;
    esac
    if _nv_fedora; then
        _nv_apply_fedora
        return
    fi
    local rebuild=0 missing

    if ((NV_ENABLE_MULTILIB)); then
        log_step "Enabling the multilib repository..."
        sudo sed -i '/^#[[:space:]]*\[multilib\]/{s/^#[[:space:]]*//;n;s/^#[[:space:]]*//}' "$NV_PACMAN_CONF" || return 1
        if ! grep -qE '^\[multilib\]' "$NV_PACMAN_CONF" && [[ -z "${LYNE_DRY_RUN:-}" ]]; then
            log_error "Could not enable multilib in $NV_PACMAN_CONF"
            return 1
        fi
        # A sync without the upgrade would leave a partial upgrade
        sudo pacman -Syu --noconfirm || return 1
    fi

    if ((${#NV_REMOVE[@]})); then
        log_step "Removing the $NV_CURRENT_BRANCH driver (${NV_REMOVE[*]})..."
        sudo pacman -Rdd --noconfirm "${NV_REMOVE[@]}" || return 1
        rebuild=1
    fi

    missing="$(_nv_missing "${NV_REPO[@]}" | xargs)"
    if [[ -n "$missing" ]]; then
        log_step "Installing $missing..."
        # shellcheck disable=SC2086
        sudo pacman -S --needed --noconfirm $missing || {
            log_error "Could not install the NVIDIA packages"
            return 1
        }
        rebuild=1
    fi

    missing="$(_nv_missing "${NV_AUR[@]}" | xargs)"
    if [[ -n "$missing" ]]; then
        if [[ -z "${AUR_HELPER:-}" ]]; then
            log_error "An AUR helper (yay or paru) is needed for $missing"
            return 1
        fi
        log_step "Installing $missing from the AUR..."
        # shellcheck disable=SC2086
        $AUR_HELPER -S --needed --noconfirm $missing || {
            log_error "Could not install $missing"
            return 1
        }
        rebuild=1
    fi

    if ((NV_DROPIN_CHANGE)); then
        log_step "Writing $NV_DROPIN..."
        sudo mkdir -p "$NV_MKINITCPIO_DIR" &&
            _nv_dropin_content "$NV_IGPU_MODULE" | sudo tee "$NV_DROPIN" >/dev/null || return 1
        rebuild=1
    fi

    if ((NV_DROPIN_CHANGE)); then
        local preset
        for preset in $(nv_presets_skipping_dropins); do
            log_warn "$preset sets its own config: mkinitcpio ignores $NV_DROPIN for it"
        done
    fi

    if ((rebuild)); then
        log_step "Rebuilding the initramfs..."
        sudo mkinitcpio -P || {
            log_error "mkinitcpio failed: check it before rebooting"
            return 1
        }
    fi

    if ((${#NV_SERVICES[@]})); then
        log_step "Enabling ${NV_SERVICES[*]}..."
        sudo systemctl enable "${NV_SERVICES[@]}" || log_warn "Could not enable the suspend services"
    fi

    if ((rebuild)); then
        log_info "NVIDIA driver set up. Reboot to load it."
    else
        log_info "NVIDIA driver already set up."
    fi
}

_nv_apply_fedora() {
    local missing kernel ext hashfile

    if ((NV_RPMFUSION)); then
        _lyne_pkg_rpmfusion_free_enable || return 1
        log_step "Enabling RPM Fusion nonfree (rpmfusion.org)..."
        sudo dnf install -y "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm" || {
            log_error "Could not enable RPM Fusion nonfree"
            return 1
        }
    fi

    # Secure Boot: the key exists and is enrolled before akmods signs with it
    if ((NV_MOK)); then
        log_step "Secure Boot: the akmods signing key..."
        if ! sudo dnf install -y akmods mokutil || ! sudo kmodgenca -a; then
            log_error "Could not create the akmods signing key"
            return 1
        fi
        if sudo mokutil --test-key "$NV_AKMODS_KEY" 2>/dev/null | grep -q 'already enrolled'; then
            log_info "The akmods key is already enrolled."
        else
            hashfile="$(mktemp)" || return 1
            mokutil --generate-hash="$NV_MOK_PASSWORD" >"$hashfile" &&
                sudo mokutil --import "$NV_AKMODS_KEY" --hash-file "$hashfile"
            local rc=$?
            rm -f "$hashfile"
            ((rc == 0)) || {
                log_error "Could not ask for the enrollment of the akmods key"
                return 1
            }
        fi
    fi

    missing="$(_nv_missing "${NV_REPO[@]}" | xargs)"
    if ((${#NV_REMOVE[@]})); then
        log_step "Switching from the $NV_CURRENT_BRANCH driver (${NV_REMOVE[*]}) to $missing..."
        # shellcheck disable=SC2086 # the names, split
        sudo dnf "do" -y --allowerasing --action=remove "${NV_REMOVE[@]}" --action=install $missing || {
            log_error "Could not switch the NVIDIA driver"
            return 1
        }
    elif [[ -n "$missing" ]]; then
        log_step "Installing $missing..."
        # shellcheck disable=SC2086
        sudo dnf install -y $missing || {
            log_error "Could not install the NVIDIA packages"
            return 1
        }
    fi

    # akmods also starts by itself after the install; it waits for that one
    kernel="$(_nv_fedora_kernels | tail -n1)"
    if [[ -n "$kernel" ]] && { ((NV_BUILD)) || ! _nv_kernel_has_module "$kernel"; }; then
        log_step "Building the NVIDIA driver for $kernel (akmods, a few minutes)..."
        # Waits for the build the install started; --force retries a failed one
        sudo akmods --kernels "$kernel"
        _nv_kernel_has_module "$kernel" || sudo akmods --force --kernels "$kernel"
        if ! _nv_kernel_has_module "$kernel" && [[ -z "${LYNE_DRY_RUN:-}" ]]; then
            log_error "akmods didn't build the driver for $kernel: don't reboot yet. Its log: /var/cache/akmods/nvidia/"
            return 1
        fi
    fi

    # Flathub can lag a new driver: that only warns
    if command -v flatpak &>/dev/null && ext="$(_nv_flatpak_ext)" && ! flatpak info "$ext" &>/dev/null; then
        log_step "Installing the Flatpak graphics extension $ext..."
        { _lyne_pkg_flathub_enable && flatpak --user install -y --noninteractive flathub "$ext"; } ||
            log_warn "Could not install $ext: Flatpak apps may not draw with NVIDIA. Try again later: lyne nvidia install"
    fi

    if ((NV_PRIME)); then
        _nv_prime_shim || log_warn "Could not write ~/.local/bin/prime-run"
    fi

    log_info "NVIDIA driver set up."
}

# ~/.local/bin/prime-run on Fedora (Arch's comes with nvidia-prime), unless
# that file is someone else's
_nv_prime_shim() {
    local shim="$HOME/.local/bin/prime-run"
    if [[ -e "$shim" ]] && ! grep -qs '^# Added by lyne' "$shim"; then
        return 0
    fi
    log_step "Adding $shim..."
    mkdir -p "${shim%/*}" &&
        cat >"$shim" <<'EOF' &&
#!/bin/sh
# Added by lyne (lib/nvidia.sh): starts one app on the NVIDIA GPU, like
# Arch's nvidia-prime (Fedora has no package for it)
__NV_PRIME_RENDER_OFFLOAD=1 __VK_LAYER_NV_optimus=NVIDIA_only __GLX_VENDOR_LIBRARY_NAME=nvidia exec "$@"
EOF
        chmod +x "$shim"
}

# What to do after nvidia_apply, one step per line (Fedora: MOK Manager
# when a key waits for it); nothing on Arch, whose apply says "reboot"
nvidia_reboot_steps() {
    _nv_fedora || return 0
    if _nv_mok_pending; then
        # MOK Manager waits about 10 s for a key, then boots on and drops the
        # request (shim's timeout)
        echo "1. Reboot and stay at the keyboard. A blue MOK Manager screen opens before Fedora starts: press a key within 10 seconds, or it boots on without the key (lyne nvidia install asks again)."
        echo "2. Choose Enroll MOK, then Continue, then Yes."
        echo "3. Type the password $NV_MOK_PASSWORD (nothing shows while you type), then choose Reboot."
        echo "4. Run lyne nvidia: it shows the driver as loaded."
    else
        echo "1. Reboot."
        echo "2. Run lyne nvidia: it shows the driver as loaded."
    fi
}

_nv_status_fedora() {
    local notes=() loaded kernel newest built=() s
    loaded="$(_nv_loaded)"
    s="$(_nv_fedora_suffix "$NV_FAMILY")"
    local driver="none (nouveau)"
    [[ -n "$NV_CURRENT" ]] && driver="$NV_CURRENT $(_nv_version "$NV_CURRENT")"
    printf '  %-10s %s%s\n' Driver "$driver" "${loaded:+, loaded $loaded}"
    printf '  %-10s %s\n' "In use" "${GPU_DRIVER[NV_GPU]:-nothing}"

    newest="$(_nv_fedora_kernels | tail -n1)"
    while read -r kernel; do
        [[ -z "$kernel" ]] && continue
        if _nv_kernel_has_module "$kernel"; then built+=("$kernel (built)"); else built+=("$kernel (NOT built)"); fi
    done < <(_nv_fedora_kernels)
    printf '  %-10s %s\n' Kernels "${built[*]:-?}"
    if [[ -n "$NV_CURRENT" && -n "$newest" ]] && ! _nv_kernel_has_module "$newest"; then
        notes+=("The driver isn't built for $newest, the kernel the next boot starts: sudo akmods --force --kernels $newest, and wait for it before rebooting")
    fi

    if nv_multilib_on; then
        printf '  %-10s %s\n' "32-bit" "i686 libraries installed"
    else
        printf '  %-10s %s\n' "32-bit" "no i686 libraries (Steam, Wine): lyne nvidia install adds them"
    fi

    if _nv_secure_boot; then
        local sb="on"
        if _nv_mok_pending; then
            sb="on, the akmods key waits for MOK Manager at the next boot"
            notes+=("Reboot and enroll the akmods key in MOK Manager (password $NV_MOK_PASSWORD)")
        elif [[ -n "$loaded" ]]; then
            sb="on, the driver's key is enrolled"
        elif [[ -n "$NV_CURRENT" ]]; then
            notes+=("Secure Boot is on and the driver isn't loaded: its signing key may not be enrolled. lyne nvidia install enrolls it")
        fi
        printf '  %-10s %s\n' "Secure Boot" "$sb"
    fi

    if grep -qE 'modprobe\.blacklist=[^ ]*nouveau' "$NV_PROC_CMDLINE" 2>/dev/null; then
        printf '  %-10s %s\n' nouveau "blocked (kernel command line)"
    else
        printf '  %-10s %s\n' nouveau "not blocked"
        [[ -n "$NV_CURRENT" ]] &&
            notes+=("nouveau isn't blocked on the kernel command line: sudo grubby --update-kernel=ALL --args='rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core', then reboot")
    fi
    local modeset fbdev
    modeset="$(cat "$GPU_SYSFS/module/nvidia_drm/parameters/modeset" 2>/dev/null)"
    fbdev="$(cat "$GPU_SYSFS/module/nvidia_drm/parameters/fbdev" 2>/dev/null)"
    [[ -n "$modeset" ]] && printf '  %-10s modeset %s, fbdev %s\n' DRM "$modeset" "${fbdev:-?}"

    case "$NV_ACTION" in
    install) notes+=("The driver isn't installed: lyne nvidia install") ;;
    replace) notes+=("$NV_CURRENT doesn't support this GPU anymore: lyne nvidia install switches to akmod-nvidia$s") ;;
    esac
    if [[ -n "$loaded" && -n "$NV_CURRENT" ]]; then
        local installed_ver
        installed_ver="$(rpm -q --qf '%{VERSION}' "xorg-x11-drv-nvidia$(_nv_fedora_suffix "$NV_CURRENT_BRANCH")" 2>/dev/null)"
        [[ -n "$installed_ver" && "$installed_ver" != "$loaded" ]] &&
            notes+=("Driver $installed_ver is installed but $loaded is loaded: reboot")
    fi
    ((NV_FLATPAK)) && [[ "$NV_ACTION" == ok ]] &&
        notes+=("Flatpak apps have no NVIDIA graphics extension for this driver: lyne nvidia install adds it")
    if [[ "$NV_ACTION" == ok ]] && nvidia_plan_lines_changes; then
        notes+=("Not everything is set up (lyne nvidia install shows what's missing)")
    fi

    if ((${#notes[@]})); then
        echo ""
        local note
        for note in "${notes[@]}"; do
            echo "  ! $note"
        done
    fi
    return 0
}

# Readable state, and what's off from the plan above
nvidia_status() {
    local notes=()
    echo "NVIDIA"
    if ((NV_GPU < 0)); then
        echo "  No NVIDIA GPU found."
        return 0
    fi
    if [[ "$NV_ACTION" == atomic ]]; then
        echo "  $(nvidia_plan_lines)"
        return 0
    fi
    printf '  %-10s %s (%s)\n' GPU "${GPU_NAME[NV_GPU]}" "$(_gpu_arch_label "$NV_ARCH")"
    printf '  %-10s %s\n' Branch "$(gpu_driver_note "$NV_FAMILY")"
    if _nv_fedora; then
        _nv_status_fedora
        return
    fi

    local driver="none (nouveau)" loaded=""
    if [[ -n "$NV_CURRENT" ]]; then
        driver="$NV_CURRENT $(_nv_version "$NV_CURRENT")"
    fi
    [[ -r /sys/module/nvidia/version ]] && loaded="$(</sys/module/nvidia/version)"
    printf '  %-10s %s%s\n' Driver "$driver" "${loaded:+, loaded $loaded}"
    printf '  %-10s %s\n' "In use" "${GPU_DRIVER[NV_GPU]:-nothing}"

    local kernel headers=()
    while read -r kernel; do
        [[ -z "$kernel" ]] && continue
        if _nv_installed "$kernel-headers"; then headers+=("$kernel (headers)"); else
            headers+=("$kernel (NO headers)")
            notes+=("$kernel-headers is missing: DKMS can't build the driver for $kernel")
        fi
    done < <(nv_kernels)
    printf '  %-10s %s\n' Kernels "${headers[*]:-?}"

    if nv_multilib_on; then
        printf '  %-10s %s\n' "32-bit" "multilib on"
    else
        printf '  %-10s %s\n' "32-bit" "multilib off (no lib32 driver for Steam/Wine)"
    fi

    if [[ -f "$NV_DROPIN" ]]; then
        printf '  %-10s %s\n' initramfs "$NV_DROPIN"
    else
        printf '  %-10s %s\n' initramfs "no lyne drop-in"
    fi
    local modeset fbdev
    modeset="$(cat /sys/module/nvidia_drm/parameters/modeset 2>/dev/null)"
    fbdev="$(cat /sys/module/nvidia_drm/parameters/fbdev 2>/dev/null)"
    [[ -n "$modeset" ]] && printf '  %-10s modeset %s, fbdev %s\n' DRM "$modeset" "${fbdev:-?}"

    # What's off
    case "$NV_ACTION" in
    install) notes+=("The driver isn't installed: lyne nvidia install") ;;
    replace) notes+=("$NV_CURRENT doesn't support this GPU anymore: lyne nvidia install switches to the $NV_FAMILY driver") ;;
    esac
    if [[ -n "$loaded" && -n "$NV_CURRENT" ]]; then
        local utils
        utils="$(pacman -Qqs '^nvidia(-[0-9]+xx)?-utils$' 2>/dev/null | head -n1)"
        local installed_ver
        installed_ver="$(_nv_version "$utils")"
        installed_ver="${installed_ver%-*}"
        [[ -n "$installed_ver" && "$installed_ver" != "$loaded" ]] &&
            notes+=("Driver $installed_ver is installed but $loaded is loaded: reboot")
    fi
    if [[ "$NV_FAMILY" == open ]]; then
        local enabled=() unit
        for unit in "${NV_SUSPEND_UNITS[@]}"; do
            [[ "$(systemctl is-enabled "$unit" 2>/dev/null)" == enabled ]] && enabled+=("${unit%.service}")
        done
        ((${#enabled[@]})) && notes+=("${enabled[*]} are enabled: not needed with 595+ drivers (kernel suspend notifiers); sudo systemctl disable ${enabled[*]}")
    fi
    local preset
    for preset in $(nv_presets_skipping_dropins); do
        notes+=("$preset sets its own config, so mkinitcpio skips the drop-ins in $NV_MKINITCPIO_DIR")
    done
    if grep -qE '^MODULES=.*nvidia' "$NV_MKINITCPIO_CONF" 2>/dev/null; then
        notes+=("$NV_MKINITCPIO_CONF loads the NVIDIA modules early (MODULES): hibernation won't work")
    fi
    if [[ "$NV_ACTION" == ok || "$NV_ACTION" == install || "$NV_ACTION" == replace ]] && nvidia_plan_lines_changes; then
        [[ "$NV_ACTION" == ok ]] && notes+=("Not everything is set up (lyne nvidia install shows what's missing)")
    fi

    if ((${#notes[@]})); then
        echo ""
        local note
        for note in "${notes[@]}"; do
            echo "  ! $note"
        done
    fi
    return 0
}
