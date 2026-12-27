#!/usr/bin/env bats
# lib/nvidia.sh: the driver plan, applying it (stand-ins only) and the status

load helpers

setup() {
    lyne_setup
    SYS="$BATS_TEST_TMPDIR/sys"
    ETC="$BATS_TEST_TMPDIR/etc"
    export LYNE_SYSFS="$SYS" LYNE_PCI_IDS="$FIXTURES/pci.ids"
    export LYNE_PACMAN_CONF="$ETC/pacman.conf" LYNE_MKINITCPIO_CONF="$ETC/mkinitcpio.conf"
    export LYNE_MKINITCPIO_DIR="$ETC/mkinitcpio.conf.d" LYNE_MKINITCPIO_PRESETS="$ETC/mkinitcpio.d"
    export LYNE_MODULES_DIR="$BATS_TEST_TMPDIR/modules"
    mkdir -p "$ETC/mkinitcpio.d" "$LYNE_MODULES_DIR/6.17.1-arch1-1" "$LYNE_MODULES_DIR/6.12.50-1-lts"
    echo linux >"$LYNE_MODULES_DIR/6.17.1-arch1-1/pkgbase"
    echo linux-lts >"$LYNE_MODULES_DIR/6.12.50-1-lts/pkgbase"
    printf '[options]\nHoldPkg = pacman glibc\n\n[core]\nInclude = /etc/pacman.d/mirrorlist\n\n#[multilib]\n#Include = /etc/pacman.d/mirrorlist\n' >"$LYNE_PACMAN_CONF"
    printf 'MODULES=()\nHOOKS=(base udev autodetect kms modconf block filesystems)\n' >"$LYNE_MKINITCPIO_CONF"
    echo 'PRESETS=(default)' >"$ETC/mkinitcpio.d/linux.preset"
}

laptop() {
    fx_gpu "$SYS" 0000:01:00.0 "10de:${1:-1f9d}" driver=nvidia card=card0
    fx_gpu "$SYS" 0000:00:02.0 8086:3e9b driver="${2-i915}" card=card1 outputs="eDP-1:connected"
}

desktop() { fx_gpu "$SYS" 0000:01:00.0 "10de:$1" driver=nouveau card=card0; }

# nv CODE [MULTILIB]: detect, plan, then CODE
nv() { in_lyne gpus nvidia -- "gpu_detect; nvidia_plan ${2:-0}; $1"; }

plan='echo "action=$NV_ACTION family=$NV_FAMILY current=$NV_CURRENT"; echo "remove=${NV_REMOVE[*]}"; echo "repo=${NV_REPO[*]}"; echo "aur=${NV_AUR[*]}"; echo "services=${NV_SERVICES[*]}"; echo "multilib=$NV_MULTILIB enable=$NV_ENABLE_MULTILIB igpu=$NV_IGPU_MODULE dropin=$NV_DROPIN_CHANGE"'

@test "no NVIDIA GPU: nothing to do" {
    fx_gpu "$SYS" 0000:00:02.0 8086:3e9b
    run nv "$plan; nvidia_plan_lines"
    assert_line --partial "action=none"
    assert_line "No NVIDIA GPU."
}

@test "Turing laptop, nothing installed: nvidia-open, headers of every kernel, prime, i915 early" {
    laptop
    run nv "$plan"
    assert_success
    assert_line "action=install family=open current="
    assert_line "remove="
    assert_line "repo=linux-headers linux-lts-headers nvidia-open-dkms nvidia-utils libva-nvidia-driver nvidia-prime"
    assert_line "aur="
    assert_line "services="
    assert_line "multilib=0 enable=0 igpu=i915 dropin=1"
    run nv 'nvidia_plan_lines'
    assert_line "Install: linux-headers linux-lts-headers nvidia-open-dkms nvidia-utils libva-nvidia-driver nvidia-prime"
    assert_line "Write $LYNE_MKINITCPIO_DIR/lyne-nvidia.conf (no kms hook, i915 early) and rebuild the initramfs"
}

@test "multilib: enabled on request, lib32 utils whenever it's on" {
    laptop
    run nv "$plan" 1
    assert_line --partial "repo=linux-headers linux-lts-headers nvidia-open-dkms nvidia-utils lib32-nvidia-utils"
    assert_line "multilib=1 enable=1 igpu=i915 dropin=1"
    sed -i 's/^#\[multilib\]/[multilib]/' "$LYNE_PACMAN_CONF"
    run nv "$plan"
    assert_line --partial "lib32-nvidia-utils"
    assert_line "multilib=1 enable=0 igpu=i915 dropin=1"
}

@test "Pascal desktop on nvidia-open: replaced by the 580xx AUR driver with suspend units" {
    desktop 1c03
    pkgs nvidia-open-dkms nvidia-utils linux-headers
    run nv "$plan"
    assert_line "action=replace family=580xx current=nvidia-open-dkms"
    assert_line "remove=nvidia-open-dkms nvidia-utils"
    assert_line "repo=linux-headers linux-lts-headers dkms libva-nvidia-driver"
    assert_line "aur=nvidia-580xx-dkms nvidia-580xx-utils"
    assert_line "services=nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service"
    # No integrated GPU: the drop-in only drops kms
    assert_line "multilib=0 enable=0 igpu= dropin=1"
    run nv 'nvidia_plan_lines'
    assert_line "Remove the open driver: nvidia-open-dkms nvidia-utils"
    assert_line "Install: linux-lts-headers dkms libva-nvidia-driver"
    assert_line "Install from the AUR: nvidia-580xx-dkms nvidia-580xx-utils"
}

@test "Kepler: unsupported, nouveau" {
    desktop 1004
    run nv "$plan; nvidia_plan_lines"
    assert_line --partial "action=unsupported family=470xx"
    assert_line "GeForce GTX 780 (kepler): only nvidia-470xx (AUR), too old for Wayland: nouveau."
}

@test "integrated GPU module: the bound driver, else the vendor's usual one" {
    laptop 1f9d xe
    run nv 'echo "$NV_IGPU_MODULE"'
    assert_output xe
    rm -rf "$SYS"
    laptop 1f9d vfio-pci
    run nv 'echo "$NV_IGPU_MODULE"'
    assert_output i915
    rm -rf "$SYS"
    fx_gpu "$SYS" 0000:01:00.0 10de:2882
    fx_gpu "$SYS" 0000:05:00.0 1002:15bf
    run nv 'echo "$NV_IGPU_MODULE"'
    assert_output amdgpu
}

@test "the drop-in, sourced like mkinitcpio does, drops kms and adds the iGPU module" {
    laptop
    run nv '_nv_dropin_content "$NV_IGPU_MODULE" >"$BATS_TEST_TMPDIR/dropin.conf"'
    run bash -c 'source "$1"; source "$2"; echo "HOOKS=${HOOKS[*]}"; echo "MODULES=${MODULES[*]}"; declare -p _lyne_hooks 2>/dev/null || echo clean' _ "$LYNE_MKINITCPIO_CONF" "$BATS_TEST_TMPDIR/dropin.conf"
    assert_line "HOOKS=base udev autodetect modconf block filesystems"
    assert_line "MODULES=i915"
    assert_line clean
}

@test "everything set up: nothing to change" {
    laptop
    pkgs linux-headers linux-lts-headers nvidia-open-dkms nvidia-utils libva-nvidia-driver nvidia-prime
    mkdir -p "$LYNE_MKINITCPIO_DIR"
    run nv '_nv_dropin_content i915 >"$NV_DROPIN"'
    run nv "$plan; nvidia_plan_lines; nvidia_plan_lines_changes || echo no-changes"
    assert_line "action=ok family=open current=nvidia-open-dkms"
    assert_line "multilib=0 enable=0 igpu=i915 dropin=0"
    assert_line "Nothing to change: nvidia-open-dkms is set up."
    assert_line no-changes
}

@test "apply: multilib, packages, drop-in and initramfs, in that order" {
    laptop
    pkgs linux-headers
    run nv 'nvidia_apply' 1
    assert_success
    assert_line --partial "Reboot to load it"
    grep -qx '\[multilib\]' "$LYNE_PACMAN_CONF"
    grep -qx 'Include = /etc/pacman.d/mirrorlist' <(sed -n '/^\[multilib\]/{n;p}' "$LYNE_PACMAN_CONF")
    grep -q '^MODULES+=(i915)$' "$LYNE_MKINITCPIO_DIR/lyne-nvidia.conf"
    run grep -E '^(pacman -S|pacman -Syu|mkinitcpio)' "$STUB_LOG"
    assert_line --index 0 "pacman -Syu --noconfirm"
    assert_line --index 1 "pacman -S --needed --noconfirm linux-lts-headers nvidia-open-dkms nvidia-utils lib32-nvidia-utils libva-nvidia-driver nvidia-prime"
    assert_line --index 2 "mkinitcpio -P"
    # Every package and system change went through sudo
    run grep -cE '^sudo ' "$STUB_LOG"
    assert_output 6
}

@test "apply: the 580xx driver needs an AUR helper; with one, suspend units get enabled" {
    desktop 1c03
    run nv 'nvidia_apply'
    assert_failure
    assert_output --partial "An AUR helper (yay or paru) is needed for nvidia-580xx-dkms nvidia-580xx-utils"
    refute [ -e "$LYNE_MKINITCPIO_DIR/lyne-nvidia.conf" ]
    : >"$STUB_LOG"
    run nv 'AUR_HELPER=yay nvidia_apply'
    assert_success
    run cat "$STUB_LOG"
    assert_line "yay -S --needed --noconfirm nvidia-580xx-dkms nvidia-580xx-utils"
    assert_line "systemctl enable nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service"
}

@test "apply: replacing removes the old branch with -Rdd" {
    desktop 1c03
    pkgs nvidia-open-dkms nvidia-utils nvidia-settings
    run nv 'AUR_HELPER=yay nvidia_apply'
    assert_success
    run cat "$STUB_LOG"
    assert_line "pacman -Rdd --noconfirm nvidia-open-dkms nvidia-utils nvidia-settings"
}

@test "status: notes on what's off" {
    laptop
    pkgs linux-headers nvidia-open-dkms=595.45-1
    echo nvidia-suspend.service >>"$FAKE_ENABLED"
    printf 'MODULES=(nvidia nvidia_drm)\n' >"$LYNE_MKINITCPIO_CONF"
    echo 'default_config="/etc/mkinitcpio-custom.conf"' >"$ETC/mkinitcpio.d/linux.preset"
    run nv 'nvidia_status'
    assert_success
    assert_line --partial "Driver     nvidia-open-dkms 595.45-1"
    assert_line "  ! linux-lts-headers is missing: DKMS can't build the driver for linux-lts"
    assert_line --partial "! nvidia-suspend are enabled: not needed with 595+ drivers"
    assert_line "  ! $ETC/mkinitcpio.d/linux.preset sets its own config, so mkinitcpio skips the drop-ins in $LYNE_MKINITCPIO_DIR"
    assert_line "  ! $LYNE_MKINITCPIO_CONF loads the NVIDIA modules early (MODULES): hibernation won't work"
    assert_line "  ! Not everything is set up (lyne nvidia install shows what's missing)"
}

# The Fedora family (os-release)
fedora() {
    printf 'ID=fedora\n' >"$BATS_TEST_TMPDIR/os-release"
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
}

# A Fedora machine: two kernels (the newest without the driver built),
# RPM Fusion free on, nouveau blocked, no Secure Boot
fedora_box() {
    fedora
    rm -rf "$LYNE_MODULES_DIR"
    mkdir -p "$LYNE_MODULES_DIR/7.3.3-300.fc45.x86_64/extra/nvidia" "$LYNE_MODULES_DIR/7.3.4-300.fc45.x86_64"
    : >"$LYNE_MODULES_DIR/7.3.3-300.fc45.x86_64/vmlinuz"
    : >"$LYNE_MODULES_DIR/7.3.4-300.fc45.x86_64/vmlinuz"
    : >"$LYNE_MODULES_DIR/7.3.3-300.fc45.x86_64/extra/nvidia/nvidia.ko.xz"
    echo rpmfusion-free >"$FAKE_REPOS"
    export LYNE_PROC_CMDLINE="$BATS_TEST_TMPDIR/cmdline" LYNE_OSTREE_BOOTED="$BATS_TEST_TMPDIR/ostree-booted"
    export LYNE_AKMODS_KEY="$BATS_TEST_TMPDIR/public_key.der" FAKE_MOK_NEW="$BATS_TEST_TMPDIR/mok-new"
    echo "BOOT_IMAGE=/vmlinuz root=UUID=x rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core" >"$LYNE_PROC_CMDLINE"
}

fplan='echo "action=$NV_ACTION family=$NV_FAMILY current=$NV_CURRENT"; echo "remove=${NV_REMOVE[*]}"; echo "repo=${NV_REPO[*]}"; echo "rpmfusion=$NV_RPMFUSION mok=$NV_MOK build=$NV_BUILD flatpak=$NV_FLATPAK prime=$NV_PRIME"'

@test "Fedora, Turing laptop, nothing installed: akmod-nvidia from RPM Fusion nonfree, build, Flatpak extension, prime-run" {
    fedora_box
    laptop
    run nv "$fplan; nvidia_plan_lines"
    assert_success
    assert_line "action=install family=open current="
    assert_line "remove="
    assert_line "repo=akmod-nvidia xorg-x11-drv-nvidia-cuda libva-nvidia-driver"
    assert_line "rpmfusion=1 mok=0 build=1 flatpak=1 prime=1"
    assert_line "Enable RPM Fusion free and nonfree (rpmfusion.org): the NVIDIA driver is nonfree"
    assert_line "Install: akmod-nvidia xorg-x11-drv-nvidia-cuda libva-nvidia-driver"
    assert_line "Build the driver with akmods and wait for it (a few minutes)"
    assert_line "Add ~/.local/bin/prime-run: it starts one app on NVIDIA"
    # Nothing of Arch's
    refute_output --partial "multilib"
    refute_output --partial "initramfs"
    refute_output --partial "headers"
}

@test "Fedora: a prime-run of the user's own on the PATH means no shim" {
    fedora_box
    laptop
    mkdir -p "$BATS_TEST_TMPDIR/own-bin"
    printf '#!/bin/sh\nexec "$@"\n' >"$BATS_TEST_TMPDIR/own-bin/prime-run"
    chmod +x "$BATS_TEST_TMPDIR/own-bin/prime-run"
    export LYNE_PRIME_PATH="$BATS_TEST_TMPDIR/own-bin"
    run nv "$fplan; nvidia_plan_lines"
    assert_success
    assert_line "rpmfusion=1 mok=0 build=1 flatpak=1 prime=0"
    refute_output --partial "prime-run"
}

@test "Fedora: 32-bit is the i686 libraries, no repo; Pascal gets the 580xx names" {
    fedora_box
    desktop 1c03
    run nv "$fplan" 1
    assert_line "action=install family=580xx current="
    assert_line "repo=akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda libva-nvidia-driver xorg-x11-drv-nvidia-580xx-libs.i686 vulkan-loader.i686"
    # Not asked, and not installed: none
    run nv "$fplan"
    assert_line "repo=akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda libva-nvidia-driver"
    # Installed already: kept in the plan
    pkgs xorg-x11-drv-nvidia-libs.i686
    run nv 'nv_multilib_on && echo on'
    assert_output on
}

@test "Fedora: Kepler unsupported, Atomic left alone, both apply nothing" {
    fedora_box
    desktop 1004
    run nv "$fplan; nvidia_plan_lines; nvidia_apply"
    assert_line --partial "action=unsupported family=470xx"
    rm -rf "$SYS"
    laptop
    : >"$LYNE_OSTREE_BOOTED"
    run nv "$fplan; nvidia_plan_lines"
    assert_line --partial "action=atomic"
    assert_line --partial "Fedora Atomic (rpm-ostree): lyne doesn't layer the driver"
    run nv 'nvidia_apply'
    assert_failure
    refute grep -qE '^(dnf|sudo)' "$STUB_LOG"
}

@test "Fedora apply: nonfree, packages, akmods waited for, Flatpak extension, prime-run, in that order" {
    fedora_box
    laptop
    run nv 'nvidia_apply'
    assert_success
    assert_line --partial "NVIDIA driver set up."
    run grep -E '^(dnf install|dnf do|akmods|flatpak --user install)' "$STUB_LOG"
    assert_line --index 0 --partial "dnf install -y https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-45.noarch.rpm"
    assert_line --index 1 "dnf install -y akmod-nvidia xorg-x11-drv-nvidia-cuda libva-nvidia-driver"
    assert_line --index 2 "akmods --kernels 7.3.4-300.fc45.x86_64"
    # The newest kernel only: the older one has it, and the next boot is the newest
    refute_line --partial "7.3.3-300"
    # The driver's version (from the libs RPM the cuda package pulls) for the
    # extension; none here: the stand-in installs only what it's asked
    [[ -f "$LYNE_MODULES_DIR/7.3.4-300.fc45.x86_64/extra/nvidia/nvidia.ko.xz" ]]
    grep -q '__NV_PRIME_RENDER_OFFLOAD=1' "$HOME/.local/bin/prime-run"
    [[ -x "$HOME/.local/bin/prime-run" ]]
    # Every package and system change went through sudo, never a mkinitcpio
    refute grep -qE '^(pacman|mkinitcpio)' "$STUB_LOG"
}

@test "Fedora apply: the Flatpak extension of the installed RPM's version; Flathub failing only warns" {
    fedora_box
    laptop
    pkgs akmod-nvidia xorg-x11-drv-nvidia=620.85.02-1.fc45 xorg-x11-drv-nvidia-libs.x86_64=620.85.02-1.fc45 \
        xorg-x11-drv-nvidia-cuda libva-nvidia-driver
    echo rpmfusion-nonfree >>"$FAKE_REPOS"
    echo flathub >"$FAKE_REMOTES"
    run nv "$fplan"
    assert_line "action=ok family=open current=akmod-nvidia"
    assert_line "rpmfusion=0 mok=0 build=1 flatpak=1 prime=1"
    run nv 'nvidia_apply'
    assert_success
    run cat "$STUB_LOG"
    assert_line "flatpak --user install -y --noninteractive flathub org.freedesktop.Platform.GL.nvidia-620-85-02//1.4"
    refute_line --partial "dnf install"
    # Then nothing left to do
    run nv "$fplan; nvidia_plan_lines"
    assert_line "rpmfusion=0 mok=0 build=0 flatpak=0 prime=0"
    assert_line "Nothing to change: akmod-nvidia is set up."
    # A Flathub without the new driver's extension yet
    sed -i '/GL.nvidia/d' "$FAKE_PKGS"
    : >"$STUB_LOG"
    run nv 'FAKE_FLATPAK_FAIL=install nvidia_apply'
    assert_success
    assert_output --partial "Could not install org.freedesktop.Platform.GL.nvidia-620-85-02//1.4"
}

@test "Fedora apply: an akmods build that fails stops before the reboot" {
    fedora_box
    laptop
    run nv 'FAKE_AKMODS_FAIL=1 nvidia_apply'
    assert_failure
    assert_output --partial "akmods didn't build the driver for 7.3.4-300.fc45.x86_64: don't reboot yet"
    run grep -c '^akmods' "$STUB_LOG"
    assert_output 2
    refute [ -e "$HOME/.local/bin/prime-run" ]
}

@test "Fedora apply: Secure Boot enrolls the akmods key with lyne's password, then MOK Manager steps" {
    fedora_box
    laptop
    # Secure Boot on: its EFI variable (attributes, then 1)
    mkdir -p "$SYS/firmware/efi/efivars"
    printf '\x06\x00\x00\x00\x01' >"$SYS/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    run nv "$fplan; nvidia_plan_lines"
    assert_line "rpmfusion=1 mok=1 build=1 flatpak=1 prime=1"
    assert_line "Secure Boot: enroll the akmods signing key unless it already is (at the next boot MOK Manager asks for the password lyne-dots)"
    run nv 'nvidia_apply && nvidia_reboot_steps'
    assert_success
    assert_line --partial "press a key within 10 seconds"
    assert_line "2. Choose Enroll MOK, then Continue, then Yes."
    assert_line --partial "3. Type the password lyne-dots"
    run grep -E '^(kmodgenca|mokutil --import|dnf install -y akmod-nvidia)' "$STUB_LOG"
    assert_line --index 0 "kmodgenca -a"
    assert_line --index 1 --partial "mokutil --import $LYNE_AKMODS_KEY --hash-file "
    assert_line --index 2 --partial "dnf install -y akmod-nvidia"
    # Waiting for MOK Manager: not asked again, and status says what to do
    run nv "$fplan"
    assert_line --partial "mok=0"
    run nv 'nvidia_status'
    assert_line --partial "Secure Boot on, the akmods key waits for MOK Manager at the next boot"
    assert_line "  ! Reboot and enroll the akmods key in MOK Manager (password lyne-dots)"
    # A loaded driver proves the key is in: nothing to enroll
    rm -f "$FAKE_MOK_NEW"
    mkdir -p "$SYS/module/nvidia" && echo 620.85.02 >"$SYS/module/nvidia/version"
    run nv "$fplan"
    assert_line --partial "mok=0"
}

@test "Fedora apply: a branch switch is one dnf transaction and rebuilds" {
    fedora_box
    desktop 1c03
    pkgs akmod-nvidia xorg-x11-drv-nvidia xorg-x11-drv-nvidia-libs nvidia-settings
    echo rpmfusion-nonfree >>"$FAKE_REPOS"
    run nv "$fplan"
    assert_line "action=replace family=580xx current=akmod-nvidia"
    assert_line "remove=akmod-nvidia xorg-x11-drv-nvidia xorg-x11-drv-nvidia-libs nvidia-settings"
    run nv 'nvidia_apply'
    assert_success
    run cat "$STUB_LOG"
    assert_line "dnf do -y --allowerasing --action=remove akmod-nvidia xorg-x11-drv-nvidia xorg-x11-drv-nvidia-libs nvidia-settings --action=install akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda libva-nvidia-driver"
    assert_line "akmods --kernels 7.3.4-300.fc45.x86_64"
}

@test "Fedora status: kernels built or not, nouveau, i686, what's off; no suspend-service note" {
    fedora_box
    laptop
    pkgs akmod-nvidia=620.85.02-1.fc45 xorg-x11-drv-nvidia=620.85.02-1.fc45
    echo nvidia-suspend.service >>"$FAKE_ENABLED"
    mkdir -p "$SYS/module/nvidia" && echo 620.70.06 >"$SYS/module/nvidia/version"
    echo "BOOT_IMAGE=/vmlinuz root=UUID=x" >"$LYNE_PROC_CMDLINE"
    run nv 'nvidia_status'
    assert_success
    assert_line "  Driver     akmod-nvidia 620.85.02-1.fc45, loaded 620.70.06"
    assert_line "  Kernels    7.3.3-300.fc45.x86_64 (built) 7.3.4-300.fc45.x86_64 (NOT built)"
    assert_line "  32-bit     no i686 libraries (Steam, Wine): lyne nvidia install adds them"
    assert_line "  nouveau    not blocked"
    assert_line "  ! The driver isn't built for 7.3.4-300.fc45.x86_64, the kernel the next boot starts: sudo akmods --force --kernels 7.3.4-300.fc45.x86_64, and wait for it before rebooting"
    assert_line --partial "  ! nouveau isn't blocked on the kernel command line: sudo grubby"
    assert_line "  ! Driver 620.85.02 is installed but 620.70.06 is loaded: reboot"
    refute_output --partial "nvidia-suspend"
    refute_output --partial "multilib"
}

@test "Fedora: lyne nvidia status works and Settings gets the full state" {
    fedora_box
    fake_dots
    laptop
    run "$REPO/local/.local/bin/lyne" nvidia status </dev/null
    assert_success
    assert_line "  ! The driver isn't installed: lyne nvidia install"
    run "$REPO/local/.local/bin/lyne" nvidia install </dev/null
    assert_success
    assert_line --partial "Enable RPM Fusion free and nonfree"
    assert_line "Nothing changed."
    refute grep -q '^sudo dnf' "$STUB_LOG"
    run "$REPO/quickshell/.config/quickshell/scripts/gpus.sh" json
    assert_success
    run jq -c '.nvidia | [.action, .family, .changes]' <<<"$output"
    assert_output '["install","open",true]'
}
