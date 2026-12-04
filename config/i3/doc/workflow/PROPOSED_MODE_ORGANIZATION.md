# Proposed i3 mode organization

This is a design proposal, not an implemented keymap. It covers the i3 modes in
`config/i3/config.d/`; Sway should receive the same navigation changes after the
i3 behavior is settled. The current generator reports 104 labeled modes and 19
entry paths from normal mode. The goal is to make the common paths predictable
without removing specialized controls.

## Organizing rule

| Frequency and behavior | Interface |
| --- | --- |
| Used several times a day, with a clear single action | Direct keybinding in normal mode |
| Repeated adjustments, such as resize, pointer movement, volume, or gaps | i3 mode that stays open until Enter or Escape |
| Occasional choice from a changing list, such as fonts, displays, devices, websites, or themes | Searchable Rofi menu, preferably through Omnisearch |
| Session ending or potentially disruptive action | Explicitly named choice followed by confirmation |

Keep modes for *doing* work. Move the long lists of configuration values into
searchable menus. A mode should have at most three levels including its entry
mode; deeper choices should open Rofi.

## Proposed top level

These entry keys are the current keys where possible. The child keys are the
proposed vocabulary; they are not a drop-in patch because some current actions
must move before the new parent modes can be installed.

| Entry | New family | Child keys and destination | Current entries folded in |
| --- | --- | --- | --- |
| `Super+Shift+W` | **Window** | `l` layout, `r` resize, `t` titlebar, `m` marks, `g` gaps, `a` autotiling | Window layout, Resize, Titlebar, Mark, Gaps |
| `Super+Shift+P` | **Workspace** | `g` go/move, `x` swap, `n` rename, `s` save, `r` restore | Workspace, Swap Workspace |
| `Ctrl+Alt+S` | **System** | `s` status, `n` network, `b` Bluetooth, `d` display and lighting, `k` keyboard, `c` caffeine, `u` removable drives, `p` power | System, Display, Backlight, Keyboard, Caffeine |
| `Ctrl+Alt+P` | **Media** | `p` playback, `o` output, `i` input, `s` Spotify, `m` MPV | Player and its audio/player children |
| `Ctrl+Alt+T` | **Capture & tools** | `s` screenshot, `c` screen capture/OCR, `d` dictation, `r` recording, `n` notifications, `l` LocalSend, `k` KDE Connect | Toolkit, Notifications and their children |
| `Super+Shift+C` | **Appearance** | `w` wallpaper, `v` Variety, `t` theme, `f` fonts, `c` compositor, `n` notification appearance, `b` bar, `y` Conky, `r` reload | Customization, Bar and their children |
| `Super+Backslash` | **Search & open** | Search files/apps/windows, open links and bookmarks, show help | Omnisearch plus Open URL, AI, Research, C-LINK |

Keep Insert (`Ctrl+Alt+I`), Vim keys (`Super+Ctrl+[`) and Mouse
(`Ctrl+Alt+M`) as explicit **persistent modes** outside this hierarchy. Their
purpose is to change how keys reach an application or pointer, rather than to
choose one desktop action. Keep their exit chord visible in the mode label.

## Where the current modes go

The table accounts for the existing mode families. Names are the current
`$mode_*` identifiers; a slash means the same proposed family, not a new key.

| Proposed location | Current modes | Treatment |
| --- | --- | --- |
| Window / layout | `mode_window_layout`, `mode_autotiling`, `mode_set_default_autotiling` | Keep layout switching in a mode; put default selection in Rofi. |
| Window / resize | `mode_resize` | Keep as a repeatable mode; retain `h/j/k/l` and step modifiers. |
| Window / titlebar | `mode_titlebar`, `mode_titlebar_fontsize`, `mode_titlebar_style` | Keep show/hide/toggle; move font size and style lists to Rofi. |
| Window / marks | `mode_mark`, `mode_automark` | Keep mark, jump and swap; put daemon settings in a small management menu. |
| Window / gaps | All 12 modes in `i3_gap.config` | Keep directional `+/-` adjustment; replace numeric preset and smart-gap submodes with one Rofi list. |
| Workspace | `mode_workspace`, `mode_swap_workspace`, `mode_save_workspace`, `mode_restore_workspace` | Keep go/move/swap; present saved layouts by name in Rofi. |
| System / devices | `mode_system`, `mode_network`, `mode_RF_device`, `mode_bluetooth`, `mode_display`, `mode_display_preset`, `mode_eDP1`, `mode_HDMI1`, `mode_keyboard`, `mode_non_HHKB`, `mode_HHKB`, `mode_TEX`, `mode_cursor_preference` | Keep the common toggles; choose saved connections, monitor presets and keyboard profiles by name. |
| System / lighting and power | `mode_backlight`, `mode_redshift`, `mode_caffeine`, `mode_set_default_caffeine` | Keep repeated brightness changes; put temperature presets and startup defaults in Rofi. Put suspend, hibernate, reboot, power off and logout behind `p`. |
| Media | `mode_player`, `mode_audio_input`, `mode_audio_output`, `mode_spotifyd`, `mode_mpv` | Keep playback and volume adjustments; use Rofi for device/playlist choices. |
| Capture & tools | `mode_toolkit`, `mode_capture`, `mode_dictation`, `mode_screenshot`, `mode_recording`, `mode_misc_tool`, `mode_tool_reload`, `mode_kdeconnect`, `mode_dunst`, `mode_dunst_logger`, `mode_dunst_idle` | Keep capture and notification actions; move miscellaneous/reload choices to searchable tools. |
| Appearance | All 35 modes in `i3_custom.config`, plus the five modes in `i3_bar.config` | Keep quick wallpaper/theme cycling; replace most value-setting submodes with named Rofi choices. Notification *controls* remain under Capture & tools; notification *appearance* stays here. |
| Search & open | `mode_open_url`, `mode_ai`, `mode_research`; C-LINK is bound but undefined | Put bookmarks and site groups into Omnisearch; retain `Ctrl+Alt+O` as a transition alias until the new menu is familiar. |

## Navigation contract

1. **Enter** returns to the parent from a child mode. At a top level it returns
   to normal. **Escape** and **Ctrl+`[`** return directly to normal everywhere,
   except Insert mode, where the existing toggle keys must remain available.
2. A repeatable adjustment stays in its mode. A one-off action exits to normal
   after the action starts. An intentional batch mode says `BATCH` in its label
   and stays open until Enter or Escape.
3. Mode labels contain the mode name, the five to eight most useful keys, and
   the exit rule. Aim for about 70 characters. Put the full command list behind
   `Super+Shift+/` or a Rofi help row rather than in the bar label.
4. A key keeps the same meaning across modes when it can: `h/j/k/l` for
   left/down/up/right; `s` for status or save only when the mode name makes the
   distinction clear; `r` for restore/reload only when shown explicitly.
5. A mode that changes the meaning of a familiar global binding must announce
   that change. Swap Workspace is the current example: `Super+1` swaps rather
   than switches while that mode is active.

## First changes to make

1. Correct `Super+[` and `Super+]` in Vim mode: they currently focus up/down,
   opposite to normal mode and the other modes.
2. Give Swap Workspace a short, prominent label and move its entry under
   Workspace (`x`). Retire the direct `Super+P` entry only after the replacement
   is tested and documented.
3. Put session ending actions in one Power menu. Reboot, power off, logout,
   suspend, and hibernate already ask for confirmation. Keep lock
   and suspend separate choices.
4. Shorten the longest labels, starting with Player, Mouse, System, Window
   layout and Open URL. Update the shortcut guide at the same time.
5. Move rare Appearance and Gap presets into Rofi one group at a time. Keep
   existing direct aliases during each transition, then remove them when the
   new path has been used successfully.
6. Keep the generated mode graph and workflow guide synchronized with config;
   both now report 104 modes. The undefined C-LINK target is deliberately
   hidden by the graph generator and should be resolved separately.

Before applying any keymap change, check `i3 -C`, compare the generated mode
graph for unreachable states, and exercise entry, Enter, Escape, and one action
from each changed family. Mirror accepted changes to Sway and its guide.
