# Script for I3WM
Script for I3WM function support

## Screen recording

`i3_screen_record.sh` records X11 video to `~/Videos` as MP4. In Toolkit →
Recording, press `p` for Peek, `s` for screenkey, `1` for the focused display,
`2` to select a region, `3` for all displays, or `0` to stop. The number keys
include a floating timer and a thin red outline of the captured area. Prepend
Shift (`Shift+1`, `Shift+2`, or `Shift+3`) for the same captures without either
overlay. Both modes mix sound playing through the default output with the
default microphone input.

The script accepts `start display|region|all [--no-overlay]`, `stop`, `toggle`,
and `status` from a terminal. `toggle` starts the focused display with overlays.
`status` includes elapsed time. Set `I3_RECORDING_DIR` to choose another output
directory.

It needs `ffmpeg`, `flock`, `pactl`, `python3` with Tkinter (`python3-tk` on
Ubuntu), `i3-msg`, and `jq`.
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
Other desktop notifications are left alone. No startup notification is sent;
recording errors, including an unexpected FFmpeg exit, show a notification.
A desktop notification with the file
path and duration appears after FFmpeg exits.
Use `stop` to let FFmpeg finalize the MP4.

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
