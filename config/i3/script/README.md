# i3 scripts

The scripts here implement i3 modes, session services, and small command-line
operators. `config.d/` owns keybindings; scripts own behavior and state. Run an
operator with its operation name from a terminal to exercise it without i3's
mode UI.

## Script map

| Area | Main entry points | Responsibility |
| --- | --- | --- |
| Login and theme | `i3_session.sh`, `i3_theme_state.sh`, `i3_wal_operator.sh`, `i3_palette_provider.sh` | Prepare colors before i3 starts; apply and save theme choices. |
| Application refresh | `i3_reload_operator.sh` | Run the same reload actions used by Reload mode and Shift theme actions. |
| Displays | `i3_display_automode.sh`, `i3_display_hotplug_watcher.sh`, `i3_display_operator.sh`, `display_profiles/` | Detect monitor changes, select ordered profiles, and handle manual controls. |
| Toolkit | `i3_toolkit_operator.sh`, `i3_screen_record.sh`, `i3_flameshot_operator.sh` | Launch utilities, recording, and screenshots. |
| Search | `i3_rofi_omnisearch.sh`, `i3_pdf_menu.sh`, `i3_pdf_search.py` | Search and open files or PDFs. |
| Windows and workspaces | `i3_window_operator.sh`, `i3_workspace_operator.sh`, `i3_mark_operator.sh` | Move, arrange, and mark containers. |
| Session views | `i3_system_status.sh`, `i3_session_env.sh`, `i3_single_instance.sh` | Show current state and scope background processes to the i3 session. |

Keep selection and notifications in an operator, persistence in the state
script, and external program calls in the provider when adding a theme source.
Use the script's own directory to call a sibling script; a terminal or a login
session may not export `I3_SCRIPT`. Keep file names and arguments quoted so
paths with spaces work. `i3_apply_template_theme.sh` remains a direct-call
compatibility entry point and delegates application to `i3_wal_operator.sh`.

For a quick static check, run `bash -n config/i3/script/*.sh
config/i3/script/display_profiles/*.sh` and `i3 -C -c config/i3/config`
from the repository root. The second command needs a writable
`XDG_RUNTIME_DIR`.

## Theme startup and wal colors

Choose **i3 (themed)** at the X11 login screen. Its session launcher runs the
saved theme before i3 reads `set_from_resource`, so window and bar colors are
correct on the first config parse. The i3 installers register this extra login
entry. On an existing installation, run
`installation/install_i3_themed_session.sh` from the repository once, then
select the new entry when logging in. The stock **i3** entry still works: it
applies the theme and reloads i3 after wal finishes, so colors may change once
just after login.

Theme mode saves its 9/16-color choice and `-s`, `-t`, and `--saturate` options
in `$XDG_STATE_HOME/i3/theme-startup` (or `~/.local/state/i3/theme-startup`);
it no longer edits
`~/.config/i3/config`. When no state exists, startup uses 9 colors with `-s -t`.
Press `1`/`2` to generate a 9/16-color palette from the current wallpaper,
`3` to select a pywal built-in palette, `4` to select a downloaded local
template, `0` for wallpaper only, or `s` to see the saved choice. Shift with
`1`–`4` applies the same choice and runs Reload mode's `all` pipeline for
Conky, i3bar, dunst, zathura, and vis, including its normal notifications.
Theme changes also report the palette source and startup behavior. The System
view also shows the saved theme. Changes to a built-in palette or local
template keep the current wallpaper; a new session uses the configured default
wallpaper. A failed theme preparation is logged at
`$XDG_STATE_HOME/i3/theme-startup.log` (or
`~/.local/state/i3/theme-startup.log`); i3 still starts with
its built-in fallback colors.
Local template folder names may contain letters, digits, `_`, `-`, and `.`.
Installing the **i3 (themed)** session also downloads pywal's bundled dark and
light color schemes and generates local templates under
`~/.config/i3/theme/templates/`. Light templates have a `light-` prefix.
Rerunning the installer keeps edited source palettes and skips complete output
templates.

`i3_palette_provider.sh` is the generator boundary. The theme controller
selects a source, saves it, reloads i3, and reports the result. Startup calls
the same provider. A replacement generator should write the files expected by
the existing consumers in `~/.cache/wal/`: at least `colors.Xresources`,
`colors`, and `colors.sh` for i3, dunst, conky, and vis; include the JSON,
kitty, and rofi files if those integrations are used. The cache path remains
wal-named for compatibility with those consumers. Pywal built-in palettes are
listed by `wal --theme` and applied with `wal --theme NAME`.
Reload mode's `7` restores base Xresources and then merges the selected cached
palette before reloading i3. It does not regenerate colors or change the
wallpaper. If the saved palette cache is missing, the action fails before
replacing the active Xresources.
Reload mode's Vis action writes `~/.config/vis/colors/wal` even when Vis is
closed; it signals running Vis processes when present.

## Maintenance notes

The directory contains 93 script and support files. The largest entry points
are `i3_rofi_omnisearch.sh`, `i3_window_operator.sh`, and `i3_pdf_menu.sh`.
Keep their existing commands stable when extracting internal search, window,
or PDF helpers; their mode bindings and callers rely on those commands.

`i3_wallpaper_operator.sh`, `i3_wal_operator.sh`, and `i3_i3lock_operator.sh`
read `~/.fehbg` separately. Their parsing and handling of missing files differ.
A shared read-only wallpaper-path helper is the next useful extraction when
changing the wallpaper or lock flow. The theme, display, and recording scripts
already have dedicated state or provider helpers; add behavior there instead
of copying state logic into a mode controller.

## Screen recording

`i3_screen_record.sh` records X11 video to `~/Videos` as MP4. In Toolkit →
Recording, press `p` for Peek, `s` for screenkey, `1` for the focused display,
`2` to select a region, `3` for all displays, or `0` to stop. The number keys
include a floating timer and a thin red outline of the captured area. Prepend
Shift (`Shift+1`, `Shift+2`, or `Shift+3`) for the same captures without either
overlay. A no-overlay recording displays `3`, `2`, and `1` in one notification,
updating it each second. It then closes the notification and waits one more
second for Picom's fade before capture. `Super+F12` stops a recording or
cancels the countdown.
Both modes mix sound playing through the default output with the default
microphone input.

The script accepts `start display|region|all [--no-overlay]`, `stop`, `toggle`,
and `status` from a terminal. `toggle` starts the focused display with overlays.
`status` includes elapsed time. Set `I3_RECORDING_DIR` to choose another output
directory.

It needs `ffmpeg`, `flock`, `pactl`, `python3` with Tkinter (`python3-tk` on
Ubuntu), `i3-msg`, and `jq`. Clean captures also need `notify-send` and
`dbus-send` (`libnotify-bin` and `dbus` on Ubuntu 22.04, `libnotify-bin` and
`dbus-bin` on Ubuntu 24.04, or `libnotify` and `dbus-tools` on Fedora).
If the countdown cannot update or close its
notification, clean capture stops before recording starts.
Capturing all displays also needs `xdpyinfo`; region selection needs `slop`.
FFmpeg must have PulseAudio input support (also works with PipeWire's PulseAudio
service). Audio comes from the default output's monitor and the default input
source at recording start. Set `I3_RECORD_MIC_SOURCE` to another source name
from `pactl list short sources` to choose a specific microphone.

The floating red timer defaults to the bottom right of the selected region or
focused display. For all displays, it defaults to the bottom right of the
rightmost active display. Drag the badge with the left mouse button to move it
during a recording. To set its initial position, export
`I3_RECORD_INDICATOR_X` and/or `I3_RECORD_INDICATOR_Y` as absolute X11 desktop
pixel coordinates before starting i3. A 3-pixel red outline marks the captured
rectangle and lets mouse clicks through. Both overlays are visible in the MP4
whenever they lie inside the captured area; no screen space is cropped for them.
Other desktop notifications are left alone. The default overlay path does not
send a start notification; no-overlay capture shows its notice only before
recording. Recording errors, including an unexpected FFmpeg exit, show a
notification. A desktop notification with the file path and duration appears
after FFmpeg exits.
Use `stop` to let FFmpeg finalize the MP4.

## Display auto layout

Automatic layouts are ordered in `display_profiles/auto.list`. Each executable
profile has two commands: `match` checks connected outputs and `apply` sets
the layout. The first successful match is used; an apply failure tries the
next profile. The order is work, home, known three-output desktop, then a safe
generic fallback. `i3_display_operator.sh`
only dispatches profiles and handles manual display controls.

To add a layout, copy an existing profile into `display_profiles/NAME.sh`,
implement `match` and `apply`, make it executable, and add `NAME` to `auto.list`
before `generic`. Run it manually with `i3_display_operator.sh profile NAME`,
or use Display → Preset → `s` to choose any listed profile in Rofi. The success
notification names the applied profile. Preset `1` and `2` apply the two
HDMI1/eDP1 joint layouts, and `3` mirrors them. Selecting a profile leaves auto
mode on: the chosen layout stays
until a monitor is plugged or unplugged, then the hotplug watcher selects from
`auto.list` again. The old `misc/ubuntu/i3/scripts/setup_monitors.sh` delegates
to the operator for compatibility.

On login or hotplug, auto layout chooses work only when the laptop, HDMI-1,
and DP-3 are connected. It chooses home only when the laptop and HDMI-1 are
connected, no other output is connected, and HDMI-1 reports the home monitor's physical
size (`HOME_MONITOR_SIZE` in `home.sh`, initially `600mmx340mm` from the old
ACER 27-inch rule). Change that value if `xrandr --query` reports a different
size at home. Other arrangements use the generic fallback. The old
`legacy_single.sh` remains available by name from the command line, but is
not part of automatic selection. You can still select either
location profile manually through the `s` profile picker.

Auto layout is enabled and applied at i3 login. `Super+Shift+X` opens Display mode: `s`
shows whether auto layout is on, `e` enables it and applies the current auto
profile, and `d` disables it. Display preset `0` also enables auto layout.
A manual display adjustment (mode, position, orientation, etc.) disables auto
layout; choosing a named profile keeps it enabled. Opening arandr from Display
mode also disables it. When auto layout is on, a monitor **connection
or disconnection** triggers the hotplug watcher after a two-second quiet period.
Manual Off commands check the current XRandR state and refuse to turn off the
last active display.
Manual layouts stay in place while it is off. `Ctrl+Alt+S`, then `s`, shows the
state under Session toggles and the watcher under Background components. The
state is stored per X11 display in the runtime directory and resets to on at
the next i3 login.

## Screenshots

Toolkit → Screenshot (`Ctrl+Alt+T`, then `s`) offers selected window (`1`),
active window (`2`), focused monitor (`3`), all monitors (`4`), or the Flameshot
GUI (`0`). Shift+`1`/`2` crops the selected window's content rectangle so its
titlebar and border are excluded. Shift+`0`/`3`/`4` temporarily hides borders
on marked windows and restores each changed window's original style and width
after Flameshot ends. Focused-monitor capture reads the active i3 output's
geometry, including its position in a multi-monitor desktop.

## Unmounting drives

System mode (`Ctrl+Alt+S`) → `u` lists mounted devices handled by udiskie in Rofi,
including drives mounted at paths such as `/mnt/data`.
`Shift+Enter` marks several rows; `Enter` unmounts the chosen devices. The
picker omits system mounts (`/`, `/home`, and `/boot`); udiskie's configuration
omits snap mounts. `Shift+u` runs udiskie's unmount-all operation. Both paths
report success or failure through a notification.

## LocalSend from Toolkit

Toolkit → LocalSend opens `localsend-cli` in a floating terminal when the CLI is
installed. Otherwise it opens a native LocalSend app or the installed Flatpak
(`org.localsend.localsend_app`). If neither is available, it shows an error.
The CLI and GUI are separate installs; the GUI can be installed with
`flatpak install flathub org.localsend.localsend_app`.

## Cursor size in i3

In Mouse → Cursor preferences, press `+` to increase or `-` to decrease the
cursor size through 16, 24, 32, 48, 64, 80, 96, 112, and 128 pixels. The same
operations are available as
`i3_cursor_operator.sh increase_cursor_size`, `decrease_cursor_size`, and
`set_cursor_size SIZE`; `cursor_size_status` prints the current size. Changes
update `~/.Xresources` and the active xsettingsd config for future sessions.
For sizes missing from the current theme, the helper creates a scaled copy in
`~/.icons` and selects it. The script refreshes X resources and the root cursor
in the current session. It also replaces existing named X11 cursors through XFixes; a running
xsettingsd receives the new GTK cursor setting immediately.
This live update needs Python 3, libXcursor, and libXfixes. Cursors without
XFixes names, and some applications that cache their own cursor images, may
still need the application reopened. Scaled copies use nearest-neighbor pixels,
so large sizes may look less smooth than sizes supplied by the original theme.

Cursor auto-hide uses the installed `unclutter` flags automatically: `-idle` for
the classic Ubuntu package or `--timeout --start-hidden` for unclutter-xfixes.
Cursor preference keys `3` and `4` toggle its startup command.

- Source code from
    - https://github.com/lincheney/i3-automark/blob/master/i3-automark.py (I rename it to `i3_automark_daemon.py` and create a simplified version called `i3_automark.py`)
        - Add more preset marks
        - Make window mark refresh when focus is change
        - Change mark option from `--replace` to `--add` to prevent mark overwriting
        - Add last window mark `'`
    - https://www.reddit.com/r/bspwm/comments/d08bzz/dunst_pywal/ (i3_dunst_walcolor.sh)
        - Not work well in dunst version > = 1.7, I rewrite one instead
        - Rename to i3_dunst_operator to integrate more dunst related operations
    - https://github.com/rjekker/i3-battery-popup (i3_battery-popup.sh)
    - https://git.bune.city/petra-fied/viscolourchanger (i3_viscolorchanger.sh)
    - https://www.youtube.com/watch?v=ulunAkEW9XU&t=636s (i3_notify_logger.sh)
    - https://aduros.com/blog/hacking-i3-window-promoting/ (i3_swap_master_window.py)
