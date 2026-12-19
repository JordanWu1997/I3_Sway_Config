# I3_Sway_Config

Backup for my configuration of i3WM (X11) and SwayWM (Wayland),
and configurations of applications for the working environment in X11/Wayland.
The i3WM configuration has been migrated to SwayWM; both are maintained side by side.
For SwayWM details and the migration record, please check `./config/sway/README.md`

# Table of Contents

<details open>
<summary>Click to expand/shrink</summary>

- [I3_Sway_Config](#i3_sway_config)
- [Context](#context)
  - [Repository Structure](#repository-structure)
  - [Sway/Wayland Support Status](#swaywayland-support-status)
  - [Section 1 - Demo Current Customization](#section-1---demo-current-customization)
    - [Features in My Configuration](#features-in-my-configuration)
    - [My Workflow Demo](#my-workflow-demo)
  - [Section 2 - Details of i3 Environment](#section-2---details-of-i3-environment)
    - [1. My i3 Environment](#1-my-i3-environment)
    - [2. Startup Programs](#2-startup-programs)
    - [3. Wallpapers](#3-wallpapers)
    - [4. Theme and Fonts](#4-theme-and-fonts)
  - [Section 3 - First Time Usage for i3](#section-3---first-time-usage-for-i3)
    - [1. Configuration/Environment Installer](#1-configurationenvironment-installer)
    - [2. Optional Configuration](#2-optional-configuration)
  - [Section 4 - Mode Usage for i3](#section-4---mode-usage-for-i3)
    - [1. Keybinding-related Mode](#1-keybinding-related-mode)
    - [2. System-related Mode](#2-system-related-mode)
    - [3. Multimedia-related Mode](#3-multimedia-related-mode)
    - [4. Window/Workspace-related Mode](#4-windowworkspace-related-mode)
    - [5. Customization-related Mode](#5-customization-related-mode)
  - [Section 5 - Mouse Usage for i3](#section-5---mouse-usage-for-i3)
    - [1. Touchpad Usage](#1-touchpad-usage)
    - [2. Mouse Usage](#2-mouse-usage)
  - [Section 6 - Keybinding Usage for i3](#section-6---keybinding-usage-for-i3)
    - [1. Prefix: Winkey](#1-prefix-winkey)
    - [2. Prefix: Winkey + Shift](#2-prefix-winkey--shift)
    - [3. Prefix: Ctrl + Alt](#3-prefix-ctrl--alt)
    - [4. Miscellaneous](#4-miscellaneous)
  - [Reference for i3 Setup](#reference-for-i3-setup)

Created by [gh-md-toc](https://github.com/ekalinin/github-markdown-toc)

</details>

# Context

<details open>
<summary>Click to expand/shrink</summary>

## Repository Structure

<details open>

- `config/`: Contains all configuration files (i3, sway, kitty, rofi, etc.) and scripts.
- [i3 script map and maintenance guide](config/i3/script/README.md): entry points, theme state, display profiles, and checks.
- `installation/`: Contains installation scripts for different Linux distributions.
- `demo/`: Screenshots and demo assets.
- `dotfile/`: Shell configuration snippets (to be added to `.bashrc`, `.zshrc`, etc.).
- `etc/`: System-wide configuration files (if any).
- `misc/`: Miscellaneous files.

</details>

## Sway/Wayland Support Status

<details>

> [!NOTE]
> **SwayWM configuration is MIGRATED** from the i3WM configuration (tested on Ubuntu 24.04, sway 1.9).

Both window managers are maintained side by side: the i3WM (X11) setup in `config/i3/` and the
SwayWM (Wayland) setup in `config/sway/`, sharing scripts, wallpapers and application configs.
- Install the sway environment with `installation/install_sway.sh` (after the i3 installer).
- X11-only tools were replaced by Wayland equivalents (e.g. `picom` → sway opacity/SwayFX,
  `xrandr` → `swaymsg output`/kanshi, `flameshot` → grim + slurp, `ibus` → fcitx5);
  see `config/sway/doc/07_I3_SWAY_CORRESPONDENCE.md` for the full application and script mapping.
- The few features that have no Wayland equivalent are listed in
  `config/sway/doc/00_MIGRATION_OVERVIEW.md`; the migration process is in
  `config/sway/doc/06_MIGRATION_PROCESS.md`.

</details>

## Section 1 - Demo Current Customization

<details open>
<summary>Click to expand/shrink</summary>

![alt text](./demo/MY_I3WM_WAL_DEMO_03.png "Title")
![alt text](./demo/MY_I3WM_WAL_DEMO_05.png "Title")

### Features in My Configuration

Note: the term "window" used in this configuration actually refers to "container" in the i3 window manager

- [x] __Dynamic Dwindling Layout__: auto-split window in long-side. (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Dynamic Master-Stack Layout__: auto-split window in master-stack layout. (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Window Auto-mark__: auto-mark window for moving/swapping. (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Pywal Integration__: change color theme based on wallpaper. (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Keyboard-driven Working Environment__: (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Customized Rofi__: easy-to-use selector/launcher. (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Customized Conky__: system monitor and keybinding hinter. (Check [Section 2](#section-2---details-of-i3-environment))
- [x] __Omnisearch__: one rofi entry (`[Winkey]`+`[\]`) for apps, windows, files, text and PDF search; `[Winkey]`+`[?]` opens its keybinding page. (Check [Section 6](#4-miscellaneous))
- [x] __Desktop Session Services__: XDG autostart (`dex`), saved passwords (`gnome-keyring`), polkit agent on Ubuntu and Fedora. (Check [Section 2](#2-startup-programs))
- [x] __Configuration Installer Script__: scripts to apply this configuration. (Check [Section 3](#section-3---first-time-usage-for-i3))
- [x] __Various Mode Usage__: organize related functions into modes to keep keybindings simple. (Check [Section 4](#section-4---mode-usage-for-i3))
- [x] __Mouse/Trackpad Usage__: empower mouse/trackpad to do more things. (Check [Section 5](#section-5---mouse-usage-for-i3))
- [x] __Fully Documented Keybinding and i3-userguide-like Cheat sheet__: (Check [Section 6](#section-6---keybinding-sheet-for-i3))
- [x] __Configuration Documentation__: Document my configuration setup details in [./config](./config) directory
- [ ] __Workflow Demo__: theme changing, mode usage, keyboard-driven workflow (Check [My Workflow Demo](#my-workflow-demo))

</details>

### My Workflow Demo

[My workflow note](https://github.com/JordanWu1997/Knowlodge_Base/blob/main/workflow/My_Frequently_Used_Program_Shortcuts.md)

## Section 2 - Details of i3 Environment

<details>
<summary>Click to expand/shrink</summary>

### 1. My i3 Environment

<details open>
<summary>Click to expand/shrink</summary>

- Display Manager: [GNOME display manager (GDM)](https://gitlab.gnome.org/GNOME/gdm)
- i3 Window Manager: [i3](https://github.com/i3/i3) `4.24` (i3-gaps merged since `4.22`)
- Status Bar: [i3 bar](https://i3wm.org/docs/userguide.html#_configuring_i3bar) `4.24` + [bumblebee-status](https://github.com/tobi-wan-kenobi/bumblebee-status) `2.0.5`
- Terminal: [kitty](https://github.com/kovidgoyal/kitty) `0.32.2`
- Shell: [fish](https://github.com/fish-shell/fish-shell) `3.7.0` + [oh-my-fish](https://github.com/oh-my-fish/oh-my-fish) `7` + [starship](https://starship.rs/) `1.24.2`
- Terminal Multiplexer: [tmux](https://github.com/tmux/tmux) `3.4` + [my configuration](https://github.com/JordanWu1997/Vim_Tmux_Config)
- Text Editor: [neovim](https://github.com/neovim/neovim) `0.9.5` + [my configuration](https://github.com/JordanWu1997/Vim_Tmux_Config)
- Application Launcher: [rofi](https://github.com/davatorium/rofi) `2.0.0 (next)`
- Theme Configurer: [pywal](https://github.com/dylanaraps/pywal) `3.3.1`
- GTK Theme Changer: [lxappearance](https://github.com/lxde/lxappearance)
- Qt/KDE Theme Change: [Kvantum](https://github.com/tsujan/Kvantum)
- X Compositor: [picom](https://github.com/jonaburg/picom) `vgit-65ad7`
- Notification Daemon: [dunst](https://github.com/dunst-project/dunst) `1.9.2`
- GUI File Manager: [Nautilus](https://gitlab.gnome.org/GNOME/nautilus)
- TUI File Manager: [ranger](https://github.com/ranger/ranger) `1.9.3`
- Web Browser: [Brave browser](https://brave.com/) + [vimium](https://vimium.github.io/)
- PDF viewer: [zathura](https://github.com/pwmt/zathura) + [zathura-pywal](https://github.com/GideonWolfe/Zathura-Pywal)

</details>

### 2. Startup Programs

<details open>
<summary>Click to expand/shrink</summary>

- [xrandr](https://www.x.org/wiki/Projects/XRandR/): multi-monitor arrangement
- [pywal](https://github.com/dylanaraps/pywal): color theme autotune by wal
- [feh](https://github.com/derf/feh): image viewer, wallpaper changer
- [conky](https://github.com/brndnmtthws/conky): system monitor for X window
- [polkit-gnome](https://gitlab.gnome.org/Archive/policykit-gnome): GUI software authentication support (path picked automatically: Ubuntu `/usr/lib/policykit-1-gnome/`, Fedora `/usr/libexec/`)
- [gnome-keyring](https://gitlab.gnome.org/GNOME/gnome-keyring): saved passwords (Secret Service) for browsers, VS Code, Wi-Fi keys, `git-credential-libsecret`
- [dex](https://github.com/jceb/dex): XDG autostart (`~/.config/autostart`, `/etc/xdg/autostart`) via [i3_autostart_operator.sh](./config/i3/script/i3_autostart_operator.sh)
  - Skips entries i3 already starts (nm-applet, blueman, picom, parcellite, ibus, kdeconnect, flameshot, ...) so nothing runs twice
  - Preview what would run: `i3_autostart_operator.sh list`
- [NetworkManger](https://fedoraproject.org/wiki/Tools/NetworkManager): network manager
- [blueman](https://fedoraproject.org/wiki/Features/Blueman): bluetooth manager
- [udiskie](https://github.com/coldfix/udiskie): USB/removable drive auto-mount (under `/media/$USER/<label>`), with notifications and a tray icon to unmount/eject (no tray icon on sway)
  - [config/udiskie/config.yml](./config/udiskie/config.yml) ignores snap package loop devices, so unmount-all and the tray menu only show real drives
- [imwheel](http://imwheel.sourceforge.net/): mouse speed manager
- [ibus-chewing](https://github.com/definite/ibus-chewing): input method for chewing
- [xss-lock](https://bitbucket.org/raymonad/xss-lock/src/master/): X session lock
  - Dims all screens 10 s before the idle lock and skips the lock during fullscreen or calls; how it works, how to test it with `xset` and how to restore: [Screen Lock and Idle Dimming](./config/i3/doc/i3_customization_note.md#screen-lock-and-idle-dimming)
  - Locking pauses playing media (playerctl) and lists what was paused after unlock
- [parcellite](https://github.com/rickyrockrat/parcellite): clipboard applet
- [flashfocus](https://github.com/fennerm/flashfocus): flash when changing focus
- [dunst](https://github.com/dunst-project/dunst): notification daemon (+ [i3_notify_logger.sh](./config/i3/script/i3_notify_logger.sh) for notification history)
- [flameshot](https://github.com/flameshot-org/flameshot): screenshot tool (background daemon)
- [libinput-gestures](https://github.com/bulletmark/libinput-gestures): touchpad gestures
- [kdeconnectd](https://community.kde.org/KDEConnect): mobile phone connector
- [bumblebee-status](https://github.com/tobi-wan-kenobi/bumblebee-status): i3 status bar information support
- [rjekker/i3-battery-popup](https://github.com/rjekker/i3-battery-popup): battery warning for laptop
- [lincheney/i3_automark.py](https://github.com/lincheney/i3-automark/blob/master/i3-automark.py): auto-mark i3 window (with preset mark)
  - [i3_automark_daemon.py](./config/i3/script/i3_automark_daemon.py): my modification of `i3_automark.py`
- [nwg-piotr/autotiling.py](https://github.com/nwg-piotr/autotiling): auto-tile i3 window (dwindling, master-stack layout)
- [jonaburg/picom](https://github.com/jonaburg/picom): X compositor for blur, transparency, animation support
- [Airblader/unclutter-xfixes](https://github.com/Airblader/unclutter-xfixes): auto-hide mouse cursor
- [i3_system_status.sh](./config/i3/script/i3_system_status.sh): login summary notification of session states that may surprise you (volume, caffeine, autotiling, bar mode, Caps Lock)

</details>

### 3. Wallpapers

<details open>
<summary>Click to expand/shrink</summary>

- Fedora 33/34 Built-in Logo: [Logos](<https://en.wikipedia.org/wiki/Fedora_(operating_system)>)
- Default Wallpapers: [Arc Dark Fedora Wallpaper](https://www.reddit.com/r/Fedora/comments/8zji6j/by_request_clean_and_simple_arc_dark_fedora/)
- Default Lock Screen Wallpaper: [Thinkpad Trackpoint Wallpaper](https://www.wallpaperflare.com/thinkpad-lenovo-full-frame-close-up-no-people-pattern-indoors-wallpaper-hivip)
- [Optional] More Wallpapers from dt: [Wallpapers](https://gitlab.com/dwt1/wallpapers)

</details>

### 4. Theme and Fonts

<details open>
<summary>Click to expand/shrink</summary>

- Theme: [Arc-Dark-solid](https://github.com/horst3180/arc-theme)
- Icon: [Papirus dark](https://www.gnome-look.org/p/1166289/)
- GUI Font: [SAN regular](https://fonts.google.com/specimen/Open+Sans)
- TUI Font: [DroidSansMono Nerd Font Bold](https://github.com/ryanoasis/nerd-fonts/blob/master/patched-fonts/DroidSansMono/complete/Droid%20Sans%20Mono%20Nerd%20Font%20Complete%20Mono.otf)

</details>
</details>

## Section 3 - First Time Usage for i3

<details>
<summary>Click to expand/shrink</summary>

### 1. Configuration/Environment Installer

<details open>
<summary>Click to expand/shrink</summary>

- **Supported OS / Pre-requisites**
    - **Ubuntu 22.04 LTS / 24.04 LTS** (via `apt`)
    - **Fedora** (via `dnf`)
    - **Other distros**: You may need to adapt the installation scripts manually.
    - **Dependencies**: The scripts will attempt to install all necessary dependencies (i3, rofi, kitty, etc.). Sudoprivileges are required.

- **CRITICAL**: You **MUST** clone this repository to `$HOME/Desktop/I3_Sway_Config` for the installation scripts to work correctly.
    ```bash
    cd ~/Desktop
    git clone https://github.com/JordanWu1997/I3_Sway_Config.git
    ```
- Run the installer script specific to your distribution in `./installation/` directory
    - `install_apt_ubuntu_2404_LTS.sh`: for Ubuntu 24.04 LTS
    - `install_apt_ubuntu_2204_LTS.sh`: for Ubuntu 22.04 LTS
    - `install_dnf.sh`: for Fedora (dnf package manager)
- At the login screen, choose **i3 (themed)** to apply the saved wal colors before
  i3 starts. On an existing installation, run
  `./installation/install_i3_themed_session.sh` once to add that session entry.
  The stock **i3** entry still applies wal, then reloads i3 after it finishes.
  Theme mode uses `1`/`2` for wallpaper palettes, `3` for pywal built-in
  palettes, `4` for downloaded local templates, and `0` for wallpaper only.
  Shift with `1`–`4` also refreshes theme-aware applications; `s` shows the
  saved choice. The themed-session installer prepares the local templates.
- Includes
  - __1. Add Environment Variables__
    - Add `I3_SCRIPT` to `$PATH` to dotfile
    - Add `I3_SCRIPT` to dotfile
    - Add `WALLPAPERI3` to dotfile
    - Note: dotfile here corresponds to `$SHELL`, (e.g. `bash`/`zsh` -> `.bashrc`/`.zshrc`, others -> `.profile`)
  - __2. Backup Old Configuration and Link/Copy New Configuration__
    - Backup old configuration file `$HOME/.config/*` to `$HOME/.config_backup` directory
    - Link/Copy configuration in git repository `./config/*` to `$HOME/.config` directory
  - __3. Install Programs for Work Environment__
    - You can install them all or go through every packed installation one by one

</details>

### 2. Optional Configuration

<details open>
<summary>Click to expand/shrink</summary>

- Optional configuration that you can try
- Includes
  - __1. Terminal Emulator Pywal Color Support__

    - __NO NEED__ for kitty terminal emulator if using my configuration `./config/kitty/kitty.conf`

    - Add the following lines to shell (e.g. bash/zsh/fish) dotfile (e.g. `~/.bashrc`/`~/.zshrc`/`~/.config/fish/config`) for pywal color support

      ```
      [ -f {$HOME}/.cache/wal/sequences ] && /usr/bin/cat {$HOME}/.cache/wal/sequences
      ```

  - __2. Preset Workspace Name Renaming__

    - My preset workspace naming style is a combination of a capital letter (A~D) and a one-digit number (1~9+0), which has 40 workspaces in total

    - Workspace name is preset in my configuration `./config/i3/config.d/i3_workspace_name.config`, you can modify it using the following syntax (the prefix number will be stripped in i3 bar workspace)

      - From

        ```
        set $ws1 "1:A1" # Change 1:A1 to 1:NEW_NAME_1
        set $ws2 "2:A2" # Change 2:A2 to 2:NEW_NAME_2
        ...
        ```

      - To

        ```
        set $ws1 "1:NEW_NAME_1" # Now workspace 1 is renamed to 1:NEW_NAME_1
        set $ws2 "2:NEW_NAME_2" # Now workspace 2 is renamed to 2:NEW_NAME_2
        ...
        ```

    - After finishing renaming process, run `./config/i3/script/i3_genereate_workspace_name_list.sh`

      - This is to generate a workspace name list for rofi selector for further workspace manipulation

</details>
</details>

## Section 4 - Mode Usage for i3

<details>
<summary>Click to expand/shrink</summary>

- i3 has a built-in mode function that overwrites current keybinding with preset mode keybinding
  - Like different key mappings in vim insert/normal/visual mode
- When i3 mode is on, mode keybinding instruction shows on the i3 status bar
  - Here I use an additional i3 bar to provide more space for text
- Shared keybindings of mode in my configuration
  - Press `[Esc]` or `[Ctrl]` + `[[]` (vim-style escape) to exit mode
  - Press `[Enter]` to go to the last level of mode and exit mode if it is already the last one
- This part configuration can be found in
  - `./config/i3/config.d/i3_mode.config`
  - `./config/i3/config.d/i3_custom.config`
  - `./config/i3/config.d/i3_bar.config`
  - `./config/i3/config.d/i3_gap.config`

### 1. Keybinding-related Mode

<details open>
<summary>Click to expand/shrink</summary>

- __Insert Mode (`[Ctrl]` + `[Alt]` + `[i]` or `[Winkey]` + `[Ctrl]` + `[i]`)__
  - i3 stops grabbing keys, so every key reaches the focused app (VMs, remote desktops, app shortcuts that clash with i3 globals). Press the same key again, or `[Ctrl]`+`[[]`, to get i3 keybindings back
- __Vim Keybinding Mode (`[Winkey]` + `[Ctrl]` + `[[]`)__
  - Enable Vim keybindings for navigation, e.g. h/j/k/l. Press `[Ctrl]` + `[[]` to exit mode
- __Mouse Mode (`[Ctrl]` + `[Alt]` + `[m]`)__
  - Mouse emulator using the keyboard, e.g. move, left/right click, cursor auto-hide
    - __Cursor Mode (`[p]`)__
      - Cursor auto-hiding (unclutter), focus_follows_cursor, cursor_follows_focus
    - __Warpd Normal Mode (`[Alt]`+`[m]`)__
      - Additional keyboard layer to emulate mouse action

</details>

### 2. System-related Mode

<details open>
<summary>Click to expand/shrink</summary>

- __System Option Mode (`[Ctrl]` + `[Alt]` + `[s]`)__
  - System command, e.g. exit, power off, reboot, suspend, hibernate (`[Shift]` + `[e/p/r/s/h]`), lock (`[l]`), kill process (`[k]`), status view (`[s]`), select mounted udiskie devices to unmount (`[u]`, Shift+Enter marks several), or unmount all (`[Shift]` + `[u]`)
    - __Network Mode (`[n]`)__
      - Activate/disconnect saved connections, enable/disable Wi-Fi or all networking
    - __Radio Blocks Mode (`[r]`)__
      - Clear/set rfkill soft block
    - __Display Mode (`[d]`)__
      - Same as `[Winkey]` + `[Shift]` + `[x]`
      - `[s]` shows automatic-layout status; `[e]` enables and reapplies it; `[Shift]`+`[e]` keeps the manual layout through future monitor plug/unplug events
    - __Bluetooth Mode (`[b]`)__
      - `[1]/[2]` connect/disconnect a device; `[Shift]`+`[1]` reconnects; `[3]/[4]` turn discoverability on/off; `[5]/[6]` turn Bluetooth power on/off; `[p]` pairs a new device
    - __Terminal Mode (`[t]`)__
      - Gnome-terminal, kitty, alacrity and other terminals
- __Toolkit Mode (`[Ctrl]` + `[Alt]` + `[t]`)__
  - Tool script mode e.g., capture screen, keyboard, caffeine, kdeconnect, localsend-cli etc.
    - __Capture Mode__ (`[c]`)
      - Capture color/text/qrcode on screen
    - __Screenshot Mode (`[s]`)__
      - Screenshot tool w/ flameshot
    - __Recording Mode (`[r]`)__
      - Screen recording tool e.g. peek, screenkey etc.; Shift captures without overlays and sends a start notification; `[Winkey]`+`[F12]` stops recording from normal mode
    - __Caffeine Mode (`[Shift]` + `[c]`)__
      - Enable/Disable caffeine (disable/enable X screen saver)
    - __Keyboard Mode (`[k]`)__
      - Map keys for non-HHKB, HHKB, TEX Shinobi keyboards, tune repeat key speed
    - __KDE Connect Mode (`[Shift]` + `[k]`)__
      - KDE Connect pointer daemon
- __Display Mode (`[Winkey]` + `[Shift]` + `[x]`)__
  - Modify display configuration, e.g. position, mode, primary, rotation etc.
    - __Preset Mode__ (`[p]`)
      - Preset monitor configuration e.g. joint monitor, mirror monitor
- __Backlight Mode (`[Ctrl]` + `[Alt]` + `[x]`)__
  - Modify monitor backlight level, blue light filter
    - __Redshift Mode (`[z]`)__
      - Screen color temperature tuner, blue light filter
- __Dunst Mode (`[Ctrl]` + `[Alt]` + `[n]`)__
  - Dunst actions, including pausing or resuming Dunst (do not disturb), notification logger and history
- __Open URL Mode (`[Ctrl]` + `[Alt]` + `[o]`)__
  - Open URL in web browser

</details>

### 3. Multimedia-related Mode

<details open>
<summary>Click to expand/shrink</summary>

- __Player Mode (`[Ctrl]` + `[Alt]` + `[p]`)__
  - Player control (e.g. previous, pause-play, next, fast-forward, rewind, stop) for spt (spotify TUI front-end), MPV, VLC, and all MPRIS players
    - __Audio Output Mode (`[o]`)__
      - Speaker volume control with pulsemixer (e.g. volume up/down, mute)
      - Select default output device with rofi (`[d]`)
    - __Audio Input Mode (`[i]`)__
      - Microphone usage (e.g. recording)
      - Select default input device with rofi (`[d]`)
    - __Spotifyd Mode (`[s]`)__
      - Spotifyd control (e.g. enable, disable, reload) for spotifyd
    - __MPV Mode (`[m]`)__
      - MPV function (e.g. playlist)

</details>

### 4. Window/Workspace-related Mode

<details open>
<summary>Click to expand/shrink</summary>

- __Resize Mode (`[Ctrl]` + `[Alt]` + `[r]`)__
  - Resize focused window
- __Title Bar Mode (`[Winkey]` + `[Shift]` + `[t]`)__
  - Modify i3 title bar, e.g. hide/show title bar, font size
- __Mark Mode (`[Winkey]` + `[Shift]` + `[m]`)__
  - Mark/Unmark window, go/swap to/with marked window
    - __Automark Mode (`[a]`)__
      - Enable/Disable automark daemon
- __Window Layout Mode (`[Winkey]` + `[Shift]` + `[w]`)__
  - Change i3 window layout, e.g. tiling, tabbed, stacking mode, auto-tiling function
    - __Auto-tiling Mode (`[a]`)__
      - Set dynamic layout in i3, e.g. dwindling layout, master-stack layout
- __Workspace Mode (`[Winkey]` + `[Shift]` + `[p]`)__
  - Manipulate i3 workspace, e.g. kill, goto, moveto, swap, save, restore
    - __Save Workspace Mode (`[s]`)__
      - Save workspace layout
    - __Restore Workspace Mode (`[r]`)__
      - Restore workspace layout

</details>

### 5. Customization-related Mode

<details open>
<summary>Click to expand/shrink</summary>

- __Gap Mode (`[Ctrl]` + `[Alt]` + `[g]`)__
  - Modify i3 gaps, e.g. inner gaps, outer gaps
- __Bar Mode (`[Winkey]` + `[Shift]` + `[b]`)__
  - Show/hide i3 bar, reload i3 bar, set default bar options (e.g. mode, position, font size)
- __Customization Mode (`[Winkey]` + `[Shift]` + `[c]`)__
  - Customize i3 wm, e.g. wallpaper, theme, X compositor
    - __Border Mode (`[b]`)__
      - Window border width, color scheme, and edge border option
    - __Conky Mode (`[c]`)__
      - System monitor, i3 keybinding sheet, color palette, position
    - __Dunst Mode (`[d]`)__
      - Dunst position, offset, alignment, font size, icon position
    - __Picom Mode (`[p]`)__
      - Blur, transparency support
    - __Flashfocus Mode (`[f]`)__
      - Flash window with additional filter provided by picom (overlay picom settings)
    - __Theme Mode (`[t]`)__
      - Auto-theme with pywal or theme template
    - __Wallpaper Mode (`[w]`)__
      - Select wallpaper, set default wallpaper
    - __Variety Mode (`[v]`)__
      - Variety wallpaper selector, set default wallpaper
    - __Font Mode (`[Shift]` + `[f]`)__
      - Set font and font size for i3, kitty, dunst etc
    - __Reload Mode (`[r]`)__
      - Reload configuration (e.g. conky) after auto-theming

</details>
</details>

## Section 5 - Mouse Usage for i3

<details>
<summary>Click to expand/shrink</summary>

- Although the keyboard-driven workflow is favored in i3, there is no harm in keeping mouse function
- This part of the configuration can be found in
  - `./config/i3/config.d/i3_bindkey.config`
  - `./config/i3/config.d/i3_mode.config`

### 1. Touchpad Usage

<details open>
<summary>Click to expand/shrink</summary>

- __2-finger Gesture__

|           Gesture           |     Action      |                    Note                    |
| :-------------------------: | :-------------: | :----------------------------------------: |
|           __Tap__           | Right key click |                                            |
|        __Swipe Up__         |   Scroll down   | Here assuming natural scrolling is enabled |
|       __Swipe Down__        |    Scroll up    | Here assuming natural scrolling is enabled |
|   __Swipe Up On Border__    | Hide title bar  | Here assuming natural scrolling is enabled |
| __Swipe Down On Title Bar__ | Show title bar  | Here assuming natural scrolling is enabled |
|        __Pinch In__         |     Zoom in     |              `[Ctrl]` + `[=]`              |
|        __Pinch Out__        |    Zoom out     |              `[Ctrl]` + `[-]`              |

- __3-finger Gesture__

|         Gesture         |                         Action                         |                             Note                              |
| :---------------------: | :----------------------------------------------------: | :-----------------------------------------------------------: |
|         __Tap__         |                    Middle key click                    |                                                               |
|       __Hold On__       | Toggle sticky window (floating window stays on screen) |                `[Winkey]` + `[Shift]` + `[s]`                 |
|      __Swipe Up__       |             Toggle window full-screen mode             |                      `[Winkey]` + `[f]`                       |
|     __Swipe Down__      |                  Toggle floating mode                  |              `[Winkey]` + `[Shift]` + `[Space]`               |
|     __Swipe Left__      |     Focus and cursor go to previous marked window      | `[Winkey]` + `[i]`, requires i3-automark with my modification |
|     __Swipe Right__     |       Focus and cursor go to next marked window        | `[Winkey]` + `[n]`, requires i3-automark with my modification |
| __Swipe Left-Up/Down__  |                 Switch to previous tab                 |                `[Ctrl]` + `[Shift]` + `[Tab]`                 |
| __Swipe Right-Up/Down__ |                   Switch to next tab                   |                      `[Ctrl]` + `[Tab]`                       |

- __4-finger Gesture__

|         Gesture         |                            Action                            |                Note                |
| :---------------------: | :----------------------------------------------------------: | :--------------------------------: |
|       __Hold On__       |                   Toggle i3 bar visibility                   |    Requires `libinput` >= 1.19     |
|      __Swipe Up__       | Bring scratchpad (background workspace) window to foreground |         `[Winkey]` + `[=]`         |
|     __Swipe Down__      |       Send window to scratchpad (background workspace)       |         `[Winkey]` + `[-]`         |
|     __Swipe Left__      | Go to previous workspace (create one if it is not existing)  | `[Winkey]` + `[Shift]` + `[Grave]` |
|     __Swipe Right__     |   Go to next workspace (create one if it is not existing)    |       `[Winkey]` + `[Grave]`       |
| __Swipe Left-Up/Down__  |        Go to previous workspace (existing ones only)         |  `[Winkey]` + `[Shift]` + `[Tab]`  |
| __Swipe Right-Up/Down__ |          Go to next workspace (existing ones only)           |        `[Winkey]` + `[Tab]`        |

</details>

### 2. Mouse Usage

<details open>
<summary>Click to expand/shrink</summary>

- __Left Button (`Button1`)__

| Left Button (`Button1`) + |   Action    | Note |
| :-----------------------: | :---------: | :--: |
|    __Drag Title Bar__     | Move window |      |

- __Middle Button (`Button2`)__

|  Middle Button (`Button2`) +  |       Action        | Note |
| :---------------------------: | :-----------------: | :--: |
|      __Click Title Bar__      | Kill current window |      |
| __`[Winkey]` + Click Window__ | Kill current window |      |

- __Right Button (`[Button3]`)__

|  Right Button (`Button3`) +   |        Action        |                     Note                      |
| :---------------------------: | :------------------: | :-------------------------------------------: |
|    __Drag Window Border__     |    Resize window     |                                               |
|      __Click Title Bar__      | Toggle floating mode | this overwrites i3 default button3 keybinding |
| __`[Winkey]` + Click Window__ | Toggle floating mode |                                               |

- __Scroll Wheel Up/Down (`[Button4]`/`[Button5]`)__

|         Mouse Wheel          |     Action     | Note |
| :--------------------------: | :------------: | :--: |
|   __Scroll Up On Border__    | Show title bar |      |
| __Scroll Down On Title Bar__ | Hide title bar |      |

- Thumb Button Up/Down (`[Button8]`/`[Button9]`)

|          Thumb Button           |           Action           |   Note    |
| :-----------------------------: | :------------------------: | :-------: |
|  __`[Ctrl]`+ Thumb Button Up__  | Enable cursor auto-hiding  | unclutter |
| __`[Ctrl]`+ Thumb Button Down__ | Disable cursor auto-hiding | unclutter |

</details>
</details>

## Section 6 - Keybinding Usage for i3

<details>
<summary>Click to expand/shrink</summary>

- Cheat sheet format, and color theme here are the same as the i3 user guide
- It is __HIGHLY RECOMMENDED__ to map `caplocks` to `ctrl` for your little finger (default in this configuration)
  - `caplocks` can be mapped to `ctrl` with the following command in the shell

    ```bash
    setxkbmap -option "ctrl:nocaps"
    ```

  - The remapping command will be automatically activated as you enter i3

    - `i3_keyboard_operator.sh default`, started from `./config/i3/config.d/i3_startup.config`
- All following keybindings can be configured in
  - `./config/i3/config.d/i3_bindkey.config`
  - `./config/i3/config.d/i3_workspace.config`
  - `./config/i3/config.d/i3_custom.config`
  - `./config/i3/config.d/i3_gap.config`
  - `./config/i3/config.d/i3_mode.config`
  - `./config/i3/config.d/i3_bar.config`

### 1. Prefix: Winkey

<details open>
<summary>Click to expand/shrink</summary>

![alt text](./demo/Shortcut_Sheet/i3_shortcut_win.png "Title")

- __Go to workspace (`[Winkey]`+\[`1`~`9`, `0`\])__

</details>

### 2. Prefix: Winkey + Shift

<details open>
<summary>Click to expand/shrink</summary>

![alt text](./demo/Shortcut_Sheet/i3_shortcut_win_shift.png "Title")

- __Send window to workspace (`[Winkey]`+`[Shift]`+\[`1`~`9`, `0`\])__

</details>

### 3. Prefix: Ctrl + Alt

<details open>
<summary>Click to expand/shrink</summary>

![alt text](./demo/Shortcut_Sheet/i3_shortcut_ctrl_alt.png "Title")

- __Application shortcut (`[Ctrl]`+`[Alt]`+\[`1`~`9`,`0`,`-`,`=`\])__
  - `1`: [Neovim (text editor)](https://neovim.io/)
  - `2`: [Ranger (file manager)](https://github.com/ranger/ranger)
  - `3`: [Pulsemixer (audio manager)](https://pypi.org/project/pulsemixer/)
  - `4`: [Htop (system monitor)](https://htop.dev/)
  - `5`: [Nmtui (network manager)](https://developer.gnome.org/NetworkManager/stable/nmtui.html)
  - `6`: [Cava (audio visualizer)](https://github.com/karlstav/cava)
  - `7`: [Nvtop (nvidia gpu monitor)](https://github.com/Syllo/nvtop)
  - `8`: [Zathura (document viewer)](https://github.com/pwmt/zathura)
  - `9`: [Blueman (bluetooth manager)](https://github.com/blueman-project/blueman)
  - `0`: [Nautilus (GUI file manager)](https://wiki.gnome.org/action/show/Apps/Files?action=show&redirect=Apps%2FNautilus)
  - `-`: [Brave browser (web browser)](https://brave.com/)
  - `=`: [Firefox (web browser)](https://www.mozilla.org/en-US/firefox/)
- __Application in floating mode shortcut (`[Ctrl]`+`[Alt]`+`[Shift]`+\[`1`~`7`\])__
  - Note that you will need a kitty terminal for floating windows

</details>

### 4. Miscellaneous

Keybindings that are not list in [Prefix: Winkey](#1-prefix-winkey), [Prefix: Winkey + Shift](#2-prefix-winkey--shift), or [Prefix: Ctrl + Alt](#3-prefix-ctrl--alt)

<details open>
<summary>Click to expand/shrink</summary>

#### Workspace

- __Go to Workspace (Absolutely)__
  - `[Winkey]` + `[Number(#)]`: Go to workspace number # (A#)
  - `[Winkey]` + `[Function(F#)]`: Go to workspace number 10+# (B#)
  - `[Winkey]` + `[Ctrl]` + `[Function(F#)]`: Go to workspace number 20+# (C#)
  - `[Winkey]` + `[Alt]` + `[Function(F#)]`: Go to workspace number 30+# (D#)
  - Note: `[Ctrl]`/`[Alt]` + `[Function(F#)]` without `[Winkey]` are disabled so apps keep `Ctrl+F5`, `Alt+F4`, IDE F-keys, etc.
  - A new workspace opens on the focused monitor; an existing one stays on its monitor
  - `[Winkey]` + `[Esc]`: Go to selected workspace (interactively)
  - `[Winkey]` + `[Shift]` + `[Esc]`: Bring selected workspace to the focused monitor (interactively)
- __Go to Workspace (Relatively)__
  - `[Winkey]` + (`[Shift]`) + `[Tab]`: Go to (prev)/next existing workspace
  - `[Winkey]` + (`[Shift]`) + `[Grave]`: Go to (prev)/next workspace (create one if it does not exist)
  - `[Winkey]` + `[Alt]` + (`[Shift]`) + `[Tab]`: Go to (prev)/next free workspace (create one if it does not exist)
  - `[Winkey]` + `[Ctrl]` + `[Tab]`: Go to the last visited workspace back and forth
  - `[Ctrl]` + `[Alt]` + `[Left/Right]`: Gnome-like workspace operation (disabled by default, uncomment in `i3_workspace.config`). Move to (prev)/next existing workspace (create one if it does not exist)
- __Swap Workspace (Relatively)__
  - `[Winkey]` + (`[Shift]`) + `[Ctrl]` + `[Grave]`: Swap current workspace with (prev)/next workspace (create one if it does not exist)
  - `[Winkey]` + `[Ctrl]` + `[Esc]`: Swap workspace with selected workspace (interactively)

#### Window

- __Kill Windows__
  - Workspace mode (`[Winkey]` + `[Shift]` + `[p]`), then `[k]`: Save, then kill all windows on current workspace
- __List Windows__
  - `[Alt]` + (`[Shift]`) + `[Tab]`: List all windows on all workspaces i.e. windows-like keybinding
  - `[Alt]` + (`[Shift]`) + `[q]`: List all windows on all workspaces with thumbnails i.e. my customized GNOME-like keybinding
- __Send Window to Workspace (Absolutely)__
  - `[Winkey]` + `[Shift]` + `[Number(#)]`: Send window to workspace number # (A#), Note: max # is 10
  - `[Winkey]` + `[Shift]` + `[Function(F#)]`: Send window to workspace number 10+# (B#), Note: max # is 10
  - `[Winkey]` + `[Ctrl]` + `[Shift]` + `[Function(F#)]`: Send window to workspace number 20+# (C#), Note: max # is 10
  - `[Winkey]` + `[Alt]` + `[Shift]` + `[Function(F#)]`: Send window to workspace number 30+# (D#), Note: max # is 10
  - `[Alt]` + (`[Shift]`) + `[Esc]`: Send window (but not focus) to the selected workspace (interactively)
- __Send Window to Workspace (Relatively)__
  - `[Alt]` + (`[Shift]`) + `[Grave]`: Send window to (prev)/next existing workspace
  - `[Winkey]` + `[Alt]` + (`[Shift]`) + `[Grave]`: Send window to (prev)/next free workspace
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[Left/Right]`: Gnome-like workspace operation (disabled by default). Send window to prev/next workspace (create one if it does not exist)
- __Manipulate Scratchpad__
  - `[Ctrl]` + `[Alt]` + `[z]`: List all windows in scratchpad or send current focused window to scratchpad if there are no windows in scratchpad
  - `[Winkey]` + `[-/z]`: Send focused window to scratchpad (background workspace)
  - `[Winkey]` + `[Shift]` + `[-/z]`: Send all floating windows to scratchpad (background workspace)
  - `[Winkey]` + `[=/g]`: Bring the window in scratchpad to the foreground one by one
  - `[Winkey]` + `[Shift]` + `[=/g]`: Bring all windows in scratchpad to foreground

#### Gap

- __Change Gap Size__
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[h/l]`: Decrease/Increase horizontal outer gap size
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[j/k]`: Decrease/Increase vertical outer gap size
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[-/=]`: Decrease/Increase inner gap size
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[u]`: Disable all inner and outer gaps
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[i]`: Restore to default inner gap size
  - `[Ctrl]` + `[Alt]` + `[Shift]` + `[o]`: Restore to default outer gap size

#### Search and Help

- __Omnisearch__
  - `[Winkey]` + `[\]`: Omnisearch (apps, windows, files, text, PDF search)
  - `[Winkey]` + `[?]`: Omnisearch keybinding page
  - `[Ctrl]` + `[Alt]` + `[?]`: Rofi keybinding hinter

#### Screenshot

- __Screenshot__
  - `[PrtSc]`: Flameshot (screenshot tool)
  - `[Winkey]` + `[PrtSc]`: Gnome-screenshot for the current window
  - `[Winkey]` + `[Shift]` + `[PrtSc]`: Gnome-screenshot interactive mode

</details>
</details>

## Reference for i3 Setup

<details>
<summary>Click to expand/shrink</summary>

- https://i3wm.org/docs/userguide.html
- https://www.reddit.com/r/unixporn/
- https://www.reddit.com/r/i3wm/
- https://www.reddit.com/r/Fedora/
- https://wiki.archlinux.org/title/I3
- https://github.com/Airblader/i3 (i3-gap has been merged to i3 since ver 4.22)
- https://github.com/levinit/i3wm-config (written in Chinese)
- https://www.itread01.com/p/142448.html (written in Chinese)
- https://segmentfault.com/a/1190000022083424 (written in Chinese)
- https://github.com/alberto-santini/i3-configuration-x1
- https://pypi.org/project/i3-resurrect/
- https://pypi.org/project/i3-workspace-swap/
- https://github.com/rjekker/i3-battery-popup
- https://github.com/lincheney/i3-automark
- https://www.youtube.com/watch?v=j1I63wGcvU4&list=PL5ze0DjYv5DbCv9vNEzFmP6sU7ZmkGzcf
- https://regolith-linux.org/
- https://arcolinux.com/
- https://github.com/endeavouros-team/endeavouros-i3wm-setup
- https://gitlab.com/garuda-linux/themes-and-settings/settings/garuda-i3-settings/-/tree/master/
- https://www.hugchange.life/posts/i3wm.html

</details>
