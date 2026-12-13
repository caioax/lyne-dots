#!/usr/bin/env bats
# lib/pkg.sh: lyne's packages on Arch and Fedora, from the maps in
# .data/lyne-cli/packages

load helpers

MAPS="$REPO/.data/lyne-cli/packages"

setup() {
    lyne_setup
    export LYNE_OS_RELEASE="$BATS_TEST_TMPDIR/os-release"
    printf 'ID=arch\n' >"$LYNE_OS_RELEASE"
}

fedora() { printf 'ID=fedora\n' >"$LYNE_OS_RELEASE"; }

# The names of an array kind (PACKAGES or AUR_PACKAGES) in .install/packages
package_names() {
    (
        for f in "$REPO"/.install/packages/*.sh; do
            # shellcheck disable=SC1090
            source "$f"
        done
        for v in $(compgen -A variable | grep "^[A-Z]*_$1\$"); do
            declare -n arr="$v"
            printf '%s\n' "${arr[@]}"
        done
    ) | sort -u
}

map_keys() { grep -v '^[[:space:]]*\(#\|$\)' "$MAPS/$1.map" | awk '{print $1}' | sort; }

@test "every package in .install/packages has a fedora.map line, AUR ones an arch.map one" {
    local names missing
    names="$(package_names PACKAGES; package_names AUR_PACKAGES)"
    [[ $(wc -l <<<"$names") -gt 50 ]]
    missing="$(comm -23 <(sort -u <<<"$names") <(map_keys fedora | sort -u))"
    [[ -z "$missing" ]] || { echo "no fedora.map line: $missing"; false; }
    missing="$(comm -23 <(package_names AUR_PACKAGES) \
        <(grep -v '^[[:space:]]*\(#\|$\)' "$MAPS/arch.map" | awk '$2 == "aur" {print $1}' | sort))"
    [[ -z "$missing" ]] || { echo "AUR but not in arch.map: $missing"; false; }
    missing="$(comm -23 <(map_keys arch) <(map_keys fedora | sort -u))"
    [[ -z "$missing" ]] || { echo "in arch.map, no fedora.map line: $missing"; false; }
}

@test "the maps hold one line per key, with a known source and what it needs" {
    run bash -c "map_keys() { grep -v '^[[:space:]]*\\(#\\|\$\\)' \"$MAPS/\$1.map\" | awk '{print \$1}'; }
        { map_keys fedora | sort | uniq -d; map_keys arch | sort | uniq -d; }"
    assert_output ""
    run awk '!/^[[:space:]]*(#|$)/ && $2 != "aur" { print "arch.map: " $0 }' "$MAPS/arch.map"
    assert_output ""
    run awk '!/^[[:space:]]*(#|$)/ {
        src = $2
        if (src == "skip") { if (NF != 2) print "skip with more: " $0; next }
        if (NF < 3) { print "nothing after the source: " $0; next }
        if (src == "fedora" || src == "fedora+rpmfusion-free" || src == "none") next
        if (src ~ /^copr:[^\/ ]+\/[^\/ ]+$/) next
        if (src == "lyne:nerd-font" && NF == 3 && $3 ~ /^[A-Za-z0-9]+$/) next
        if (src == "lyne:cursor" && NF == 3 && $3 ~ /^https:\/\/.*\.tar\.[a-z]+$/) next
        if (src ~ /^flathub:[a-z0-9-]+$/ && NF == 3 && $3 ~ /^[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)+$/) next
        print "bad line: " $0
    }' "$MAPS/fedora.map"
    assert_output ""
}

@test "Arch: repo packages with pacman, AUR ones one at a time with the chosen helper" {
    mkdir -p "$BATS_TEST_TMPDIR/bin" "$HOME/.config/quickshell"
    ln -s "$BATS_TEST_DIRNAME/stubs/yay" "$BATS_TEST_TMPDIR/bin/paru"
    echo '{"system":{"aurHelper":"paru"}}' >"$HOME/.config/quickshell/state.json"
    pkgs neovim
    PATH="$BATS_TEST_TMPDIR/bin:$PATH" run in_lyne pkg -- 'lyne_pkg_install neovim tmux ffmpeg mpvpaper quickshell-git'
    assert_success
    assert_equal "$(grep -v '^pacman -T' "$STUB_LOG")" "$(printf '%s\n' \
        "sudo pacman -S --needed --noconfirm tmux ffmpeg" \
        "pacman -S --needed --noconfirm tmux ffmpeg" \
        "yay -S --needed --noconfirm mpvpaper" \
        "yay -S --needed --noconfirm quickshell-git")"
    run in_lyne pkg -- 'lyne_pkg_installed neovim tmux mpvpaper && ! lyne_pkg_installed zsh'
    assert_success
    # All there: nothing runs
    : >"$STUB_LOG"
    run in_lyne pkg -- 'lyne_pkg_install tmux mpvpaper'
    assert_success
    run grep -v '^pacman -T' "$STUB_LOG"
    assert_output ""
}

@test "Arch: a failed build or no AUR helper returns 1" {
    FAKE_YAY_FAIL=mpvpaper run in_lyne pkg -- 'lyne_pkg_install mpvpaper qview'
    assert_failure
    run in_lyne pkg -- 'lyne_pkg_installed qview'
    assert_success
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    for t in bash awk grep jq dirname realpath sed cat; do ln -s "$(command -v "$t")" "$BATS_TEST_TMPDIR/bin/"; done
    for t in pacman sudo; do ln -s "$BATS_TEST_DIRNAME/stubs/$t" "$BATS_TEST_TMPDIR/bin/"; done
    PATH="$BATS_TEST_TMPDIR/bin" run in_lyne pkg -- 'lyne_pkg_install zsh mpvpaper'
    assert_failure
    assert_output --partial "mpvpaper: from the AUR, and there's no AUR helper"
    run in_lyne pkg -- 'lyne_pkg_installed zsh'
    assert_success
}

@test "Fedora: dnf names, enabling the COPR and RPM Fusion free once, saying so" {
    fedora
    pkgs ffmpeg-free
    run in_lyne pkg -- 'lyne_pkg_install neovim fd hyprland quickshell-git ffmpeg npm'
    assert_success
    assert_output --partial "Enabling the COPR lionheartp/Hyprland"
    assert_output --partial "Enabling RPM Fusion free"
    run grep -c "copr enable" "$STUB_LOG"
    assert_output 2 # sudo + the dnf it runs
    run grep "^sudo dnf install -y https://.*rpmfusion-free-release-45.noarch.rpm" "$STUB_LOG"
    assert_success
    # One transaction with every name
    run grep "^sudo dnf install -y [a-z]" "$STUB_LOG"
    assert_success
    for n in neovim fd-find hyprland quickshell ffmpeg-free libavcodec-freeworld nodejs-npm; do
        [[ " $output " == *" $n "* ]] || { echo "missing $n in: $output"; false; }
    done
    run in_lyne pkg -- 'lyne_pkg_installed neovim fd hyprland quickshell-git ffmpeg npm'
    assert_success
    # Enabled repos stay: no second enable
    : >"$STUB_LOG"
    rm -f "$BATS_TEST_TMPDIR/pkgs" && : >"$FAKE_PKGS"
    run in_lyne pkg -- 'lyne_pkg_install hyprland ffmpeg'
    assert_success
    refute_output --partial Enabling
}

@test "Fedora: dnf groups count as installed by their id" {
    fedora
    run in_lyne pkg -- 'lyne_pkg_installed base-devel'
    assert_failure
    run in_lyne pkg -- 'lyne_pkg_install base-devel gcc'
    assert_success
    run grep "^sudo dnf install -y" "$STUB_LOG"
    assert_output "sudo dnf install -y @development-tools gcc"
    run in_lyne pkg -- 'lyne_pkg_installed base-devel gcc'
    assert_success
}

@test "Fedora: Flathub apps for the user, with a shim named like the Arch command" {
    fedora
    run in_lyne pkg -- 'lyne_pkg_install zen-browser-bin mission-center'
    assert_success
    assert_output --partial "Adding Flathub"
    run grep -c "remote-add" "$STUB_LOG"
    assert_output 1
    grep -q "^flatpak --user install -y --noninteractive flathub app.zen_browser.zen" "$STUB_LOG"
    run cat "$HOME/.local/bin/zen-browser"
    assert_line 'exec flatpak run app.zen_browser.zen "$@"'
    [[ -x "$HOME/.local/bin/missioncenter" ]]
    run in_lyne pkg -- 'lyne_pkg_installed zen-browser-bin mission-center'
    assert_success
    # Installed already: no install, the shim comes back; someone else's file stays
    rm "$HOME/.local/bin/zen-browser"
    echo mine >"$HOME/.local/bin/missioncenter"
    : >"$STUB_LOG"
    run in_lyne pkg -- 'lyne_pkg_install zen-browser-bin mission-center'
    assert_success
    assert_output --partial "missioncenter is already there: run the app with flatpak run io.missioncenter.MissionCenter"
    run grep -c "install" "$STUB_LOG"
    assert_output 0
    [[ -x "$HOME/.local/bin/zen-browser" ]]
    assert_equal "$(cat "$HOME/.local/bin/missioncenter")" mine
}

@test "Fedora: none and unmapped keys hint without failing, skip does nothing" {
    fedora
    run in_lyne pkg -- 'lyne_pkg_install satty archlinux-xdg-menu some-new-tool'
    assert_success
    assert_line --partial "satty: satty isn't packaged for Fedora"
    assert_line "   some-new-tool: no Fedora package known for it yet, try: sudo dnf install some-new-tool"
    refute_output --partial archlinux-xdg-menu
    run grep "dnf install\|flatpak" "$STUB_LOG"
    assert_output ""
    run in_lyne pkg -- 'lyne_pkg_installed archlinux-xdg-menu'
    assert_success
    run in_lyne pkg -- 'lyne_pkg_installed satty'
    assert_failure
    run in_lyne pkg -- 'lyne_pkg_installed some-new-tool'
    assert_failure
}

@test "Fedora: a repo that doesn't enable leaves its keys out, a failed install returns 1" {
    fedora
    FAKE_DNF_FAIL=copr run in_lyne pkg -- 'lyne_pkg_install hyprland neovim'
    assert_failure
    assert_output --partial "The COPR lionheartp/Hyprland didn't enable: not installing hyprland"
    run grep "^sudo dnf install -y" "$STUB_LOG"
    assert_output "sudo dnf install -y neovim"
    FAKE_DNF_FAIL=install run in_lyne pkg -- 'lyne_pkg_install tmux'
    assert_failure
    FAKE_FLATPAK_FAIL=install run in_lyne pkg -- 'lyne_pkg_install spotify'
    assert_failure
    [[ ! -e "$HOME/.local/bin/spotify" ]]
}

@test "missing: what lyne_pkg_install would install, without none, skip or unmapped keys on Fedora" {
    pkgs neovim
    run in_lyne pkg -- 'lyne_pkg_missing neovim tmux mpvpaper'
    assert_output $'tmux\nmpvpaper'
    fedora
    pkgs hyprland @development-tools
    run in_lyne pkg -- 'lyne_pkg_missing hyprland uwsm base-devel satty archlinux-xdg-menu no-such-key ffmpeg zen-browser-bin'
    assert_success
    assert_output $'uwsm\nffmpeg\nzen-browser-bin'
    run in_lyne pkg -- 'lyne_pkg_missing'
    assert_output ""
}

# downloads: archives the curl stand-in serves, a Nerd Font and a cursor
# theme, like the releases lay them out
downloads() {
    export FAKE_DOWNLOADS="$BATS_TEST_TMPDIR/downloads"
    local src="$BATS_TEST_TMPDIR/src"
    mkdir -p "$FAKE_DOWNLOADS" "$src/font" "$src/Bibata-Modern-Classic/cursors"
    echo font >"$src/font/CaskaydiaCoveNerdFont-Regular.ttf"
    echo license >"$src/font/LICENSE"
    tar -cJf "$FAKE_DOWNLOADS/CascadiaCode.tar.xz" -C "$src/font" .
    : >"$src/Bibata-Modern-Classic/cursors/left_ptr"
    printf '[Icon Theme]\nName=Bibata-Modern-Classic\n' >"$src/Bibata-Modern-Classic/index.theme"
    tar -cJf "$FAKE_DOWNLOADS/Bibata-Modern-Classic.tar.xz" -C "$src" Bibata-Modern-Classic
    # Only the user's icons: no system theme counts
    export LYNE_ICON_DIRS="$HOME/.local/share/icons"
}

@test "Fedora: a Nerd Font from its release into ~/.local/share/fonts/NerdFonts, again only for a new version" {
    fedora
    downloads
    local dir="$HOME/.local/share/fonts/NerdFonts/CascadiaCode"
    run in_lyne pkg -- 'lyne_pkg_install ttf-cascadia-code-nerd'
    assert_success
    assert_output "   Installing the Nerd Font CascadiaCode v3.5.1 into ~/.local/share/fonts/NerdFonts/CascadiaCode"
    grep -qx "curl -fsSL --retry 2 -o .* https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/CascadiaCode.tar.xz" "$STUB_LOG"
    grep -qx "fc-cache -f $dir" "$STUB_LOG"
    [[ -f "$dir/CaskaydiaCoveNerdFont-Regular.ttf" ]]
    assert_equal "$(cat "$dir/.lyne-version")" v3.5.1
    assert_equal "$(ls -A "${dir%/*}")" CascadiaCode
    run in_lyne pkg -- 'lyne_pkg_installed ttf-cascadia-code-nerd'
    assert_success
    # Installed: nothing downloaded
    : >"$STUB_LOG"
    run in_lyne pkg -- 'lyne_pkg_install ttf-cascadia-code-nerd'
    assert_success
    run grep -c curl "$STUB_LOG"
    assert_output 0
    # An older release: replaced, its stray files gone
    echo v3.4.0 >"$dir/.lyne-version"
    : >"$dir/old.ttf"
    run in_lyne pkg -- 'lyne_pkg_installed ttf-cascadia-code-nerd'
    assert_failure
    run in_lyne pkg -- 'lyne_pkg_missing ttf-cascadia-code-nerd'
    assert_output ttf-cascadia-code-nerd
    run in_lyne pkg -- 'lyne_pkg_install ttf-cascadia-code-nerd'
    assert_success
    assert_equal "$(cat "$dir/.lyne-version")" v3.5.1
    [[ ! -e "$dir/old.ttf" ]]
}

@test "Fedora: a download that fails returns 1 and keeps the font there was" {
    fedora
    downloads
    local fonts="$HOME/.local/share/fonts/NerdFonts"
    run in_lyne pkg -- 'lyne_pkg_install ttf-nerd-fonts-symbols'
    assert_failure
    assert_line --partial "NerdFontsSymbolsOnly wasn't installed: couldn't download or unpack https://"
    assert_equal "$(ls -A "$fonts")" ""
    # Not an archive: the old version stays
    mkdir -p "$fonts/NerdFontsSymbolsOnly"
    echo v3.4.0 >"$fonts/NerdFontsSymbolsOnly/.lyne-version"
    echo "not a tarball" >"$FAKE_DOWNLOADS/NerdFontsSymbolsOnly.tar.xz"
    run in_lyne pkg -- 'lyne_pkg_install ttf-nerd-fonts-symbols'
    assert_failure
    assert_equal "$(cat "$fonts/NerdFontsSymbolsOnly/.lyne-version")" v3.4.0
    assert_equal "$(ls -A "$fonts")" NerdFontsSymbolsOnly
    run grep -c fc-cache "$STUB_LOG"
    assert_output 0
}

@test "Fedora: the cursor theme downloaded and installed by lyne cursor install, bsdtar first" {
    fedora
    downloads
    run in_lyne pkg -- 'lyne_pkg_install bibata-cursor-theme'
    assert_success
    assert_output --partial "Installing the cursor theme Bibata-Modern-Classic"
    grep -qx "sudo dnf install -y bsdtar" "$STUB_LOG"
    grep -qx "curl -fsSL --retry 2 -o .*/Bibata-Modern-Classic.tar.xz https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Classic.tar.xz" "$STUB_LOG"
    [[ -f "$HOME/.local/share/icons/Bibata-Modern-Classic/cursors/left_ptr" ]]
    run in_lyne pkg -- 'lyne_pkg_installed bibata-cursor-theme'
    assert_success
    : >"$STUB_LOG"
    run in_lyne pkg -- 'lyne_pkg_install bibata-cursor-theme'
    assert_success
    run grep -c curl "$STUB_LOG"
    assert_output 0
    # An archive with no cursor theme: refused, 1
    rm -rf "$HOME/.local/share/icons/Bibata-Modern-Classic"
    tar -cJf "$FAKE_DOWNLOADS/Bibata-Modern-Classic.tar.xz" -C "$BATS_TEST_TMPDIR/src" font
    run in_lyne pkg -- 'lyne_pkg_install bibata-cursor-theme'
    assert_failure
    assert_line --partial "Bibata-Modern-Classic wasn't installed: lyne cursor install refused Bibata-Modern-Classic.tar.xz"
}

@test "Fedora: the dry run only says what it would download" {
    fedora
    downloads
    LYNE_DRY_RUN=1 run in_lyne pkg -- 'lyne_pkg_install ttf-cascadia-code-nerd bibata-cursor-theme'
    assert_success
    assert_line "[dry-run] would download https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/CascadiaCode.tar.xz"
    assert_line "[dry-run] would download https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Classic.tar.xz"
    run grep -c "curl\|dnf install" "$STUB_LOG"
    assert_output 0
    [[ ! -e "$HOME/.local/share/fonts" && ! -e "$HOME/.local/share/icons" ]]
}

@test "by hand: on Fedora the keys with no package there that rpm doesn't know, with their hint" {
    run in_lyne pkg -- 'lyne_pkg_by_hand satty unrar kitty'
    assert_success
    assert_output ""
    fedora
    pkgs kitty
    run in_lyne pkg -- 'lyne_pkg_by_hand satty unrar kitty archlinux-xdg-menu some-new-tool'
    assert_success
    assert_line --index 0 --regexp "^satty: satty isn.t packaged for Fedora: build it from https://github.com/gabm/Satty"
    assert_line --index 1 "unrar: unrar is in RPM Fusion nonfree (https://rpmfusion.org/Configuration), then: sudo dnf install unrar"
    assert_line --index 2 "some-new-tool: no Fedora package known for it yet, try: sudo dnf install some-new-tool"
    assert_equal "${#lines[@]}" 3
    # unrar from RPM Fusion nonfree, installed by hand
    pkgs unrar
    run in_lyne pkg -- 'lyne_pkg_by_hand satty unrar'
    assert_line --index 0 --partial "satty: "
    assert_equal "${#lines[@]}" 1
}

@test "hints: one line per family, from the maps" {
    run in_lyne pkg -- 'lyne_pkg_hint tmux mpvpaper'
    assert_output "sudo pacman -S tmux; yay -S mpvpaper"
    mkdir -p "$HOME/.config/quickshell"
    echo '{"system":{"aurHelper":"paru"}}' >"$HOME/.config/quickshell/state.json"
    run in_lyne pkg -- 'lyne_pkg_hint spotify'
    assert_output "paru -S spotify"
    fedora
    run in_lyne pkg -- 'lyne_pkg_hint neovim fd v4l-utils'
    assert_output "sudo dnf install neovim fd-find v4l-utils"
    run in_lyne pkg -- 'lyne_pkg_hint hyprland zen-browser-bin unknown-pkg ffmpeg archlinux-xdg-menu'
    assert_output "sudo dnf install unknown-pkg; flatpak install flathub app.zen_browser.zen; sudo dnf copr enable lionheartp/Hyprland && sudo dnf install hyprland; sudo dnf install ffmpeg-free libavcodec-freeworld (with RPM Fusion free: https://rpmfusion.org/Configuration)"
    run in_lyne pkg -- 'lyne_pkg_hint unrar'
    assert_output "unrar is in RPM Fusion nonfree (https://rpmfusion.org/Configuration), then: sudo dnf install unrar"
    run in_lyne pkg -- 'lyne_pkg_hint archlinux-xdg-menu'
    assert_output ""
    # What lyne downloads itself
    run in_lyne pkg -- 'lyne_pkg_hint ttf-cascadia-code-nerd bibata-cursor-theme'
    assert_output "unpack https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/CascadiaCode.tar.xz into ~/.local/share/fonts/NerdFonts/CascadiaCode; download https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Classic.tar.xz and run lyne cursor install on it (needs bsdtar: sudo dnf install bsdtar)"
}
