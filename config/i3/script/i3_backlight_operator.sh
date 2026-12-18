#!/bin/bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_backlight_operator.sh [operations] [backlight_levels]"
    echo ""
    echo "OPERATIONS"
    echo "  [set_focused_display_backlight_with_rofi]: dim focused output (xrandr software dimming) to input value [10~100]"
    echo "  [set_all_connected_displays_backlight_with_rofi]: dim all connected outputs (xrandr software dimming) to input value [10~100]"
    echo "  [reset_software_dimming]: undo the software dimming on all connected outputs"
    echo "  [set_xbacklight_with_rofi]: set hardware backlight to input value [1~100]"
    echo "  [set_xbacklight]: set hardware backlight to argument backlight_levels"
    echo "  [inc_xbacklight]: increase hardware backlight by argument backlight_levels"
    echo "  [dec_xbacklight]: decrease hardware backlight by argument backlight_levels"
    echo "  [show_xbacklight]: show current hardware backlight level"
    echo ""
    echo "BACKLIGHT_LEVELS"
    echo "  [0~100]: number between 0 and 100"
}

ICON="$HOME/.config/i3/share/64x64/lightbulb_icon.png"

backlight_error () {
    printf '%s\n' "$1" >&2
    notify-send -u critical -a 'i3 Displays' 'Brightness not changed' "$1" --icon="$ICON" || true
    return 1
}

read_xbacklight () {
    local value
    command -v xbacklight >/dev/null 2>&1 || return 1
    value=$(xbacklight 2>/dev/null) || return 1
    [[ $value =~ ^[0-9]+([.][0-9]+)?$ ]] || return 1
    printf '%.0f\n' "$value"
}

read_brightnessctl () {
    local info value
    command -v brightnessctl >/dev/null 2>&1 || return 1
    info=$(brightnessctl -m -c backlight info 2>/dev/null) || return 1
    value=$(awk -F, 'NR == 1 { gsub(/%/, "", $4); if ($4 ~ /^[0-9]+$/) print $4 }' <<< "$info")
    [[ -n $value ]] || return 1
    printf '%s\n' "$value"
}

show_xbacklight () {
    local level=
    case ${1:-auto} in
        xbacklight) level=$(read_xbacklight) || level= ;;
        brightnessctl) level=$(read_brightnessctl) || level= ;;
        auto) level=$(read_xbacklight) || level=$(read_brightnessctl) || level= ;;
    esac
    [[ -n $level ]] || { backlight_error 'Could not read a display backlight'; return 1; }
    # Software dimming (xrandr) darkens on top of the backlight and the
    # brightness keys do not change it, so say when it is on
    local body="${level}%" dimmed
    dimmed=$(dimmed_outputs)
    [[ -n $dimmed ]] && body+=$'\n'"Software dimming on ${dimmed} (reset: Ctrl+Alt+X, then 0)"
    # The stack tag replaces the previous popup without adding a progress bar.
    notify-send -u low -a 'i3 Displays' -h string:x-dunst-stack-tag:brightness \
        'Brightness' "$body" --icon="$ICON" || true
}

# Outputs with xrandr software brightness below 100%, e.g. "eDP-1 70%, HDMI-1 50%".
# --current reads the cached state, so this does not reprobe the monitors.
dimmed_outputs () {
    xrandr --current --verbose 2>/dev/null | awk '
        / connected/ { output = $1 }
        /^[[:space:]]+Brightness:/ && $2 < 1 {
            list = list (list ? ", " : "") output " " int($2 * 100 + 0.5) "%"
        }
        END { print list }'
}

# Notify after changing the software dimming: TARGET [PERCENT]
notify_dimming () {
    local text
    if [[ -n $(dimmed_outputs) ]]; then
        text="$1 dimmed to $2%. Brightness keys do not change this; reset: Ctrl+Alt+X, then 0"
    else
        text="Off on all displays"
    fi
    notify-send -u low -a 'i3 Displays' -h string:x-dunst-stack-tag:brightness \
        'Software dimming' "$text" --icon="$ICON" || true
}

set_backlight () {
    local level=$1 max raw
    [[ $level =~ ^[0-9]+([.][0-9]+)?$ ]] &&
        awk -v value="$level" 'BEGIN { exit !(value <= 100) }' ||
        { backlight_error 'Enter a brightness level from 0 to 100'; return 1; }
    if command -v xbacklight >/dev/null 2>&1 && xbacklight -set "$level" >/dev/null 2>&1; then
        show_xbacklight xbacklight
        return $?
    fi
    if command -v brightnessctl >/dev/null 2>&1; then
        max=$(brightnessctl -c backlight max 2>/dev/null) || max=
        if [[ $max =~ ^[0-9]+$ && $max -gt 0 ]]; then
            raw=$(awk -v value="$level" -v max="$max" 'BEGIN {
                result = int(value * max / 100 + 0.5)
                if (value > 0 && result < 1) result = 1
                print result
            }')
            if brightnessctl -q -c backlight set "$raw" >/dev/null 2>&1; then
                show_xbacklight brightnessctl
                return $?
            fi
        fi
    fi
    backlight_error 'Neither xbacklight nor brightnessctl could set the backlight'
}

change_backlight () {
    local direction=$1 amount=$2 value
    [[ $amount =~ ^[0-9]+([.][0-9]+)?$ ]] &&
        awk -v value="$amount" 'BEGIN { exit !(value > 0 && value <= 100) }' ||
        { backlight_error 'Enter a brightness step from 1 to 100'; return 1; }
    if command -v xbacklight >/dev/null 2>&1; then
        if [[ $direction == inc ]]; then
            xbacklight -inc "$amount" >/dev/null 2>&1 && { show_xbacklight xbacklight; return $?; }
        else
            xbacklight -dec "$amount" >/dev/null 2>&1 && { show_xbacklight xbacklight; return $?; }
        fi
    fi
    if command -v brightnessctl >/dev/null 2>&1; then
        if [[ $direction == inc ]]; then value="+${amount}%"; else value="${amount}%-"; fi
        brightnessctl -q -c backlight set "$value" >/dev/null 2>&1 &&
            { show_xbacklight brightnessctl; return $?; }
    fi
    backlight_error 'Neither xbacklight nor brightnessctl could change the backlight'
}

# Ask for a brightness level with rofi and print it, clamped to [MIN, 100].
# Prints nothing on cancel; notifies and fails on input that is not a number.
read_level_with_rofi () {
    local prompt=$1 min=$2 level
    level=$(rofi -dmenu -p "${prompt}")
    [[ -z ${level} ]] && return 1
    if [[ ! ${level} =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        notify-send -u low -a "i3 Displays" "Brightness not changed" \
            "'${level}' is not a number between ${min} and 100" --icon="$HOME/.config/i3/share/64x64/lightbulb_icon.png"
        return 1
    fi
    if awk -v value="$level" -v minimum="$min" 'BEGIN { exit !(value < minimum) }'; then
        level=${min}
    elif awk -v value="$level" 'BEGIN { exit !(value > 100) }'; then
        level=100
    fi
    echo "${level}"
}

backlight_operation () {
    case $1 in
        "set_focused_display_backlight_with_rofi")
            # Get backlight input level from user input via rofi
            PERCENT=$(read_level_with_rofi "Dim focused display (software) to [10~100]" 10) || return
            # Get focues output display
            INPUT_LEVEL=$(awk -v value="$PERCENT" 'BEGIN { printf "%.2f\n", value / 100 }')
            FOCUS_OUTPUT=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused).output')
            # Set backlight
            xrandr \
                --output "${FOCUS_OUTPUT}" \
                --brightness "${INPUT_LEVEL}"
            notify_dimming "${FOCUS_OUTPUT}" "${PERCENT}"
            ;;
        "set_all_connected_displays_backlight_with_rofi")
            # Get backlight input level from user input via rofi
            PERCENT=$(read_level_with_rofi "Dim all displays (software) to [10~100]" 10) || return
            INPUT_LEVEL=$(awk -v value="$PERCENT" 'BEGIN { printf "%.2f\n", value / 100 }')
            for FOCUS_OUTPUT in $(xrandr | grep ' connected' | awk '{print $1}'); do
                # Set backlight
                xrandr \
                    --output "${FOCUS_OUTPUT}" \
                    --brightness "${INPUT_LEVEL}"
            done
            notify_dimming "All displays" "${PERCENT}"
            ;;
        "reset_software_dimming")
            for FOCUS_OUTPUT in $(xrandr --current | awk '/ connected/ {print $1}'); do
                xrandr --output "${FOCUS_OUTPUT}" --brightness 1
            done
            notify_dimming "All displays"
            ;;
        "set_xbacklight_with_rofi")
            # Get backlight input level from user input via rofi
            INPUT_LEVEL=$(read_level_with_rofi "Set xbacklight to [1~100]" 1) || return 0
            set_backlight "$INPUT_LEVEL"
            ;;
        "set_xbacklight")
            set_backlight "${2:-}"
            ;;
        "inc_xbacklight")
            change_backlight inc "${2:-}"
            ;;
        "dec_xbacklight")
            change_backlight dec "${2:-}"
            ;;
        "show_xbacklight")
            show_xbacklight
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

backlight_operation "$@"
