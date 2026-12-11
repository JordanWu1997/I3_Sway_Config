#!/usr/bin/env bash

# Rofi configuration
ROFI_SELECTOR_CONFIG="$HOME/.config/rofi/config_i3mark.rasi"
# Mark input list for rofi
ROFI_AUTOMARK_INPUT_TEXT="$HOME/.config/rofi/i3_automark_list.txt"

mark_rofi () {
    local output_width window_width window_height window_size menu_width=640 monitor=-2

    # Keep the grid within the focused output on narrow displays.
    output_width=$(i3-msg -t get_workspaces 2>/dev/null |
        jq -r '.[] | select(.focused) | .rect.width' 2>/dev/null)
    if [[ $output_width =~ ^[0-9]+$ ]] && (( output_width > 48 && output_width - 48 < menu_width )); then
        menu_width=$((output_width - 48))
    fi

    # Use the focused display when the menu cannot fit over the focused window.
    window_size=$(i3-msg -t get_tree 2>/dev/null |
        jq -r 'first(.. | objects | select(.focused? == true and .rect? != null) | .rect | "\(.width) \(.height)") // empty' 2>/dev/null)
    read -r window_width window_height <<< "$window_size"
    if [[ ! $window_width =~ ^[0-9]+$ || ! $window_height =~ ^[0-9]+$ ]] ||
        (( window_width < menu_width || window_height < 240 )); then
        monitor=-4
    fi

    rofi -monitor "$monitor" "$@" -theme-str "window { width: ${menu_width}px; }"
}

snapshot_focused_border () {
    i3-msg -t get_tree | jq -er '
        first(.. | objects | select(.focused? == true and .window? != null))
        | [.id, .border, .current_border_width] | @tsv
    '
}

snapshot_marked_borders () {
    i3-msg -t get_tree | jq -er '
        [.. | objects | select(.window? != null and ((.marks? // []) | length > 0))
         | [.id, .border, .current_border_width] | @tsv] | join("\n")
    '
}

restore_window_border () {
    local id style width
    IFS=$'\t' read -r id style width <<< "$1"
    [[ $id =~ ^[0-9]+$ && $style =~ ^(normal|pixel|none)$ && $width =~ ^[0-9]+$ ]] || return 1
    if [[ $style == none ]]; then
        i3-msg -q "[con_id=$id] border none" >/dev/null
    else
        i3-msg -q "[con_id=$id] border $style $width" >/dev/null
    fi
}

restore_marked_borders () {
    local border
    while IFS= read -r border; do
        [[ -n $border ]] && restore_window_border "$border"
    done <<< "$1"
}

# Hide only the originally focused window's border while the fullscreen mark
# chooser is open. Restore it even on Escape or a failed Rofi invocation.
borderless_mark_rofi () (
    local border id
    border=$(snapshot_focused_border) || return 1
    IFS=$'\t' read -r id _ <<< "$border"

    trap 'restore_window_border "$border"' EXIT
    i3-msg -q "[con_id=$id] border pixel 0" >/dev/null || return 1
    mark_rofi "$@"
)

with_mark_titlebars () (
    local borders border id width
    borders=$(snapshot_marked_borders) || return 1
    width=$(awk '$1 == "set" && $2 == "$default_border_width" {print $3; exit}' "$HOME/.config/i3/config")
    [[ $width =~ ^[0-9]+$ ]] || return 1
    trap 'restore_marked_borders "$borders"' EXIT
    while IFS= read -r border; do
        [[ -n $border ]] || continue
        IFS=$'\t' read -r id _ <<< "$border"
        i3-msg -q "[con_id=$id] border normal $width" >/dev/null || return 1
    done <<< "$borders"
    mark_operation "$@"
)
# Automark marks
#ALL_AUTOMARK_LIST=(\
    #1 2 3 4 5 6 7 8 9 0 \
    #q w e r t y u i o p \
    #a s d f g h j k l \
    #z x c v b n m)
readarray -t ALL_AUTOMARK_LIST < "$HOME/.config/i3/share/i3_automark_list.txt"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_mark_operator.sh [operations] [input/selector] [titlebar]"
    echo ""
    echo "OPERATIONS"
    echo "  [mark]: add mark to window"
    echo "  [unmark]: unmark existing mark"
    echo "  [unmark_all]: unmark all existing marks"
    echo "  [unmark_all_automark]: unmark all automarked marks"
    echo "  [unmark_all_automark_and_remark]: unmark all automarked marks and re-automark"
    echo "  [goto]: go to marked window"
    echo "  [swap]: swap with marked window"
    echo "  [show_then_goto]: show all marks and go to marked window"
    echo "  [show_then_swap]: show all marks and swap with marked window"
    echo ""
    echo "INPUT/SELECTOR"
    echo "  [i3]: use i3-input as input/selector"
    echo "  [rofi]: use rofi as input/selector"
    echo "  [none]: do not use input/selector"
    echo ""
    echo "TITLEBAR"
    echo "  [title_on]: show window title bar when selecting"
    echo "  [title_off]: do not show winow title bar when selecting"
}

# i3 criteria matching exactly one mark. con_mark is a regex, so [con_mark="a"] would
# also match a mark "ab"; anchor it and escape regex characters. Accepts the mark with
# or without the surrounding quotes the show_then_* lists keep.
mark_criteria () {
    local mark=$1
    mark=${mark#\"}; mark=${mark%\"}
    mark=$(sed 's/[][\.|$(){}?+*^]/\\&/g' <<< "$mark")
    printf '[con_mark="^%s$"]' "$mark"
}

# Operation for i3 vim-style mark
mark_operation () {
    case $1 in
        # Show all marked window, modified from
        # -- https://github.com/EllaTheCat/dopamine-2020/blob/master/i3scripts/i3-list-windows
        "show")
            i3-msg -t get_tree | jq '.. | objects | .name,.marks' | \
                command grep -B1 -A1 '[[]' | tr -d \\n\[ | sed 's/--/\n/g' | \
                command grep -v 'null' | awk -F '  ' '{print $2, $1}' | \
                mark_rofi -dmenu -sort -select -p 'Show [Mark]'
            ;;
        # Mark current window
        "mark")
            if [ $2 == "i3" ]; then
                i3-input -F "mark --add %s" -l 1 -P "Mark: "
            elif [ $2 == "rofi" ]; then
                mark_mark=$(mark_rofi -dmenu -config "${ROFI_SELECTOR_CONFIG}" -p 'Mark')
                if [[ -z ${mark_mark} ]]; then
                    return
                fi
                i3-msg "mark --add ${mark_mark}"
            else
                i3-input -F "mark --add %s" -l 1 -P "Mark: "
            fi
            ;;
        # Unmark current window
        "unmark")
            if [ $2 == "i3" ]; then
                i3-input -F "unmark %s" -l 1 -P "Mark: "
            elif [ $2 == "rofi" ]; then
                mark_mark=$(mark_rofi -dmenu -config "${ROFI_SELECTOR_CONFIG}" -p 'Unmark')
                if [[ ! -z ${mark_mark} ]]; then
                    i3-msg unmark ${mark_mark}
                fi
            else
                i3-input -F "unmark %s" -l 1 -P "Unmark: "
            fi
            ;;
        # Unmark all marks
        "unmark_all")
            i3-msg unmark
            ;;
        # Unmark all automark marks
        "unmark_all_automark")
            for mark in ${ALL_AUTOMARK_LIST[@]}; do
                i3-msg unmark ${mark}
            done
            ;;
        "unmark_all_automark_and_remark")
            for mark in ${ALL_AUTOMARK_LIST[@]}; do
                i3-msg unmark ${mark}
            done
            python3 $I3_SCRIPT/i3_automark.py
            ;;
        # Goto mark window
        "goto")
            if [ $2 == "i3" ]; then
                i3-input -F "[con_mark=\"^%s$\"] focus" -l 1 -P "Goto Window [Mark]: "
            elif [ $2 == "rofi" ]; then
                mark_mark=$(mark_rofi -dmenu -config "${ROFI_SELECTOR_CONFIG}" \
                    -select -input "${ROFI_AUTOMARK_INPUT_TEXT}" \
                    -p 'Goto Window [Mark]')
                if [[ -z ${mark_mark} ]]; then
                    return
                fi
                i3-msg "$(mark_criteria "$mark_mark") focus"

            fi
            ;;
        "show_then_goto")
            mark_title="$(i3-msg -t get_tree | jq '.. | objects | .name,.marks' | \
                command grep -x '^\[$' -A1 -B1 | command grep -vx '^\[$' | tr -d '\n' | \
                sed 's/\"\,/\"/g' | sed 's/--/\n/g' | awk -F '  ' '{print $2,$1}' | \
                borderless_mark_rofi -dmenu -sort -auto-select -p 'Goto Window [Mark]')"
            mark_mark=$(echo $mark_title | awk '{print $1}' | cut -d',' -f1)
            if [[ -z ${mark_mark} ]]; then
                return
            fi
            i3-msg "$(mark_criteria "$mark_mark") focus"
            ;;
        # Swap current window to mark window but remain focus
        "swap")
            if [ $2 == "i3" ]; then
                # Keep focus stay in current container
                if [ $3 == "stay" ]; then
                    i3-input -F "swap container with mark %s, [con_mark=\"^%s$\"] focus" -l 1 -P "Swap with Window [Mark]: "
                else
                    i3-input -F "swap container with mark %s" -l 1 -P "Swap with Window [Mark]: "
                fi
            elif [ $2 == "rofi" ]; then
                mark_title="$(mark_rofi -dmenu -config "${ROFI_SELECTOR_CONFIG}" -select \
                    -input "${ROFI_AUTOMARK_INPUT_TEXT}" -p 'Swap with Window [Mark]')"
                mark_mark=$(echo $mark_title | awk '{print $1}' | cut -d',' -f1)
                if [[ -z ${mark_mark} ]]; then
                    return
                fi
                # Keep focus stay in current container
                if [ $3 == "stay" ]; then
                    i3-msg "swap container with mark $mark_mark, $(mark_criteria "$mark_mark") focus"
                else
                    i3-msg "swap container with mark $mark_mark"
                fi
            fi
            ;;
        "show_then_swap")
            mark_title="$(i3-msg -t get_tree | jq '.. | objects | .name,.marks' | \
                command grep -x '^\[$' -A1 -B1 | command grep -vx '^\[$' | tr -d '\n' | \
                sed 's/\"\,/\"/g' | sed 's/--/\n/g' | awk -F '  ' '{print $2,$1}' | \
                borderless_mark_rofi -dmenu -sort -auto-select -p 'Swap with Window [Mark]')"
            mark_mark=$(echo $mark_title | awk '{print $1}' | cut -d',' -f1)
            if [[ -z ${mark_mark} ]]; then
                return
            fi
            # Keep focus stay in current container
            if [ $3 == "stay" ]; then
                i3-msg "swap container with mark $mark_mark, $(mark_criteria "$mark_mark") focus"
            else
                i3-msg "swap container with mark $mark_mark"
            fi
            ;;
        # Print usage
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
if [[ ${4:-} == title_on ]]; then
    with_mark_titlebars "$1" "$2" "$3"
else
    mark_operation "$1" "$2" "$3"
fi
