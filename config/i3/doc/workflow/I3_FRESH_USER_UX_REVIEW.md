# Fresh-user UX review of the i3 desktop

Reviewed: 2026-12-04. Scope: the repository's **i3/X11** configuration and the
applications it invokes. This is a walkthrough from a newcomer's point of view,
followed by a complete function-family inventory and prioritized findings. It
describes the files as they stood on that date, not the proposed reorganization in
`PROPOSED_MODE_ORGANIZATION.md`.

**Status, 2026-12-12:** This is the original 2026-12-04 review, preserved as a
historical snapshot. The C-LINK binding was removed; screenshots now restore
the exact borders they change and select the focused output; clean recordings
show `3, 2, 1` before capture and can be stopped with `Super+F12`. Bluetooth
key order, removable-drive selection, display auto-mode status, and the listed
label typos were also addressed. The original findings below describe behavior
at the review date. Use the [current workflow](I3_WORKFLOW_FSM.md) for current
behavior.

## How I reviewed it

I traced the included i3 config, the mode graph, startup, the invoked scripts,
and relevant Rofi, Ranger, kitty, mpv, Zathura, Dunst, Parcellite, udiskie, and
gesture configs. The mode generator currently reports **104 labeled modes, 124
entry edges, 85 Enter-to-parent edges, and 19 modes entered from normal**. It
reports no unreachable modes because it explicitly excludes the missing
`$mode_clink` target. A simple text count finds about **1,840 active `bindsym`
lines**, including repetitions inside modes and the 40-workspace grid. `i3 -C`
accepts the config; in this environment it also prints a read-only error-log
warning. These are static checks. I did not use the live keyboard, monitor,
audio, notification daemon, or external applications, so the first-person
reactions below are an informed simulation, not a usability test with a human.

Source map: [main config](../../config), [global keys](../../config.d/i3_bindkey.config),
[window rules](../../config.d/i3_window.config), [workspaces](../../config.d/i3_workspace.config),
[modes](../../config.d/i3_mode.config), [gaps](../../config.d/i3_gap.config),
[appearance](../../config.d/i3_custom.config), [bars](../../config.d/i3_bar.config),
[startup](../../config.d/i3_startup.config), and [Omnisearch flow](OMNISEARCH_WORKFLOW.md).

## My first 15 minutes

1. **I log in.** The environment starts with a wallpaper-based color setup,
   Bumblebee status bar, notification daemon, NetworkManager and Bluetooth tray
   applets, USB automounting, clipboard history, keyboard/input method, screen
   locking, automark, and autotiling. After eight seconds I receive a useful
   session summary with volume, caffeine, auto-lock, autotiling, bar mode, focus
   behavior, possible background-process problems, and the help key. This is a
   strong answer to the classic minimal-window-manager problem of invisible
   state. The summary lasts 20 seconds; if I miss it, the route to the same
   information is `Ctrl+Alt+S`, then `s`. Sources:
   [startup](../../config.d/i3_startup.config), [status](../../script/i3_system_status.sh).
2. **I look for a start menu.** `Super+D` opens applications, `Super+Shift+D`
   opens executable names, and `Super+Backslash` opens Omnisearch. `Super+Shift+/`
   goes directly to Keybindings. A newcomer can discover the system if they see
   the login notice. Without it, the shortcuts are not visually advertised.
   Omnisearch is a useful central door; the separate launcher, Rofi window
   switcher, workspace selectors, mark selectors, and mode bar mean there are
   several different kinds of menus to learn.
3. **I open a terminal and browser.** `Super+Enter` launches kitty. `Ctrl+Alt+-`
   launches Brave; `Ctrl+Alt+=` launches Firefox. The numeric `Ctrl+Alt+1..0`
   series opens common text/TUI/GUI apps, with `Shift` variants for some
   floating terminal apps. This is fast after memorization, but number-to-app
   associations are personal, not guessable. `Super+D` remains the forgiving
   fallback.
4. **I attempt to navigate.** `Super+H/J/K/L` moves focus and moves the cursor
   into the focused window. `Super+1..0` selects workspaces; `Super+Tab` and
   `Super+Shift+Tab` cycle them. This feels familiar to a keyboard-driven user.
   The default is `focus_follows_mouse yes`, while the focus keys move the mouse,
   so keyboard and pointer focus are intentionally synchronized. I would want
   the login notice and help to explain that movement before I mistake it for
   pointer drift. Source: [window rules](../../config.d/i3_window.config).
5. **I try the most obvious exit.** In most modes `Escape` goes to normal and
   `Enter` goes to the parent. Insert mode and Mouse mode differ, and Rofi has
   its own layered back behavior. The mode bar is valuable here, but some mode
   labels are long enough to become a dense sentence rather than a usable hint.

## Daily task walkthrough

| Task I try | Current path and what I discover | New-user reaction / UX cost |
| --- | --- | --- |
| Open an app | `Super+D` for desktop apps; `Super+Shift+D` for commands; `Ctrl+Alt+number` for favorite apps. | Excellent fast path plus searchable fallback. The numeric favorites need a printable map. |
| Return to a terminal session | `Ctrl+Alt+Enter` chooses a tmux session; `Ctrl+Alt+Shift+Enter` makes it floating. `Ctrl+Alt+Shift+1/2` also attach to named nvim/ranger sessions. | Powerful continuity, but tmux is a second application model that needs a short first-use explanation. |
| Change focus or layout | `Super+H/J/K/L`; `Super+S/W/E` for stacking/tabbed/split; `Super+V` or `Super+Shift+V` sets split direction; `Super+F` fullscreen. | Core tiling path is quick. `Super+Q` toggles split, while `Super+Shift+Q` kills: close physical proximity makes a slip consequential. |
| Move or resize a window | `Super+Shift+H/J/K/L` moves; `Ctrl+Alt+H/J/K/L` resizes; `Ctrl+Alt+R` opens fine-grained Resize; `Super+X`, `Super+C`, and `Super+/` ask for geometry. | Three scales of control are useful. A newcomer cannot infer which movement applies to tiling versus floating without trying it. |
| Make a window float | `Super+Shift+Space`; `Super+Space` changes focus between tiling/floating; `Super+Shift+W` opens a window operations mode with centering, corners, master swap, float/tile all, and scratchpad operations. | The single-window operations are easy; the multi-window batch actions merit prominent scope labels. |
| Hide and retrieve a window | `Super+Z` sends to scratchpad, `Super+G` shows it; `Super+-` and `Super++` duplicate those actions. `Ctrl+Alt+Z` opens a scratchpad selector. | Having both mnemonic and symbol aliases helps different keyboards, but the duplicated bindings add learning surface. |
| Find a window | `Alt+Tab` opens Rofi's window list; `Alt+Q` opens thumbnails; Omnisearch has Go · Windows and Go · Marks. Automark cycling is `Super+N/I`. | Good choices for many windows. The five ways to go to a window need a “use this when…” guide. |
| Name, mark, or swap windows | `Super+M` adds a mark; `Super+U` removes one; `Super+'` jumps; `Super+;` swaps. `Ctrl+Alt+'`/`;` show marked windows before jump/swap. | Marks solve complex navigation. The mark menu's border and titlebar manipulation is invisible behavior unless documented; the direct and show-then variants should say which titlebars they expose. |
| Move across workspaces | `Super+number`, `Super+Tab`, selector at `Super+Escape`; `Super+Shift+number` moves a window; `Alt+Escape` chooses a target and follows it. `Super+Shift+P` exposes naming, saving, restoring, moving, swapping, and closing. | Very capable. Forty numbered workspaces plus multiple selectors feel like an expert's system. The first ten can be taught first; F-key banks can be an advanced page. |
| Work on another monitor | `Super+,/[ / ]/.` focuses left/down/up/right output; shifted combinations move the window, with a Ctrl variant that keeps focus. `Ctrl+Alt+grave` moves an entire workspace to the next display. | Thoughtful keyboard coverage. “Move container”, “move workspace”, and “bring workspace here” should be distinguished visually, since all change where content appears. |
| Search files, text, PDFs | `Super+Backslash` → Files, Grep, Documents, PDF Search, or Results. Search runs in a worker; slow jobs release the keyboard and notify later. Results support preview, actions, hidden/ignored scope, task re-entry and cancellation. | One of the strongest parts of the setup. The top menu has more than 20 rows, and “Files”, “Documents”, “Recent Files”, “PDF Search”, “PDF Tools”, and “Results” need task-oriented wording to avoid choice overload. |
| Use clipboard or translation | Omnisearch → Tool · Clipboard/Calculator/Translate; Parcellite keeps ten history items; Toolkit → Capture can OCR, read screenshot text aloud, decode QR, or translate clipboard. | Valuable integrated flow. I would first look for clipboard history using the familiar `Ctrl+Alt+C` from Parcellite, while Omnisearch offers another route. Make both visible in help. |
| Take a screenshot | `Print` runs plain Flameshot GUI; Toolkit → Screenshot provides selected/active window, current screen, all screens, and Shift for decoration control. Screenshots go through different applications (`flameshot`, `gnome-screenshot`) depending on key. | Rich coverage but different capture prompts and save behavior create uncertainty. A result notification is helpful; the script currently confirms completion without naming the saved file. |
| Record the screen | Toolkit → Recording → `1` display, `2` region, `3` all; Shift suppresses timer/outline; `0` stops. Videos go to `~/Videos`, with desktop and microphone audio. | Clear scope and visible timer in the default path. With overlays off, start success only goes to standard error; I would need a reliable on-screen “recording” cue and one-step stop. |
| Connect network/Bluetooth | `Ctrl+Alt+S` → `n`/`b`; network can choose saved profiles, Wi-Fi, or all networking; Bluetooth can pair, connect/disconnect, discoverability, or power. Tray applets are also started. | Good fallback for both keyboard and mouse. The numeric state pairs (`3` enable, `4` disable; etc.) are easy to misremember. A stateful menu that shows current state would reduce guessing. |
| Plug in a drive | udiskie automounts and exposes a tray menu; System → `u` unmounts all removable drives with success/failure notification. | Covers a modern desktop expectation. “Unmount all” is broad; a device picker/eject action would make the choice safer and clearer. |
| Change display/brightness | `Super+Shift+X` opens Display presets and interactive layout controls; `Ctrl+Alt+X` opens Backlight and Redshift; brightness hardware keys adjust 1/5/10%. Hotplug reapplies auto layout. | Good coverage for a laptop/dock. Hotplug overrides a manual layout on the next plug/unplug, so the mode should tell me whether I am in manual or auto state. |
| Play music/video | Media keys work directly. `Ctrl+Alt+P` opens Player, audio input/output, Spotify, mpv playlist and per-player controls. `Ctrl+Alt+3` opens pulsemixer. | Powerful but the Player label is hard to scan. “Current”, “Spotify”, “mpv/VLC”, “all players” and audio device selection are different scopes; show scope before action. |
| Manage notifications | Dunst provides close, history pop, action, pause/resume, logger history; Omnisearch can browse logged notifications. | Much better than default i3. `Ctrl+Space` and `Alt+Space` globally close a notification, which may surprise a user expecting those chords in an application. |
| Avoid idle locking for a presentation | Toolkit → Shift+C → `1` enables Caffeine; status and login notice say when it is on. Idle inhibition also covers fullscreen and microphone use. | The state feedback is excellent. “Caffeine” is jargon to a newcomer; help should say “Keep screen awake”. |
| Lock, suspend, reboot | System mode offers lock, lock+screen-off, suspend, hibernate, reboot, power off and exit. All five session-ending/sleep actions have an explicit Rofi confirmation; lock is immediate. | Good safety design. Uppercase shortcuts in a long System label are harder to read than a dedicated Power menu. |
| Change appearance | Customization mode controls wallpaper/Variety, Pywal, borders, Conky, Dunst appearance, picom, Flashfocus, fonts and reload. Bar and Gaps have separate modes. | The depth is impressive, but this is closer to a settings application than a transient key mode. The path to a specific setting can be four or five key choices deep. |
| Share with a device | Toolkit → `l` opens LocalSend; Ranger `,s` sends selected files and `,r` receives into the current directory; KDE Connect has pointer controls. | Excellent cross-device coverage. The same task has a desktop and a file-manager route, which should be cross-linked in help. |
| Use a VM or remote desktop | `Ctrl+Alt+I` enables Insert mode so i3 stops grabbing most keys; same chord, `Super+Ctrl+I`, or `Ctrl+[` restores normal. Mouse mode and Warpd provide pointer control from the keyboard. | Necessary escape hatch. The way out must stay visible; `Ctrl+[` is consumed by i3 in Insert mode, so Vim users need to use plain Escape inside Vim. |

## Function inventory: what exists beyond the daily path

This inventory names every **mode family and child group**, including settings
that are not part of a normal workday. It complements, rather than repeats, each
of the 1,840 binding lines. `Enter` generally backs up one level; `Escape` and
`Ctrl+[` generally leave modes, with the special cases described below.

| Area | All mode groups and available function types | Discovery comment |
| --- | --- | --- |
| Input and pointer | Insert; Vim keybinding emulation; Mouse emulation; Cursor preferences. Mouse has movement at four speeds, scroll at four amounts, 3×3 window jump, click/hold/release, magnifier and Warpd. Cursor preferences control hide, size, focus-follows-mouse and mouse-follows-focus. | Three persistent input models are justified, but their entry and exit instructions should be the first line of the mode bar. Mouse mode overloads some familiar Super keys. |
| System and devices | System; radio block; Network; Bluetooth; Terminal selector; Display; Display presets; eDP1; HDMI1; Backlight; Redshift. Also status, process picker, USB unmount, lock/sleep/power/logout. | System mixes device settings, terminal selection and irreversible session actions. Display contains both generic interactive controls and laptop-specific presets. |
| Toolkit and capture | Toolkit; Capture/OCR/QR/translation/color; Dictation; Screenshot; Recording; Caffeine; startup Caffeine default; Keyboard; non-HHKB; HHKB; TEX Shinobi; daemon Reload; KDE Connect. | This is a useful toolbox, but its top label has ten branches and the keyboard profile branch has several destructive-to-muscle-memory actions. |
| Notifications | Dunst controls; notification logger; idle expiry. Appearance also has Dunst position, X/Y offsets, alignment, font size and icon position. | The control/appearance split makes sense after it is explained; the two Dunst branches are otherwise hard to distinguish. |
| Media | Player; Spotifyd; mpv; audio output; audio input. Covers per-player transport, seek, playlist, device selection, mute, volume and test/record. | Media scope should be named consistently across physical media keys and Player mode. |
| Window | Resize; Titlebar; titlebar font/style; Mark; Automark; Window layout; Autotiling; default Autotiling. Global keys additionally cover focus, move, fullscreen, float, sticky, geometry, scratchpad and last/urgent focus. | Strong capability. Window titlebar control is split between global `Super+T`, Titlebar mode, Appearance → Border and Screenshot/Mark operations. |
| Workspace | Workspace; Swap Workspace; Save Workspace; Restore Workspace. Global bindings cover forty workspaces, next/previous/free, selectors, moving a window, moving a workspace, output focus, and swap. | The top ten paths are learnable; 11–40 and swap need a separate advanced reference. |
| Gaps | Gaps; inner, outer, horizontal, vertical, top, right, bottom, left; default inner/outer values; smart gap option. Local versus global adjustment is encoded in Shift. | Repeated directional adjustment suits a mode; numeric default presets are settings-menu material. |
| Appearance | Customization; Wallpaper; Variety; Border; border width/default/option/color scheme; Conky; Conky bindkey/system variants, opacity, position and four palettes; Conky style/startup; Theme; Reload; Picom/default; Flashfocus/default; Font. | This is the deepest and most memorization-heavy portion. The visual result is immediate for many actions, but persistence across restart is not always obvious. |
| Bars | i3bar; bar options; bar font size; bar height; bar theme. Two actual bars separate general status from mode hints. | Separation gives mode hints space; changing bar visibility/height also changes where the hint appears, so recovery needs a guaranteed shortcut. |
| Open sites | Open URL; AI; Research. Main mode supports batch opening and Shift-private variants for its own site keys; children are separate site lists. | Bookmarks are convenient. The C-LINK child is advertised and bound but has no mode definition. |

## What works especially well

- **Progressive paths exist.** A beginner can use Rofi and Omnisearch while an
  expert can use direct keys, marks, modes and application-native controls.
- **Information comes back to the user.** Login summary, System status tabs,
  screenshot and display notifications, recording completion, audio/media
  notices, and background-search completion cover many silent operations.
- **Keyboard use is truly end to end.** App launch, tiling, monitor moves,
  device selection, file search, OCR, PDF review, clipboard, shutdown, and mouse
  emulation all have keyboard routes.
- **Modern desktop basics are present.** Secret Service/password storage,
  polkit, XDG autostart, network/Bluetooth tray controls, USB automount, screen
  locking, idle inhibition, clipboard history, notifications, and multi-monitor
  hotplug are handled explicitly in [startup](../../config.d/i3_startup.config).
- **Safety has improved.** Workspace close saves a layout and confirms; power
  and sleep actions confirm; the process picker has an explicit selection path;
  Omnisearch cache cleanup protects running searches.

## Confirmed surprises and likely friction, in priority order

### P0 — Broken or misleading path

1. **C-LINK cannot be reached as advertised.** Open URL lists `[c]link` and
   binds `c` to `$mode_clink`, but no `set $mode_clink` or corresponding mode
   exists. The mode graph hides this identifier in `HIDDEN_MODES`, so its “no
   undefined targets” result is not a clean bill of health. The Sway migration
   notes also flag this. Remove the entry, implement it, or label it unavailable.
   Sources: [Open URL mode](../../config.d/i3_mode.config),
   [graph generator](tools/gen_mode_fsm.py).
2. **“Hide decorations” screenshot can change unrelated windows.** For screen
   and GUI captures, the script first sets `border pixel 0` on marked windows,
   then restores default styles with `[all] border ...`, followed by floating
   and selected tiling rules. Any window with a custom border width/style can
   lose that state; this is broader than the requested capture. Active/selected
   window capture uses a cropped region and does not need that global reset.
   Snapshot and restore the affected windows' exact border state, as the mark
   script already does. Source: [Flameshot operator](../../script/i3_flameshot_operator.sh).

### P1 — A common task can fail or be misunderstood

3. **Recording with overlays off has weak start feedback.** `notice` writes to
   standard error for “Recording started”, but only failure and completion
   events call `notify-send`. The default timer/outline solves this for ordinary
   capture; the Shift no-overlay path removes that cue. Send a start
   notification with scope, audio sources and a stop key. Source:
   [recording script](../../script/i3_screen_record.sh).
4. **Current-screen screenshot chooses a desktop index as a screen index.** The
   script gets `xdotool get_desktop` and passes `screen${SCREEN}` to Flameshot.
   An EWMH desktop number is not an output identifier. The intended monitor
   may be wrong in multi-monitor sessions; this needs a live multi-monitor
   test before calling it a confirmed failure. Use focused-output geometry from
   i3, as the recording script already does. Source:
   [Flameshot operator](../../script/i3_flameshot_operator.sh).
5. **A mode silently changes a familiar global key.** In normal mode `Super+O`
   opens an empty container; in Mouse mode it toggles floating. In normal mode
   `Super+Backslash` opens Omnisearch; in Window layout mode it toggles split.
   In Swap Workspace mode `Super+number` swaps workspaces instead of switching.
   These exceptions are useful to their authors but risky for someone relying
   on muscle memory. Put an explicit “keys remapped” warning in those labels,
   or use unmodified keys inside the mode. Sources:
   [global keys](../../config.d/i3_bindkey.config),
   [modes](../../config.d/i3_mode.config).
6. **Notification shortcuts claim high-value application keys.** Global
   `Ctrl+Space` and `Alt+Space` close notifications, while Shift variants recall
   history. These can preempt text editor completion or application menus.
   This is a design tradeoff, not a config parse error. Keep one desktop-scoped
   combination and let the other pass to applications, or make their purpose
   explicit in the starter guide. Source: [global keys](../../config.d/i3_bindkey.config).

### P2 — Learning, naming, and consistency

7. **The menu system has several overlapping doors.** `Super+D`, `Alt+Tab`,
   `Alt+Q`, `Super+Backslash`, `Ctrl+Alt+O`, and many modes can each launch or
   select something. A task-first “Where do I go?” screen would reduce recall:
   open an app, switch window, find file, move workspace, change system state.
8. **Modes often display a compressed command reference instead of a hint.**
   Mouse, Player, System, Window layout and Open URL labels are long; mode bar
   space depends on monitor width and font. A short label with an on-demand
   full list is easier to scan, especially on a laptop.
9. **Mode navigation is mostly regular, with meaningful exceptions.** Enter
   usually returns to parent, Escape usually returns to normal, and Rofi Escape
   usually goes back one screen. Insert mode deliberately uses a toggle and
   intercepts `Ctrl+[`. Mouse mode uses `Ctrl+[` for scroll-up, so it exits with
   Escape/Enter/its entry chord. The exception should be printed wherever a
   user enters Mouse or Insert mode. Sources: [modes](../../config.d/i3_mode.config),
   [Omnisearch flow](OMNISEARCH_WORKFLOW.md).
10. **“Current” and “all” operations look alike.** Window layout offers float,
    tile, hide and show for one or all windows; Gaps uses Shift for current/all;
    audio player controls target current, named, or all players. Add scope words
    to mode labels and confirmation for bulk changes that are hard to undo.
11. **Settings have too many modal levels.** Appearance → Conky → bindkey →
    title color → numeric color is a five-step route. Appearance → Border →
    width → default width is four. Because i3 modes replace normal bindings,
    exploration temporarily removes familiar keys. Searchable Rofi settings
    with current value, preview and a clear “save as default” choice would fit
    better than value tables encoded in 1–9.
12. **The browser shortcut catalog and modern search interface compete.** Open
    URL and AI/Research are hard-coded numbered lists; Omnisearch already has
    Brave history/bookmarks and an Open section. Keep frequent sites as direct
    aliases and make searchable bookmarks the default discovery route. The
    parent mode's “Shift private” note only applies to its own site entries,
    not the AI/Research children.
13. **The documentation has drifted.** The workflow guide still says 103
    modes; the current generator says 104. The previous proposed-mode document
    says 105 and describes C-LINK as defined, which is inaccurate now. It also
    says hibernate lacks confirmation; the current System script confirms it.
    A newcomer should see one dated “current behavior” guide, while proposals
    are visibly marked as proposals. Sources: [workflow guide](I3_WORKFLOW_FSM.md),
    [proposal](PROPOSED_MODE_ORGANIZATION.md), [power script](../../script/i3_system_action.sh).
14. **Some labels contain small errors that add up.** “semicolumn” in Mark,
    “killall_reshift” in Redshift, “Steamer” in the app comments, and the
    Screenshot label “hide titlebar/border” without saying that window captures
    are cropped each make the interface less trustworthy. Source:
    [modes](../../config.d/i3_mode.config).

## Modern desktop expectation check

| Expectation | Current state | Best next improvement |
| --- | --- | --- |
| App launcher, window switcher, search | Present in Rofi/Omnisearch. | Explain which entry is for which task in one first-run page. |
| Network, Bluetooth, removable media | Present, with tray fallback. | Show current state and named device in the keyboard menu; offer per-device eject. |
| Notifications and history | Present, including searchable log. | Surface do-not-disturb state persistently and avoid stealing common app shortcuts. |
| Clipboard history | Present through Parcellite and Omnisearch. | Add a prominent key in the starter guide; consider a sensitive-entry pause/clear action. |
| Screen lock and idle policy | Present, with fullscreen/microphone inhibition and Caffeine. | Show “awake until…” or a timer when Caffeine is on, to avoid leaving it enabled. |
| Screenshots and recording | Present, with scope choices and saved MP4. | Make screenshot save path and recording state immediately visible; repair decoration restoration. |
| Multi-monitor setup | Present with hotplug and presets. | Show whether layout is automatic/manual and which hotplug event will override it. |
| Accessibility / low-motion | Magnifier, keyboard mouse and Warpd exist; Flashfocus and picom effects are optional. | Add one “reduced motion / readable text” profile with font, opacity and effects together. |
| Settings persistence | Many live and startup-default choices exist. | In each settings menu show the live value, startup value and whether this choice changes one or both. |
| Backup and recovery | i3-resurrect workspace layouts and config reload are present. | Provide a safe “reset desktop UI” command for bar, compositor, notifications and key mode, plus a compact recovery card. |

## Suggested sequence of improvements

1. Remove or implement C-LINK and make the graph generator report intentionally
   omitted targets separately from truly valid targets. Update the two stale
   workflow documents.
2. Repair screenshot decoration state restoration and determine current-screen
   output geometry from i3. Live-test on one and two displays.
3. Give recording start and stop an unambiguous notification/status cue, even
   when overlays are hidden. Add the stop key to the start notice.
4. Write a one-screen first-use guide: **launch, navigate, search, change
   workspace, capture, system status, lock, escape from modes**. Link to it
   from the login summary and `Super+Shift+/`.
5. Mark the few modes that repurpose global keys. Trim long labels and publish
   the full mode tree in searchable help.
6. Move rarely changed appearance, bar and gap defaults into stateful Rofi
   settings. Keep repeatable adjustment modes and direct daily shortcuts.
7. Run a short observed walkthrough with a real new user and a two-monitor
   laptop. Record where they reach for a key, where they hesitate, and whether
   the mode bar and notifications are legible at their actual display scale.

## Practical limits of this review

The report can confirm bindings, script calls, labels, and state transitions in
the repository. It cannot confirm that every installed program starts, that
the active `~/.config` symlinks point to these files, that monitor indices map
as intended, that Rofi shows every label legibly, or that gestures feel natural
on a particular touchpad. The high-priority source findings above are concrete;
the firsthand “feels” and live-display questions should be validated in a
real session.
