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
    echo "  [set_focused_display_backlight_with_rofi]: set focused output backlight to input value [10~100]"
    echo "  [set_all_connected_displays_backlight_with_rofi]: set all connected outputs backlight to input value [10~100]"
    echo "  [set_xbacklight_with_rofi]: set xbacklight to input value [1~100]"
    echo "  [set_xbacklight]: set xbacklight to argument backlight_levels"
    echo "  [inc_xbacklight]: increase xbacklight in amount argument backlight_levels"
    echo "  [dec_xbacklight]: decrease xbacklight in amount argument backlight_levels"
    echo "  [show_xbacklight]: show current xbacklight backlight levels"
    echo ""
    echo "BACKLIGHT_LEVELS"
    echo "  [0~100]: number between 0 and 100"
}

show_xbacklight () {
    # Try xbacklight first, and then brightnessctl
    command -v xbacklight && printf -v BACKLIGHT "%0.0f" "$(xbacklight)"
    command -v brightnessctl && printf -v BACKLIGHT "%0.0f" "$(brightnessctl | grep 'Current brightness' | tr '()%' '\n\n ' | awk 'NR==2 {print $1}')"
    # Send notification
    ICON="$HOME/.config/i3/share/64x64/lightbulb_icon.png"
    # The stack tag makes dunst replace the previous brightness popup instead of stacking
    notify-send -u low -a "i3 Displays" -h string:x-dunst-stack-tag:brightness \
        -h "int:value:${BACKLIGHT}" "Brightness" "${BACKLIGHT}%" --icon="${ICON}"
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
    if (( $(echo "${level} < ${min}" | bc -l) )); then
        level=${min}
    elif (( $(echo "${level} > 100" | bc -l) )); then
        level=100
    fi
    echo "${level}"
}

backlight_operation () {
    case $1 in
        "set_focused_display_backlight_with_rofi")
            # Get backlight input level from user input via rofi
            INPUT_LEVEL=$(read_level_with_rofi "Set focused display backlight to [10~100]" 10) || return
            # Get focues output display
            INPUT_LEVEL=$(echo "scale=2; ${INPUT_LEVEL}/100" | bc)
            FOCUS_OUTPUT=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused).output')
            # Set backlight
            xrandr \
                --output "${FOCUS_OUTPUT}" \
                --brightness "${INPUT_LEVEL}"
            ;;
        "set_all_connected_displays_backlight_with_rofi")
            # Get backlight input level from user input via rofi
            INPUT_LEVEL=$(read_level_with_rofi "Set all connected displays backlight to [10~100]" 10) || return
            INPUT_LEVEL=$(echo "scale=2; ${INPUT_LEVEL}/100" | bc)
            for FOCUS_OUTPUT in $(xrandr | grep ' connected' | awk '{print $1}'); do
                # Set backlight
                xrandr \
                    --output "${FOCUS_OUTPUT}" \
                    --brightness "${INPUT_LEVEL}"
            done
            ;;
        "set_xbacklight_with_rofi")
            # Get backlight input level from user input via rofi
            INPUT_LEVEL=$(read_level_with_rofi "Set xbacklight to [1~100]" 1) || return
            # Set backlight
            command -v xbacklight && xbacklight -set "${INPUT_LEVEL}"
            command -v brightnessctl && brightnessctl set "${INPUT_LEVEL}%"
            # Show backlight
            show_xbacklight
            ;;
        "set_xbacklight")
            INPUT_LEVEL=$2
            # Set backlight
            command -v xbacklight && xbacklight -set "${INPUT_LEVEL}"
            command -v brightnessctl && brightnessctl set "${INPUT_LEVEL}%"
            # Show backlight
            show_xbacklight
            ;;
        "inc_xbacklight")
            INPUT_LEVEL=$2
            # Set backlight
            command -v xbacklight && xbacklight -inc "${INPUT_LEVEL}" && show_xbacklight && exit
            command -v brightnessctl && brightnessctl set "+${INPUT_LEVEL}%" && show_xbacklight && exit
            ;;
        "dec_xbacklight")
            INPUT_LEVEL=$2
            # Set backlight
            command -v xbacklight && xbacklight -dec "${INPUT_LEVEL}" && show_xbacklight && exit
            command -v brightnessctl && brightnessctl set "${INPUT_LEVEL}%-" && show_xbacklight && exit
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

backlight_operation $1 $2
