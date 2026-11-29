#!/usr/bin/env bash

GAP_CONFIG="$HOME/.config/i3/config.d/i3_gap.config"
COL_SMART_GAP=$(awk '$1~/smart_gaps/ {print NR}' $GAP_CONFIG)
ICON="$HOME/.config/i3/share/64x64/window.png"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_gap_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [smart_gaps_on]: enable smart gaps (i.e. disable gaps if there is only one window)"
    echo "  [smart_gaps_inverse_outer]: enable outer gaps if there is only one window"
    echo "  [smart_gaps_off]: disable smart gaps"
}

gap_operation () {
    local description
    case $1 in
        "smart_gaps_on")
            description='Outer gaps hidden when only one window is visible'
            sed -i "$COL_SMART_GAP s/.*/smart_gaps on/" "$GAP_CONFIG" || return 1
            ;;
        "smart_gaps_inverse_outer")
            description='Outer gaps shown only when one window is visible'
            sed -i "$COL_SMART_GAP s/.*/smart_gaps inverse_outer/" "$GAP_CONFIG" || return 1
            ;;
        "smart_gaps_off")
            description='Automatic outer gap changes disabled'
            sed -i "$COL_SMART_GAP s/.*/\#smart_gaps on/" "$GAP_CONFIG" || return 1
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
    i3-msg reload >/dev/null || return 1
    notify-send -a 'i3 Appearance' -u low 'Window gaps' "$description" --icon="$ICON"
}

# Main
gap_operation $1
