#!/usr/bin/env bash
# vim: set fileencoding=utf-8

set -o pipefail

###########################################################
# Author      : Kuan-Hsien Wu
# Contact     : jordankhwu@gmail.com
# Description : Rofi search and navigation menu
# Workflow    : See OMNISEARCH_WORKFLOW.md in this directory
###########################################################

# Requirements:
#   rofi(>=1.7.0) fd/fdfind ripgrep pdfgrep sqlite3 jq xclip git neovim poppler-utils file xdg-utils
#
# Optional:
#   notify-send xdg-open parcellite i3-msg

# Installation:
#   apt install fdfind ripgrep pdfgrep sqlite jq xclip git neovim poppler-utils
#   apt install notify-send parcellite

# ============================================================
# Configuration
# ============================================================

ROFI_OPTION=(
    -config "$HOME/.config/rofi/config_omnisearch.rasi"
)
# Alt+B always returns to Search; Ctrl+Left keeps word-backward movement.
ROFI_BACK_BINDING=(-kb-move-word-back 'Control+Left' -kb-custom-6 'Alt+b')
TERMINAL="${TERMINAL:-kitty}"
HISTORY="$HOME/.config/BraveSoftware/Brave-Browser/Default/History"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/rofi-omnisearch"
LAST_DIR_FILE="$CACHE_DIR/last_dir"
LAST_GREP_QUERY_FILE="$CACHE_DIR/last_grep_query"
LAST_GREP_DIR_FILE="$CACHE_DIR/last_grep_dir"
LAST_FILE_QUERY_FILE="$CACHE_DIR/last_file_query"
LAST_EXTENSIONS_FILE="$CACHE_DIR/last_extensions"
LAST_TEXT_MATCH_FILE="$CACHE_DIR/last_text_match"
RECENT_FILES_CACHE="$CACHE_DIR/recent_files"
# Detached file/text searches: <id>.meta .rows .raw .err .status .pid
SEARCH_DIR="$CACHE_DIR/search"
SEARCH_KEEP_COUNT=10
SEARCH_KEEP_DAYS=7
SEARCH_KEEP_BYTES=$((200 * 1024 * 1024))
SCRIPT_PATH=$(realpath -- "${BASH_SOURCE[0]}")
mkdir -p "$CACHE_DIR" "$SEARCH_DIR"
NAV_BACK_FILE="$CACHE_DIR/nav-back-$$"
rm -f -- "$NAV_BACK_FILE"

global_back_requested() {
    [[ -e "$NAV_BACK_FILE" ]]
}

# ============================================================
# Cache cleanup
# ============================================================

show_cache_cleanup() {
    local helper="$(dirname -- "${BASH_SOURCE[0]}")/i3_omnisearch_cache.py"
    local snapshot selection confirmation status index id row size total summary
    local result deleted skipped failed filter='' focus=0 first=yes
    local -a rows=() ids=() entry_ids=() entry_labels=() entry_locked=() entry_sizes=()
    local -A chosen=()

    while true; do
        snapshot=$(python3 "$helper" list --cache-dir "$CACHE_DIR") || {
            notify 'Could not read Omnisearch cache'
            return 1
        }
        mapfile -t entry_ids < <(jq -r '.[].id' <<< "$snapshot")
        mapfile -t entry_labels < <(jq -r '.[].label' <<< "$snapshot")
        mapfile -t entry_locked < <(jq -r '.[].locked' <<< "$snapshot")
        mapfile -t entry_sizes < <(jq -r '.[].size' <<< "$snapshot")
        if (( ${#entry_ids[@]} == 0 )); then
            printf '%s\n' 'No stored Omnisearch cache' |
                rofi_menu 'Cache cleanup' -no-custom \
                    -mesg 'Esc: Search · Alt+B: Search' >/dev/null
            return 0
        fi

        rows=()
        for index in "${!entry_ids[@]}"; do
            if [[ ${entry_locked[index]} == true ]]; then
                rows+=("🔒 ${entry_labels[index]}")
            else
                rows+=("${entry_labels[index]}")
            fi
        done

        status=0
        selection=$(printf '%s\n' "${rows[@]}" |
            rofi_menu 'Cache cleanup' -multi-select -no-custom -format "f"$'\t'"i" \
                -filter "$filter" -selected-row "$focus" \
                -mesg 'Shift+Enter: mark multiple · Enter: review selected · 🔒: running cache protected · Esc/Alt+B: Search') || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 ]] || return 0
        ids=()
        chosen=()
        total=0
        first=yes
        while IFS= read -r row; do
            [[ $row == *$'\t'* ]] || continue
            filter=${row%$'\t'*}
            index=${row##*$'\t'}
            [[ $index =~ ^[0-9]+$ && $index -lt ${#entry_ids[@]} ]] || continue
            [[ $first == yes ]] && { focus=$index; first=no; }
            id=${entry_ids[index]}
            if [[ ${entry_locked[index]} == true ]]; then
                continue
            fi
            [[ -v chosen["$id"] ]] && continue
            chosen["$id"]=1
            ids+=("$id")
            ((total+=entry_sizes[index]))
        done <<< "$selection"
        if (( ${#ids[@]} == 0 )); then
            notify 'No removable cache selected; running searches are protected'
            continue
        fi
        summary=$(numfmt --to=iec-i --suffix=B "$total" 2>/dev/null) || summary="$total bytes"

        status=0
        confirmation=$(printf '%s\n' 'Delete selected cache entries' 'Back to cache list' |
            rofi_menu "Clean ${#ids[@]} entries ($summary)?" -no-custom \
                -mesg 'Only Omnisearch cache is deleted · Esc: cache list · Alt+B: Search') || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 && $confirmation == 'Delete selected cache entries' ]] || continue

        result=$(python3 "$helper" --cache-dir "$CACHE_DIR" delete "${ids[@]}") || {
            notify 'Could not clean Omnisearch cache'
            return 1
        }
        deleted=$(jq -r '.deleted' <<< "$result")
        skipped=$(jq -r '.skipped' <<< "$result")
        failed=$(jq -r '.failed' <<< "$result")
        size=$(jq -r '.bytes' <<< "$result")
        summary=$(numfmt --to=iec-i --suffix=B "$size" 2>/dev/null) || summary="$size bytes"
        notify "Cleaned $deleted cache entries ($summary). Skipped $skipped; failed $failed."
        filter=''
        focus=0
    done
}

# ============================================================
# Global Process Tracking
# ============================================================

# Track only background search workers. Include the Linux process start tick so
# a stale record cannot refer to an unrelated process after PID reuse.
process_start_tick() {
    local stat
    local -a fields
    [[ $1 =~ ^[0-9]+$ && -r /proc/$1/stat ]] || return 1
    IFS= read -r stat < "/proc/$1/stat" || return 1
    read -r -a fields <<< "${stat##*) }"
    [[ ${fields[19]:-} =~ ^[0-9]+$ ]] || return 1
    printf '%s\n' "${fields[19]}"
}

track_search_pid() {
    local start
    start=$(process_start_tick "$1") || return 0
    printf '%s\n' "$start" > "$CACHE_DIR/search-$1.pid"
}

# True while the worker recorded for search <id> is still the same live process.
search_running() {
    local pid start current
    [[ -s $SEARCH_DIR/$1.pid ]] || return 1
    pid=$(<"$SEARCH_DIR/$1.pid")
    [[ -r $CACHE_DIR/search-$pid.pid ]] || return 1
    start=$(<"$CACHE_DIR/search-$pid.pid")
    current=$(process_start_tick "$pid") || return 1
    [[ -n $start && $current == "$start" ]]
}

cancel_search() {
    local pid
    if search_running "$1"; then
        pid=$(<"$SEARCH_DIR/$1.pid")
        pkill -TERM -P "$pid" 2>/dev/null || true
        kill -TERM "$pid" 2>/dev/null || true
        notify 'Search cancelled'
    else
        notify 'Search already finished'
    fi
}

search_scope_flags() {
    local tool=$1
    local -n flags=$2
    flags=()
    [[ $INCLUDE_HIDDEN == yes ]] && flags+=(--hidden)
    [[ $INCLUDE_IGNORED == yes ]] && flags+=(--no-ignore)
    if [[ $INCLUDE_HIDDEN == yes || $INCLUDE_IGNORED == yes ]]; then
        if [[ $tool == fd ]]; then
            flags+=(--exclude .git)
        else
            flags+=(--glob '!.git/**')
        fi
    fi
}

search_scope_label() {
    printf 'Hidden: %s · Ignored: %s' "$INCLUDE_HIDDEN" "$INCLUDE_IGNORED"
}

toggle_search_scope() {
    local status=$1 selection=$2
    [[ $selection == *$'\t'* ]] && last_filter=${selection%%$'\t'*}
    if [[ $status == 13 ]]; then
        [[ $INCLUDE_HIDDEN == yes ]] && INCLUDE_HIDDEN=no || INCLUDE_HIDDEN=yes
    else
        [[ $INCLUDE_IGNORED == yes ]] && INCLUDE_IGNORED=no || INCLUDE_IGNORED=yes
    fi
    last_selection=''
}

# ============================================================
# Generic helpers
# ============================================================

rofi_menu() {
    local prompt="$1"
    local status=0 arg has_back=no has_message=no
    shift

    for arg in "$@"; do
        [[ $arg == -kb-custom-6 ]] && has_back=yes
        [[ $arg == -mesg ]] && has_message=yes
    done
    local -a navigation=()
    if [[ $prompt != Search && $has_back == no ]]; then
        navigation+=("${ROFI_BACK_BINDING[@]}")
    fi
    if [[ $prompt != Search && $has_message == no ]]; then
        navigation+=(-mesg 'Esc: back · Alt+B: Search')
    fi

    rofi -dmenu -p "$prompt" -i "${ROFI_OPTION[@]}" "${navigation[@]}" "$@" || status=$?
    [[ $status == 15 ]] && : > "$NAV_BACK_FILE"
    return "$status"
}

# Keep the mode bar visible during the workspace picker without changing
# its visibility after the picker closes.
workspace_rofi_menu() {
    local previous_state rofi_status
    previous_state=$(i3-msg -t get_bar_config bar_mode 2>/dev/null |
        jq -er '.hidden_state | select(. == "show" or . == "hide")' 2>/dev/null) || previous_state=
    if [[ $previous_state == hide ]]; then
        i3-msg 'bar hidden_state show bar_mode' >/dev/null || true
    fi
    rofi_menu "$@"
    rofi_status=$?
    if [[ $previous_state == hide ]]; then
        i3-msg 'bar hidden_state hide bar_mode' >/dev/null || true
    fi
    return "$rofi_status"
}

# A short, searchable guide. Keep these labels in sync with the i3 config.
# The separate "All keybindings" view is generated from config files at runtime.
shortcut_guide_items() {
    printf '%s\n' \
        'Mode use   |  Enter: parent mode (top level: exit)' \
        'Mode use   |  Escape: return to normal keybindings' \
        'Mode use   |  Ctrl+[: exits most modes' \
        'Mode use   |  Insert: same key or Ctrl+[ exits; Vim: Ctrl+[ exits; Mouse: Ctrl+[ scrolls' \
        'Mode use   |  Adjustments and batch actions stay open for repeats' \
        'Mode use   |  One-off actions usually exit or return to parent' \
        'Launch     |  Applications                    Super+D' \
        'Launch     |  Commands                        Super+Shift+D' \
        'Launch     |  Omnisearch                      Super+Backslash' \
        'Launch     |  Keybinding help                 Super+Shift+Slash (?)' \
        'Omnisearch |  Root: type to filter, Up/Down then Enter to open' \
        'Omnisearch |  Escape: back one layer (Search: close)' \
        'Omnisearch |  Alt+B: return to Search from any menu' \
        'Omnisearch |  Text: Exact/Fuzzy + ALL/ANY; separate terms with ; and exclude with !' \
        'Omnisearch |  File results: Shift+Enter select several, Enter review, Alt+R resume' \
        'Launch     |  Terminal                        Super+Enter' \
        'Launch     |  Clipboard history               Ctrl+Alt+C' \
        'Windows    |  Focus left/down/up/right        Super+H/J/K/L' \
        'Windows    |  Move left/down/up/right         Super+Shift+H/J/K/L' \
        'Windows    |  Resize or position              Super+Slash' \
        'Windows    |  Toggle floating                 Super+Shift+Space' \
        'Windows    |  Toggle fullscreen               Super+F' \
        'Windows    |  Close focused window            Super+Shift+Q' \
        'Windows    |  Hide in scratchpad              Super+Z' \
        'Windows    |  Show scratchpad                 Super+G' \
        'Windows    |  Mark focused window             Super+M' \
        'Windows    |  Go to marked window             Super+Apostrophe' \
        'Windows    |  Switch window (list)            Alt+Tab' \
        'Windows    |  Resize mode                     Ctrl+Alt+R' \
        'Windows    |  Mark mode                       Super+Shift+M' \
        'Windows    |  Titlebar mode                   Super+Shift+T' \
        'Workspace  |  Go to workspace 1-10            Super+1-0' \
        'Workspace  |  Move window to workspace 1-10   Super+Shift+1-0' \
        'Workspace  |  Next / previous workspace       Super+Tab / Super+Shift+Tab' \
        'Workspace  |  Pick a workspace                Super+Escape' \
        'Modes      |  System controls                 Ctrl+Alt+S' \
        'Modes      |  Toolkit tools                   Ctrl+Alt+T' \
        'Modes      |  Insert (all keys to the app)    Ctrl+Alt+I' \
        'Modes      |  Mouse from the keyboard         Ctrl+Alt+M' \
        'Modes      |  Player and audio devices        Ctrl+Alt+P' \
        'Modes      |  Notifications                   Ctrl+Alt+N' \
        'Modes      |  Brightness and night light      Ctrl+Alt+X' \
        'Modes      |  Gaps                            Ctrl+Alt+G' \
        'Modes      |  Bar                             Super+Shift+B' \
        'Modes      |  Open websites                   Ctrl+Alt+O' \
        'Dictation  |  Ctrl+Alt+T, D, hold Space; release to copy' \
        'Dictation  |  Click the result notification to paste' \
        'Notify     |  Browse saved notifications    Super+Backslash, Notifications' \
        'Share      |  LocalSend receive               Ctrl+Alt+T then l' \
        'Share      |  Ranger: send selection          ,s' \
        'Share      |  Ranger: receive in this folder  ,r' \
        'Modes      |  Display controls                Super+Shift+X' \
        'Modes      |  Window layout                   Super+Shift+W' \
        'Modes      |  Workspace tools                 Super+Shift+P' \
        'Modes      |  Customization                   Super+Shift+C' \
        'Session    |  Lock screen                     Ctrl+Alt+S, then L' \
        'Session    |  Log out / reboot / power off    Ctrl+Alt+S, then Shift+E/R/P' \
        'Session    |  Suspend / hibernate             Ctrl+Alt+S, then Shift+S/H' \
        'Session    |  Reload config / restart i3      Super+R / Super+Shift+R' \
        'Capture    |  Screenshot selection            Print Screen' \
        'Capture    |  Active window screenshot        Super+Print Screen' \
        'Media      |  Volume up/down                  Volume keys' \
        'Media      |  Play/pause                      Play/Pause key'
}

show_all_keybindings() {
    # This is a guide: selecting a row must never run an arbitrary i3 command.
    # Rows read "Mode | Key | Action". The files are read twice: first for the
    # mode names ("set $mode_x Name: ..."), then for the bindings.
    local files=("$HOME"/.config/i3/config.d/*.config)
    { cat "${files[@]}"; echo '@@BINDINGS@@'; cat "${files[@]}"; } | awk '
        # Mode name: label text before the first ":" or " ["
        function mode_name(var) {
            return (var in name) ? name[var] : var
        }
        # Turn an i3 command into a readable action
        function action(a,   tok, var) {
            gsub(/exec (--no-startup-id )?/, "", a)
            gsub(/\$I3_SCRIPT\/|\$HOME\/\.config\/i3\/script\//, "", a)
            gsub(/"/, "", a)
            sub(/; *mode default$/, "", a)
            if (a == "mode default") return "Exit mode"
            while (match(a, /mode \$mode_[A-Za-z0-9_]+/)) {
                tok = substr(a, RSTART, RLENGTH)
                var = tok; sub(/^mode \$/, "", var)
                a = substr(a, 1, RSTART - 1) "→ " mode_name(var) " mode" substr(a, RSTART + RLENGTH)
            }
            return a
        }
        $0 == "@@BINDINGS@@" {
            # Two modes with the same name (e.g. both "System"): name them
            # after their variable instead ("mode_conky_system" -> "Conky system")
            for (var in name) seen[name[var]]++
            for (var in name) if (seen[name[var]] > 1) {
                label = var; sub(/^mode_/, "", label); gsub(/_/, " ", label)
                name[var] = toupper(substr(label, 1, 1)) substr(label, 2)
            }
            pass = 2; next
        }
        pass != 2 {
            if ($1 == "set" && $2 ~ /^\$mode_/) {
                var = substr($2, 2); label = $0
                sub(/^[[:space:]]*set[[:space:]]+\$mode_[A-Za-z0-9_]+[[:space:]]+/, "", label)
                sub(/:.*/, "", label); sub(/ \[.*/, "", label)
                name[var] = label
            }
            next
        }
        /^[[:space:]]*mode[[:space:]]/ && /\{[[:space:]]*$/ {
            mode = $0
            sub(/^[[:space:]]*mode[[:space:]]*"?\$?/, "", mode)
            sub(/"?[[:space:]]*\{[[:space:]]*$/, "", mode)
            mode = mode_name(mode)
            next
        }
        /^[[:space:]]*}[[:space:]]*$/ { mode = ""; next }
        /^[[:space:]]*bindsym[[:space:]]/ {
            line = $0
            sub(/^[[:space:]]*bindsym[[:space:]]+/, "", line)
            while (line ~ /^--/) sub(/^--[a-z-]+[[:space:]]+/, "", line)
            key = line; sub(/[[:space:]].*/, "", key)
            cmd = line; sub(/^[^[:space:]]+[[:space:]]+/, "", cmd)
            gsub(/Mod4/, "Super", key); gsub(/Mod1/, "Alt", key)
            act = action(cmd)
            # Escape / Ctrl+[ leave every mode; listing them each time is noise
            if (mode != "" && act == "Exit mode" && (key == "Escape" || key == "Ctrl+bracketleft")) next
            printf "%-26s %-24s %s\n", (mode == "" ? "Global" : mode), key, act
        }
    ' |
        rofi_menu "All keybindings" -no-custom \
            -mesg 'Read-only guide · Esc: Keybindings · Alt+B: Search' >/dev/null
}

show_keybinding_menu() {
    local choice
    while true; do
        choice=$(printf '%s\n' 'Shortcut guide' 'All keybindings' |
            rofi_menu "Keybindings" -no-custom -mesg 'Esc: Search · Alt+B: Search') || return 0
        case $choice in
            'Shortcut guide')
                shortcut_guide_items |
                    rofi_menu "Shortcut guide" -no-custom \
                        -mesg 'Read-only guide · Esc: Keybindings · Alt+B: Search' >/dev/null
                ;;
            'All keybindings')
                show_all_keybindings
                ;;
        esac
        global_back_requested && return 42
    done
}

notify() {
    command -v notify-send >/dev/null 2>&1 &&
        notify-send -a 'i3 Omnisearch' -t "${2:-1000}" 'Search' "$1" --icon="$HOME/.config/i3/share/64x64/list.png"
}

brave_bookmark_files() {
    local root file
    local -a roots=()
    if [[ -n ${I3_BRAVE_BOOKMARKS_FILE:-} ]]; then
        [[ -f $I3_BRAVE_BOOKMARKS_FILE ]] && printf '%s\n' "$I3_BRAVE_BOOKMARKS_FILE"
        return
    fi
    if [[ -n ${I3_BRAVE_USER_DATA_DIR:-} ]]; then
        roots=("$I3_BRAVE_USER_DATA_DIR")
    else
        roots=(
            "${XDG_CONFIG_HOME:-$HOME/.config}/BraveSoftware/Brave-Browser"
            "$HOME/.var/app/com.brave.Browser/config/BraveSoftware/Brave-Browser"
            "$HOME/snap/brave/current/.config/BraveSoftware/Brave-Browser"
            "$HOME/snap/brave/common/.config/BraveSoftware/Brave-Browser"
        )
    fi
    for root in "${roots[@]}"; do
        [[ -d $root ]] || continue
        for file in "$root"/Default/Bookmarks "$root"/Profile\ */Bookmarks; do
            [[ -f $file ]] && printf '%s\n' "$file"
        done
    done
}

focus_target_visible() {
    local field=$1 target=$2
    i3-msg -t get_tree 2>/dev/null |
        jq -e --arg field "$field" --argjson target "$target" '
            def focused_within:
                .focused == true or any(((.nodes // []) + (.floating_nodes // []))[]; focused_within);
            any(recurse(.nodes[]?, .floating_nodes[]?);
                .[$field] == $target and focused_within)
        ' >/dev/null
}

wait_for_focus() {
    local attempt
    for ((attempt = 0; attempt < 6; attempt++)); do
        focus_target_visible "$1" "$2" && return 0
        sleep 0.05
    done
    return 1
}

global_cancel() {
    local count=0 pdf_count=0 marker pid start current

    # PDF workers have their own PID identity checks and graceful cleanup.
    if [[ -f "$(dirname -- "${BASH_SOURCE[0]}")/i3_pdf_search.py" ]]; then
        pdf_count=$(python3 "$(dirname -- "${BASH_SOURCE[0]}")/i3_pdf_search.py" cancel \
            --cache-dir "$CACHE_DIR/pdf" 2>/dev/null) || pdf_count=0
    fi

    # Stop tracked fd/rg workers. Stale markers are harmless and removed here.
    for marker in "$CACHE_DIR"/search-*.pid; do
        [[ -f "$marker" ]] || continue
        pid=${marker##*/search-}
        pid=${pid%.pid}
        IFS= read -r start < "$marker" || start=
        current=$(process_start_tick "$pid") || current=
        if [[ -n "$start" && "$current" == "$start" ]]; then
            pkill -TERM -P "$pid" 2>/dev/null || true
            kill -TERM "$pid" 2>/dev/null || true
            ((count++))
        fi
        rm -f -- "$marker"
    done

    if (( count + pdf_count > 0 )); then
        notify "Cancelled $count file/text search(es) and $pdf_count PDF search(es)."
    else
        notify "No active searches to cancel."
    fi
}

copy_text() {
    local text="$1"

    if command -v xclip >/dev/null 2>&1; then
        printf '%s' "$text" | xclip -selection clipboard
        printf '%s' "$text" | xclip -selection primary
        notify "Copied to clipboard"
    else
        notify "xclip is not installed"
    fi
}

copy_lines() {
    local lines="$1"

    [[ -n "$lines" ]] || return 0
    copy_text "$lines"
}

# Convert a list of selected lines into a Bash array.
read_selected_lines() {
    local data="$1"
    local -n output="$2"

    output=()

    while IFS= read -r line; do
        [[ -n "$line" ]] && output+=("$line")
    done <<< "$data"
}

record_recent_files() {
    local files=("$@")
    (( ${#files[@]} > 0 )) || return 0

    touch "$RECENT_FILES_CACHE"
    local tmp
    tmp=$(mktemp)

    # Push newly selected files to the top
    for f in "${files[@]}"; do
        realpath "$f" 2>/dev/null || echo "$f"
    done > "$tmp"

    # Append existing history
    cat "$RECENT_FILES_CACHE" >> "$tmp" 2>/dev/null || true

    # Keep only unique lines (preserving the most recent order) and limit to 100
    awk '!seen[$0]++' "$tmp" | head -n 100 > "$RECENT_FILES_CACHE"
    rm -f "$tmp"
}

# ============================================================
# Universal action system
# ============================================================

action_menu() {
    local type="$1"

    case "$type" in
        file|document)
            printf '%s\n' \
                "Preview (Rofi)" \
                "Preview (Less)" \
                "Open" \
                "Edit in Neovim" \
                "Open in terminal" \
                "Open containing directory" \
                "Copy path"
            ;;
        grep)
            printf '%s\n' \
                "Preview file (Rofi)" \
                "Preview file (Less)" \
                "Open at match" \
                "Open file" \
                "Open containing directory" \
                "Copy file:line" \
                "Copy file path"
            ;;
        url)
            printf '%s\n' \
                "Open" \
                "Copy URL"
            ;;
        ssh)
            printf '%s\n' \
                "Connect" \
                "Copy host"
            ;;
        *)
            return 1
            ;;
    esac
}

select_action() {
    local type="$1"
    local action

    action=$(action_menu "$type" | rofi_menu "Action" -no-custom)
    [[ -n "$action" ]] || return 1

    printf '%s\n' "$action"
}

preview_plain_file() {
    local file=$1 level=0 status=0 limit prompt message has_more=no
    # Inspect only enough lines to decide whether expanding would reveal more.
    awk 'NR > 1000 { exit 1 }' "$file" || has_more=yes

    while true; do
        status=0
        if (( level == 0 )); then
            limit=1000
            prompt="File content: $(basename -- "$file")"
            if [[ $has_more == yes ]]; then
                message='First 1000 lines · Enter: full file · Esc: results · Alt+B: Search'
            else
                message='Complete file · Enter or Esc: results · Alt+B: Search'
            fi
        else
            limit=0
            prompt="Full file: $(basename -- "$file")"
            message='Complete file · Type to filter · Enter: results · Esc: first 1000 lines · Alt+B: Search'
        fi

        # Stream the full view into Rofi and keep the first line selected.
        (set +o pipefail
            awk -v max="$limit" '
                max > 0 && NR > max { exit }
                {
                    content = $0
                    sub(/\r$/, "", content)
                    if (max > 0 && length(content) > 500)
                        content = substr(content, 1, 500) "…"
                    printf "%7d │ %s\n", NR, content
                }
            ' "$file" |
                rofi_menu "$prompt" -no-custom -selected-row 0 -async-pre-read 1 \
                    -mesg "$message" >/dev/null
        ) || status=$?
        global_back_requested && return 42

        if (( level == 0 )) && [[ $has_more == yes && $status == 0 ]]; then
            level=1
        elif (( level == 1 )) && (( status != 0 )); then
            level=0
        else
            return 0
        fi
    done
}

run_file_action() {
    local action="$1"
    shift
    local files=("$@")

    (( ${#files[@]} > 0 )) || return 0

    case "$action" in
        "Preview (Rofi)")
            local file encoding mime size choice
            for file in "${files[@]}"; do
                [[ -r $file ]] || { notify "File is no longer readable: $file"; continue; }
                if [[ "${file,,}" == *.pdf ]]; then
                    pdf_preview_text "$file" '' 'results'
                    global_back_requested && return 42
                else
                    encoding=$(file --brief --mime-encoding -- "$file" 2>/dev/null) || encoding=binary
                    if [[ $encoding == binary ]]; then
                        mime=$(xdg-mime query filetype "$file" 2>/dev/null) || mime='Unknown type'
                        size=$(stat -c '%s bytes' -- "$file" 2>/dev/null) || size='Unknown size'
                        choice=$(printf '%s\n' 'Open' 'Open containing directory' 'Copy path' |
                            rofi_menu "$(basename -- "$file")" -no-custom \
                                -mesg "${mime:-Unknown type} · $size · $file · Esc: results · Alt+B: Search") || {
                                    global_back_requested && return 42
                                    continue
                                }
                        run_file_action "$choice" "$file"
                    else
                        preview_plain_file "$file"
                        global_back_requested && return 42
                    fi
                fi
            done
            ;;
        "Preview (Less)")
            local file
            for file in "${files[@]}"; do
                if [[ "${file,,}" == *.pdf ]]; then
                    "$TERMINAL" -e bash -c 'pdftotext "$1" - | less' _ "$file"
                else
                    "$TERMINAL" -e less "$file"
                fi
            done
            ;;
        "Open")
            local file
            for file in "${files[@]}"; do
                xdg-open "$file" && record_recent_files "$file"
            done
            ;;
        "Edit in Neovim")
            "$TERMINAL" -e nvim "${files[@]}" && record_recent_files "${files[@]}"
            ;;
        "Open in terminal")
            local file
            for file in "${files[@]}"; do
                "$TERMINAL" --directory "$(dirname "$file")" &
            done
            ;;
        "Open containing directory")
            local dir
            for dir in "${files[@]}"; do
                xdg-open "$(dirname "$dir")"
            done
            ;;
        "Copy path")
            printf '%s\n' "${files[@]}" | copy_lines "$(cat)"
            ;;
    esac
}

preview_grep_match() {
    local file=$1 focus=$2 level=0 start end selected_row prompt message status
    [[ -r $file && $focus =~ ^[0-9]+$ && $focus -gt 0 ]] || {
        notify "Match is no longer available: $file"
        return 1
    }

    while true; do
        case $level in
            0)
                start=$((focus > 10 ? focus - 10 : 1))
                end=$((focus + 10))
                prompt="Match ±10: $(basename -- "$file"):$focus"
                message='Matched line selected · Enter: ±1000 lines · Esc: results · Alt+B: Search'
                ;;
            1)
                start=$((focus > 1000 ? focus - 1000 : 1))
                end=$((focus + 1000))
                prompt="Match ±1000: $(basename -- "$file"):$focus"
                message='Matched line selected · Enter: full file · Esc: ±10 lines · Alt+B: Search'
                ;;
            2)
                start=1
                end=0
                prompt="Full file: $(basename -- "$file"):$focus"
                message='Matched line selected · Enter: results · Esc: ±1000 lines · Alt+B: Search'
                ;;
        esac
        selected_row=$((focus - start))

        # Read through the match before showing Rofi so its selected row is present.
        # Later rows can load asynchronously, including in the full-file view.
        status=0
        (set +o pipefail
            awk -v first="$start" -v last="$end" -v focus="$focus" '
                NR < first { next }
                last > 0 && NR > last { exit }
                {
                    content = $0
                    sub(/\r$/, "", content)
                    if (last > 0 && length(content) > 500)
                        content = substr(content, 1, 500) "…"
                    printf "%s %7d │ %s\n", NR == focus ? "▶" : " ", NR, content
                }
            ' "$file" |
                rofi_menu "$prompt" -no-custom -selected-row "$selected_row" \
                    -async-pre-read "$((selected_row + 1))" -mesg "$message" >/dev/null
        ) || status=$?
        global_back_requested && return 42
        if [[ $status != 0 ]]; then
            (( level == 0 )) && return 0
            ((level--))
        elif (( level == 2 )); then
            return 0
        else
            ((level++))
        fi
    done
}

run_grep_action() {
    local action="$1"
    shift
    local files=()
    local lines=()
    local locations=()
    local item file line i

    for item in "$@"; do
        IFS=$'\t' read -r file line <<< "$item"
        [[ -n "$file" ]] || continue
        files+=("$file")
        lines+=("$line")
        locations+=("$file:$line")
    done

    (( ${#files[@]} > 0 )) || return 0

    case "$action" in
        "Preview file (Rofi)")
            local f line
            for i in "${!files[@]}"; do
                f=${files[$i]}
                line=${lines[$i]}
                if [[ "${f,,}" == *.pdf ]]; then
                    pdf_preview_text "$f" '' 'Text results'
                else
                    preview_grep_match "$f" "$line"
                fi
            done
            ;;
        "Preview file (Less)")
            local f line
            for i in "${!files[@]}"; do
                f=${files[$i]}
                line=${lines[$i]}
                if [[ "${f,,}" == *.pdf ]]; then
                    "$TERMINAL" -e bash -c 'pdftotext "$1" - | less' _ "$f"
                else
                    "$TERMINAL" -e less "+${line}g" "$f"
                fi
            done
            ;;
        "Open at match")
            local nvim_args=()
            for i in "${!files[@]}"; do
                nvim_args+=("+${lines[$i]}" "${files[$i]}")
            done
            "$TERMINAL" -e nvim "${nvim_args[@]}" && record_recent_files "${files[@]}"
            ;;
        "Open file")
            "$TERMINAL" -e nvim "${files[@]}" && record_recent_files "${files[@]}"
            ;;
        "Open containing directory")
            local dir
            for dir in "${files[@]}"; do
                xdg-open "$(dirname "$dir")"
            done
            ;;
        "Copy file:line")
            printf '%s\n' "${locations[@]}" | copy_lines "$(cat)"
            ;;
        "Copy file path")
            printf '%s\n' "${files[@]}" | copy_lines "$(cat)"
            ;;
    esac
}

run_url_action() {
    local action="$1"
    shift
    local urls=("$@")

    (( ${#urls[@]} > 0 )) || return 0

    case "$action" in
        "Open")
            local url
            for url in "${urls[@]}"; do
                xdg-open "$url"
            done
            ;;
        "Copy URL")
            printf '%s\n' "${urls[@]}" | copy_lines "$(cat)"
            ;;
    esac
}

run_ssh_action() {
    local action="$1"
    shift
    local hosts=("$@")

    (( ${#hosts[@]} > 0 )) || return 0

    case "$action" in
        "Connect")
            local host
            for host in "${hosts[@]}"; do
                "$TERMINAL" -e ssh "$host" &
            done
            ;;
        "Copy host")
            printf '%s\n' "${hosts[@]}" | copy_lines "$(cat)"
            ;;
    esac
}

# ============================================================
# Directory helpers
# ============================================================

select_directory() {
    local choice status filter='' message='' error='' hidden=${3:-no} ignored=${4:-no}
    local last_dir=""
    local preferred_dir=${1:-}
    local scope=${2:-no}
    local -a scope_args=()

    [[ -f "$LAST_DIR_FILE" ]] &&
        last_dir=$(<"$LAST_DIR_FILE")

    while true; do
    scope_args=()
    if [[ $scope == yes ]]; then
        scope_args=(-kb-custom-4 'Alt+d' -kb-custom-5 'Alt+i')
        message="Hidden: $hidden · Ignored: $ignored · Alt+D: hidden · Alt+I: ignored · Enter: search here · Esc: back"
    else
        message='Enter: search here or type a path · Esc: back'
    fi
    status=0
    choice=$(
        {
            [[ -n "$preferred_dir" && -d "$preferred_dir" ]] &&
                printf '🔍 Last search │ %s\n' "$preferred_dir"

            [[ -n "$last_dir" && -d "$last_dir" && "$last_dir" != "$preferred_dir" ]] &&
                printf '🕒 Last used │ %s\n' "$last_dir"

            printf '🏠 Home │ %s\n' "$HOME"

            [[ -d "$HOME/Documents" ]] &&
                printf '📝 Documents │ %s\n' "$HOME/Documents"

            [[ -d "$HOME/Downloads" ]] &&
                printf '⬇️ Downloads │ %s\n' "$HOME/Downloads"

            [[ -d "$HOME/Projects" ]] &&
                printf '💻 Projects │ %s\n' "$HOME/Projects"
            :
        } |
        rofi_menu 'Choose search location' -filter "$filter" \
            "${scope_args[@]}" -mesg "${message}${error:+ · $error}"
    ) || status=$?
    [[ $status == 15 ]] && return 42
    if [[ $status == 13 || $status == 14 ]]; then
        [[ $status == 13 ]] && { [[ $hidden == yes ]] && hidden=no || hidden=yes; }
        [[ $status == 14 ]] && { [[ $ignored == yes ]] && ignored=no || ignored=yes; }
        [[ $choice == *' │ '* ]] && choice=${choice##* │ }
        filter=$choice
        error=''
        continue
    fi
    [[ $status == 0 && -n $choice ]] || return 1

    # Extract path if selected from formatted list, otherwise treat input directly as path
    if [[ "$choice" == *" │ "* ]]; then
        choice="${choice##* │ }"
    fi
    filter=$choice

    # Expand tilde (handles both manual typing and empty default)
    choice="${choice/#\~/$HOME}"

    [[ -d "$choice" ]] || {
        error="Directory does not exist: $choice"
        continue
    }

    printf '%s' "$choice" > "$LAST_DIR_FILE"
    if [[ $scope == yes ]]; then
        printf '%s\t%s\t%s\n' "$choice" "$hidden" "$ignored"
    else
        printf '%s\n' "$choice"
    fi
    return 0
    done
}

select_extensions() {
    local choice status=0 filter=${1:-} error='' extensions
    while true; do
        status=0
        choice=$(printf '%s\n' \
            'All types │ search every allowed extension' \
            'Markdown (.md) │ notes and diary entries' \
            'PDF (.pdf) │ search extracted PDF text' \
            'Text (.md,.txt) │ notes plus plain text' |
            rofi_menu 'File types' -filter "$filter" \
                -mesg "Enter: choose or type extensions (md,pdf) · Esc: location · Alt+B: Search${error:+ · $error}") || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 ]] || return 1
        filter=$choice
        case $choice in
            'All types │ search every allowed extension') extensions='' ;;
            'Markdown (.md) │ notes and diary entries') extensions=md ;;
            'PDF (.pdf) │ search extracted PDF text') extensions=pdf ;;
            'Text (.md,.txt) │ notes plus plain text') extensions=md,txt ;;
            *)
                extensions=${choice//[[:space:]]/}
                extensions=${extensions#.}
                if [[ ! $extensions =~ ^[[:alnum:]]+(\.[[:alnum:]]+)*(,[[:alnum:]]+(\.[[:alnum:]]+)*)*$ ]]; then
                    error='Use extensions such as md,pdf or tar.gz'
                    continue
                fi
                extensions=${extensions,,}
                ;;
        esac
        printf '%s\n' "$extensions" > "$LAST_EXTENSIONS_FILE"
        printf '%s\n' "$extensions"
        return 0
    done
}

select_text_match() {
    local previous=${1:-exact$'\t'all} selected status=0
    local -a options=(
        'Exact · ALL (AND) │ every positive phrase in the file'
        'Exact · ANY (OR) │ at least one positive phrase'
        'Fuzzy · ALL (AND) │ every term, allowing small typos'
        'Fuzzy · ANY (OR) │ one approximate term is enough'
    )
    case $previous in
        exact$'\t'any) previous=${options[1]} ;;
        fuzzy$'\t'all) previous=${options[2]} ;;
        fuzzy$'\t'any) previous=${options[3]} ;;
        *) previous=${options[0]} ;;
    esac
    selected=$(printf '%s\n' "${options[@]}" |
        rofi_menu 'Text matching' -no-custom -select "$previous" \
            -mesg 'Exact: literal phrases · Fuzzy: nearby words with small typos · ALL=AND · ANY=OR · !term excludes · Esc: file types') || status=$?
    [[ $status == 15 ]] && return 42
    [[ $status == 0 ]] || return 1
    case $selected in
        "${options[0]}") printf 'exact\tall\n' ;;
        "${options[1]}") printf 'exact\tany\n' ;;
        "${options[2]}") printf 'fuzzy\tall\n' ;;
        "${options[3]}") printf 'fuzzy\tany\n' ;;
        *) return 1 ;;
    esac
}

# ============================================================
# Display helpers
# ============================================================

shorten_paths() {
    awk -v home="$HOME" '{
        orig = $0
        display = $0
        sub(home, "~", display)

        n = split(display, parts, "/")
        short = parts[1]

        for (i = 2; i < n; i++)
            if (parts[i] != "")
                short = short "/" substr(parts[i], 1, 1)

        if (n > 1)
            short = short "/" parts[n]

        print short " │ " orig

        # Vital for live-streaming Rofi updates
        fflush()
    }'
}

build_grep_rows() {
    awk -F '\t' -v home="$HOME" '
    {
        file = $1
        line = $2
        content = $3

        # Truncate long lines (like base64) to prevent Rofi freezes
        if (length(content) > 500) {
            content = substr(content, 1, 500) "..."
        }

        display = file
        sub(home, "~", display)

        n = split(display, parts, "/")
        short = parts[1]

        for (i = 2; i < n; i++)
            if (parts[i] != "")
                short = short "/" substr(parts[i], 1, 1)

        if (n > 1)
            short = short "/" parts[n]

        print short ":" line ": " content

        # Vital for live-streaming Rofi updates
        fflush()
    }'
}

# ============================================================
# Shared file, document, and grep search flow
# ============================================================

search_kind_label() {
    case $1 in
        name) printf 'Files by name' ;;
        text) printf 'Text in files' ;;
        files) printf 'Files' ;;
        grep) printf 'Text in files' ;;
        documents) printf 'Markdown notes' ;;
    esac
}

# Print done, failed, cancelled, or running for search <id>.
search_state() {
    local base=$SEARCH_DIR/$1 code kind
    if [[ -s $base.status ]]; then
        code=$(<"$base.status")
        kind=$(head -n 1 -- "$base.meta" 2>/dev/null)
        if [[ $code == 0 ]] || [[ $kind == grep && $code == 1 && ! -s $base.err ]]; then
            printf 'done'
        elif (( code > 128 )); then
            printf 'cancelled'
        else
            printf 'failed'
        fi
    elif search_running "$1"; then
        printf 'running'
    else
        printf 'cancelled'
    fi
}

# Runs in its own session (see --search-worker), so it outlives Omnisearch
# and never holds Rofi's keyboard and pointer grab while it works.
search_worker() {
    local id=$1 base=$SEARCH_DIR/$1 kind directory query extensions match_mode logic status=0 count label skipped skipped_note
    local -a meta scope_flags=()
    mapfile -t meta < "$base.meta" || return 1
    kind=${meta[0]} directory=${meta[1]} query=${meta[2]}
    INCLUDE_HIDDEN=${meta[3]} INCLUDE_IGNORED=${meta[4]}
    extensions=${meta[5]:-}
    match_mode=${meta[6]:-exact} logic=${meta[7]:-all}
    trap 'rm -f -- "$CACHE_DIR/search-$$.pid"; exit 143' TERM

    if [[ $kind == name || $kind == text ]]; then
        python3 "$(dirname -- "$SCRIPT_PATH")/i3_omnisearch_files.py" \
            --base "$base" --kind "$kind" --directory "$directory" --query "$query" \
            --extensions "$extensions" --hidden "$INCLUDE_HIDDEN" --ignored "$INCLUDE_IGNORED" \
            --match-mode "$match_mode" --logic "$logic" \
            2> "$base.err" || status=$?
    elif [[ $kind == grep ]]; then
        search_scope_flags rg scope_flags
        rg --line-buffered --line-number --no-heading --color=never --max-columns=500 \
            --field-match-separator $'\t' --smart-case --max-filesize 10M --no-binary \
            "${scope_flags[@]}" -- "$query" "$directory" 2> "$base.err" |
            tee "$base.raw" | build_grep_rows > "$base.rows" || status=$?
    elif [[ $kind == documents ]]; then
        search_scope_flags fd scope_flags
        fdfind --type f --extension md "${scope_flags[@]}" . "$directory" 2> "$base.err" |
            shorten_paths > "$base.rows" || status=$?
    else
        search_scope_flags fd scope_flags
        fdfind --type f "${scope_flags[@]}" "" "$directory" 2> "$base.err" |
            shorten_paths > "$base.rows" || status=$?
    fi
    printf '%s\n' "$status" > "$base.status"
    rm -f -- "$CACHE_DIR/search-$$.pid"

    # Only announce searches that Omnisearch handed off to the background.
    [[ -e $base.detached ]] || return 0
    label=$(search_kind_label "$kind")
    [[ -n $query ]] && label+=" '$query'"
    if [[ $(search_state "$id") == done ]]; then
        count=$(wc -l < "$base.rows")
        skipped=$(jq -r '.skipped_pdfs // 0' "$base.stats.json" 2>/dev/null) || skipped=0
        skipped_note=''
        [[ $skipped =~ ^[0-9]+$ && $skipped -gt 0 ]] && skipped_note=" · $skipped PDFs unreadable"
        notify "$label finished: $count files$skipped_note in ${directory/#$HOME/\~} · Super+\\ → Search · Activity" 8000
    else
        notify "$label failed: $(head -n 1 -- "$base.err")" 8000
    fi
}

# Walk finished searches newest first. Drop one when it is older than
# SEARCH_KEEP_DAYS, when SEARCH_KEEP_COUNT newer ones are already kept, or when
# keeping it would exceed SEARCH_KEEP_BYTES. The newest finished search is
# always kept, so a single large grep is still there to open. Running
# searches are never removed.
prune_searches() {
    local id size cutoff kept=0 total=0 i
    local -a metas=("$SEARCH_DIR"/*.meta)
    [[ -e ${metas[0]} ]] || return 0
    cutoff=$(( $(date +%s) - SEARCH_KEEP_DAYS * 86400 ))
    for (( i = ${#metas[@]} - 1; i >= 0; i-- )); do
        id=${metas[i]##*/}
        id=${id%.meta}
        search_running "$id" && continue
        size=$(du -cb -- "$SEARCH_DIR/$id".* 2>/dev/null | tail -n 1 | cut -f1)
        if (( $(stat -c %Y -- "${metas[i]}") < cutoff || kept >= SEARCH_KEEP_COUNT ||
              (kept > 0 && total + size > SEARCH_KEEP_BYTES) )); then
            rm -f -- "${SEARCH_DIR:?}/${id:?}".*
        else
            ((kept++, total += size))
        fi
    done
}

# Start a detached worker and print its search id.
start_search() {
    local kind=$1 directory=$2 query=$3 hidden=$4 ignored=$5 extensions=${6:-}
    local match_mode=${7:-exact} logic=${8:-all} id pid
    id="$(date +%Y%m%d-%H%M%S)-$RANDOM"
    printf '%s\n' "$kind" "$directory" "$query" "$hidden" "$ignored" "$extensions" "$match_mode" "$logic" > "$SEARCH_DIR/$id.meta"
    : > "$SEARCH_DIR/$id.rows"
    setsid "$SCRIPT_PATH" --search-worker "$id" </dev/null >/dev/null 2>&1 &
    pid=$!
    track_search_pid "$pid"
    printf '%s\n' "$pid" > "$SEARCH_DIR/$id.pid"
    prune_searches
    printf '%s\n' "$id"
}

# Show quick searches directly. Slower ones keep running in the background and
# return 43 so the caller closes Omnisearch and releases the input grab.
open_search() {
    local id=$1 origin=${2:-setup} base=$SEARCH_DIR/$1 i=0
    while (( i++ < 15 )) && [[ ! -s $base.status ]] && search_running "$id"; do
        sleep 0.1
    done
    if [[ ! -s $base.status ]] && search_running "$id"; then
        : > "$base.detached"
        # The worker may have finished while the marker was being written.
        if [[ ! -s $base.status ]]; then
            notify "Still searching in the background. You will be notified when it finishes." 4000
            return 43
        fi
    fi
    show_search_results "$id" "$origin"
}

run_search_results() {
    local id
    id=$(start_search "$1" "$2" "${3:-}" "${4:-no}" "${5:-no}" "${6:-}" "${7:-exact}" "${8:-all}") || return 1
    open_search "$id"
}

file_record_path() {
    local base=$1 index=$2
    [[ $index =~ ^[0-9]+$ ]] || return 1
    sed -n "$((index + 1))p" "$base.records" | jq -er '.path'
}

file_record_field() {
    local base=$1 index=$2 field=$3
    [[ $index =~ ^[0-9]+$ ]] || return 1
    sed -n "$((index + 1))p" "$base.records" | jq -r --arg field "$field" '.[$field] // empty'
}

preview_research_file() {
    local file=$1 query=$2 kind=$3 line=${4:-0} first_match
    [[ -r $file ]] || { notify "File is no longer readable: $file"; return 1; }
    if [[ ${file,,} == *.pdf ]]; then
        pdf_preview_text "$file" "$query" 'file review' "$line"
    elif [[ $(file --brief --mime-encoding -- "$file" 2>/dev/null) == binary ]]; then
        notify "No plain text preview for $(basename -- "$file"); open it with its application"
    elif [[ $kind == text ]]; then
        if [[ ! $line =~ ^[1-9][0-9]*$ && -n $query ]]; then
            first_match=$(rg -n -m1 -F --smart-case -- "$query" "$file" 2>/dev/null | head -n 1)
            line=${first_match%%:*}
        fi
        if [[ $line =~ ^[0-9]+$ ]]; then
            preview_grep_match "$file" "$line"
        else
            preview_plain_file "$file"
        fi
    else
        preview_plain_file "$file"
    fi
}

review_open_external() {
    local file=$1 label=$2 viewer=${3:-} page=${4:-0} answer
    if [[ -n $viewer ]]; then
        if [[ $viewer == sioyek ]]; then
            if [[ $page =~ ^[1-9][0-9]*$ ]]; then
                sioyek --new-window --page "$page" "$file" >/dev/null 2>&1 &
            else
                sioyek --new-window "$file" >/dev/null 2>&1 &
            fi
        else
            "$viewer" "$file" >/dev/null 2>&1 &
        fi
    else
        xdg-open "$file" >/dev/null 2>&1 &
    fi
    record_recent_files "$file"
    # Dunst actions leave focus on the reader until the user decides to advance.
    if command -v dunstify >/dev/null 2>&1; then
        answer=$(dunstify -a 'Omnisearch review' -t 0 \
            --action='default,Next file' --action='current,Review this file again' \
            --action='pause,Pause review' 'Review window opened' \
            "$label · Ctrl+Alt+Shift+Space: next file · Other actions: notification menu") || answer=pause
        printf '%s\n' "$answer"
    else
        notify "$label opened · Search → Resume last review continues it" 8000
        printf 'pause\n'
    fi
}

show_file_review() {
    local base=$1 kind=$2 query=$3 review=$1.review file index position choice status answer viewer encoding matched match_line page last_choice=''
    local -a saved=() queue=() choices=() review_args=()
    while true; do
        mapfile -t saved < "$review" 2>/dev/null || return 0
        position=${saved[0]:-0}
        queue=("${saved[@]:1}")
        (( ${#queue[@]} )) || { rm -f -- "$review"; return 0; }
        [[ $position =~ ^[0-9]+$ ]] || position=0
        if (( position >= ${#queue[@]} )); then
            rm -f -- "$review"
            notify 'Review complete'
            return 0
        fi
        index=${queue[position]}
        file=$(file_record_path "$base" "$index") || {
            printf '%s\n' "$((position + 1))" "${queue[@]}" > "$review"
            continue
        }
        matched=$(file_record_field "$base" "$index" match)
        match_line=$(file_record_field "$base" "$index" line)
        page=$(file_record_field "$base" "$index" page)
        choices=()
        encoding=$(file --brief --mime-encoding -- "$file" 2>/dev/null) || encoding=binary
        if [[ ${file,,} == *.pdf || $encoding != binary ]]; then
            choices+=('Preview text in Rofi')
        fi
        if [[ ${file,,} != *.pdf && $encoding != binary ]]; then
            command -v nvim >/dev/null 2>&1 && choices+=('Edit in terminal (Neovim)')
            command -v vim >/dev/null 2>&1 && choices+=('Edit in terminal (Vim)')
        fi
        if [[ ${file,,} == *.pdf ]]; then
            for viewer in sioyek okular evince; do
                command -v "$viewer" >/dev/null 2>&1 && choices+=("Open PDF in $viewer")
            done
        fi
        choices+=('Open with default application' 'Next file' 'Previous file' 'Pause review' 'Finish review')
        review_args=(-no-custom)
        [[ -n $last_choice ]] && review_args+=(-select "$last_choice")
        status=0
        choice=$(printf '%s\n' "${choices[@]}" |
            rofi_menu "Review $((position + 1))/${#queue[@]} · $(basename -- "$file")" "${review_args[@]}" \
                -mesg "${file/#$HOME/\~} · Enter: choose tool · Esc: results (queue saved) · Alt+B: Search") || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 ]] || { notify 'Review saved · Search → Resume last review continues it'; return 0; }
        last_choice=$choice
        case $choice in
            'Preview text in Rofi')
                preview_research_file "$file" "$matched" "$kind" "$match_line"
                global_back_requested && return 42
                ;;
            'Edit in terminal (Neovim)')
                "$TERMINAL" -e nvim "$file"
                record_recent_files "$file"
                ;;
            'Edit in terminal (Vim)')
                "$TERMINAL" -e vim "$file"
                record_recent_files "$file"
                ;;
            'Open PDF in '*|'Open with default application')
                viewer=''
                [[ $choice == 'Open PDF in '* ]] && viewer=${choice#Open PDF in }
                answer=$(review_open_external "$file" "Review $((position + 1))/${#queue[@]} · $(basename -- "$file")" "$viewer" "$page")
                case $answer in
                    default|next) printf '%s\n' "$((position + 1))" "${queue[@]}" > "$review"; last_choice='' ;;
                    pause) notify 'Review saved · Search → Resume last review continues it'; return 43 ;;
                esac
                ;;
            'Next file') printf '%s\n' "$((position + 1))" "${queue[@]}" > "$review"; last_choice='' ;;
            'Previous file') printf '%s\n' "$((position > 0 ? position - 1 : 0))" "${queue[@]}" > "$review"; last_choice='' ;;
            'Pause review') notify 'Review saved · Search → Resume last review continues it'; return 0 ;;
            'Finish review') rm -f -- "$review"; return 0 ;;
        esac
    done
}

show_file_results() (
    local id=$1 origin=${2:-setup} base=$SEARCH_DIR/$1 kind directory query hidden ignored extensions match_mode logic
    local state status selected filter='' selected_row='' first row index file new_id count progress back_hint action error_message review_status matched match_line skipped
    local -a meta=() args=() indexes=() paths=()
    mapfile -t meta < "$base.meta" || return 1
    kind=${meta[0]} directory=${meta[1]} query=${meta[2]}
    INCLUDE_HIDDEN=${meta[3]} INCLUDE_IGNORED=${meta[4]} extensions=${meta[5]:-}
    match_mode=${meta[6]:-exact} logic=${meta[7]:-all}
    if [[ -s $base.ui ]]; then
        filter=$(jq -r '.filter // ""' "$base.ui" 2>/dev/null) || filter=''
        selected_row=$(jq -r '.row // ""' "$base.ui" 2>/dev/null) || selected_row=''
    fi
    while true; do
        state=$(search_state "$id")
        count=$(wc -l < "$base.rows")
        progress="$count files${state:+ · $state}"
        if [[ -s $base.stats.json ]]; then
            skipped=$(jq -r '.skipped_pdfs // 0' "$base.stats.json" 2>/dev/null) || skipped=0
            [[ $skipped =~ ^[0-9]+$ && $skipped -gt 0 ]] && progress+=" · $skipped PDFs unreadable"
        fi
        [[ $kind == text ]] && progress+=" · ${match_mode^} ${logic^^}"
        if [[ $state == failed ]]; then
            error_message=$(head -n 1 -- "$base.err" 2>/dev/null)
            progress+=" · ${error_message:-Search worker failed}"
        fi
        [[ -n $extensions ]] && progress+=" · .$extensions"
        [[ $origin == activity ]] && back_hint='Search activity' || back_hint='search setup'
        args=(-multi-select -no-custom -format "f"$'\t'"i" -filter "$filter"
            -kb-custom-1 'Alt+r' -kb-custom-2 'Alt+p' -kb-custom-3 'Alt+a'
            -kb-custom-4 'Alt+d' -kb-custom-5 'Alt+i'
            -kb-custom-9 'Escape' -kb-cancel 'Control+g,Control+bracketleft')
        [[ -n $selected_row ]] && args+=(-select "$selected_row")
        status=0
        selected=$(rofi_menu "$(search_kind_label "$kind")" "${args[@]}" \
            -mesg "$progress · ${query:+Query: $query · }$(search_scope_label) · Shift+Enter: select files · Enter: new review queue · Alt+P: text preview · Alt+A: actions · Alt+R: resume review · Alt+D/I: scope · Esc: $back_hint · Alt+B: Search" \
            < "$base.rows") || status=$?
        if [[ $status == 15 || $status == 18 ]]; then
            [[ $selected == *$'\t'* ]] && {
                filter=${selected%$'\t'*}
                index=${selected##*$'\t'}
                [[ $index =~ ^[0-9]+$ ]] && selected_row=$(sed -n "$((index + 1))p" "$base.rows")
            }
            jq -n --arg filter "$filter" --arg row "$selected_row" '{filter: $filter, row: $row}' > "$base.ui"
            [[ $status == 15 ]] && return 42
            return 0
        fi
        [[ $status == 10 ]] && {
            if [[ -s $base.review ]]; then
                show_file_review "$base" "$kind" "$query"
                review_status=$?
                [[ $review_status == 43 ]] && return 43
            fi
            global_back_requested && return 42
            continue
        }
        if [[ $status == 13 || $status == 14 ]]; then
            [[ $selected == *$'\t'* ]] && filter=${selected%%$'\t'*}
            if [[ $status == 13 ]]; then
                [[ $INCLUDE_HIDDEN == yes ]] && INCLUDE_HIDDEN=no || INCLUDE_HIDDEN=yes
            else
                [[ $INCLUDE_IGNORED == yes ]] && INCLUDE_IGNORED=no || INCLUDE_IGNORED=yes
            fi
            search_running "$id" && cancel_search "$id"
            new_id=$(start_search "$kind" "$directory" "$query" "$INCLUDE_HIDDEN" "$INCLUDE_IGNORED" "$extensions" "$match_mode" "$logic") || return 1
            jq -n --arg filter "$filter" '{filter: $filter, row: ""}' > "$SEARCH_DIR/$new_id.ui"
            open_search "$new_id" "$origin"
            return $?
        fi
        [[ $status == 0 || $status == 11 || $status == 12 ]] || {
            [[ $state == failed ]] && notify "Search failed: $(head -n 1 -- "$base.err")"
            [[ $state == done && $count == 0 ]] && notify 'No matching files'
            return 0
        }
        [[ -n $selected ]] || continue
        indexes=() paths=()
        first=yes
        while IFS= read -r row; do
            [[ $row == *$'\t'* ]] || continue
            [[ $first == yes ]] && { filter=${row%$'\t'*}; first=no; }
            index=${row##*$'\t'}
            [[ $index =~ ^[0-9]+$ ]] || continue
            file=$(file_record_path "$base" "$index") || continue
            indexes+=("$index") paths+=("$file")
            [[ -z $selected_row ]] && selected_row=$(sed -n "$((index + 1))p" "$base.rows")
        done <<< "$selected"
        (( ${#indexes[@]} )) || continue
        selected_row=$(sed -n "$((indexes[0] + 1))p" "$base.rows")
        jq -n --arg filter "$filter" --arg row "$selected_row" '{filter: $filter, row: $row}' > "$base.ui"
        case $status in
            0)
                printf '%s\n' 0 "${indexes[@]}" > "$base.review"
                show_file_review "$base" "$kind" "$query"
                review_status=$?
                [[ $review_status == 43 ]] && return 43
                ;;
            11)
                matched=$(file_record_field "$base" "${indexes[0]}" match)
                match_line=$(file_record_field "$base" "${indexes[0]}" line)
                preview_research_file "${paths[0]}" "$matched" "$kind" "$match_line"
                ;;
            12)
                action=$(select_action file) || { global_back_requested && return 42; continue; }
                run_file_action "$action" "${paths[@]}"
                ;;
        esac
        global_back_requested && return 42
    done
)

show_search_results() (
    local id=$1 origin=${2:-setup} base=$SEARCH_DIR/$1
    local kind directory query prompt format default_action preview_action action_type empty_message enter_label
    local display raw state error_message selected clean_selected first_line row first_index action file match rest line progress back_hint
    local rofi_status=0 last_filter='' last_selection='' new_id
    local INCLUDE_HIDDEN INCLUDE_IGNORED
    local -a meta rofi_args=() files=() grep_items=()

    mapfile -t meta < "$base.meta" 2>/dev/null || { notify 'Search results are no longer available'; return 1; }
    kind=${meta[0]} directory=${meta[1]} query=${meta[2]}
    if [[ $kind == name || $kind == text ]]; then
        show_file_results "$id" "$origin"
        return $?
    fi
    INCLUDE_HIDDEN=${meta[3]} INCLUDE_IGNORED=${meta[4]}

    case $kind in
        files)
            prompt='Files by name'; format=s; default_action=Open; preview_action='Preview (Rofi)'; action_type=file
            enter_label=open
            empty_message="No files found in $directory"
            ;;
        grep)
            prompt='Text in files'; format=i; default_action='Open at match'; preview_action='Preview file (Rofi)'; action_type=grep
            enter_label='open at match'
            empty_message="No grep matches for '$query' in $directory"
            ;;
        documents)
            prompt='Markdown documents'; format=s; default_action=Open; preview_action='Preview (Rofi)'; action_type=file
            enter_label=open
            empty_message="No Markdown documents found in $directory"
            ;;
        *) return 2 ;;
    esac

    display=$base.rows
    raw=$display
    [[ $kind == grep ]] && raw=$base.raw

    while true; do
        state=$(search_state "$id")
        progress=''
        [[ $state == running ]] && progress="Still searching · $(wc -l < "$display") rows so far · "
        if [[ $origin == activity ]]; then
            back_hint='Esc: Search activity'
        elif [[ $kind == documents ]]; then
            back_hint='Esc: Search'
        else
            back_hint='Esc: directory picker'
        fi
        [[ $state == running ]] && back_hint+=' (search continues)'
        rofi_args=(-multi-select -no-custom -async-pre-read 0 -format "f"$'\t'"$format"
            -kb-custom-2 'Alt+p' -kb-custom-3 'Alt+a'
            -kb-custom-4 'Alt+d' -kb-custom-5 'Alt+i' "${ROFI_BACK_BINDING[@]}"
            -mesg "$progress${query:+Query: $query · }${directory/#$HOME/\~} · $(search_scope_label) · Shift+Enter: mark multiple · Enter: $enter_label · Alt+P: preview · Alt+A: actions · Alt+D: hidden · Alt+I: ignored · $back_hint · Alt+B: Search")
        [[ -n $last_selection ]] && rofi_args+=(-select "$last_selection")
        [[ -n $last_filter ]] && rofi_args+=(-filter "$last_filter")

        # A fixed snapshot: Rofi never receives a stream that keeps growing.
        rofi_status=0
        selected=$(rofi_menu "$prompt" "${rofi_args[@]}" < "$display") || rofi_status=$?

        [[ $rofi_status == 15 ]] && return 42

        # A finished worker may have produced partial rows before failing.
        # Report its error even when the user has selected one of those rows.
        if [[ $state == failed ]]; then
            error_message=$(head -n 1 -- "$base.err")
            notify "$prompt search failed${error_message:+: $error_message}"
            break
        fi

        if [[ $rofi_status == 13 || $rofi_status == 14 ]]; then
            toggle_search_scope "$rofi_status" "$selected"
            search_running "$id" && cancel_search "$id"
            new_id=$(start_search "$kind" "$directory" "$query" "$INCLUDE_HIDDEN" "$INCLUDE_IGNORED") || return 1
            open_search "$new_id" "$origin"
            return $?
        fi
        if [[ $rofi_status != 0 && $rofi_status != 11 && $rofi_status != 12 ]] || [[ -z $selected ]]; then
            if [[ ! -s $display && $state == done ]]; then
                notify "$empty_message"
            fi
            break
        fi

        if [[ $selected == *$'\t'* ]]; then
            first_line=${selected%%$'\n'*}
            last_filter=${first_line%%$'\t'*}
            clean_selected=$(printf '%s\n' "$selected" | cut -f2-)
        else
            last_filter=''
            clean_selected=$selected
        fi

        if [[ $kind == grep ]]; then
            first_index=${clean_selected%%$'\n'*}
            last_selection=''
            if [[ $first_index =~ ^[0-9]+$ ]]; then
                last_selection=$(sed -n "$((first_index + 1))p" "$display")
            fi
        else
            last_selection=${clean_selected%%$'\n'*}
            last_selection=${last_selection%$'\r'}
        fi

        case $rofi_status in
            0) action=$default_action ;;
            11) action=$preview_action ;;
            12) action=$(select_action "$action_type") || {
                    global_back_requested && return 42
                    continue
                } ;;
        esac

        if [[ $kind == grep ]]; then
            grep_items=()
            while IFS= read -r row; do
                [[ $row =~ ^[0-9]+$ ]] || continue
                match=$(sed -n "$((row + 1))p" "$raw")
                file=${match%%$'\t'*}
                rest=${match#*$'\t'}
                line=${rest%%$'\t'*}
                [[ -n $file && $line =~ ^[0-9]+$ ]] && grep_items+=("$file"$'\t'"$line")
            done <<< "$clean_selected"
            run_grep_action "$action" "${grep_items[@]}"
        else
            files=()
            while IFS= read -r row; do
                file=${row##* │ }
                [[ -n $file ]] && files+=("$file")
            done <<< "$clean_selected"
            run_file_action "$action" "${files[@]}"
        fi
        global_back_requested && return 42
    done
)

# One return point for file/text workers and PDF scans, including saved results.
show_search_activity() {
    local meta id state icon label directory count selected status key query mode created scanned matches
    local stamp rank row kind index active_json filter='' focus=0
    local -a meta_lines entries=() ordered=() rows=() kinds=() keys=() pdf_tasks=()
    local -A active_pdf=()
    prune_searches
    while true; do
        entries=() rows=() kinds=() keys=() active_pdf=()
        for meta in "$SEARCH_DIR"/*.meta; do
            [[ -f $meta ]] || continue
            id=${meta##*/}
            id=${id%.meta}
            mapfile -t meta_lines < "$meta"
            state=$(search_state "$id")
            case $state in
                running) icon='⏳ Running'; rank=0 ;;
                done) icon='✅ Done'; rank=1 ;;
                failed) icon='⚠ Failed'; rank=2 ;;
                *) icon='✖ Cancelled'; rank=2 ;;
            esac
            label=$(search_kind_label "${meta_lines[0]}")
            [[ ${meta_lines[0]} == text ]] && label+=" [${meta_lines[6]:-exact} ${meta_lines[7]:-all}]"
            [[ -n ${meta_lines[2]:-} ]] && label+=" '${meta_lines[2]}'"
            directory=${meta_lines[1]/#$HOME/\~}
            count=$(wc -l < "$SEARCH_DIR/$id.rows" 2>/dev/null) || count=0
            stamp=$(date -d "${id:0:8} ${id:9:2}:${id:11:2}:${id:13:2}" +%s 2>/dev/null) || stamp=0
            entries+=("$rank"$'\t'"$stamp"$'\t'"file"$'\t'"$id"$'\t'"$icon · $label · $directory · $count results")
        done

        active_json=$(python3 "$PDF_SEARCH_HELPER" active --cache-dir "$PDF_CACHE_DIR" 2>/dev/null) || active_json='[]'
        mapfile -t pdf_tasks < <(jq -r '
            .[] | [.key, (.query // ""), (.directory // ""), (.mode // "words"),
                   ((.scanned // 0) | tostring), ((.files // 0) | tostring), (.created // "")]
            | map(tostring | gsub("[\\t\\r\\n]+"; " ")) | @tsv
        ' <<< "$active_json" 2>/dev/null)
        for row in "${pdf_tasks[@]}"; do
            IFS=$'\t' read -r key query directory mode scanned matches created <<< "$row"
            [[ $key =~ ^[0-9a-f]{64}$ ]] || continue
            active_pdf[$key]=1
            directory=${directory/#$HOME/\~}
            stamp=$(date -d "$created" +%s 2>/dev/null) || stamp=0
            entries+=("0"$'\t'"$stamp"$'\t'"pdf"$'\t'"$key"$'\t'"⏳ Running · PDF ($mode) '$query' · $directory · $matches PDFs · $scanned scanned")
        done
        for meta in "$PDF_CACHE_DIR"/*.meta.json; do
            [[ -f $meta ]] || continue
            key=${meta##*/}
            key=${key%.meta.json}
            [[ $key =~ ^[0-9a-f]{64}$ && -z ${active_pdf[$key]:-} ]] || continue
            [[ -f $PDF_CACHE_DIR/$key.jsonl && -f $PDF_CACHE_DIR/$key.rows ]] || continue
            row=$(jq -r '[.created // "", .query // "", .directory // "", .mode // "words", ((.files // 0) | tostring)]
                | map(tostring | gsub("[\\t\\r\\n]+"; " ")) | @tsv' "$meta" 2>/dev/null) || continue
            IFS=$'\t' read -r created query directory mode count <<< "$row"
            directory=${directory/#$HOME/\~}
            stamp=$(date -d "$created" +%s 2>/dev/null) || stamp=$(stat -c %Y -- "$meta")
            entries+=("1"$'\t'"$stamp"$'\t'"pdf"$'\t'"$key"$'\t'"✅ Done · PDF ($mode) '$query' · $directory · $count PDFs")
        done
        if (( ${#entries[@]} == 0 )); then
            notify 'No running or recent searches yet'
            return 0
        fi
        mapfile -t ordered < <(printf '%s\n' "${entries[@]}" | LC_ALL=C sort -t $'\t' -k1,1n -k2,2nr)
        for row in "${ordered[@]}"; do
            IFS=$'\t' read -r rank stamp kind key label <<< "$row"
            kinds+=("$kind") keys+=("$key") rows+=("$label")
        done

        status=0
        selected=$(printf '%s\n' "${rows[@]}" |
            rofi_menu 'Search activity' -no-custom -format "f"$'\t'"i" \
                -filter "$filter" -selected-row "$focus" -kb-custom-4 'Alt+c' \
                -mesg 'Running first, then recent · Enter: open snapshot · Alt+C: cancel running search · Esc/Alt+B: Search') || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 || $status == 13 ]] || return 0
        [[ $selected == *$'\t'* ]] || continue
        filter=${selected%$'\t'*}
        index=${selected##*$'\t'}
        [[ $index =~ ^[0-9]+$ && $index -lt ${#keys[@]} ]] || continue
        focus=$index
        key=${keys[index]}
        kind=${kinds[index]}
        if [[ $status == 13 ]]; then
            if [[ $kind == file ]]; then
                cancel_search "$key"
            else
                count=$(python3 "$PDF_SEARCH_HELPER" cancel --cache-dir "$PDF_CACHE_DIR" --key "$key") || count=0
                [[ $count == 1 ]] && notify 'PDF search cancelled' || notify 'PDF search already finished'
            fi
            continue
        fi
        if [[ $kind == file ]]; then
            show_search_results "$key" activity
        else
            pdf_show_results "$key"
        fi
        status=$?
        [[ $status == 42 || $status == 43 ]] && return "$status"
        global_back_requested && return 42
    done
}

# ============================================================
# Main mode selector
# ============================================================

source "$(dirname -- "${BASH_SOURCE[0]}")/i3_pdf_menu.sh"

show_pdf_tools() {
    local choice status=0 filter='' focus=0 index
    local -a options=(
        'Search PDF pages │ query → page excerpts; regex available'
        'Open clipboard PDF │ use a full PDF path already copied'
        'Saved PDF searches │ reopen results or rerun a scan'
        'Cancel PDF scans │ stop every running PDF-only scan'
    )
    while true; do
        status=0
        choice=$(printf '%s\n' "${options[@]}" |
            rofi_menu 'PDF utilities' -no-custom -format "f"$'\t'"i" \
                -filter "$filter" -selected-row "$focus" \
                -mesg 'For file-level PDF matches use Find text · Here: page matches and PDF-only tools · Esc/Alt+B: Search') || status=$?
        [[ $status == 15 ]] && return 42
        [[ $status == 0 ]] || return 0
        [[ $choice == *$'\t'* ]] || continue
        filter=${choice%$'\t'*}
        index=${choice##*$'\t'}
        [[ $index =~ ^[0-9]+$ && $index -lt ${#options[@]} ]] || continue
        focus=$index
        case $index in
            0) pdf_search choose ;;
            1) pdf_open_clipboard_only ;;
            2) pdf_command --pdf-view ;;
            3) pdf_command --pdf-cancel ;;
        esac
        status=$?
        [[ $status == 42 || $status == 43 ]] && return "$status"
        global_back_requested && return 42
    done
}

resume_last_review() {
    local path newest='' newest_time='' modified base records
    local -a meta=() pdf_queue=()
    for path in "$SEARCH_DIR"/*.review "$PDF_CACHE_DIR"/review-*.position; do
        [[ -s $path ]] || continue
        if [[ $path == *.review ]]; then
            base=${path%.review}
            [[ -s $base.meta && -f $base.records ]] || continue
        fi
        modified=$(stat -c %y -- "$path") || continue
        if [[ -z $newest || $modified > $newest_time ]]; then
            newest=$path
            newest_time=$modified
        fi
    done
    [[ -n $newest ]] || {
        notify 'No saved review queue · start one from file or PDF results'
        return 0
    }

    if [[ $newest == *.review ]]; then
        base=${newest%.review}
        mapfile -t meta < "$base.meta" || return 1
        [[ ${meta[0]:-} == name || ${meta[0]:-} == text ||
           ${meta[0]:-} == files || ${meta[0]:-} == grep || ${meta[0]:-} == documents ]] || {
            notify 'Saved file review has invalid search metadata'
            return 1
        }
        show_file_review "$base" "${meta[0]}" "${meta[2]:-}"
    else
        [[ -s $newest.meta ]] || {
            notify 'Older PDF review: reopen its saved scan and choose Review once to enable direct resume'
            return 0
        }
        mapfile -d '' -t pdf_queue < "$newest.meta" || return 1
        (( ${#pdf_queue[@]} > 1 )) || {
            notify 'Saved PDF review has no files to resume'
            return 1
        }
        records=${pdf_queue[0]}
        pdf_review_files "$records" --files "${pdf_queue[@]:1}"
    fi
}

close_omnisearch() {
    rm -f -- "$NAV_BACK_FILE"
    exit 0
}

# Internal: detached file/text search started by start_search.
if [[ ${1:-} == --search-worker ]]; then
    rm -f -- "$NAV_BACK_FILE"
    search_worker "$2"
    exit
fi

# Direct entry from the help key: Esc then continues to Search, as the page hint says.
if [[ ${1:-} == --keybindings ]]; then
    shift
    show_keybinding_menu
    rm -f -- "$NAV_BACK_FILE"
fi

if [[ ${1:-} == --stop-processes ]]; then
    exec "$(dirname -- "$SCRIPT_PATH")/i3_process_picker.sh" all
fi

if (( $# > 0 )); then
    pdf_command "$@"
    PDF_COMMAND_STATUS=$?
    if [[ $PDF_COMMAND_STATUS != 42 ]] && ! global_back_requested; then
        rm -f -- "$NAV_BACK_FILE"
        exit "$PDF_COMMAND_STATUS"
    fi
fi

while true; do
BACK_TO_SEARCH=no
rm -f -- "$NAV_BACK_FILE"
ROOT_ACTIONS=(
    find_files find_text search_activity resume_review
    open_apps open_recent open_bookmarks open_history browse_notifications
    go_windows go_workspaces go_marks connect_ssh
    tool_calculator tool_translate tool_clipboard tool_pdf
    help_keys manage_processes manage_cancel manage_cache
)
ROOT_ROWS=(
    '📁 Find files by name │ folder → type → review files'
    '🔍 Find text in files │ PDFs/notes; Exact/Fuzzy + AND/OR/NOT'
    '⏳ Search activity │ resume results or stop a running search'
    '⏯️ Resume last review │ continue the newest saved file/PDF queue'
    '🚀 Open applications │ launch installed apps'
    '🕒 Recent files │ reopen files used through Omnisearch'
    '🔖 Browser bookmarks │ search saved Brave links'
    '🌐 Browser history │ search visited Brave pages'
    '🔔 Notification history │ read logged messages'
    '🪟 Go to window │ focus an open i3 window'
    '🗂️ Go to workspace │ choose a named workspace'
    '🏷️ Go to marked window │ jump by i3 mark'
    '🖥️ Connect to SSH host │ connect or copy host names'
    '🧮 Calculator │ Python math; copy the result'
    '🌐 Translate text │ choose language, then copy result'
    '📋 Clipboard history │ search Parcellite entries'
    '📄 PDF utilities │ page search, saved scans, clipboard PDF'
    '⌨️ Keyboard help │ shortcut guide or all i3 bindings'
    '🛑 Stop processes │ choose PIDs and send a signal'
    '⏹️ Cancel searches │ stop all file/text and PDF scans'
    '🧹 Clean cache │ select stored searches, then confirm'
)
MODE_INDEX=$(
    printf '%s\n' "${ROOT_ROWS[@]}" |
    rofi_menu 'Search' -no-custom -format i \
        -mesg $'Type a task or detail to filter · ↑/↓: select · Enter: open\nEsc: close · In submenus: Esc goes back; Alt+B returns here' \
        -theme-str '
#window {
    padding: 0px 20%;
    children: [top-space, mainbox, bottom-space];
}
#mainbox { expand: false; }
#listview { lines: 14; columns: 1; }
top-space, bottom-space { expand: true; }
'
)

[[ $MODE_INDEX =~ ^[0-9]+$ && $MODE_INDEX -lt ${#ROOT_ACTIONS[@]} ]] || exit 0
MODE=${ROOT_ACTIONS[MODE_INDEX]}

# ============================================================
# Modes
# ============================================================

case "$MODE" in

    browse_notifications)
        python3 "$(dirname -- "$SCRIPT_PATH")/i3_notification_history.py" --menu \
            --operator "$(dirname -- "$SCRIPT_PATH")/i3_dunst_operator.sh"
        BACK_TO_SEARCH=yes
        ;;

    manage_cache)
        show_cache_cleanup
        BACK_TO_SEARCH=yes
        ;;

    open_apps)
        # Invokes Rofi's native application launcher directly
        rofi -show drun "${ROFI_OPTION[@]}" "${ROFI_BACK_BINDING[@]}"
        [[ $? != 0 ]] && BACK_TO_SEARCH=yes
        ;;

    tool_calculator)
        EXPR=""
        while true; do
            EXPR=$(echo "" | rofi_menu 'Calculator · Python math' -filter "$EXPR" \
                -mesg $'Python math: + - * / // % ** and parentheses (^ is not power)\nExamples: 2*(3+4), 2**8, sqrt(9), sin(pi/2) · Enter: calculate · Esc: Search')

            # Exit if user presses Escape or submits an empty string
            [[ $? -ne 0 || -z "$EXPR" ]] && break

            # Pass input as data and allow only arithmetic and math functions.
            # Time-limited: e.g. 9**9**9 would otherwise run (and hang the menu) for hours.
            RESULT=$(timeout 3 python3 - "$EXPR" <<'PY'
import ast
import math
import operator
import sys

binary = {
    ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul,
    ast.Div: operator.truediv, ast.FloorDiv: operator.floordiv,
    ast.Mod: operator.mod, ast.Pow: operator.pow,
}
unary = {ast.UAdd: operator.pos, ast.USub: operator.neg}
names = {name: getattr(math, name) for name in dir(math) if not name.startswith('_')}
names.update(abs=abs, round=round, pow=pow)

def calculate(node):
    if isinstance(node, ast.Expression):
        return calculate(node.body)
    if isinstance(node, ast.Constant) and type(node.value) in (int, float):
        return node.value
    if isinstance(node, ast.Name) and node.id in names:
        return names[node.id]
    if isinstance(node, ast.BinOp) and type(node.op) in binary:
        return binary[type(node.op)](calculate(node.left), calculate(node.right))
    if isinstance(node, ast.UnaryOp) and type(node.op) in unary:
        return unary[type(node.op)](calculate(node.operand))
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and not node.keywords:
        function = calculate(node.func)
        if callable(function):
            return function(*(calculate(arg) for arg in node.args))
    raise ValueError('Unsupported expression')

try:
    print(calculate(ast.parse(sys.argv[1], mode='eval')))
except (ArithmeticError, SyntaxError, TypeError, ValueError, OverflowError):
    print('Error: Invalid Expression')
PY
)
            if [[ $? -eq 124 ]]; then
                notify 'Calculation took too long' 4000
                RESULT='Error: Calculation took too long (over 3 s)'
            fi

            # Display the result
            ACTION=$(printf "📋 Copy to clipboard\n🔙 Edit expression" | rofi_menu "= $RESULT" -no-custom)

            # The result is one layer below the expression input.
            if [[ $? -ne 0 ]]; then
                global_back_requested && break
                continue
            fi

            if [[ "$ACTION" == *Copy* ]]; then
                copy_lines "$RESULT"
                break
            fi
            # If Edit is chosen, the loop natively continues and $EXPR is pre-filled via -filter
        done
        BACK_TO_SEARCH=yes
        ;;

    tool_translate)
        # translate-shell is required for actual translation.
        if ! command -v trans >/dev/null 2>&1; then
            notify "Please install 'translate-shell' (trans)."
            BACK_TO_SEARCH=yes
            continue
        fi

        QUERY=""
        TL=""
        LANG_TARGET=""
        RESELECT_LANGUAGE=no
        while true; do

            # 1. Get input text
            if [[ $RESELECT_LANGUAGE != yes ]]; then
                QUERY=$(
                    printf '%s\n' "" |
                        rofi_menu "Translate (Enter text)" \
                            -filter "$QUERY"
                )
                RofiStatus=$?

                if [[ $RofiStatus -ne 0 ]]; then
                    break
                fi

                if [[ -z "$QUERY" ]]; then
                    notify "No text entered"
                    continue
                fi
            fi
            RESELECT_LANGUAGE=no

            # 2. Select target language
            LANG_TARGET=$(
                printf '%s\n' \
                    '🇹🇼 To Chinese' \
                    '🇺🇸 To English' |
                    rofi_menu "Target Language" -no-custom
            )
            RofiStatus=$?

            if [[ $RofiStatus -ne 0 ]]; then
                # Return to text input instead of closing everything.
                global_back_requested && break
                continue
            fi

            [[ -n "$LANG_TARGET" ]] || continue
            case "$LANG_TARGET" in
                *Chinese*)
                    TL="zh"
                    ;;
                *English*)
                    TL="en"
                    ;;
                *)
                    notify "Unsupported target language"
                    continue
                    ;;
            esac

            # 3. Translate
            notify "Translating..."
            RESULT=$(
                trans \
                    -b \
                    -t "$TL" \
                    -- "$QUERY" \
                    2>/dev/null
            )
            TransStatus=$?

            # translate-shell may return an empty result on failure.
            if [[ $TransStatus -ne 0 || -z "$RESULT" ]]; then
                RESULT="Error: Could not fetch translation."

                # Show the error and let the user decide what to do.
                ACTION=$(
                    printf '%s\n' \
                        '🔙 Edit text' \
                        '❌ Close' |
                        rofi_menu "Translation Error" -no-custom \
                            -mesg "$(printf \
                                'Input:\n%s\n\n%s' \
                                "$QUERY" \
                                "$RESULT"
                            )"
                )
                RofiStatus=$?
                if [[ $RofiStatus -ne 0 ||
                      "$ACTION" == *"Close"* ]]; then
                    global_back_requested && break
                    if [[ $RofiStatus -ne 0 ]]; then
                        RESELECT_LANGUAGE=yes
                        continue
                    fi
                    break
                fi
                # Edit text
                continue
            fi

            # 4. Display translation result
            ACTION=$(
                printf '%s\n' \
                    '📋 Copy to clipboard' \
                    '🔙 Edit text' \
                    '🌐 Translate again' |
                    rofi_menu "Translation Result" -no-custom \
                        -mesg "$(printf \
                            'Input:\n%s\n\nTranslation:\n%s' \
                            "$QUERY" \
                            "$RESULT"
                        )"
            )
            RofiStatus=$?

            # 5. Handle result window close / Escape
            if [[ $RofiStatus -ne 0 ]]; then
                global_back_requested && break
                RESELECT_LANGUAGE=yes
                continue
            fi

            # 6. Copy result
            if [[ "$ACTION" == *"Copy"* ]]; then
                copy_lines "$RESULT"
                notify "Translation copied"
                break
            fi

            # 7. Edit text
            if [[ "$ACTION" == *"Edit"* ]]; then
                continue
            fi

            # 8. Translate again
            if [[ "$ACTION" == *"Translate again"* ]]; then
                LANG_TARGET=""
                TL=""
                continue
            fi

        done
        BACK_TO_SEARCH=yes
        ;;

    # Must be placed before *File*
    open_recent)
        [[ -f "$RECENT_FILES_CACHE" ]] || touch "$RECENT_FILES_CACHE"

        # Verify files still exist before displaying them
        VALID_RECENTS=$(while IFS= read -r f; do [[ -f "$f" ]] && echo "$f"; done < "$RECENT_FILES_CACHE")

        if [[ -z "$VALID_RECENTS" ]]; then
            notify "No recent files found in history."
            BACK_TO_SEARCH=yes
            continue
        fi

        # Generate the list OUTSIDE the loop so it remains stable during this session.
        # This guarantees the cursor stays exactly where it was and doesn't jump to row 0.
        RECENT_DISPLAY=$(printf '%s\n' "$VALID_RECENTS" | shorten_paths)

        LAST_SELECTION=""
        LAST_FILTER=""
        while true; do
            ROFI_ARGS=("-multi-select" "-no-custom" "-format" "f"$'\t'"s"
                -kb-custom-2 'Alt+p' -kb-custom-3 'Alt+a' "${ROFI_BACK_BINDING[@]}"
                -mesg 'Shift+Enter: mark multiple · Enter: open · Alt+P: preview · Alt+A: actions · Esc/Alt+B: Search')

            # Restore the previous input and selected row after an action.
            [[ -n "$LAST_SELECTION" ]] && ROFI_ARGS+=("-select" "$LAST_SELECTION")
            [[ -n "$LAST_FILTER" ]] && ROFI_ARGS+=("-filter" "$LAST_FILTER")

            ROFI_STATUS=0
            SELECTED=$(printf '%s\n' "$RECENT_DISPLAY" | rofi_menu "Recent files" "${ROFI_ARGS[@]}") || ROFI_STATUS=$?
            [[ $ROFI_STATUS == 15 ]] && { BACK_TO_SEARCH=yes; break; }
            [[ -n "$SELECTED" && ( $ROFI_STATUS == 0 || $ROFI_STATUS == 11 || $ROFI_STATUS == 12 ) ]] || break

            if [[ "$SELECTED" == *$'\t'* ]]; then
                FIRST_LINE="${SELECTED%%$'\n'*}"
                LAST_FILTER="${FIRST_LINE%%$'\t'*}"
                CLEAN_SELECTED=$(printf '%s\n' "$SELECTED" | cut -f2-)
            else
                LAST_FILTER=""
                CLEAN_SELECTED="$SELECTED"
            fi

            # Clean formatting and carriage returns to ensure perfect Rofi matching
            LAST_SELECTION="${CLEAN_SELECTED%%$'\n'*}"
            LAST_SELECTION="${LAST_SELECTION%$'\r'}"

            case $ROFI_STATUS in
                0) ACTION=Open ;;
                11) ACTION='Preview (Rofi)' ;;
                12) ACTION=$(select_action file) || {
                        global_back_requested && { BACK_TO_SEARCH=yes; break; }
                        continue
                    } ;;
            esac

            FILES=()
            while IFS= read -r row; do
                FILE="${row##* │ }"
                [[ -n "$FILE" ]] && FILES+=("$FILE")
            done <<< "$CLEAN_SELECTED"

            run_file_action "$ACTION" "${FILES[@]}"
            global_back_requested && { BACK_TO_SEARCH=yes; break; }
        done
        BACK_TO_SEARCH=yes
        ;;

    find_files|find_text)
        if [[ $MODE == find_text ]]; then
            SEARCH_KIND=text
            QUERY_CACHE=$LAST_GREP_QUERY_FILE
            SEARCH_IGNORED=yes
        else
            SEARCH_KIND=name
            QUERY_CACHE=$LAST_FILE_QUERY_FILE
            SEARCH_IGNORED=no
        fi
        SEARCH_HIDDEN=no
        SEARCH_DIR_HINT=''
        [[ -s $LAST_GREP_DIR_FILE && $SEARCH_KIND == text ]] && SEARCH_DIR_HINT=$(<"$LAST_GREP_DIR_FILE")
        SEARCH_EXTENSIONS=''
        [[ -s $LAST_EXTENSIONS_FILE ]] && SEARCH_EXTENSIONS=$(<"$LAST_EXTENSIONS_FILE")
        SEARCH_MATCH_MODE=exact SEARCH_LOGIC=all
        if [[ -s $LAST_TEXT_MATCH_FILE ]]; then
            IFS=$'\t' read -r SEARCH_MATCH_MODE SEARCH_LOGIC < "$LAST_TEXT_MATCH_FILE"
        fi
        SEARCH_QUERY=''
        [[ -s $QUERY_CACHE ]] && SEARCH_QUERY=$(<"$QUERY_CACHE")
        SEARCH_STAGE=location
        QUERY_ERROR=''
        while true; do
            case $SEARCH_STAGE in
                location)
                    SEARCH_LOCATION=$(select_directory "$SEARCH_DIR_HINT" yes "$SEARCH_HIDDEN" "$SEARCH_IGNORED") || break
                    IFS=$'\t' read -r TARGET_DIR SEARCH_HIDDEN SEARCH_IGNORED <<< "$SEARCH_LOCATION"
                    SEARCH_DIR_HINT=$TARGET_DIR
                    SEARCH_STAGE=types
                    ;;
                types)
                    if EXT_INPUT=$(select_extensions "$SEARCH_EXTENSIONS"); then
                        SEARCH_EXTENSIONS=$EXT_INPUT
                        [[ $SEARCH_KIND == text ]] && SEARCH_STAGE=match || SEARCH_STAGE=query
                    else
                        global_back_requested && break
                        SEARCH_STAGE=location
                    fi
                    ;;
                match)
                    if MATCH_INPUT=$(select_text_match "$SEARCH_MATCH_MODE"$'\t'"$SEARCH_LOGIC"); then
                        IFS=$'\t' read -r SEARCH_MATCH_MODE SEARCH_LOGIC <<< "$MATCH_INPUT"
                        printf '%s\t%s\n' "$SEARCH_MATCH_MODE" "$SEARCH_LOGIC" > "$LAST_TEXT_MATCH_FILE"
                        SEARCH_STAGE=query
                    else
                        global_back_requested && break
                        SEARCH_STAGE=types
                    fi
                    ;;
                query)
                    QUERY_STATUS=0
                    if [[ $SEARCH_KIND == name ]]; then
                        QUERY_INPUT=$(printf 'All files\n' | rofi_menu 'Filename contains' -format f -filter "$SEARCH_QUERY" \
                            -kb-custom-9 'Escape' -kb-cancel 'Control+g,Control+bracketleft' \
                            -mesg 'Type part of a filename · Empty input: list everything · Esc: file types · Alt+B: Search') || QUERY_STATUS=$?
                    else
                        QUERY_INPUT=$(rofi_menu 'Text to find' -format f -filter "$SEARCH_QUERY" \
                            -kb-custom-9 'Escape' -kb-cancel 'Control+g,Control+bracketleft' \
                            -mesg "Terms: climate ; policy ; !draft · ! excludes · ${SEARCH_MATCH_MODE^} ${SEARCH_LOGIC^^} · Esc: matching · Alt+B: Search${QUERY_ERROR:+ · $QUERY_ERROR}") || QUERY_STATUS=$?
                    fi
                    if [[ $QUERY_STATUS == 18 || $QUERY_STATUS == 15 ]]; then
                        SEARCH_QUERY=$QUERY_INPUT
                        printf '%s\n' "$SEARCH_QUERY" > "$QUERY_CACHE"
                        [[ $QUERY_STATUS == 15 ]] && break
                        [[ $SEARCH_KIND == text ]] && SEARCH_STAGE=match || SEARCH_STAGE=types
                        continue
                    fi
                    if [[ $QUERY_STATUS != 0 ]]; then
                        global_back_requested && break
                        [[ $SEARCH_KIND == text ]] && SEARCH_STAGE=match || SEARCH_STAGE=types
                        continue
                    fi
                    SEARCH_QUERY=$QUERY_INPUT
                    if [[ $SEARCH_KIND == text ]]; then
                        QUERY_ERROR=$(python3 "$(dirname -- "$SCRIPT_PATH")/i3_omnisearch_files.py" \
                            --validate-only --kind text --query "$SEARCH_QUERY" \
                            --match-mode "$SEARCH_MATCH_MODE" --logic "$SEARCH_LOGIC" 2>&1) || continue
                        QUERY_ERROR=''
                    fi
                    printf '%s\n' "$SEARCH_QUERY" > "$QUERY_CACHE"
                    [[ $SEARCH_KIND == text ]] && printf '%s\n' "$TARGET_DIR" > "$LAST_GREP_DIR_FILE"
                    notify "Searching ${SEARCH_KIND/name/filenames} in ${TARGET_DIR/#$HOME/\~} · types: ${SEARCH_EXTENSIONS:-all}"
                    run_search_results "$SEARCH_KIND" "$TARGET_DIR" "$SEARCH_QUERY" "$SEARCH_HIDDEN" "$SEARCH_IGNORED" \
                        "$SEARCH_EXTENSIONS" "$SEARCH_MATCH_MODE" "$SEARCH_LOGIC"
                    SEARCH_STATUS=$?
                    [[ $SEARCH_STATUS == 43 ]] && close_omnisearch
                    [[ $SEARCH_STATUS == 42 ]] && break
                    global_back_requested && break
                    ;;
            esac
        done
        BACK_TO_SEARCH=yes
        ;;

    search_activity)
        show_search_activity
        [[ $? == 43 ]] && close_omnisearch
        BACK_TO_SEARCH=yes
        ;;

    resume_review)
        resume_last_review
        [[ $? == 43 ]] && close_omnisearch
        BACK_TO_SEARCH=yes
        ;;

    manage_cancel)
        global_cancel
        ;;

    tool_pdf)
        show_pdf_tools
        [[ $? == 43 ]] && close_omnisearch
        BACK_TO_SEARCH=yes
        ;;

    open_history)
        [[ -f "$HISTORY" ]] || {
            notify "Brave history database not found"
            BACK_TO_SEARCH=yes
            continue
        }

        HISTORY_COPY=$(mktemp)
        trap 'rm -f "$HISTORY_COPY"' EXIT
        cp "$HISTORY" "$HISTORY_COPY"

        HISTORY_DATA=$(
            sqlite3 -separator $'\t' "$HISTORY_COPY" \
                "SELECT url, COALESCE(REPLACE(REPLACE(REPLACE(title, char(10), ' '), char(13), ' '), char(9), ' '), url)
                 FROM urls
                 ORDER BY last_visit_time DESC
                 LIMIT 1000"
        )

        [[ -n "$HISTORY_DATA" ]] || {
            notify "🚫 No history data found."
            rm -f -- "$HISTORY_COPY"
            trap - EXIT
            BACK_TO_SEARCH=yes
            continue
        }

        HISTORY_ROWS=()
        HISTORY_URLS=()
        while IFS=$'\t' read -r URL TITLE; do
            [[ -n "$URL" ]] || continue
            HISTORY_ROWS+=("${TITLE:-$URL} │ $URL")
            HISTORY_URLS+=("$URL")
        done <<< "$HISTORY_DATA"

        LAST_SELECTION=""
        LAST_FILTER=""
        while true; do
            ROFI_ARGS=("-multi-select" "-no-custom" "-format" "f"$'\t'"i"
                -kb-custom-3 'Alt+a' "${ROFI_BACK_BINDING[@]}"
                -mesg 'Shift+Enter: mark multiple · Enter: open · Alt+A: actions · Esc/Alt+B: Search')

            [[ -n "$LAST_SELECTION" ]] && ROFI_ARGS+=("-select" "$LAST_SELECTION")
            [[ -n "$LAST_FILTER" ]] && ROFI_ARGS+=("-filter" "$LAST_FILTER")

            ROFI_STATUS=0
            SELECTED=$(printf '%s\n' "${HISTORY_ROWS[@]}" | rofi_menu "Brave history" "${ROFI_ARGS[@]}") || ROFI_STATUS=$?
            [[ $ROFI_STATUS == 15 ]] && { BACK_TO_SEARCH=yes; break; }
            [[ -n "$SELECTED" && ( $ROFI_STATUS == 0 || $ROFI_STATUS == 12 ) ]] || break

            if [[ "$SELECTED" == *$'\t'* ]]; then
                FIRST_LINE="${SELECTED%%$'\n'*}"
                LAST_FILTER="${FIRST_LINE%%$'\t'*}"
                CLEAN_SELECTED=$(printf '%s\n' "$SELECTED" | cut -f2-)
            else
                LAST_FILTER=""
                CLEAN_SELECTED="$SELECTED"
            fi

            FIRST_INDEX="${CLEAN_SELECTED%%$'\n'*}"
            LAST_SELECTION=""
            [[ "$FIRST_INDEX" =~ ^[0-9]+$ ]] && LAST_SELECTION="${HISTORY_ROWS[FIRST_INDEX]:-}"

            if [[ $ROFI_STATUS == 12 ]]; then
                ACTION=$(select_action url) || {
                    global_back_requested && { BACK_TO_SEARCH=yes; break; }
                    continue
                }
            else
                ACTION=Open
            fi

            URLS=()
            while IFS= read -r row_index; do
                [[ "$row_index" =~ ^[0-9]+$ ]] || continue
                URL="${HISTORY_URLS[row_index]:-}"
                [[ -n "$URL" ]] && URLS+=("$URL")
            done <<< "$CLEAN_SELECTED"

            run_url_action "$ACTION" "${URLS[@]}"
            global_back_requested && { BACK_TO_SEARCH=yes; break; }
        done
        rm -f -- "$HISTORY_COPY"
        trap - EXIT
        BACK_TO_SEARCH=yes
        ;;

    open_bookmarks)
        mapfile -t BOOKMARK_FILES < <(brave_bookmark_files)
        ((${#BOOKMARK_FILES[@]})) || {
            if [[ -n ${I3_BRAVE_BOOKMARKS_FILE:-} ]]; then
                notify "Brave bookmarks file not found: $I3_BRAVE_BOOKMARKS_FILE" 6000
            elif [[ -n ${I3_BRAVE_USER_DATA_DIR:-} ]]; then
                notify "No Brave bookmarks found in: $I3_BRAVE_USER_DATA_DIR" 6000
            else
                notify 'No Brave bookmarks found; set I3_BRAVE_BOOKMARKS_FILE for a custom path' 6000
            fi
            BACK_TO_SEARCH=yes
            continue
        }

        BMARK_DATA=$(
            for bookmark_file in "${BOOKMARK_FILES[@]}"; do
                profile=${bookmark_file%/Bookmarks}
                profile=${profile##*/}
                jq -r --arg profile "$profile" '
                    .. | objects | select(.url | type == "string") |
                    "\($profile)\t\(.url | gsub("[\\n\\r\\t]"; " "))\t\((.name // "Untitled") | gsub("[\\n\\r\\t]"; " "))"
                ' "$bookmark_file"
            done
        )

        [[ -n "$BMARK_DATA" ]] || { notify "🚫 No bookmarks found."; BACK_TO_SEARCH=yes; continue; }

        BMARK_ROWS=()
        BMARK_URLS=()
        while IFS=$'\t' read -r PROFILE URL TITLE; do
            [[ -n "$URL" ]] || continue
            if ((${#BOOKMARK_FILES[@]} > 1)); then
                BMARK_ROWS+=("[$PROFILE] ${TITLE:-Untitled} │ $URL")
            else
                BMARK_ROWS+=("${TITLE:-Untitled} │ $URL")
            fi
            BMARK_URLS+=("$URL")
        done <<< "$BMARK_DATA"

        LAST_SELECTION=""
        LAST_FILTER=""
        while true; do
            ROFI_ARGS=("-multi-select" "-no-custom" "-format" "f"$'\t'"i"
                -kb-custom-3 'Alt+a' "${ROFI_BACK_BINDING[@]}"
                -mesg 'Shift+Enter: mark multiple · Enter: open · Alt+A: actions · Esc/Alt+B: Search')

            # Restore the previous input and selected row after an action.
            [[ -n "$LAST_SELECTION" ]] && ROFI_ARGS+=("-select" "$LAST_SELECTION")
            [[ -n "$LAST_FILTER" ]] && ROFI_ARGS+=("-filter" "$LAST_FILTER")

            ROFI_STATUS=0
            SELECTED=$(printf '%s\n' "${BMARK_ROWS[@]}" | rofi_menu "Brave bookmarks" "${ROFI_ARGS[@]}") || ROFI_STATUS=$?
            [[ $ROFI_STATUS == 15 ]] && { BACK_TO_SEARCH=yes; break; }
            [[ -n "$SELECTED" && ( $ROFI_STATUS == 0 || $ROFI_STATUS == 12 ) ]] || break

            if [[ "$SELECTED" == *$'\t'* ]]; then
                FIRST_LINE="${SELECTED%%$'\n'*}"
                LAST_FILTER="${FIRST_LINE%%$'\t'*}"
                CLEAN_SELECTED=$(printf '%s\n' "$SELECTED" | cut -f2-)
            else
                LAST_FILTER=""
                CLEAN_SELECTED="$SELECTED"
            fi

            FIRST_INDEX="${CLEAN_SELECTED%%$'\n'*}"
            LAST_SELECTION=""
            [[ "$FIRST_INDEX" =~ ^[0-9]+$ ]] && LAST_SELECTION="${BMARK_ROWS[FIRST_INDEX]:-}"

            if [[ $ROFI_STATUS == 12 ]]; then
                ACTION=$(select_action url) || {
                    global_back_requested && { BACK_TO_SEARCH=yes; break; }
                    continue
                }
            else
                ACTION=Open
            fi

            URLS=()
            while IFS= read -r row_index; do
                [[ "$row_index" =~ ^[0-9]+$ ]] || continue
                URL="${BMARK_URLS[row_index]:-}"
                [[ -n "$URL" ]] && URLS+=("$URL")
            done <<< "$CLEAN_SELECTED"

            run_url_action "$ACTION" "${URLS[@]}"
            global_back_requested && { BACK_TO_SEARCH=yes; break; }
        done
        BACK_TO_SEARCH=yes
        ;;

    tool_clipboard)
        OMNI_NAV_BACK_FILE="$NAV_BACK_FILE" python3 - <<'PY'
import os
import struct
import subprocess
import sys
from pathlib import Path

history_file = os.path.expanduser("~/.local/share/parcellite/history")
signature = b"1.0ParcelliteHistoryFile"
header_size = 32
record_header_size = 28

def notify(message):
    try:
        subprocess.run(["notify-send", "-a", "i3 Omnisearch", "-i", os.path.expanduser("~/.config/i3/share/64x64/list.png"),
                        "Clipboard history", message],
                       stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL)
    except FileNotFoundError:
        pass

try:
    with open(history_file, "rb") as f:
        data = f.read()
except FileNotFoundError:
    notify("Parcellite history file not found")
    sys.exit(1)

if not data.startswith(signature):
    notify("Unknown Parcellite history format")
    sys.exit(1)

entries = []
offset = header_size

while offset + record_header_size <= len(data):
    record_size = struct.unpack_from("<I", data, offset)[0]

    if record_size < record_header_size:
        break

    record_end = offset + record_size
    if record_end > len(data):
        break

    raw_payload = data[offset + record_header_size:record_end]

    # Split by null bytes to separate duplicate paste targets
    parts = raw_payload.split(b"\x00")

    # Grab the very first non-empty string and ignore the duplicates
    extracted_text = ""
    for p in parts:
        if p.strip():
            try:
                extracted_text = p.decode("utf-8")
            except UnicodeDecodeError:
                extracted_text = p.decode("utf-8", errors="replace")
            break

    if extracted_text:
        # Detect the 8-byte C memory alignment duplication and slice it off.
        # Grab the chunk starting at index 8 and check if the string starts with it.
        if len(extracted_text) > 8:
            chunk_to_match = extracted_text[8:16]
            if extracted_text.startswith(chunk_to_match):
                extracted_text = extracted_text[8:]

        entries.append(extracted_text)

    offset = record_end

if not entries:
    notify("No clipboard history found")
    sys.exit(0)

display_entries = []

for i, text in enumerate(entries):
    display = (
        text
        .replace("\r\n", "\n")
        .replace("\r", "\n")
        .replace("\n", " ↵ ")
    )

    if len(display) > 400:
        display = display[:400] + " …"

    display_entries.append(f"{i}\t{display}")

result = subprocess.run(
    [
        "rofi",
        "-dmenu",
        "-i",
        "-config",
        os.path.expanduser("~/.config/rofi/config_omnisearch.rasi"),
        "-p",
        "Clipboard",
        "-no-custom",
        "-format",
        "s",
        "-kb-move-word-back",
        "Control+Left",
        "-kb-custom-6",
        "Alt+b",
        "-mesg",
        "Parcellite history · Type to filter · Enter: copy to clipboard and primary selection · Esc/Alt+B: Search",
    ],
    input="\n".join(display_entries),
    text=True,
    stdout=subprocess.PIPE,
)

selected = result.stdout.rstrip("\n")
if result.returncode == 15:
    Path(os.environ["OMNI_NAV_BACK_FILE"]).touch()
    sys.exit(42)
if result.returncode != 0:
    sys.exit(3)
if not selected:
    sys.exit(3)

try:
    index = int(selected.split("\t", 1)[0])
except (ValueError, IndexError):
    sys.exit(0)
if not 0 <= index < len(entries):
    sys.exit(0)

clipboard_text = entries[index]
clipboard_bytes = clipboard_text.encode("utf-8")

for selection in ("clipboard", "primary"):
    try:
        subprocess.run(
            ["xclip", "-selection", selection],
            input=clipboard_bytes,
        )
    except FileNotFoundError:
        notify("xclip is not installed")
        break
PY
        [[ $? != 0 ]] && BACK_TO_SEARCH=yes
        ;;

    go_windows)
        WINDOW_ENTRIES=$(i3-msg -t get_tree | jq -r '
            def clean: tostring | gsub("[\\t\\r\\n]+"; " ");
            def walk($workspace):
                . as $node
                | (if .type == "workspace" then .name else $workspace end) as $ws
                | (if .window != null and $ws != null then
                    [(.window | tostring),
                     ((if .focused then "● " else "  " end)
                      + ((if $ws == "__i3_scratch" then "Scratchpad" else $ws end) | clean)
                      + "  ·  " + ((.window_properties.class // .window_properties.instance // "Unknown app") | clean)
                      + "  ·  " + ((.name // .window_properties.title // "(untitled)") | clean))]
                    | join("\t")
                   else empty end),
                  ((.nodes[]?, .floating_nodes[]?) | walk($ws));
            walk(null)
        ') || {
            notify 'Could not read open windows'
            BACK_TO_SEARCH=yes
            continue
        }
        [[ -n $WINDOW_ENTRIES ]] || { notify 'No open windows'; BACK_TO_SEARCH=yes; continue; }

        WINDOW_ROWS=()
        WINDOW_IDS=()
        while IFS=$'\t' read -r WINDOW_ID WINDOW_LABEL; do
            [[ $WINDOW_ID =~ ^[0-9]+$ ]] || continue
            WINDOW_IDS+=("$WINDOW_ID")
            WINDOW_ROWS+=("$WINDOW_LABEL")
        done <<< "$WINDOW_ENTRIES"
        (( ${#WINDOW_ROWS[@]} > 0 )) || { notify 'No open windows'; BACK_TO_SEARCH=yes; continue; }

        WINDOW_INDEX=$(printf '%s\n' "${WINDOW_ROWS[@]}" |
            rofi_menu "Open windows" -no-custom -format i \
                -mesg 'Workspace · App · Title   |   ● focused · Enter: switch · Esc: Search') || {
            BACK_TO_SEARCH=yes
            continue
        }
        [[ $WINDOW_INDEX =~ ^[0-9]+$ && -n ${WINDOW_IDS[WINDOW_INDEX]:-} ]] || {
            BACK_TO_SEARCH=yes
            continue
        }
        # i3 focus switches workspace too; wmctrl's activation request could be
        # downgraded to "urgent" by focus_on_window_activation smart.
        i3-msg "[id=${WINDOW_IDS[WINDOW_INDEX]}] focus" >/dev/null ||
            notify 'Could not switch; the window may have closed'
        ;;

    go_workspaces)
        WORKSPACE=$(workspace_rofi_menu 'Go to WS' -config "$HOME/.config/rofi/config_i3workspace.rasi" \
            -input "$HOME/.config/i3/share/i3_workspace_name_list.txt")
        WORKSPACE_STATUS=$?
        if [[ $WORKSPACE_STATUS == 0 && -n "$WORKSPACE" ]]; then
            i3-msg "workspace \"$WORKSPACE\"" >/dev/null
        else
            BACK_TO_SEARCH=yes
        fi
        ;;

    go_marks)
        MARK_ENTRIES=$(i3-msg -t get_tree | jq -r '
                recurse(.nodes[], .floating_nodes[]?)
                | select(.marks != null and (.marks | length > 0))
                | . as $node
                | .marks[]
                | [$node.id, .,
                   ($node.name // $node.window_properties.title // "(untitled)")
                  ]
                | @tsv
            ') || { notify 'Could not read i3 marks'; exit 1; }
        [[ -n $MARK_ENTRIES ]] || { notify 'No marked windows'; BACK_TO_SEARCH=yes; continue; }

        MARK_ROWS=()
        MARK_IDS=()
        while IFS=$'\t' read -r MARK_ID MARK_LABEL MARK_TITLE; do
            [[ $MARK_ID =~ ^[0-9]+$ ]] || continue
            MARK_IDS+=("$MARK_ID")
            MARK_ROWS+=("$MARK_LABEL"$'\t'"$MARK_TITLE")
        done <<< "$MARK_ENTRIES"
        (( ${#MARK_ROWS[@]} > 0 )) || { notify 'No marked windows'; BACK_TO_SEARCH=yes; continue; }

        MARK_INDEX=$(printf '%s\n' "${MARK_ROWS[@]}" |
            rofi_menu "Jump to mark" -auto-select -no-custom -format i) || {
                BACK_TO_SEARCH=yes
                continue
            }
        [[ $MARK_INDEX =~ ^[0-9]+$ && -n ${MARK_IDS[MARK_INDEX]:-} ]] || {
            BACK_TO_SEARCH=yes
            continue
        }
        if ! i3-msg "[con_id=${MARK_IDS[MARK_INDEX]}] focus" >/dev/null 2>&1 ||
            ! wait_for_focus id "${MARK_IDS[MARK_INDEX]}"; then
            MARK_NAME=${MARK_ROWS[MARK_INDEX]%%$'\t'*}
            notify "Could not jump to mark $MARK_NAME. Its window may have closed." 5000
            BACK_TO_SEARCH=yes
        fi
        ;;

    help_keys)
        show_keybinding_menu
        BACK_TO_SEARCH=yes
        ;;

    connect_ssh)
        ACTION=''
        while true; do
            SELECTED=$(
                grep -E '^Host ' ~/.ssh/config 2>/dev/null |
                awk '{print $2}' |
                grep -v '[*?!]' |
                rofi_menu "SSH to" -multi-select -no-custom \
                    -mesg 'Shift+Enter: mark multiple · Enter: choose hosts · Esc: Search'
            ) || break
            [[ -n "$SELECTED" ]] || break
            ACTION=$(select_action ssh) || {
                global_back_requested && break
                continue
            }
            HOSTS=()
            while IFS= read -r host; do
                [[ -n "$host" ]] && HOSTS+=("$host")
            done <<< "$SELECTED"
            run_ssh_action "$ACTION" "${HOSTS[@]}"
            break
        done
        [[ -z "$ACTION" ]] && BACK_TO_SEARCH=yes
        global_back_requested && BACK_TO_SEARCH=yes
        ;;

    manage_processes)
        "$(dirname -- "$SCRIPT_PATH")/i3_process_picker.sh" all
        BACK_TO_SEARCH=yes
        ;;

    *)
        notify "Unknown menu action: $MODE" 3000
        BACK_TO_SEARCH=yes
        ;;
esac
if [[ $BACK_TO_SEARCH == yes ]] || global_back_requested; then
    continue
fi
break
done
rm -f -- "$NAV_BACK_FILE"
