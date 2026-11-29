#!/usr/bin/env bash

BORDER_CONFIG="$HOME/.config/i3/config.d/i3_window.config"
COL_EDGE_BORDER=$(awk '$1~/hide_edge_borders/ {print NR}' $BORDER_CONFIG)
ICON="$HOME/.config/i3/share/64x64/window.png"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_border_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [show_both_edge]: show both top/bottom and left/right borders"
    echo "  [hide_both_edge]: hide both top/bottom and left/right borders"
    echo "  [hide_both_edge_if_only_one]: if there is only one window, hide both borders"
    echo "  [hide_both_edge_if_no_outer_gaps]: if there are no outer gaps, hide both borders"
}

border_operation () {
    local description
    case $1 in
        "show_both_edge")
            description='Borders shown on all edges'
            sed -i "$COL_EDGE_BORDER s/.*/hide_edge_borders none/" "$BORDER_CONFIG" || return 1
            ;;
        "hide_both_edge")
            description='Borders hidden on all edges'
            sed -i "$COL_EDGE_BORDER s/.*/hide_edge_borders both/" "$BORDER_CONFIG" || return 1
            ;;
        "hide_vertical_edge")
            description='Vertical edge borders hidden'
            sed -i "$COL_EDGE_BORDER s/.*/hide_edge_borders vertical/" "$BORDER_CONFIG" || return 1
            ;;
        "hide_horizontal_edge")
            description='Horizontal edge borders hidden'
            sed -i "$COL_EDGE_BORDER s/.*/hide_edge_borders horizontal/" "$BORDER_CONFIG" || return 1
            ;;
        "hide_both_edge_if_only_one")
            description='Borders hidden when only one window is visible'
            sed -i "$COL_EDGE_BORDER s/.*/hide_edge_borders smart/" "$BORDER_CONFIG" || return 1
            ;;
        "hide_both_edge_if_no_outer_gaps")
            description='Borders hidden when there are no outer gaps'
            sed -i "$COL_EDGE_BORDER s/.*/hide_edge_borders smart_no_gaps/" "$BORDER_CONFIG" || return 1
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
    i3-msg reload >/dev/null || return 1
    notify-send -a 'i3 Appearance' -u low 'Window borders' "$description" --icon="$ICON"
}

# Main
border_operation $1
