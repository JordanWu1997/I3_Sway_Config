#!/usr/bin/env bash
set -o pipefail

# Modified from
# -- https://github.com/flameshot-org/flameshot/issues/273

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_flameshot_operator.sh [options] [titlebar_border_option]"
    echo ""
    echo "OPTIONS"
    echo "  [active_window]: get active window (current focus) snapshot"
    echo "  [select_window]: select window to snapshot"
    echo "  [current_screen]: get current screen snapshot"
    echo "  [full]: get snapshot of all screens"
    echo "  [GUI]: open flameshot GUI"
    echo ""
    echo "TITLEBAR_BORDER_OPTION"
    echo "  [keep]: include titlebar and border (default)"
    echo "  [hide]: exclude titlebar and border for window captures; hide temporarily for screen captures"
}

window_region () {
    local window_id=$1 geometry
    geometry=$(i3-msg -t get_tree | jq -er --arg mode "$2" --argjson wid "$window_id" '
        first(.. | objects | select(.window? != null and
            (if $wid == 0 then .focused? == true else .window == $wid end))) as $window
        | (if $mode == "hide" then $window.window_rect else $window.rect end) as $rect
        | [($window.rect.x + (if $mode == "hide" then $rect.x else 0 end)),
           ($window.rect.y + (if $mode == "hide" then $rect.y else 0 end)),
           $rect.width, $rect.height]
        | select(.[2] > 0 and .[3] > 0)
        | @tsv
    ') || return 1
    [[ -n $geometry ]] || return 1

    read -r X Y WIDTH HEIGHT <<< "$geometry"
    printf -v REGION '%dx%d%+d%+d' "$WIDTH" "$HEIGHT" "$X" "$Y"
}

current_output_region () {
    local output geometry
    output=$(i3-msg -t get_workspaces | jq -er '.[] | select(.focused) | .output') || return 1
    geometry=$(i3-msg -t get_outputs | jq -er --arg output "$output" '
        .[] | select(.name == $output and .active and .rect.width > 0 and .rect.height > 0)
        | [.rect.width, .rect.height, .rect.x, .rect.y] | @tsv
    ') || return 1
    [[ -n $geometry ]] || return 1
    read -r WIDTH HEIGHT X Y <<< "$geometry"
    printf -v REGION '%dx%d%+d%+d' "$WIDTH" "$HEIGHT" "$X" "$Y"
}

snapshot_marked_borders () {
    i3-msg -t get_tree | jq -er '
        [.. | objects | select(.window? != null and ((.marks? // []) | length > 0))
         | [.id, .border, .current_border_width] | @tsv] | join("\n")
    '
}

restore_marked_borders () {
    local id style width
    while IFS=$'\t' read -r id style width; do
        [[ $id =~ ^[0-9]+$ && $style =~ ^(normal|pixel|none)$ && $width =~ ^[0-9]+$ ]] || continue
        if [[ $style == none ]]; then
            i3-msg -q "[con_id=$id] border none" >/dev/null || true
        else
            i3-msg -q "[con_id=$id] border $style $width" >/dev/null || true
        fi
    done <<< "$MARKED_BORDERS"
}

hide_marked_borders () {
    local id style width
    MARKED_BORDERS=$(snapshot_marked_borders) || return 1
    trap restore_marked_borders EXIT
    while IFS=$'\t' read -r id style width; do
        [[ $id =~ ^[0-9]+$ ]] || continue
        i3-msg -q "[con_id=$id] border pixel 0" >/dev/null || return 1
    done <<< "$MARKED_BORDERS"
}

select_region () {
    case "$1" in
        "active_window")
            window_region 0 "${2:-keep}" || return 1
            ;;
        "select_window")
            # Resolve the clicked X11 window to its i3 container.
            SELECTED_WINDOW_ID=$(xdotool selectwindow) || return 1
            [[ $SELECTED_WINDOW_ID =~ ^[0-9]+$ ]] || return 1
            window_region "$SELECTED_WINDOW_ID" "${2:-keep}" || return 1
            ;;
        "current_screen")
            # Use the focused i3 output, not an EWMH desktop index.
            current_output_region || return 1
            ;;
        "full")
            REGION="full"
            ;;
        "GUI")
            ;;
        # Print usage
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

capture_description () {
    case $1 in
        active_window) printf 'Active window' ;;
        select_window) printf 'Selected window' ;;
        current_screen) printf 'Current screen' ;;
        full) printf 'All screens' ;;
        GUI) printf 'Interactive region' ;;
    esac
}

capture_notice () {
    command -v notify-send >/dev/null || return 0
    notify-send -a 'i3 Screenshot' -u "$1" -t 3500 \
        --icon="$HOME/.config/i3/share/64x64/picture.png" "$2" "$3" || true
}

main () {
    local selection_failed=0 description decoration

    # Hide titlebar and border temporarily
    if [[ $2 == 'hide' && $1 != active_window && $1 != select_window ]]; then
        hide_marked_borders || return 1
    fi

    # Pause flashfocus
    FLASHFOCUS_ON=0
    if pgrep -x flashfocus >/dev/null; then
        killall flashfocus
        FLASHFOCUS_ON=1
    fi

    # A cancelled window selection must not open a second screenshot prompt.
    SCREENSHOT_STATUS=0
    if select_region "$1" "$2"; then
        if [[ -z "${REGION}" ]]; then
            flameshot gui -p "$HOME/Pictures"
        elif [[ "${REGION}" == 'full' ]]; then
            flameshot full -p "$HOME/Pictures"
        else
            flameshot gui --region "${REGION}" -p "$HOME/Pictures"
        fi
        SCREENSHOT_STATUS=$?
    else
        SCREENSHOT_STATUS=1
        selection_failed=1
    fi

    if [[ "${FLASHFOCUS_ON}" == 1 ]]; then
        i3-msg -- exec --no-startup-id "$HOME/.config/i3/script/i3_flashfocus_operator.sh start"
    fi

    # Restore the exact style and width of only the windows we changed.
    if [[ $2 == 'hide' && $1 != active_window && $1 != select_window ]]; then
        restore_marked_borders
        trap - EXIT
    fi

    description=$(capture_description "$1")
    decoration='window borders left unchanged'
    if [[ $1 == active_window || $1 == select_window ]]; then
        decoration='visible titlebar and border included'
        [[ $2 == hide ]] && decoration='titlebar and border excluded'
    elif [[ $2 == hide ]]; then
        decoration='marked-window borders temporarily hidden and restored'
    fi
    if [[ $SCREENSHOT_STATUS == 0 ]]; then
        capture_notice low 'Screenshot complete' "$description · $decoration. Flameshot finished the capture."
    elif [[ $selection_failed == 1 && $1 == select_window ]]; then
        capture_notice low 'Screenshot not captured' 'Window selection ended; no capture was started.'
    elif [[ $selection_failed == 1 ]]; then
        capture_notice normal 'Screenshot not captured' "Could not find the $description capture region."
    else
        capture_notice normal 'Screenshot not captured' "$description capture was cancelled or Flameshot failed."
    fi

    return "$SCREENSHOT_STATUS"

}

# Main
main "$@"
