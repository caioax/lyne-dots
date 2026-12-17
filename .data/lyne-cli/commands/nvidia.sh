# lyne nvidia - NVIDIA driver status and setup

local subcmd="${1:-status}"

source "$DOTS_DIR/.install/lib/log.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/gpus.sh"
source "$DOTS_DIR/.data/lyne-cli/lib/nvidia.sh"

case "$subcmd" in
    -h|--help)
        echo "Usage: lyne nvidia [status|install]"
        echo ""
        echo "The driver that supports the NVIDIA GPU found, and what it needs."
        echo "  Arch    nvidia-open for Turing and newer, nvidia-580xx from the AUR for"
        echo "          Maxwell to Volta, the headers of every kernel, and an initramfs"
        echo "          drop-in (/etc/mkinitcpio.conf.d/lyne-nvidia.conf) without the kms hook"
        echo "  Fedora  akmod-nvidia (or -580xx) from RPM Fusion nonfree, built by akmods"
        echo "          before the reboot; with Secure Boot, the akmods key for MOK Manager;"
        echo "          the Flatpak graphics extension; prime-run on hybrid machines"
        echo "Older cards stay on nouveau."
        echo ""
        echo "Subcommands:"
        echo "  status    GPU, driver, kernels and what's off (default)"
        echo "  install   Show the changes, ask, then install or fix the driver (sudo)"
        return 0
        ;;
esac

case "$subcmd" in
    status)
        gpu_detect
        nvidia_plan 0
        nvidia_status
        ;;
    install)
        gpu_detect
        nvidia_plan 0
        case "$NV_ACTION" in
            none|unsupported|atomic)
                nvidia_plan_lines
                return 0
                ;;
        esac

        local answer
        if ! nv_multilib_on; then
            if [[ "$(lyne_distro)" == fedora ]]; then
                read -rp "Add the 32-bit driver (Steam, Wine)? [y/N] " answer
            else
                read -rp "Enable multilib for the 32-bit driver (Steam, Wine)? It edits /etc/pacman.conf and runs pacman -Syu [y/N] " answer
            fi
            [[ "$answer" =~ ^[Yy]$ ]] && nvidia_plan 1
        fi

        if ! nvidia_plan_lines_changes; then
            nvidia_plan_lines
            return 0
        fi
        echo "Changes:"
        nvidia_plan_lines | sed 's/^/  - /'
        echo ""
        read -rp "Apply them? [y/N] " answer
        [[ "$answer" =~ ^[Yy]$ ]] || { echo "Nothing changed."; return 0; }

        local AUR_HELPER
        AUR_HELPER="$(jq -r '.system.aurHelper // empty' "$DOTS_DIR/quickshell/.config/quickshell/state.json" 2>/dev/null)"
        command -v "$AUR_HELPER" &>/dev/null || AUR_HELPER=""
        [[ -n "$AUR_HELPER" ]] || AUR_HELPER="$(command -v yay || command -v paru)"
        AUR_HELPER="${AUR_HELPER##*/}"

        sudo -v || return 1
        nvidia_apply || return 1
        local steps
        steps="$(nvidia_reboot_steps)"
        if [[ -n "$steps" ]]; then
            echo ""
            echo "Next:"
            echo "  ${steps//$'\n'/$'\n'  }"
        fi
        if gpu_hybrid_laptop; then
            echo ""
            echo "Hybrid laptop: Hyprland sets the NVIDIA variables itself, only when"
            echo "NVIDIA renders (lyne gpu order). prime-run <app> starts one app on NVIDIA."
        elif ! grep -qs 'LIBVA_DRIVER_NAME' "$HOME/.config/hypr/local/extra_environment.lua"; then
            echo ""
            echo "Hyprland doesn't have the NVIDIA variables yet: copy"
            echo "  $DOTS_DIR/.data/hyprland/templates/extra_environment_nvidia.lua"
            echo "to ~/.config/hypr/local/extra_environment.lua"
        fi
        ;;
    *)
        echo "lyne nvidia: unknown subcommand '$subcmd'"
        echo "Run 'lyne nvidia --help' for usage information."
        return 1
        ;;
esac
