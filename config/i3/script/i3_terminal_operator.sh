#!/usr/bin/env bash

I3_CONFIG="$HOME/.config/i3/config"
ICON="$HOME/.config/i3/share/64x64/wrench.png"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_terminal_operator.sh [operations] [options]"
    echo ""
    echo "OPERATIONS"
    echo "  [set_default_terminal]: set up default terminal to use in i3 environment"
    echo "  [attach_to_tmux_session]: create new terminal and attach to tmux session"
    echo "  [attach_to_selected_tmux_session]: create new terminal terminal and attach to selected tmux session"
    echo "  [close_terminal_and_capture_tmux_cmd]: close terminal and copy tmux cmd if there is one"
}

attach_to_tmux_session () {
    if [[ -z $1 ]]; then
        return
    fi
    TERMINAL=$(grep -m 1 -w '^set $terminal' ${I3_CONFIG} 2> /dev/null | cut -d' ' -f 3-)
    TERMINAL=${TERMINAL:-kitty}
    TERMINAL_OPTIONS=""
    if [[ $2 == 'floating' ]]; then
        TERMINAL_OPTIONS="${TERMINAL_OPTIONS} --class floating_terminal"
    fi
    if $(tmux list-sessions | grep -q -w $1); then
        i3-msg -- exec --no-startup-id "${TERMINAL} ${TERMINAL_OPTIONS} -- tmux attach -t $1"
    else
        i3-msg -- exec --no-startup-id "${TERMINAL} ${TERMINAL_OPTIONS} -- $1"
    fi
}

terminal_operation () {
    case $1 in
        "set_default_terminal")
            NEW_TERMINAL=$(echo i3-sensible-terminal | rofi -dmenu -config "$HOME/.config/rofi/config_singlecol.rasi" \
                -p "Set Default Terminal to" -i | awk -F: '{print $1}')
            # Ignore empty selection
            if [[ -z "${NEW_TERMINAL}" ]]; then
                return
            fi
            # Check if input is vaild executable file
            if [[ ! $(command -v "$NEW_TERMINAL") ]]; then
                notify-send -a 'i3 Terminal' -u normal 'Terminal not found' "${NEW_TERMINAL} is not an executable command" --icon="$ICON"
                return
            fi
            # Set new terminal as default
            # Replace only the first `set $terminal` line; refuse if there is none
            if ! grep -qE '^set \$terminal( |$)' "${I3_CONFIG}" 2> /dev/null; then
                notify-send -a 'i3 Terminal' -u critical 'Default terminal not changed' \
                    "No 'set \$terminal' line found in ${I3_CONFIG}" --icon="$ICON"
                return 1
            fi
            TMP_CONFIG=$(mktemp) || return 1
            NEW_TERMINAL="$NEW_TERMINAL" awk '!done && /^set \$terminal( |$)/ { print "set $terminal " ENVIRON["NEW_TERMINAL"]; done = 1; next } { print }' \
                "${I3_CONFIG}" > "$TMP_CONFIG" && cat "$TMP_CONFIG" > "${I3_CONFIG}"
            RC=$?
            rm -f "$TMP_CONFIG"
            (( RC == 0 )) || return 1
            # Reload configuration
            i3-msg reload >/dev/null || return 1
            # Notification
            notify-send -a 'i3 Terminal' -u low 'Default terminal changed' "$NEW_TERMINAL" --icon="$ICON"
            ;;
        "attach_to_tmux_session")
            attach_to_tmux_session $2 $3
            ;;
        "attach_to_selected_tmux_session")
            PROMPT="Attatch to TMUX session"
            if [[ $2 == 'tiling' ]]; then
                PROMPT="${PROMPT} [TILING]"
            else
                PROMPT="${PROMPT} [FLOATING]"
            fi
            SESSION=$(tmux list-sessions | \
                rofi -dmenu -config "$HOME/.config/rofi/config_singlecol.rasi" \
                -p "${PROMPT}" -i -auto-select | awk -F: '{print $1}')
            if [[ -z "${SESSION}" ]]; then
                return
            fi
            attach_to_tmux_session ${SESSION} $2
            ;;
        "close_terminal_and_capture_tmux_cmd")
            # Get window ID and name
            FOCUS_XPROP_WD_ID=$(xprop -root | grep -E '_NET_ACTIVE_WINDOW\b' | awk '{print $NF}' | awk 'NR==1')
            FOCUS_WD_NAME=$(xprop -id ${FOCUS_XPROP_WD_ID} | grep 'WM_NAME(STRING)')
            FOCUS_WD_ID=$(xdotool getwindowfocus)
            # Kill previously focused terminal with tmux session
            i3-msg "[id=${FOCUS_WD_ID}] kill"
            # If tmux session is on the focused terminal
            TMUX_SESSION_NAME=$(echo ${FOCUS_WD_NAME} | cut -d= -f2 |  cut -d\" -f2 | cut -d' ' -f2 | cut -d\| -f2)
            tmux list-sessions -F '#S' | grep -q -x -E "$TMUX_SESSION_NAME"
            # Get attached TMUX session name
            if [ $? -eq 0 ]; then
                CAPTURED_CMD="tmux a -t ${TMUX_SESSION_NAME}"
            else
                CAPTURED_CMD=$(echo ${FOCUS_WD_NAME} | cut -d= -f2 |  cut -d\" -f2)
            fi
            printf '%s' "$CAPTURED_CMD" | xclip -selection clipboard
            notify-send -a 'i3 Terminal' -u low 'Command copied to clipboard' "$CAPTURED_CMD" --icon="$ICON"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

terminal_operation $@
