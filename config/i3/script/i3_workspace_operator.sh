#!/usr/bin/env bash

# Rofi selector configuration
ROFI_SELECTOR_CONFIG="$HOME/.config/rofi/config_i3workspace.rasi"

# Workspace list
WS_NAME_LIST="$HOME/.config/i3/share/i3_workspace_name_list.txt"

# Set workspace list to workspace array
readarray -t WS_ARRAY < "$WS_NAME_LIST"

# Maximal number of workspaces
MAX_NUM_WS=${#WS_ARRAY[@]}

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_workspace_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [rename_current]: rename current workspace"
    echo "  [kill_current]: confirm, save, and close windows in current workspace"
    echo "  [goto]: goto selected workspace"
    echo "  [goto_with_input]: goto input workspace"
    echo "  [bring]: bring selected workspace to current output display and focus it"
    echo "  [move_container]: move current window and focus to selected workspace"
    echo "  [move_container_not_focus]: move current window but not focus to selected workspace"
    echo "  [move_container_with_input]: move current window and focus to input workspace"
    echo "  [move_container_to_output]: move current window and focus to input output"
    echo "  [move_workspace_and_focus]: move workspace and focus to output display"
    echo "  [swap]: swap current workspace with selected workspace"
    echo "  [kill]: confirm, save, and close windows in selected workspace"
    echo "  [save_current]: save layout in current workspace"
    echo "  [restore_current]: restore layout in current workspace"
    echo "  [save]: save layout in selected workspace"
    echo "  [restore]: restore layout in selected workspace"
    echo "  [swap_with_input]: swap current workspace with input name"
    echo "  [swap_with_index]: swap current workspace with index (1 to the number of names in the workspace list)"
    echo "  [swap_next]: swap current workspace with next workspace"
    echo "  [swap_prev]: swap current workspace with previous workspace"
    echo "  [save_all]: save layout in all open workspaces"
    echo "  [restore_all]: restore layout in all workspaces"
}

workspace_next_WS_NUM () {
    if (( $1 == ${MAX_NUM_WS} )); then
        NEXT_WS_NUM=1
    else
        NEXT_WS_NUM=$(( $1 + 1 ))
    fi
}

workspace_prev_WS_NUM () {
    if (( $1 == 1 )); then
        PREV_WS_NUM=${MAX_NUM_WS}
    else
        PREV_WS_NUM=$(( $1 - 1 ))
    fi
}

# Show the mode bar while choosing a workspace, then restore its prior state.
workspace_rofi () {
    local previous_state rofi_status
    previous_state=$(i3-msg -t get_bar_config bar_mode 2>/dev/null |
        jq -er '.hidden_state | select(. == "show" or . == "hide")' 2>/dev/null) || previous_state=
    if [[ $previous_state == hide ]]; then
        i3-msg 'bar hidden_state show bar_mode' >/dev/null || true
    fi
    rofi "$@"
    rofi_status=$?
    if [[ $previous_state == hide ]]; then
        i3-msg 'bar hidden_state hide bar_mode' >/dev/null || true
    fi
    return "$rofi_status"
}

confirm_workspace_close () {
    local workspace=$1 choice
    choice=$(printf '%s\n' 'Cancel' 'Save layout and close all windows' |
        workspace_rofi -dmenu -no-custom -selected-row 0 \
            -p "Close windows in $workspace?" \
            -mesg 'All windows in this workspace will close; the saved layout can be restored') || return 1
    [[ $choice == 'Save layout and close all windows' ]]
}

# Report a save/restore result: notify_layout ACTION WORKSPACE STATUS
notify_layout () {
    local icon="$HOME/.config/i3/share/64x64/notification.png"
    if [[ $3 == 0 ]]; then
        notify-send -a 'i3 Workspace' -u low "Layout ${1}d" "$2" --icon="$icon"
    else
        notify-send -a 'i3 Workspace' -u critical "Layout not ${1}d" "$2" --icon="$icon"
    fi
}

save_and_close_focused_workspace () {
    if ! i3-resurrect save; then
        notify-send -a 'i3 Workspace' -u critical 'Workspace not closed' \
            'Could not save the workspace layout' \
            --icon="$HOME/.config/i3/share/64x64/notification.png"
        return 1
    fi
    i3-msg [workspace='__focused__'] kill
}

workspace_operation () {
    local original_ws
    case $1 in
        # For current workspace
        "rename_current")
            WS=$(rofi -dmenu -line 0 -p "New Workspace Name")
            [[ -n $WS ]] && i3-msg "rename workspace to \"$WS\""
            ;;
        "kill_current")
            WS=$(i3-msg -t get_workspaces | jq -er '.[] | select(.focused) | .name') || return 1
            confirm_workspace_close "$WS" || return 0
            save_and_close_focused_workspace
            ;;
        "save_current")
            WS=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .name')
            i3-resurrect save
            notify_layout save "$WS" $?
            ;;
        "restore_current")
            WS=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .name')
            i3-resurrect restore
            notify_layout restore "$WS" $?
            ;;
        # For selected workspace
        "goto")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Go to WS")
            if [[ ! -z ${WS} ]]; then
                i3-msg "workspace \"$WS\""
            fi
            ;;
        "bring")
            # Read the output first: switching to the workspace may move focus to another display
            OUTPUT=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .output')
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Bring WS here")
            if [[ -n ${WS} ]]; then
                i3-msg "workspace \"$WS\"; move workspace to output \"$OUTPUT\""
            fi
            ;;
        "goto_with_input")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -p "Go to WS")
            if [[ ! -z ${WS} ]]; then
                i3-msg "workspace \"$WS\""
            fi
            ;;
        "move_container_not_focus")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Move WD to WS")
            if [[ ! -z ${WS} ]]; then
                i3-msg "move container to workspace \"$WS\""
            fi
            ;;
        "move_container")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Move WD and focus to")
            if [[ ! -z ${WS} ]]; then
                i3-msg "move container to workspace \"$WS\""
                i3-msg "workspace \"$WS\""
            fi
            ;;
        "move_container_with_input")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -p "Move WD and focus to")
            if [[ ! -z ${WS} ]]; then
                i3-msg "move container to workspace \"$WS\""
                i3-msg "workspace \"$WS\""
            fi
            ;;
        "move_container_to_output")
            i3-msg move container to output $2; sleep 0.1
            i3-msg focus output $2
            ;;
        "move_workspace_and_focus")
            # Load current workspace
            CURRENT_WS_NAME=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .name')
            sleep 0.05
            i3-msg move workspace to output $2; sleep 0.1
            i3-msg "workspace \"$CURRENT_WS_NAME\""
            ;;
        "swap")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Swap with WS")
            if [[ ! -z ${WS} ]]; then
                i3-workspace-swap -d "$WS"
            fi
            ;;
        "kill")
            WS=$(i3-msg -t get_workspaces | jq -r '.[].name' |
                workspace_rofi -dmenu -i -no-custom -config "$ROFI_SELECTOR_CONFIG" \
                    -p "Close workspace") || return 0
            [[ -n $WS ]] || return 0
            confirm_workspace_close "$WS" || return 0
            original_ws=$(i3-msg -t get_workspaces | jq -er '.[] | select(.focused) | .name') || return 1
            if [[ $WS != "$original_ws" ]]; then
                i3-msg "workspace \"$WS\"" >/dev/null || return 1
            fi
            if ! save_and_close_focused_workspace; then
                [[ $WS == "$original_ws" ]] || i3-msg "workspace \"$original_ws\"" >/dev/null
                return 1
            fi
            [[ $WS == "$original_ws" ]] || i3-msg "workspace \"$original_ws\"" >/dev/null
            ;;
        "save")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Save WS")
            if [[ ! -z ${WS} ]]; then
                i3-resurrect save -w "$WS"
                notify_layout save "$WS" $?
            fi
            ;;
        "restore")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -input ${WS_NAME_LIST} -p "Restore WS")
            if [[ ! -z ${WS} ]]; then
                i3-resurrect restore -w "$WS"
                notify_layout restore "$WS" $?
            fi
            ;;
        "swap_with_input")
            WS=$(workspace_rofi -dmenu -i -config ${ROFI_SELECTOR_CONFIG} -p "Swap with WS")
            if [[ ! -z ${WS} ]]; then
                i3-workspace-swap -d "$WS"
            fi
            ;;
        "swap_with_index")
            if [[ $2 =~ ^[0-9]+$ ]] && (( $2 >= 1 && $2 <= MAX_NUM_WS )); then
                INDEX=$(( $2 - 1 ))
                i3-workspace-swap -d "${WS_ARRAY[${INDEX}]}"
            else
                echo
                echo Input index $2 is out of range.
                echo Minimal availble index: 1
                echo Maximal availble index: $(( ${MAX_NUM_WS} ))
                exit
            fi
            ;;
        "swap_next")
            # Load current workspace
            CURRENT_WS_NUM=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .num')
            workspace_next_WS_NUM $CURRENT_WS_NUM
            NEXT_WS_NAME="${WS_ARRAY[$(( ${NEXT_WS_NUM} - 1 ))]}"
            i3-workspace-swap -d "$NEXT_WS_NAME"
            ;;
        "swap_prev")
            # Load current workspace
            CURRENT_WS_NUM=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .num')
            workspace_prev_WS_NUM $CURRENT_WS_NUM
            PREV_WS_NAME="${WS_ARRAY[$((${PREV_WS_NUM} - 1))]}"
            i3-workspace-swap -d "$PREV_WS_NAME"
            ;;
        # For all workspaces
        "save_all")
            # Loop open workspaces only, so layouts saved for closed ones are kept
            failed=()
            while IFS= read -r WS; do
                i3-resurrect save -w "$WS" || failed+=("$WS")
            done < <(i3-msg -t get_workspaces | jq -r '.[].name')
            if (( ${#failed[@]} )); then
                notify_layout save "Failed: ${failed[*]}" 1
            else
                notify_layout save "All open workspaces" 0
            fi
            ;;
        "restore_all")
            # Loop all defined workspaces
            failed=()
            for WS in "${WS_ARRAY[@]}"; do
                i3-resurrect restore -w "$WS" || failed+=("$WS")
            done
            if (( ${#failed[@]} )); then
                notify_layout restore "Failed: ${failed[*]}" 1
            else
                notify_layout restore "All saved workspaces" 0
            fi
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
workspace_operation "$1" "$2"
