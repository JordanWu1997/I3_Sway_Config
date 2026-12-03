#!/usr/bin/env bash

STARTUP_CONFIG="$HOME/.config/i3/config.d/i3_startup.config"
WINDOW_CONFIG="$HOME/.config/i3/config.d/i3_window.config"
BINDKEY_CONFIG="$HOME/.config/i3/config.d/i3_bindkey.config"
CUSTOM_CONFIG="$HOME/.config/i3/config.d/i3_custom.config"
MODE_CONFIG="$HOME/.config/i3/config.d/i3_mode.config"
COL_FOCUS=$(awk '$0~/focus_follows_mouse/ {print NR}' "$WINDOW_CONFIG" 2>/dev/null)
COL_WARP=$(awk '$0~/mouse_warping/ {print NR}' "$WINDOW_CONFIG" 2>/dev/null)
TIMEOUT=3 # Unit: second
ICON="$HOME/.config/i3/share/64x64/cursor.png"
CURSOR_RESIZE_HELPER="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/i3_resize_cursor.py"
CURSOR_SIZE_MIN=16
CURSOR_SIZE_MAX=128
CURSOR_SIZE_CHOICES=(16 24 32 48 64 80 96 112 128)
source "$(dirname "$(readlink -f "$0")")/i3_session_env.sh"

show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

show_help_message () {
    echo "Usage:"
    echo "  i3_cursor_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [enable_unclutter]: enable unclutter (cursor auto-hiding)"
    echo "  [disable_unclutter]: disable unclutter"
    echo "  [start_unclutter]: start the installed unclutter variant"
    echo "  [set_unclutter_as_default]: enable unclutter as default"
    echo "  [set_no_unclutter_as_default]: disable unclutter as default"
    echo "  [enable_focus_follows_mouse]: set i3wm focus_follows_mouse to yes"
    echo "  [disable_focus_follows_mouse]: set i3wm focus_follows_mouse to no"
    echo "  [enable_mouse_follows_focus]: move cursor after focus changes"
    echo "  [disable_mouse_follows_focus]: do not move cursor after focus changes"
    echo "  [move_cursor_inside_window]: move cursor to inside focus window"
    echo "  [increase_cursor_size]: use the next size (16–128px)"
    echo "  [decrease_cursor_size]: use the previous size (16–128px)"
    echo "  [set_cursor_size SIZE]: set cursor size in pixels"
    echo "  [cursor_size_status]: show the configured cursor size"
}

unclutter_running () {
    [[ -n ${DISPLAY:-} ]] && [[ -n $(i3_session_proc_pids -x unclutter) ]]
}

start_unclutter () {
    local help_output display_key runtime_dir lockfile status
    unclutter_running && return 0
    command -v unclutter >/dev/null 2>&1 || {
        printf 'unclutter is not installed.\n' >&2
        return 1
    }
    command -v flock >/dev/null 2>&1 || {
        printf 'flock (util-linux) is required to start unclutter once per display.\n' >&2
        return 1
    }
    display_key=${DISPLAY:-unknown}
    display_key=${display_key//[^[:alnum:]]/_}
    runtime_dir=${XDG_RUNTIME_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}}
    mkdir -p -- "$runtime_dir" || return 1
    lockfile="$runtime_dir/i3-unclutter-$display_key.lock"
    help_output=$(unclutter --help 2>&1) || true
    if [[ $help_output == *--timeout* ]]; then
        flock -n -E 200 "$lockfile" unclutter --timeout "$TIMEOUT" --start-hidden
    elif [[ $help_output == *-idle* ]]; then
        flock -n -E 200 "$lockfile" unclutter -idle "$TIMEOUT"
    else
        printf 'Could not identify the installed unclutter options.\n' >&2
        return 1
    fi
    status=$?
    [[ $status == 200 ]] && return 0
    return "$status"
}

set_unclutter_startup () {
    local line='exec --no-startup-id $I3_SCRIPT/i3_cursor_operator.sh start_unclutter'
    local replacement=$line
    [[ $1 == enabled ]] || replacement="#$line"
    if ! grep -Eq '^#?exec --no-startup-id \$I3_SCRIPT/i3_cursor_operator\.sh start_unclutter$' "$STARTUP_CONFIG"; then
        printf 'Could not find the cursor auto-hide startup command in %s.\n' "$STARTUP_CONFIG" >&2
        return 1
    fi
    sed -i -E "s|^#?exec --no-startup-id \\\$I3_SCRIPT/i3_cursor_operator\\.sh start_unclutter$|$replacement|" "$STARTUP_CONFIG"
}

current_cursor_size () {
    local size=
    if command -v xrdb >/dev/null 2>&1 && [[ -n ${DISPLAY:-} ]]; then
        size=$(xrdb -get Xcursor.size 2>/dev/null) || size=
    fi
    if [[ ! $size =~ ^[0-9]+$ && -r $HOME/.Xresources ]]; then
        size=$(awk '$1 == "Xcursor.size:" { value = $2 } END { print value }' "$HOME/.Xresources")
    fi
    if [[ ! $size =~ ^[0-9]+$ ]]; then
        size=48 # Matches the repository's dotfile/Xresources default.
    fi
    printf '%s\n' "$((10#$size))"
}

update_cursor_setting () {
    local file=$1 pattern=$2 line=$3
    if [[ -f $file ]] && grep -Eq "$pattern" "$file"; then
        sed -Ei --follow-symlinks "s|${pattern}.*|${line}|" "$file"
    else
        printf '%s\n' "$line" >> "$file"
    fi
}

cursor_theme_name () {
    local theme=
    if [[ -n ${XCURSOR_THEME:-} ]]; then
        theme=$XCURSOR_THEME
    elif command -v xrdb >/dev/null 2>&1 && [[ -n ${DISPLAY:-} ]]; then
        theme=$(xrdb -get Xcursor.theme 2>/dev/null) || theme=
    fi
    if [[ -z $theme ]] && command -v gsettings >/dev/null 2>&1; then
        theme=$(gsettings get org.gnome.desktop.interface cursor-theme 2>/dev/null) || theme=
        theme=${theme#\'}
        theme=${theme%\'}
    fi
    [[ -n $theme ]] || theme=Adwaita
    if [[ $theme == I3Scaled-* && -f $CURSOR_RESIZE_HELPER ]] && command -v python3 >/dev/null 2>&1; then
        theme=$(python3 "$CURSOR_RESIZE_HELPER" --base-theme "$theme") || return 1
    fi
    printf '%s\n' "$theme"
}

# left_ptr of the theme, following inherited themes and "default" like X does
cursor_theme_file () {
    python3 "$CURSOR_RESIZE_HELPER" --cursor-file "$1" 2>/dev/null
}

set_cursor_size () {
    local size=${1:-} xsettings_file theme_file theme active_theme pid live_update=0
    if [[ ! $size =~ ^[0-9]+$ ]] || (( 10#$size < CURSOR_SIZE_MIN || 10#$size > CURSOR_SIZE_MAX )); then
        printf 'Cursor size must be between %s and %s pixels.\n' "$CURSOR_SIZE_MIN" "$CURSOR_SIZE_MAX" >&2
        return 2
    fi
    size=$((10#$size))
    theme=$(cursor_theme_name) || return 1
    command -v python3 >/dev/null 2>&1 && [[ -f $CURSOR_RESIZE_HELPER ]] || {
        printf 'Python 3 and i3_resize_cursor.py are required for cursor resizing.\n' >&2
        return 1
    }
    active_theme=$(python3 "$CURSOR_RESIZE_HELPER" --ensure-theme "$theme" "$size") || return 1
    if [[ -n ${XCURSOR_THEME:-} && $XCURSOR_THEME != "$active_theme" ]]; then
        printf 'XCURSOR_THEME=%s overrides the selected theme for new applications; update the session environment.\n' "$XCURSOR_THEME" >&2
    fi
    if [[ -n ${XCURSOR_SIZE:-} && $XCURSOR_SIZE != "$size" ]]; then
        printf 'XCURSOR_SIZE=%s overrides the selected size for new applications; update the session environment.\n' "$XCURSOR_SIZE" >&2
    fi
    theme_file=$(cursor_theme_file "$active_theme") || theme_file=
    update_cursor_setting "$HOME/.Xresources" '^[[:space:]]*Xcursor\.size[[:space:]]*:' "Xcursor.size: $size" || return 1
    update_cursor_setting "$HOME/.Xresources" '^[[:space:]]*Xcursor\.theme[[:space:]]*:' "Xcursor.theme: $active_theme" || return 1
    if [[ -f $HOME/.xsettingsd ]]; then
        xsettings_file=$HOME/.xsettingsd
    elif [[ -f ${XDG_CONFIG_HOME:-$HOME/.config}/xsettingsd/xsettingsd.conf ]]; then
        xsettings_file=${XDG_CONFIG_HOME:-$HOME/.config}/xsettingsd/xsettingsd.conf
    else
        xsettings_file=$HOME/.xsettingsd
    fi
    update_cursor_setting "$xsettings_file" '^[[:space:]]*Gtk/CursorThemeSize[[:space:]]+' "Gtk/CursorThemeSize $size" || return 1
    update_cursor_setting "$xsettings_file" '^[[:space:]]*Gtk/CursorThemeName[[:space:]]+' "Gtk/CursorThemeName \"$active_theme\"" || return 1

    if [[ -n ${DISPLAY:-} ]]; then
        if command -v xrdb >/dev/null 2>&1; then
            printf 'Xcursor.size: %s\nXcursor.theme: %s\n' "$size" "$active_theme" | xrdb -merge || return 1
        fi
        if python3 "$CURSOR_RESIZE_HELPER" "$size" "$active_theme"; then
            live_update=1
        else
            printf 'Existing X11 cursors could not be resized; new applications will use the new size.\n' >&2
        fi
        if command -v xsetroot >/dev/null 2>&1; then
            [[ -n $theme_file ]] && xsetroot -xcf "$theme_file" "$size" || true
        fi
        if command -v pgrep >/dev/null 2>&1; then
            while read -r pid; do
                [[ -n $pid ]] && kill -HUP "$pid" 2>/dev/null || true
            done < <(pgrep -u "$(id -u)" -x xsettingsd || true)
        fi
    fi
    if (( live_update )); then
        notify-send -a 'i3 Mouse' -u low 'Cursor size' "${size}px (some apps may need reopening)" --icon="$ICON" 2>/dev/null || true
    else
        notify-send -a 'i3 Mouse' -u low 'Cursor size' "${size}px saved; reopen apps to refresh their cursors" --icon="$ICON" 2>/dev/null || true
    fi
    printf 'Cursor size: %spx\n' "$size"
}

adjust_cursor_size () {
    local current next size limit
    current=$(current_cursor_size)
    next=$current
    if [[ $1 == 1 ]]; then
        for size in "${CURSOR_SIZE_CHOICES[@]}"; do
            if (( size > current )); then
                next=$size
                break
            fi
        done
    else
        for size in "${CURSOR_SIZE_CHOICES[@]}"; do
            (( size < current )) && next=$size
        done
    fi
    if (( next == current )); then
        if [[ $1 == 1 ]]; then
            limit=$CURSOR_SIZE_MAX
            printf 'Cursor size is already at the %spx maximum.\n' "$limit"
        else
            limit=$CURSOR_SIZE_MIN
            printf 'Cursor size is already at the %spx minimum.\n' "$limit"
        fi
        return 0
    fi
    set_cursor_size "$next"
}

move_cursor_inside_window () {
    # Source Code: https://github.com/i3/i3/issues/2971
    WINDOW=$(xdotool getwindowfocus)
    # This brings in variables WIDTH and HEIGHT
    eval `xdotool getwindowgeometry --shell $WINDOW`
    CENTER_X=`expr $WIDTH / 2`
    CENTER_Y=`expr $HEIGHT / 2`
    BLOCK_W=`expr $WIDTH / 3`
    BLOCK_H=`expr $HEIGHT / 3`
    case $1 in
        "1")
            TX=`expr $CENTER_X - $BLOCK_W`
            TY=`expr $CENTER_Y - $BLOCK_H`
            ;;
        "2")
            TX=$CENTER_X
            TY=`expr $CENTER_Y - $BLOCK_H`
            ;;
        "3")
            TX=`expr $CENTER_X + $BLOCK_W`
            TY=`expr $CENTER_Y - $BLOCK_H`
            ;;
        "4")
            TX=`expr $CENTER_X - $BLOCK_W`
            TY=$CENTER_Y
            ;;
        "5"|"")
            TX=$CENTER_X
            TY=$CENTER_Y
            ;;
        "6")
            TX=`expr $CENTER_X + $BLOCK_W`
            TY=$CENTER_Y
            ;;
        "7")
            TX=`expr $CENTER_X - $BLOCK_W`
            TY=`expr $CENTER_Y + $BLOCK_H`
            ;;
        "8")
            TX=$CENTER_X
            TY=`expr $CENTER_Y + $BLOCK_H`
            ;;
        "9")
            TX=`expr $CENTER_X + $BLOCK_W`
            TY=`expr $CENTER_Y + $BLOCK_H`
            ;;
        "top_titlebar")
            TX=$CENTER_X
            TY=`expr $CENTER_Y - $HEIGHT / 2`
            TY=`expr $TY - 10`
            ;;
        *)
            return
    esac
    xdotool mousemove -window $WINDOW $TX $TY
}

cursor_operation () {
    case $1 in
        "start_unclutter")
            start_unclutter
            ;;
        "enable_unclutter")
            if unclutter_running; then
                notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Already running' --icon="$ICON"
                return 0
            fi
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Starting' --icon="$ICON"
            start_unclutter
            ;;
        "disable_unclutter")
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Stopping' --icon="$ICON"
            i3_session_kill i3_session_proc_pids -x unclutter
            ;;
        "set_unclutter_as_default")
            set_unclutter_startup enabled || return 1
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Enabled at startup' --icon="$ICON"
            ;;
        "set_no_unclutter_as_default")
            set_unclutter_startup disabled || return 1
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Disabled at startup' --icon="$ICON"
            ;;
        "enable_focus_follows_mouse")
            sed -i "${COL_FOCUS} s/.*/focus_follows_mouse yes/" "$WINDOW_CONFIG" || return 1
            sed -i "${COL_WARP} s/.*/mouse_warping output/" "$WINDOW_CONFIG" || return 1
            i3-msg reload >/dev/null || return 1
            notify-send -a 'i3 Mouse' -u low 'Focus follows mouse' 'On' --icon="$ICON"
            ;;
        "disable_focus_follows_mouse")
            sed -i "${COL_FOCUS} s/.*/focus_follows_mouse no/" "$WINDOW_CONFIG" || return 1
            sed -i "${COL_WARP} s/.*/mouse_warping none/" "$WINDOW_CONFIG" || return 1
            i3-msg reload >/dev/null || return 1
            notify-send -a 'i3 Mouse' -u low 'Focus follows mouse' 'Off' --icon="$ICON"
            ;;
        "enable_mouse_follows_focus")
            for CONFIG in "${BINDKEY_CONFIG}" "${CUSTOM_CONFIG}" "${MODE_CONFIG}"; do
                # Change focus
                sed -i "s/Mod4+h focus left$/Mod4+h focus left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+j focus down$/Mod4+j focus down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+k focus up$/Mod4+k focus up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+l focus right$/Mod4+l focus right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left 50 px$/Mod4+Shift+h move left 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down 50 px$/Mod4+Shift+j move down 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up 50 px$/Mod4+Shift+k move up 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right 50 px$/Mod4+Shift+l move right 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left$/Mod4+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down$/Mod4+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up$/Mod4+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right$/Mod4+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Ctrl+Shift+h move left$/Mod4+Ctrl+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+j move down$/Mod4+Ctrl+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+k move up$/Mod4+Ctrl+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+l move right$/Mod4+Ctrl+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Resize window
                sed -i "s/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt$/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+j resize grow height 50 px or 5 ppt$/Ctrl+Mod1+j resize grow height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt$/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+l resize grow width 50 px or 5 ppt$/Ctrl+Mod1+l resize grow width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
            done
            i3-msg reload
            ;;
        "disable_mouse_follows_focus")
            for CONFIG in "${BINDKEY_CONFIG}" "${CUSTOM_CONFIG}" "${MODE_CONFIG}"; do
                # Change focus
                sed -i "s/Mod4+h focus left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+h focus left/" ${CONFIG}
                sed -i "s/Mod4+j focus down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+j focus down/" ${CONFIG}
                sed -i "s/Mod4+k focus up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+k focus up/" ${CONFIG}
                sed -i "s/Mod4+l focus right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+l focus right/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+h move left 50 px/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+j move down 50 px/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+k move up 50 px/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+l move right 50 px/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+h move left/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+j move down/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+k move up/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+l move right/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Ctrl+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+h move left/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+j move down/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+k move up/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+l move right/" ${CONFIG}
                # Resize window
                sed -i "s/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+j resize grow height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+j resize grow height 50 px or 5 ppt/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+l resize grow width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+l resize grow width 50 px or 5 ppt/" ${CONFIG}
            done
            i3-msg reload
            ;;
        "move_cursor_inside_window")
            move_cursor_inside_window $2
            ;;
        "increase_cursor_size")
            adjust_cursor_size 1
            ;;
        "decrease_cursor_size")
            adjust_cursor_size -1
            ;;
        "set_cursor_size")
            set_cursor_size "${2:-}"
            ;;
        "cursor_size_status")
            printf 'Cursor size: %spx\n' "$(current_cursor_size)"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
cursor_operation "$@"
