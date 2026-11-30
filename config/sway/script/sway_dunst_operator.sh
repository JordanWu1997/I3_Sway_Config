#!/usr/bin/env bash
# Ported from i3_dunst_operator.sh for sway.
# Replaced i3-isms:
#   ~/.config/i3/config (default_border_width, default_i3bar_*, default_*_gap)
#       -> ~/.config/sway/config (same `set $default_* <value>` lines, matched by
#          exact variable name)
#   i3-msg -- exec --no-startup-id <logger> -> swaymsg exec <logger>
# dunst >= 1.6 runs natively on Wayland (layer-shell), so reload is unchanged.
# The logger itself (i3_notify_logger.sh, dbus based) is used from $I3_SCRIPT.

SWAY_SCRIPT="${SWAY_SCRIPT:-$HOME/.config/sway/script}"
I3_SCRIPT="${I3_SCRIPT:-$HOME/.config/i3/script}"

DUNST_CONFIG="$HOME/.config/dunst/dunstrc"
SWAY_CONFIG="$HOME/.config/sway/config"

# Print the value of `set $<name> <value>` from the sway config
sway_config_value () {
    awk -v name="$1" '$1 == "set" && $2 == "$" name {print $3; exit}' "$SWAY_CONFIG"
}
ICON="$HOME/.config/i3/share/64x64/notification.png"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  sway_dunst_operator.sh [options]"
    echo ""
    echo "OPTIONS"
    echo "  [load_wal_color]: Load wal color to dunst"
    echo "  [load_i3_border_width]: Load border width to dunst"
    echo "  [load_offset]: Load x, y offset to dunst"
    echo "  [reload]: Reload dunst"
    echo "  [reload_all]: Load wal color and border width to dunst and reload dunst"
    echo "  [expire_while_idle]: Expire notifications while idle"
    echo "  [keep_while_idle]: Keep notifications after 120 seconds of idle time"
    echo "  [enable_dunst_logger]: Enable dunst logger"
    echo "  [disable_dunst_logger]: Disable dunst logger"
    echo "  [show_dunst_logger_status]: Show dunst logger status"
    echo "  [show_dunst_logger_history]: Show dunst logger history"
}

load_wal_border_width () {
    BORDER_WIDTH=$(sway_config_value default_border_width)
    FRAME_BORDER_WIDTH_COL=$(awk '$0~/frame_width =/ {print NR}' $DUNST_CONFIG)
    SEPARATOR_BORDER_WIDTH_COL=$(awk '$0~/separator_height =/ {print NR}' $DUNST_CONFIG)
    # Separator border width
    sed -i "$SEPARATOR_BORDER_WIDTH_COL s/.*/    separator_height \= $BORDER_WIDTH/" "$DUNST_CONFIG"
    # Frame border width
    sed -i "$FRAME_BORDER_WIDTH_COL s/.*/    frame_width \= $BORDER_WIDTH/" "$DUNST_CONFIG"
}

load_wal_color () {
    WAL_COLOR="$HOME/.cache/wal/colors"
    WAL_COLOR1="$(awk 'NR==1' $WAL_COLOR)"
    WAL_COLOR3="$(awk 'NR==4' $WAL_COLOR)"
    WAL_COLOR12="$(awk 'NR==13' $WAL_COLOR)"
    WAL_COLOR15="$(awk 'NR==16' $WAL_COLOR)"
    BG_COLOR_COL=$(awk '$0~/background/ {print NR}' $DUNST_CONFIG)
    FG_COLOR_COL=$(awk '$0~/foreground/ {print NR}' $DUNST_CONFIG)
    FRAME_COLOR_COL=$(awk '$0~/frame_color/ {print NR}' $DUNST_CONFIG)
    # Background: wal color3 (Yellow)
    for col in $BG_COLOR_COL; do
        sed -i "$col s/.*/    background \= \"$WAL_COLOR3\"/" "$DUNST_CONFIG"
    done
    # Foreground: wal color15 (White)
    for col in $FG_COLOR_COL; do
        sed -i "$col s/.*/    foreground \= \"$WAL_COLOR15\"/" "$DUNST_CONFIG"
    done
    # Frame: wal color12 (Magenta)
    for col in $FRAME_COLOR_COL; do
        sed -i "$col s/.*/    frame_color \= \"$WAL_COLOR12\"/" "$DUNST_CONFIG"
    done
}

load_offset_and_text_alignment () {
    DEFAULT_BAR_MODE=$(sway_config_value default_i3bar_mode)
    DEFAULT_BAR_HEIGHT=$(sway_config_value default_i3bar_height)
    DEFAULT_BAR_POS=$(sway_config_value default_i3bar_position)
    DEFAULT_INNER_GAP=$(sway_config_value default_inner_gap)
    DEFAULT_OUTER_GAP=$(sway_config_value default_outer_gap)
    DEFAULT_DUNST_OFFSET=$(expr ${DEFAULT_INNER_GAP} + ${DEFAULT_OUTER_GAP} + 15)

    # Text alignment according to dunst position
    DUNST_POS=$(awk '$0~/ origin/' $DUNST_CONFIG | cut -d= -f 2 | cut -c 2-)
    if [[ -n ${DUNST_POS} ]]; then
        DUNST_POS_Y=$(echo $DUNST_POS | cut -d- -f1)
        DUNST_POS_X=$(echo $DUNST_POS | cut -d- -f2)
        # Dunst text alignment
        case ${DUNST_POS} in
            *-left)
                DUNST_ALIGN='left'
                ;;
            *-center)
                DUNST_ALIGN='center'
                ;;
            *-right)
                DUNST_ALIGN='right'
                ;;
            *)
                DUNST_ALIGN='left'
        esac
    else
        DUNST_ALIGN='left'
    fi
    COL_DUNST_ALIGN=$(awk '$0~/ alignment = / {print NR}' $DUNST_CONFIG | awk 'NR==1')
    sed -i "$COL_DUNST_ALIGN s/.*/    alignment = ${DUNST_ALIGN}/" $DUNST_CONFIG

    # Dunst offset
    case ${DEFAULT_BAR_MODE}/${DEFAULT_BAR_POS}/${DUNST_POS} in
        dock/top/top-*|dock/bottom/bottom-*)
            DUNST_OFFSET_Y=$(expr ${DEFAULT_DUNST_OFFSET} + ${DEFAULT_BAR_HEIGHT})
            DUNST_OFFSET_X=${DEFAULT_DUNST_OFFSET}
            ;;
        *)
            DUNST_OFFSET_Y=${DEFAULT_DUNST_OFFSET}
            DUNST_OFFSET_X=${DEFAULT_DUNST_OFFSET}
    esac
    # Check dunst version
    DUNST_VERSION=$(dunst --version | cut -d' ' -f8 | cut -d. -f1-2)
    # Assign offset (for dunst version >= 1.7)
    if printf "1.7\n$DUNST_VERSION" | sort -V -C; then
        COL_DUNST_OFFSET=$(awk '$0~/ offset = / {print NR}' $DUNST_CONFIG | awk 'NR==1')
        sed -i "$COL_DUNST_OFFSET s/.*/    offset = ${DUNST_OFFSET_X}x${DUNST_OFFSET_Y}/" $DUNST_CONFIG
    else
        COL_DUNST_OFFSET=$(awk '$0~/ geometry = / {print NR}' $DUNST_CONFIG | awk 'NR==1')
        DUNST_POS=$(awk '$0~/geometry/' .config/dunst/dunstrc | cut -d= -f2 | cut -d\" -f2 | cut -d- -f1)
        sed -i "$COL_DUNST_OFFSET s/.*/    geometry = \"${DUNST_POS}-${DUNST_OFFSET_X}-${DUNST_OFFSET_Y}\"/" $DUNST_CONFIG
    fi
}

reload_dunst () {
    # Reload dunst
    if pidof dunst >/dev/null 2>&1; then
        killall dunst || return 1
    fi
    dunst > /dev/null 2>&1 &
    sleep 1
    if pidof dunst >/dev/null 2>&1; then
        notify-send -u low "Dunst" "Dunst is up and running" --icon="$ICON" || true
    else
        printf 'Dunst failed to start.\n' >&2
        return 1
    fi
}

set_idle_expiry () {
    local threshold message
    case "$1" in
        expire) threshold=0; message='Notifications now expire while you are idle' ;;
        keep) threshold=120; message='Notifications now stay after 120 seconds of idle time' ;;
        *) return 2 ;;
    esac

    if ! grep -Eq '^[[:space:]]*idle_threshold[[:space:]]*=' "$DUNST_CONFIG"; then
        printf 'idle_threshold is missing from %s\n' "$DUNST_CONFIG" >&2
        return 1
    fi
    sed -i -E "s/^([[:space:]]*idle_threshold[[:space:]]*=[[:space:]]*).*/\1${threshold}/" "$DUNST_CONFIG" || return 1
    # Restarting dunst clears shown notifications and history-pop; log.txt keeps them
    reload_dunst || return 1
    notify-send -u low "Dunst" "$message" --icon="$ICON"
}

logger_pids () {
    pgrep -u "$(id -u)" -f -- '^([^ ]*/)?(ba)?sh ([^ ]*/)?i3_notify_logger[.]sh( |$)'
}

logger_running () {
    logger_pids >/dev/null
}

wait_for_logger () {
    local wanted=$1 attempt
    for ((attempt = 0; attempt < 20; attempt++)); do
        if [[ $wanted == on ]] && logger_running; then
            # Give startup failures time to surface before reporting success.
            sleep 0.2
            logger_running && return 0
        elif [[ $wanted == off ]] && ! logger_running; then
            return 0
        fi
        sleep 0.1
    done
    return 1
}

enable_dunst_logger () {
    swaymsg exec "'$I3_SCRIPT/i3_notify_logger.sh' '$HOME/.config/dunst/log.txt'" >/dev/null || return 1
    wait_for_logger on
}

disable_dunst_logger () {
    local -a pids=()
    mapfile -t pids < <(logger_pids)
    if ((${#pids[@]})); then
        kill "${pids[@]}" 2>/dev/null || true
    fi
    wait_for_logger off
}

show_dunst_logger_status () {
    if logger_running; then
        notify-send -a 'sway Notifications' 'Logging' 'Saving new notifications is on (30-day history)' --icon="$ICON"
    else
        notify-send -a 'sway Notifications' 'Logging' 'Saving new notifications is off; existing history remains available' --icon="$ICON"
    fi
}

show_dunst_logger_history () {
    python3 "$I3_SCRIPT/i3_notification_history.py"
}

dunst_operation () {
    case $1 in
        "load_wal_color")
            load_wal_color
            ;;
        "load_i3_border_width")
            load_wal_border_width
            ;;
        "load_offset_and_text_alignment")
            load_offset_and_text_alignment
            ;;
        "reload")
            reload_dunst
            ;;
        "reload_all")
            load_wal_color || return 1
            load_wal_border_width || return 1
            load_offset_and_text_alignment || return 1
            reload_dunst
            ;;
        "expire_while_idle")
            set_idle_expiry expire
            ;;
        "keep_while_idle")
            set_idle_expiry keep
            ;;
        "enable_dunst_logger")
            if ! disable_dunst_logger; then
                notify-send -a 'sway Notifications' -u critical 'Logging failed to restart' 'The existing notification logger could not be stopped' --icon="$ICON"
                return 1
            fi
            if ! enable_dunst_logger; then
                notify-send -a 'sway Notifications' -u critical 'Logging failed to start' 'New notifications are not being saved; check the logger or D-Bus session' --icon="$ICON"
                return 1
            fi
            notify-send -a 'sway Notifications' -u low 'Logging' 'Saving new notifications is on (30-day history)' --icon="$ICON"
            ;;
        "disable_dunst_logger")
            if ! disable_dunst_logger; then
                notify-send -a 'sway Notifications' -u critical 'Logging failed to stop' 'The notification logger is still running' --icon="$ICON"
                return 1
            fi
            notify-send -a 'sway Notifications' -u low 'Logging' 'Saving new notifications is off; existing history remains available' --icon="$ICON"
            ;;
        "show_dunst_logger_status")
            show_dunst_logger_status
            ;;
        "show_dunst_logger_history")
            show_dunst_logger_history
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
dunst_operation $1
