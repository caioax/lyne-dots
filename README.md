<!-- Images and videos live on the orphan `media` branch (readme/), so cloning
     main stays light. Keybindings: regenerate with
     `lua .data/readme/keybinds.lua README.md`. -->

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/logo-dark.svg">
  <img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/logo-light.svg" alt="lyne-dots" width="150">
</picture>

# lyne-dots

**A Hyprland desktop for Arch Linux, with a Quickshell shell you set up from its own Settings app.**<br>
One theme follows the bar, terminal, editor, GTK/Qt apps, Hyprland, Zen Browser and the login screen.

[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?style=flat-square&logo=archlinux&logoColor=white)](https://archlinux.org) [![Hyprland](https://img.shields.io/badge/Hyprland-0.57-58E1FF?style=flat-square&logo=hyprland&logoColor=white)](https://hypr.land) [![Quickshell](https://img.shields.io/badge/Quickshell-QML-7aa2f7?style=flat-square)](https://quickshell.org) [![License](https://img.shields.io/github/license/caioax/lyne-dots?style=flat-square&color=bb9af7)](LICENSE) [![Last commit](https://img.shields.io/github/last-commit/caioax/lyne-dots?style=flat-square&color=9ece6a)](https://github.com/caioax/lyne-dots/commits) [![Ko-fi](https://img.shields.io/badge/Ko--fi-support-f7768e?style=flat-square&logo=ko-fi&logoColor=white)](https://ko-fi.com/caioax)

</div>

https://github.com/user-attachments/assets/2af45d15-e9e0-489d-8346-630e7cb265b6

<div align="center">

```bash
curl -fsSL https://caioax.github.io/lyne-dots/install | bash
```

[Highlights](#highlights) · [Gallery](#gallery) · [Themes](#themes) · [Install](#install) · [Update](#update) · [Reference](#reference) · [Credits](#credits)

</div>

## Highlights

<table>
<tr>
<td width="33%" valign="top">

**A Settings app for everything**<br>
30 pages: appearance, bar, launcher, dashboard, lock screen, monitors, GPUs, workspaces, keybinds, autostart. Searchable, applied live, in English or Português (Brasil). No config files to edit.

</td>
<td width="33%" valign="top">

**Themes that reach every app**<br>
13 presets plus Material You from the wallpaper. Switching fades the shell and Hyprland's borders and recolors kitty, Neovim, GTK/Qt apps, icons, Zen Browser and the login screen.

</td>
<td width="33%" valign="top">

**Make your own theme**<br>
Start from a color, a wallpaper or another theme; an OKLCH picker and a live preview do the rest. Wallpapers in the theme's colors are rendered for it.

</td>
</tr>
<tr>
<td valign="top">

**A shell with templates**<br>
Bar, launcher, Quick Settings, OSD, lock screen and power menu each come in several styles, previewed in Settings before you pick one. Fonts, opacity, radius, shadows and gaps are yours too.

</td>
<td valign="top">

**Wallpapers, still or moving**<br>
Images or videos (mp4, webm, mkv) with a frame rate cap and a pause on battery. A library with favorites, renaming and folder imports, and a picker on <kbd>Super</kbd> + <kbd>B</kbd>.

</td>
<td valign="top">

**Dashboard and notifications**<br>
Calendar, weather, system stats and a player with synced lyrics, one swipe apart. A bell in the bar keeps the history, one card per conversation, with do not disturb.

</td>
</tr>
<tr>
<td valign="top">

**Monitors and workspaces**<br>
Drag monitors on a map with a keep-or-revert timer, give each monitor its own workspaces, choose which GPU renders on hybrid laptops.

</td>
<td valign="top">

**Neovim and tmux per project**<br>
Files you open from any terminal go to the project's one Neovim, and tmux keeps a session per project. Space shows the keys that follow; <code>&lt;leader&gt;fk</code> searches every shortcut.

</td>
<td valign="top">

**Install once, then update**<br>
Every question first, then an unattended install with a progress bar. <code>lyne update</code> pulls, syncs your settings and runs migrations; the shell tells you when a release is out and shows what's new.

</td>
</tr>
</table>

## Gallery

Every shot below is the same shell, set up differently from Settings. Bar template and position, fonts, opacity, corner radius, gaps, borders, and the style of the launcher, lock screen, OSD, power menu and each bar module all mix freely, so these are only a few of the combinations.

<table>
<tr>
<td width="50%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/shell/docked-tokyonight.webp" alt="Tokyo Night"></td>
<td width="50%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/shell/floating-rose-pine.webp" alt="Rose Pine"></td>
</tr>
<tr>
<td align="center"><sub>Tokyo Night: docked bar with corners, CaskaydiaCove, Dashboard › Media</sub></td>
<td align="center"><sub>Rose Pine: floating bar at the bottom, JetBrains Mono, rounder corners, the launcher's calculator</sub></td>
</tr>
<tr>
<td width="50%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/shell/islands-catppuccin-mocha.webp" alt="Catppuccin Mocha"></td>
<td width="50%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/shell/square-gruvbox.webp" alt="Gruvbox"></td>
</tr>
<tr>
<td align="center"><sub>Catppuccin Mocha: islands bar, Iosevka, 75% opacity, thicker borders, Quick Settings</sub></td>
<td align="center"><sub>Gruvbox: docked bar at the bottom, Mononoki, no gaps or rounding, notifications</sub></td>
</tr>
<tr>
<td width="50%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/shell/floating-catppuccin-latte.webp" alt="Catppuccin Latte"></td>
<td width="50%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/shell/lock-mono.webp" alt="Mono"></td>
</tr>
<tr>
<td align="center"><sub>Catppuccin Latte: floating bar, Dashboard › Weather</sub></td>
<td align="center"><sub>Mono: islands bar at the bottom, the lock screen's cards style</sub></td>
</tr>
</table>

## Themes

Switch from Settings › Theme, the Quick Settings palette button or `lyne theme set <name>`. Each theme brings its own generated wallpaper; the shots here use wallpapers from the community (see [Credits](#credits)).

<table>
<tr>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/tokyonight.webp" alt="Tokyo Night"><br><sub>Tokyo Night</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/catppuccin-mocha.webp" alt="Catppuccin Mocha"><br><sub>Catppuccin Mocha</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/dracula.webp" alt="Dracula"><br><sub>Dracula</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/gruvbox.webp" alt="Gruvbox Dark"><br><sub>Gruvbox Dark</sub></td>
</tr>
<tr>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/nord.webp" alt="Nord"><br><sub>Nord</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/rose-pine.webp" alt="Rose Pine"><br><sub>Rose Pine</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/mono.webp" alt="Mono"><br><sub>Mono</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/tokyonight-light.webp" alt="Tokyo Night Day"><br><sub>Tokyo Night Day</sub></td>
</tr>
<tr>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/catppuccin-latte.webp" alt="Catppuccin Latte"><br><sub>Catppuccin Latte</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/gruvbox-light.webp" alt="Gruvbox Light"><br><sub>Gruvbox Light</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/nord-light.webp" alt="Nord Light"><br><sub>Nord Light</sub></td>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/rose-pine-dawn.webp" alt="Rose Pine Dawn"><br><sub>Rose Pine Dawn</sub></td>
</tr>
<tr>
<td align="center" width="25%"><img src="https://raw.githubusercontent.com/caioax/lyne-dots/media/readme/themes/mono-light.webp" alt="Mono Light"><br><sub>Mono Light</sub></td>
<td align="center" valign="middle" width="25%"><b>+ Material You</b><br><sub>colors from your wallpaper<br>(<code>lyne theme auto</code>)</sub></td>
</tr>


A theme sets the colors of:

| Target | What changes |
| --- | --- |
| Quickshell | Every panel, with a color fade on switches |
| Hyprland | Active and inactive borders, shadow (faded too) |
| kitty | Terminal palette, cursor, tabs |
| Neovim | The `lyne` colorscheme, sent to running instances |
| Icons | The icon theme's dark or light variant |
| GTK / Qt / KDE apps | Colors and light or dark variant |
| Zen Browser | Toolbars, tabs and menus (`lyne zen enable`) |
| Login screen | lyne-sddm's colors and wallpaper (`lyne sddm install`) |
| Wallpaper | The theme's wallpaper (optional) |

Keeping your own kitty or Neovim config (installed without the terminal or editor category)? The shell still writes the colors for them:

- **kitty:** add `include current-theme.conf` to your `~/.config/kitty/kitty.conf`.
- **Neovim:** copy `nvim/.config/nvim/colors/lyne.lua` and `nvim/.config/nvim/lua/lyne/` into your config and use `colorscheme lyne`; open instances using it follow theme switches.

## Install

**Requirements:** Arch Linux (or a close derivative), a user with `sudo`, and an internet connection.

```bash
curl -fsSL https://caioax.github.io/lyne-dots/install | bash
```

It clones the repo into `~/.lyne-dots` (installing `git` if needed) at the latest [release](https://github.com/caioax/lyne-dots/releases), the Stable channel's version, and starts the installer. Prefer to read it first? [`bootstrap.sh`](bootstrap.sh) is short.

The installer asks everything first:

1. **Packages:** pick categories (core, terminal, editor, apps, utils, fonts, quickshell, theming). The shell's own files (Hyprland, Quickshell, `~/.local/`) are always linked; **terminal** also links the kitty, Zsh, tmux and fastfetch configs, **editor** the Neovim one and **theming** the GTK, Qt and KDE ones. Leave a category out and your configs for it stay as they are.
2. **Graphics:** the GPUs it found; for NVIDIA, the driver (open or 580xx, optionally 32-bit) and its environment. Which GPU renders stays automatic (Settings › Hyprland › Graphics changes it).
3. **Login screen:** where SDDM is the display manager, whether to install the lyne-sddm theme, which follows your theme and wallpaper.
4. **Reboot** when done, then a review screen with the packages to link and every file of yours that will be replaced.

After the sudo password (asked once, kept alive), it installs without further questions, with a progress bar and the latest output. Files it replaces go to `~/.lyne-dots-backup/<date>/`; the full log is in `~/.cache/lyne/install-<date>.log`. Changed your mind later? `lyne link nvim` links a package (your files to the backup first) and `lyne unlink nvim` brings yours back.

<details>
<summary><b>Installer options</b></summary>

| Option | What it does |
| --- | --- |
| `--dry-run` | Change nothing: a throwaway HOME and stand-ins for sudo, pacman, yay... |
| `--answers FILE` | Unattended: answers as `id=value` lines (`categories=`, `nvidia=`, `gpu_order=`, `sddm=`, `reboot=`) |
| `--packages NAME` | Install one category (`--packages nvidia` installs or fixes the driver) |
| `--stow-only` | Only link the dotfiles again: the packages linked before (`lyne link` adds others) |
| `--setup-only` | Only create the local Hyprland files |

More in [.install/README.md](.install/README.md).

</details>

## Update

```bash
lyne update
```

Updates the dotfiles, adds new settings to your `state.json` without touching the ones you changed, runs pending migrations (new packages, moved files) and reloads Quickshell. Settings › System › About shows when an update is available and runs it for you.

Two channels, picked in Settings › System › About or with `lyne update channel`:

- **Stable** (default): the newest [release](https://github.com/caioax/lyne-dots/releases).
- **Latest**: every change as soon as it lands on `main`.

Switching back to Stable never goes back in time: you stay where you are until the next release.

> [!NOTE]
> Changes you made inside `~/.lyne-dots` are listed first, and you choose to stash them (`git stash pop` brings them back), discard them or cancel. Keep personal changes in `~/.config/hypr/local/` or in Settings, which are not tracked.

## Reference

<details>
<summary><b>lyne CLI</b></summary>

`lyne` is installed to `~/.local/bin`. Run `lyne <command> --help` for subcommands.

| Command | Description |
| --- | --- |
| `lyne theme` | Show the theme; `list`, `set <name>`, `auto` (Material You), `scheme dark\|light` |
| `lyne update` | Update to the channel's version, sync `state.json`, run migrations, reload Quickshell; `status`, `channel stable\|latest` |
| `lyne reload` | Restart Quickshell |
| `lyne cursor` | Cursor theme and size; `list`, `set <theme> [size]`, `install <archive>` |
| `lyne icons` | Icon theme (dark and light variants follow the theme); `list`, `set <theme>` |
| `lyne sddm` | The lyne-sddm login screen; `install`, `apply`, `status` |
| `lyne nvim` | `open <file> [line]` in the project's Neovim, inside tmux |
| `lyne state` | Edit `state.json`; `sync`, `rebuild` |
| `lyne migrate` | `list`, `run`, `done` for migrations |
| `lyne link` | Each dotfiles package, linked or not; `lyne link <package>` links one the install left out |
| `lyne unlink` | Removes a package's links and brings back your files from the backup |
| `lyne monitors` | Monitor rules from Settings; revert a trial or reset them |
| `lyne workspaces` | Each monitor's workspace blocks |
| `lyne keyboard` | Layouts, options and per-keyboard layouts |
| `lyne autostart` | What starts at login |
| `lyne gpu` | GPUs found; `order`, `links` |
| `lyne nvidia` | NVIDIA driver status; `install` installs or fixes it |
| `lyne zen` | Zen Browser profiles that follow the theme |
| `lyne whatsapp` | Open WhatsApp Web (the app of the WhatsApp special) |
| `lyne welcome` | Open the welcome screen again |
| `lyne git` | Run git in the dotfiles repository |

</details>

<details>
<summary><b>Keybindings</b></summary>

Every bind below can be changed or turned off in Settings › Hyprland › Keybinds, where you can also add your own. Prefer the arrow keys over H / J / K / L? Pick Arrows (or Both) under Navigation keys there. <kbd>Super</kbd> + left / right drag moves / resizes windows.

<!-- keybinds:start -->

**Apps**

| Keys | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>Enter</kbd> | Terminal |
| <kbd>Super</kbd> + <kbd>D</kbd> | File manager |
| <kbd>Super</kbd> + <kbd>Z</kbd> | Browser |

**Windows**

| Keys | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>Q</kbd> | Close window |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>Space</kbd> | Toggle floating |
| <kbd>Super</kbd> + <kbd>F</kbd> | Fullscreen |
| <kbd>Super</kbd> + <kbd>Tab</kbd> | Split / swap with main / column width |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>Tab</kbd> | Previous column width (scrolling) |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>Tab</kbd> | Next window layout |
| <kbd>Super</kbd> + <kbd>,</kbd> | Swap column left (scrolling) |
| <kbd>Super</kbd> + <kbd>.</kbd> | Swap column right (scrolling) |
| <kbd>Super</kbd> + <kbd>[</kbd> | Join / leave previous column (scrolling) |
| <kbd>Super</kbd> + <kbd>]</kbd> | Join / leave next column (scrolling) |
| <kbd>Super</kbd> + <kbd>C</kbd> | Center column (scrolling) |
| <kbd>Super</kbd> + <kbd>R</kbd> | Fit visible columns (scrolling) |
| <kbd>Super</kbd> + <kbd>H / L / K / J</kbd> | Focus left / right / up / down |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>H / L / K / J</kbd> | Move window left / right / up / down |
| <kbd>Super</kbd> + <kbd>Alt</kbd> + <kbd>H</kbd> | Shrink width |
| <kbd>Super</kbd> + <kbd>Alt</kbd> + <kbd>L</kbd> | Grow width |
| <kbd>Super</kbd> + <kbd>Alt</kbd> + <kbd>K</kbd> | Shrink height |
| <kbd>Super</kbd> + <kbd>Alt</kbd> + <kbd>J</kbd> | Grow height |

**Workspaces**

| Keys | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>1–0</kbd> | Go to workspace 1–10 |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>1–0</kbd> | Move window to workspace 1–10 |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>L</kbd> | Next workspace |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>H</kbd> | Previous workspace |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>L</kbd> | Move window to next workspace |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>H</kbd> | Move window to previous workspace |

**Media**

| Keys | Action |
| --- | --- |
| <kbd>Volume Up</kbd> | Volume up |
| <kbd>Volume Down</kbd> | Volume down |
| <kbd>Mute</kbd> | Mute |
| <kbd>Mic Mute</kbd> | Mute microphone |
| <kbd>Brightness Up</kbd> | Brightness up |
| <kbd>Brightness Down</kbd> | Brightness down |
| <kbd>Next</kbd> | Next track |
| <kbd>Pause</kbd> or <kbd>Play</kbd> | Play / pause |
| <kbd>Previous</kbd> | Previous track |

**Shell**

| Keys | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>=</kbd> | Zoom in |
| <kbd>Super</kbd> + <kbd>-</kbd> | Zoom out |
| <kbd>Super (tap)</kbd> | App launcher |
| <kbd>Super</kbd> + <kbd>V</kbd> | Clipboard history |
| <kbd>Print</kbd> | Screenshot |
| <kbd>Super</kbd> + <kbd>End</kbd> | Power menu |
| <kbd>Super</kbd> + <kbd>Esc</kbd> | Lock screen |
| <kbd>Super</kbd> + <kbd>B</kbd> | Wallpaper picker |
| <kbd>Super</kbd> + <kbd>I</kbd> | Settings |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>R</kbd> | Reload Quickshell |

**Keyboard**

| Keys | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>Space</kbd> | Next keyboard layout |

**Special workspaces**

| Keys | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>W</kbd> | Toggle WhatsApp |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>W</kbd> | Move window to WhatsApp |
| <kbd>Super</kbd> + <kbd>M</kbd> | Toggle Music |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>M</kbd> | Move window to Music |

<!-- keybinds:end -->

</details>

<details>
<summary><b>Repository layout</b></summary>

Each top-level folder is a [GNU Stow](https://www.gnu.org/software/stow/) package linked into `$HOME`: `quickshell/`, `hyprland/` and `local/` always, the others with their installer category (`lyne link` shows which are linked). The repo doesn't have to stay at `~/.lyne-dots`: the `lyne` command, the session and the shell follow where it really is.

| Folder | Contents |
| --- | --- |
| `quickshell/` | The shell: bar, launcher, dashboard, notifications, OSD, lock, power, screenshots, Settings |
| `hyprland/` | Hyprland config in Lua (`conf/`), plus `local/` for per-machine files |
| `kitty/`, `zsh/`, `tmux/`, `nvim/` | Terminal, shell (Oh My Zsh + Powerlevel10k), multiplexer, editor |
| `theming/`, `kde/` | GTK 3/4, Qt 5/6 and KDE color settings |
| `fastfetch/` | System info |
| `local/` | Scripts, the `lyne` command, themes and wallpapers (`~/.local/`) |
| `.install/` | Installer libraries, package lists and setup |
| `.data/` | Default themes, wallpapers and their generator, state defaults, CLI commands and migrations |

</details>

<details>
<summary><b>Customization</b></summary>

- **Settings first.** Almost everything is in Settings (<kbd>Super</kbd> + <kbd>I</kbd>). Its values live in `~/.config/quickshell/state.json`; `lyne state` opens it.
- **Language**: English or Português (Brasil), in Settings › Profile & Region (Automatic follows your system). Dates and numbers follow it.
- **Machine-specific Hyprland files** live in `~/.config/hypr/local/` (not tracked). Settings writes `settings.lua`, `monitors.lua` and `gpus.lua` there; any other `.lua` file you add is loaded too.
- **Themes** are JSON files in `~/.local/themes/`. Create one in Settings › Theme › New theme, or copy a file from `.data/themes/`.
- **Wallpapers** live in `~/.local/wallpapers/`, with each theme's in `themes/<theme>/`. `.data/wallpapers/generator/generate.py --theme-file <json>` renders the contour wallpaper for any palette.

</details>

<details>
<summary><b>Languages and translations</b></summary>

The shell speaks English and Português (Brasil). Every string goes through an `I18n` singleton with one JSON file per language in `quickshell/.config/quickshell/i18n/`, so a new language needs no code:

```sh
node tools/i18n.js add de "Deutsch"   # creates i18n/de.json, every value empty
node tools/i18n.js extract            # after translating: refresh the language list
node tools/i18n.js check              # placeholders, plural forms, files up to date
```

Partial translations work (untranslated strings show in English). [i18n/README.md](quickshell/.config/quickshell/i18n/README.md) has the rules (placeholders, plurals, contexts, date formats), how to try a language live and the pseudo-language for finding untranslated or cut text.

</details>

## Credits

- [Caelestia shell](https://github.com/caelestia-dots/shell): inspiration for many of the shell's panels and its Settings
- [HyprQuickFrame](https://github.com/Ronin-CK/HyprQuickFrame): the screenshot tool's starting point
- [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell): inspiration for the installer's TUI layout and its questions before installing
- [Quickshell](https://quickshell.org), [Hyprland](https://hypr.land), [matugen](https://github.com/InioX/matugen), [awww](https://codeberg.org/LGFae/awww), [cliphist](https://github.com/sentriz/cliphist), [cava](https://github.com/karlstav/cava), [tesseract](https://github.com/tesseract-ocr/tesseract)
- Weather from [Open-Meteo](https://open-meteo.com); lyrics from [LRCLIB](https://lrclib.net) and NetEase
- Wallpapers in the screenshots: [rose-pine/wallpapers](https://github.com/rose-pine/wallpapers), [dracula/wallpaper](https://github.com/dracula/wallpaper), [orangci/walls-catppuccin-mocha](https://github.com/orangci/walls-catppuccin-mocha), [linuxdotexe/nordic-wallpapers](https://github.com/linuxdotexe/nordic-wallpapers), [AngelJumbo/gruvbox-wallpapers](https://github.com/AngelJumbo/gruvbox-wallpapers), [D3Ext/aesthetic-wallpapers](https://github.com/D3Ext/aesthetic-wallpapers), [FrenzyExists/wallpapers](https://github.com/FrenzyExists/wallpapers), [dharmx/walls](https://github.com/dharmx/walls); all credit to their artists

## Support

If lyne-dots is useful to you, you can support it on [GitHub Sponsors](https://github.com/sponsors/caioax) or [Ko-fi](https://ko-fi.com/caioax).

## License

[GPL-3.0](LICENSE)
