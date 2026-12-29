# 052-pacman-contrib.sh - checkupdates for the bar's update button
#
# Settings › About › System updates counts the pending updates in the bar. On
# Arch the count comes from checkupdates (pacman-contrib), which leaves
# pacman's own database alone. Where the shell is (qs): installed when
# missing. A failed install only warns: the count then says it couldn't check
# pacman. On Fedora dnf does it, nothing to install.

if command -v qs &>/dev/null; then
    lyne_pkg_install pacman-contrib ||
        echo "   pacman-contrib didn't install: $(lyne_pkg_hint pacman-contrib) to count the updates in the bar"
fi
true
