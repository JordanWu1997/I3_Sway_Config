#!/usr/bin/env bash

# ICON
ICON="$HOME/.config/i3/share/64x64/monitor.png"
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

display_run () {
    local description=$1 status
    shift
    if "$@"; then
        DISPLAY_CHANGED=1
        notify-send -a "i3 Displays" -u low "Set Display" "$description" --icon="$ICON" || true
    else
        status=$?
        notify-send -a "i3 Displays" -u critical "Display change failed" "$description" --icon="$ICON" || true
        return "$status"
    fi
}

# Keep at least one visible output when a manual command turns a display off.
# Recheck immediately before changing it; the startup snapshot may be stale.
display_off () {
    local output=$1 state active_count target_active
    state=$(xrandr --query) || {
        notify-send -a 'i3 Displays' -u critical 'Display change failed' \
            'Could not check active displays; no output was disabled' --icon="$ICON" || true
        return 1
    }
    read -r active_count target_active < <(awk -v target="$output" '
        $2 == "connected" && $0 ~ /[0-9]+x[0-9]+[+-][0-9]+[+-][0-9]+/ {
            count++
            if ($1 == target) selected=1
        }
        END { print count+0, selected+0 }
    ' <<< "$state")
    if (( target_active && active_count <= 1 )); then
        notify-send -a 'i3 Displays' -u critical 'Display left on' \
            "$output is the only active display" --icon="$ICON" || true
        return 1
    fi
    display_run "$output disabled" xrandr --output "$output" --off
}

# Read one XRandR snapshot so connector names and connection states agree.
XRANDR_QUERY=$(xrandr --query) || {
    notify-send -a "i3 Displays" -u critical "Display change failed" "Could not read display outputs" --icon="$ICON" || true
    exit 1
}
eDP1=$(awk '$1 ~ /^eDP-?[0-9]+$/ && $2 ~ /^(connected|disconnected)$/ {print $1; exit}' <<< "$XRANDR_QUERY")
[[ -n "$eDP1" ]] || eDP1=eDP-1
HDMI1=$(awk '$1 ~ /^HDMI-?1$/ && $2 ~ /^(connected|disconnected)$/ {print $1; exit}' <<< "$XRANDR_QUERY")
[[ -n "$HDMI1" ]] || { [[ "$eDP1" == eDP1 ]] && HDMI1=HDMI1 || HDMI1=HDMI-1; }

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_display_operator.sh [options] [conky]"
    echo "  i3_display_operator.sh profile NAME [conky]"
    echo ""
    echo "OPTIONS"
    echo "  [eDP1]"
    echo "      [eDP1_default]: activate HDMI1 in default mode"
    echo "      [eDP1_auto]: activate eDP1"
    echo "      [eDP1_1440x810_60]: activate eDP1 in shrink mode (1440x810_60)"
    echo "      [eDP1_1368x768_60]: activate eDP1 in shrink mode (1368x768_60)"
    echo "      [eDP1_primary]: set eDP1 as primary display"
    echo "      [eDP1_off]: deactivate eDP1"
    echo "  [HDMI1]"
    echo "      [HDMI1_auto]: activate HDMI1"
    echo "      [HDMI1_default]: activate HDMI1 in default mode"
    echo "      [HDMI1_1912x960_60]: activate HDMI1 in shrink mode (1912x960_60)"
    echo "      [HDMI1_1920x1200_50]: activate HDMI1 in extended mode (1920x1200_50)"
    echo "      [HDMI1_primary]: set HDMI1 as primary display"
    echo "      [HDMI1_off]: deactivate HDMI1"
    echo "  [Combination]"
    echo "      [eDP1_HDMI1_joint]: activate eDP1 and HDMI1 in joint mode (eDP1+HDMI1)"
    echo "      [HDMI1_eDP1_joint]: activate eDP1 and HDMI1 in joint mode (HDMI1+eDP1)"
    echo "      [eDP1_HDMI1_mirror]: activate eDP1 and HDMi1 in mirror mode"
    echo "  [Preset/Auto]"
    echo "      [auto]: select the first matching profile from display_profiles/auto.list"
    echo "      [profile NAME]: apply a named profile manually"
    echo "      [select_profile]: choose a profile from auto.list in Rofi"
    echo "      [auto_in_office]: apply the work profile"
    echo "      [auto_at_home]: apply the home profile"
    echo "  [Interactive Selection]"
    echo "      [select_display_position]: select display position (top-left)"
    echo "      [select_display_mode]: select display mode"
    echo "      [select_display_as_primary]: select display as primary display"
    echo "      [select_display_orientation]: select display orientation"
    echo "      [select_display_scale]: select display scale"
    echo "      [show_display_layout]: show display layout"
    echo ""
    echo "CONKY"
    echo "  [enable]: show conky after changing"
    echo "  [disable]: do not show conky after changing"
}

# Reload conky after monitor display is set
reload_conky () {
    # Reload conky
    killall conky; sleep 1
    i3-msg -- exec --no-startup-id "conky -c $HOME/.config/conky/conky_config_bindkey"
    i3-msg -- exec --no-startup-id "conky -c $HOME/.config/conky/conky_config_system"
}

reload_misc () {
    # Reload wallpaper
    feh --bg-fill "$HOME/.config/i3/share/default_wallpaper"
    # Reload compositor
    "$I3_SCRIPT/i3_picom_operator.sh" default
}

HDMI1_1912x960_60 () {
    # Create new mode
    xrandr --newmode "1912x960_60.00"  152.20  1912 2024 2232 2552  960 961 964 994  -HSync +Vsync
    # Add new mode to HDMI1
    xrandr --addmode "${HDMI1}" "1912x960_60.00"
}

HDMI1_1920x1200_50 () {
    # Create new mode
    xrandr --newmode "1920x1200_50.00"  158.08  1920 2032 2240 2560  1200 1201 1204 1235  -HSync +Vsync
    # Add new mode to HDMI1
    xrandr --addmode "${HDMI1}" "1920x1200_50.00"
}

eDP1_1440x810_60 () {
    # Create new mode
    xrandr --newmode "1440x810_60.00"  95.04  1440 1512 1664 1888  810 811 814 839  -HSync +Vsync
    # Add new mode to eDP1
    xrandr --addmode "${eDP1}" "1440x810_60.00"
}

# Profiles implement `match` and `apply`; their auto order is in auto.list.
# Add a script and one list entry to support a new automatic layout.
apply_profile () {
    local name=$1 context=${2:-manual} profile status
    [[ $name =~ ^[a-z][a-z0-9_]*$ ]] || {
        printf 'Invalid display profile: %s\n' "$name" >&2
        return 2
    }
    profile="$SCRIPT_DIR/display_profiles/$name.sh"
    [[ -x $profile ]] || {
        printf 'Missing display profile: %s\n' "$profile" >&2
        return 1
    }
    if "$profile" apply; then
        DISPLAY_CHANGED=1
        PROFILE_APPLIED=1
        notify-send -a 'i3 Displays' -u low "Display profile: $name" \
            'Applied · auto layout remains on for monitor connection changes' --icon="$ICON" || true
    else
        status=$?
        if [[ $context != auto ]]; then
            notify-send -a 'i3 Displays' -u critical "Display profile failed: $name" \
                'The layout could not be applied' --icon="$ICON" || true
        fi
        return "$status"
    fi
}

auto_profile () {
    local name profile list="$SCRIPT_DIR/display_profiles/auto.list"
    [[ -r $list ]] || { printf 'Missing display profile list: %s\n' "$list" >&2; return 1; }
    while IFS= read -r name || [[ -n $name ]]; do
        [[ -n $name && $name != \#* ]] || continue
        [[ $name =~ ^[a-z][a-z0-9_]*$ ]] || {
            printf 'Invalid profile name in %s: %s\n' "$list" "$name" >&2
            return 1
        }
        profile="$SCRIPT_DIR/display_profiles/$name.sh"
        if [[ ! -x $profile ]]; then
            printf 'Missing display profile: %s\n' "$profile" >&2
            continue
        fi
        if "$profile" match; then
            apply_profile "$name" auto && return 0
        fi
    done < "$list"
    printf 'No display profile could be applied\n' >&2
    notify-send -a 'i3 Displays' -u critical 'Display profile failed' \
        'No automatic layout could be applied' --icon="$ICON" || true
    return 1
}

select_profile () {
    local name list="$SCRIPT_DIR/display_profiles/auto.list"
    [[ -r $list ]] || { printf 'Missing display profile list: %s\n' "$list" >&2; return 1; }
    name=$(awk '/^[a-z][a-z0-9_]*$/ { print }' "$list" |
        rofi -dmenu -i -no-custom -p 'Display profile' \
            -mesg 'Apply now · auto selection runs on the next monitor connection change') || return 10
    [[ -n $name ]] || return 10
    apply_profile "$name"
}

# Keep output selection predictable: one connected output is selected silently,
# while two or more outputs require an explicit choice. Every following prompt
# names the target so the skipped step is still visible to the user.
choose_connected_display () {
    local operation=$1 selected
    local -a displays=()
    mapfile -t displays < <(awk '$2 == "connected" {print $1}' <<< "$XRANDR_QUERY")
    if (( ${#displays[@]} == 0 )); then
        notify-send -a "i3 Displays" -u critical "Display change failed" "No connected outputs" --icon="$ICON" || true
        return 1
    fi
    DISPLAY_AUTO_SELECTED=no
    if (( ${#displays[@]} == 1 )); then
        SELECTED_DISPLAY=${displays[0]}
        DISPLAY_AUTO_SELECTED=yes
        return 0
    fi
    selected=$(printf '%s\n' "${displays[@]}" |
        rofi -dmenu -i -no-custom -p "$operation · Select output") || return 1
    [[ -n $selected ]] || return 1
    SELECTED_DISPLAY=$selected
}

display_target_hint () {
    if [[ $DISPLAY_AUTO_SELECTED == yes ]]; then
        printf 'Only connected output: %s' "$SELECTED_DISPLAY"
    else
        printf 'Target output: %s' "$SELECTED_DISPLAY"
    fi
}

# An active output has a geometry token such as 1920x1080+0+0.
active_output_geometry () {
    awk -v output="$1" '
        $1 == output && $2 == "connected" {
            for (i = 3; i <= NF; i++) {
                if ($i ~ /^[0-9]+x[0-9]+[+-][0-9]+[+-][0-9]+$/) {
                    print $i
                    exit
                }
            }
        }
    ' <<< "$XRANDR_QUERY"
}

# Preserve simple arithmetic in custom coordinates, but reject other bc input.
evaluate_coordinate () {
    local value
    [[ $1 =~ ^[[:space:]0-9+*/().-]+$ && $1 =~ [0-9] ]] || return 1
    value=$(printf 'scale=2; %s\n' "$1" | bc -l 2>/dev/null) || return 1
    [[ $value =~ ^[-+]?([0-9]+([.][0-9]*)?|[.][0-9]+)$ ]] || return 1
    printf '%.0f\n' "$value"
}

select_display_mode () {
    local selected_mode
    local -a modes=()
    choose_connected_display 'Resolution' || return 1
    mapfile -t modes < <(awk -v output="$SELECTED_DISPLAY" '
        $1 == output && $2 == "connected" {in_output = 1; next}
        in_output && $2 ~ /^(connected|disconnected)$/ {exit}
        in_output && $1 ~ /^[0-9]+x[0-9]+/ {print $1}
    ' <<< "$XRANDR_QUERY")
    if (( ${#modes[@]} == 0 )); then
        notify-send -a "i3 Displays" -u critical "Display change failed" "No modes for $SELECTED_DISPLAY" --icon="$ICON" || true
        return 1
    fi
    selected_mode=$(printf '%s\n' "${modes[@]}" 'off' |
        rofi -dmenu -i -no-custom -p "Resolution · $SELECTED_DISPLAY" \
            -mesg "$(display_target_hint)") || return 1
    [[ -n $selected_mode ]] || return 1
    if [[ $selected_mode == off ]]; then
        display_off "$SELECTED_DISPLAY"
    else
        display_run "$SELECTED_DISPLAY set to $selected_mode" xrandr --output "$SELECTED_DISPLAY" --mode "$selected_mode"
    fi
}

select_display_position () {
    local geometry current_position choice index reference direction input_pos x_expr y_expr pos_x pos_y
    local -a rows=() directions=() references=() active_displays=()
    choose_connected_display 'Position' || return 1
    geometry=$(active_output_geometry "$SELECTED_DISPLAY")
    if [[ ! $geometry =~ ^([0-9]+)x([0-9]+)([+-][0-9]+)([+-][0-9]+)$ ]]; then
        notify-send -a "i3 Displays" -u critical "Display change failed" "Enable $SELECTED_DISPLAY before moving it" --icon="$ICON" || true
        return 1
    fi
    current_position="${BASH_REMATCH[3]},${BASH_REMATCH[4]}"
    rows=("Keep current ($current_position)" 'Custom X,Y')
    directions=('keep' 'custom')
    references=('' '')
    mapfile -t active_displays < <(awk '$2 == "connected" {print $1}' <<< "$XRANDR_QUERY")
    for reference in "${active_displays[@]}"; do
        [[ $reference == "$SELECTED_DISPLAY" ]] && continue
        [[ -n $(active_output_geometry "$reference") ]] || continue
        rows+=("Right of $reference" "Left of $reference" "Above $reference" "Below $reference")
        directions+=(right-of left-of above below)
        references+=("$reference" "$reference" "$reference" "$reference")
    done
    choice=$(printf '%s\n' "${rows[@]}" |
        rofi -dmenu -i -no-custom -format i -p "Position · $SELECTED_DISPLAY" \
            -mesg "$(display_target_hint) · Current: $current_position") || return 0
    [[ $choice =~ ^[0-9]+$ && $choice -lt ${#directions[@]} ]] || return 1
    index=$choice
    direction=${directions[index]}
    case $direction in
        keep) return 0 ;;
        custom)
            input_pos=$(rofi -dmenu -p "Position · $SELECTED_DISPLAY (X,Y)" \
                -mesg "Current: $current_position · Example: 1920,0 · Esc: cancel" </dev/null) || return 0
            [[ -n $input_pos ]] || return 0
            [[ $input_pos == *,* && ${input_pos#*,} != *,* ]] || {
                notify-send -a "i3 Displays" -u critical "Display change failed" "Enter two coordinates as X,Y" --icon="$ICON" || true
                return 1
            }
            x_expr=${input_pos%%,*}
            y_expr=${input_pos#*,}
            pos_x=$(evaluate_coordinate "$x_expr") && pos_y=$(evaluate_coordinate "$y_expr") || {
                notify-send -a "i3 Displays" -u critical "Display change failed" "Invalid position: $input_pos" --icon="$ICON" || true
                return 1
            }
            display_run "$SELECTED_DISPLAY moved to ${pos_x}x${pos_y}" \
                xrandr --output "$SELECTED_DISPLAY" --pos "${pos_x}x${pos_y}"
            ;;
        *)
            display_run "$SELECTED_DISPLAY placed $direction ${references[index]}" \
                xrandr --output "$SELECTED_DISPLAY" "--$direction" "${references[index]}"
            ;;
    esac
}

select_display_as_primary () {
    choose_connected_display 'Primary' || return 1
    display_run "$SELECTED_DISPLAY is primary" xrandr --output "$SELECTED_DISPLAY" --primary
}

select_display_scale () {
    local selected_scale
    choose_connected_display 'Scale' || return 1
    selected_scale=$(rofi -dmenu -p "Scale · $SELECTED_DISPLAY" \
        -mesg "$(display_target_hint) · Enter a positive value, e.g. 1 or 1.25" </dev/null) || return 0
    [[ -n $selected_scale ]] || return 0
    if [[ ! $selected_scale =~ ^([0-9]+([.][0-9]+)?|[.][0-9]+)$ ]] ||
        ! awk -v value="$selected_scale" 'BEGIN {exit !(value > 0)}'; then
        notify-send -a "i3 Displays" -u critical "Display change failed" "Scale must be a positive number" --icon="$ICON" || true
        return 1
    fi
    display_run "$SELECTED_DISPLAY scaled to $selected_scale" \
        xrandr --output "$SELECTED_DISPLAY" --scale "${selected_scale}x${selected_scale}"
}

select_display_orientation () {
    local orientation
    choose_connected_display 'Orientation' || return 1
    orientation=$(printf '%s\n' normal left right inverted |
        rofi -dmenu -i -no-custom -p "Orientation · $SELECTED_DISPLAY" \
            -mesg "$(display_target_hint)") || return 0
    [[ -n $orientation ]] || return 0
    display_run "$SELECTED_DISPLAY rotated $orientation" \
        xrandr --output "$SELECTED_DISPLAY" --rotate "$orientation"
}


select_input_to_output () {
    # Select INPUT device
    # Filter for pointer devices to avoid mapping keyboards
    INPUT_LINES=$(xinput list | grep 'pointer' | grep 'id=')
    SELECTED_INPUT_LINE=$(echo "${INPUT_LINES}" | rofi -dmenu -i -p '[MAPPING] Select INPUT device')
    if [[ -z "${SELECTED_INPUT_LINE}" ]]; then
        # Early stop
        echo "[ERROR] NO INPUT is selected. Exiting ..."
        return
    fi
    # Extract ID from the selected line
    INPUT_ID=$(echo "${SELECTED_INPUT_LINE}" | sed -n 's/.*id=\([0-9]*\).*/\1/p')
    if [[ -z "${INPUT_ID}" ]]; then
        echo "[ERROR] Could not parse INPUT ID. Exiting ..."
        return
    fi
    # Select OUTPUT display; a single connected output is chosen automatically.
    choose_connected_display 'Map pointer' || return 1
    # Execute mapping
    display_run "Input ID ${INPUT_ID} mapped to ${SELECTED_DISPLAY}" xinput map-to-output "${INPUT_ID}" "${SELECTED_DISPLAY}"
}


display_operation () {
    case $1 in
        # Combination of HDMI1, eDP1
        "eDP1_HDMI1_joint")
            display_run "eDP1-HDMI1 joint mode activated" xrandr --output "${eDP1}" --auto --output "${HDMI1}" --auto --primary --right-of "${eDP1}"
            ;;
        "eDP1_HDMI1_mirror")
            display_run "eDP1-HDMI1 mirror mode activated" xrandr --output "${eDP1}" --auto --output "${HDMI1}" --auto --primary --same-as "${eDP1}"
            ;;
        "HDMI1_eDP1_joint")
            display_run "HDMI1-eDP1 joint mode activated" xrandr --output "${eDP1}" --auto --output "${HDMI1}" --auto --primary --left-of "${eDP1}"
            ;;
        # HDMI1
        "HDMI1_auto")
            display_run "${HDMI1} activated (auto)" xrandr --output "${HDMI1}" --auto
            ;;
        "HDMI1_off")
            display_off "$HDMI1"
            ;;
        "HDMI1_1912x960_60")
            HDMI1_1912x960_60
            display_run "${HDMI1} set to 1912x960_60.00" xrandr --output "${HDMI1}" --mode "1912x960_60.00"
            ;;
        "HDMI1_1920x1200_50")
            HDMI1_1920x1200_50
            display_run "${HDMI1} set to 1920x1200_50.00" xrandr --output "${HDMI1}" --mode "1920x1200_50.00"
            ;;
        "HDMI1_default")
            display_run "${HDMI1} set to 1920x1080" xrandr --output "${HDMI1}" --mode "1920x1080"
            ;;
        "HDMI1_primary")
            display_run "${HDMI1} is primary" xrandr --output "${HDMI1}" --primary
            ;;
        # eDP1
        "eDP1_auto")
            display_run "${eDP1} activated (auto)" xrandr --output "${eDP1}" --auto
            ;;
        "eDP1_off")
            display_off "$eDP1"
            ;;
        "eDP1_1440x810_60")
            eDP1_1440x810_60
            display_run "${eDP1} set to 1440x810_60.00" xrandr --output "${eDP1}" --mode "1440x810_60.00"
            ;;
        "eDP1_1368x768_60")
            display_run "${eDP1} set to 1368x768" xrandr --output "${eDP1}" --mode "1368x768"
            ;;
        "eDP1_default")
            display_run "${eDP1} set to 1920x1080" xrandr --output "${eDP1}" --mode "1920x1080"
            ;;
        "eDP1_primary")
            display_run "${eDP1} is primary" xrandr --output "${eDP1}" --primary
            ;;
        # Interactive selection
        "select_display_position")
            select_display_position
            ;;
        "select_display_mode")
            select_display_mode
            ;;
        "select_display_as_primary")
            select_display_as_primary
            ;;
        "select_display_orientation")
            select_display_orientation
            ;;
        "select_display_scale")
            select_display_scale
            ;;
        "select_input_to_output")
            select_input_to_output
            ;;
        "show_display_layout")
            local layout
            layout=$(xrandr --listmonitors) || return 1
            notify-send -a "i3 Displays" -u low "Display Mode" "$layout" --icon="${ICON}"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit 2
    esac
}

# Main
main () {
    local conky=${2:-disable} status
    DISPLAY_CHANGED=0
    PROFILE_APPLIED=0

    # Automatically setup display
    case $1 in
        "auto")
            auto_profile || return $?
            ;;
        "auto_in_office")
            apply_profile work || return $?
            ;;
        "auto_at_home")
            apply_profile home || return $?
            ;;
        "profile")
            conky=${3:-disable}
            apply_profile "${2:-}" || return $?
            ;;
        "select_profile")
            select_profile || {
                status=$?
                [[ $status == 10 ]] && return 0
                return "$status"
            }
            ;;
        *)
            display_operation "$1" || return $?
    esac

    # A selected profile stays until the next connection change, when the
    # watcher reruns auto selection. Other manual display edits still pause it.
    if [[ $PROFILE_APPLIED == 1 ]]; then
        "$SCRIPT_DIR/i3_display_automode.sh" arm || return $?
    elif [[ $DISPLAY_CHANGED == 1 && $1 != select_input_to_output ]]; then
        "$SCRIPT_DIR/i3_display_automode.sh" manual || return $?
    fi

    # Reload conky
    [[ $conky == enable && $DISPLAY_CHANGED == 1 ]] && reload_conky

    # Miscellaneous: only after the layout changed (a cancelled prompt or an
    # input mapping leaves the wallpaper and compositor alone)
    if [[ $DISPLAY_CHANGED == 1 && $1 != select_input_to_output ]]; then
        sleep 1; reload_misc
    fi
}

# Main
main "$@"
