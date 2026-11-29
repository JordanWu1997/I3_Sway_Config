#!/usr/bin/env bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_scratchpad_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [select]: select window in scratchpad"
    echo "  [select_and_send_focus_if_no_one_to_select]: select window in scratchpad and if there is no window to select, send focus one"
}

scratchpad_operation () {
    ICON="$HOME/.config/i3/share/64x64/window.png"
    case $1 in
        'select')
            SCRATCHPAD_WD_NUM=$(wmctrl -l | awk '$2<0' | wc -l)
            if [[ ${SCRATCHPAD_WD_NUM} -gt "0" ]]; then
                WINDOW_ID=$(wmctrl -l | awk '$2<0' | \
                    rofi -dmenu -config "$HOME/.config/rofi/config_singlecol.rasi" \
                    -p "scratchpad" -i | cut -d' ' -f1)
                    #-p "scrtachpad" -i -auto-select | cut -d' ' -f1)
                if [[ -z ${WINDOW_ID} ]]; then
                    return
                fi
                i3-msg "[id="${WINDOW_ID}"] focus"
            else
                notify-send -a "i3 Scratchpad" -u low 'Scratchpad' 'No windows are in the scratchpad' --icon="$ICON"
            fi
            ;;
        'select_and_send_focus_if_no_one_to_select')
            SCRATCHPAD_WD_NUM=$(wmctrl -l | awk '$2<0' | wc -l)
            if [[ ${SCRATCHPAD_WD_NUM} -gt "0" ]]; then
                WINDOW_ID=$(wmctrl -l | awk '$2<0' | \
                    rofi -dmenu -config "$HOME/.config/rofi/config_singlecol.rasi" \
                    -p "scratchpad" -i | cut -d' ' -f1)
                    #-p "scratchpad" -i -auto-select | cut -d' ' -f1)
                if [[ -z ${WINDOW_ID} ]]; then
                    return
                fi
                i3-msg "[id="${WINDOW_ID}"] focus"
            else
                notify-send -a "i3 Scratchpad" -u low 'Scratchpad' 'No windows were in the scratchpad. Moving the focused floating window there.' --icon="$ICON"
                i3-msg "floating focus"
                i3-msg "move scratchpad"
            fi
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

scratchpad_operation $1
