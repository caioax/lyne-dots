# 051-udisks2.sh - udisks2 for ejecting drives in the dashboard's Storage tab
#
# The dashboard has a Storage tab, and its Eject button unmounts and powers
# off removable drives with udisksctl. udisks2 often comes in as a dependency
# (KDE's solid, for one), but a lean install may lack it, and then Eject only
# shows an error. Where the shell's packages are (quickshell): udisks2 from
# the repos when missing. A failed install only warns: the tab still lists
# the drives.

if command -v pacman &>/dev/null && { pacman -Q quickshell-git &>/dev/null || pacman -Q quickshell &>/dev/null; }; then
    if pacman -Q udisks2 &>/dev/null; then
        echo "   udisks2 already installed, skipping"
    else
        echo "   Installing udisks2..."
        sudo pacman -S --needed --noconfirm udisks2 ||
            echo "   udisks2 didn't install: run sudo pacman -S udisks2 to eject drives from the Storage tab"
    fi
fi
true
