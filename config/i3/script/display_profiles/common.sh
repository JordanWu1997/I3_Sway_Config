#!/usr/bin/env bash
# Shared checks for the location profiles. Keep connector names in the profiles.

XRANDR_QUERY=$(xrandr --query) || exit 1

profile_refresh() {
    XRANDR_QUERY=$(xrandr --query)
}

profile_internal_output() {
    awk '$1 ~ /^eDP-?[0-9]+$/ && $2 ~ /^(connected|disconnected)$/ { print $1; exit }' <<< "$XRANDR_QUERY"
}

profile_connected_externals() {
    awk -v internal="$1" '$2 == "connected" && $1 != internal { print $1 }' <<< "$XRANDR_QUERY"
}

profile_connected() {
    awk -v output="$1" '$1 == output && $2 == "connected" { found=1 } END { exit !found }' <<< "$XRANDR_QUERY"
}

# Auto selection only uses a profile when its complete connector set is present.
# Explicit profile selection may still turn off additional connected outputs.
profile_exactly_connected() {
    local output wanted
    local -a connected=()
    mapfile -t connected < <(awk '$2 == "connected" { print $1 }' <<< "$XRANDR_QUERY")
    (( ${#connected[@]} == $# )) || return 1
    for output in "${connected[@]}"; do
        for wanted in "$@"; do
            [[ $output == "$wanted" ]] && continue 2
        done
        return 1
    done
}

# XRandR reports physical width/height in the connected output's header.
# Match both connector and size so a second HDMI desk is not mistaken for home.
profile_physical_size_is() {
    local output=$1 expected=$2
    awk -v output="$output" -v expected="$expected" '
        $1 == output && $2 == "connected" {
            for (i = 3; i <= NF - 2; i++) {
                if ($i ~ /^[0-9]+mm$/ && $(i+1) == "x" && $(i+2) ~ /^[0-9]+mm$/) {
                    size = $i "x" $(i+2)
                    exit
                }
            }
        }
        END { exit !(size == expected) }
    ' <<< "$XRANDR_QUERY"
}

profile_mode_available() {
    awk -v output="$1" -v mode="$2" '
        $1 == output && $2 == "connected" { inside=1; next }
        inside && $2 ~ /^(connected|disconnected)$/ { exit }
        inside && $1 == mode { found=1 }
        END { exit !found }
    ' <<< "$(xrandr --query)"
}

# Register a custom mode only when an output does not already advertise it.
profile_ensure_mode() {
    local output=$1 mode=$2
    shift 2
    profile_mode_available "$output" "$mode" && return 0
    xrandr --newmode "$mode" "$@" 2>/dev/null || true
    xrandr --addmode "$output" "$mode" || return 1
    profile_mode_available "$output" "$mode"
}

profile_require() {
    local output
    for output in "$@"; do
        profile_connected "$output" || {
            printf 'Display profile requires connected output %s\n' "$output" >&2
            return 1
        }
    done
}

profile_require_modes() {
    local output mode
    while (( $# )); do
        output=$1 mode=$2
        shift 2
        profile_mode_available "$output" "$mode" || {
            printf '%s does not offer mode %s\n' "$output" "$mode" >&2
            return 1
        }
    done
}

# Outputs that were unplugged but still hold a place in the layout
# (`HDMI-1 disconnected 1920x1080+1920+0`); i3 keeps workspaces on them.
profile_stale_outputs() {
    awk '$2 == "disconnected" && $0 ~ /[0-9]+x[0-9]+[+-][0-9]+[+-][0-9]+/ { print $1 }' <<< "$XRANDR_QUERY"
}

profile_stale_outputs_off() {
    local output
    PROFILE_STALE_ARGS=()
    while read -r output; do
        [[ -n $output ]] && PROFILE_STALE_ARGS+=(--output "$output" --off)
    done < <(profile_stale_outputs)
}

profile_other_outputs_off() {
    local output keep
    PROFILE_OFF_ARGS=()
    while read -r output; do
        [[ -n $output ]] || continue
        for keep in "$@"; do
            [[ $output == "$keep" ]] && continue 2
        done
        PROFILE_OFF_ARGS+=(--output "$output" --off)
    done < <(awk '$2 == "connected" { print $1 }' <<< "$XRANDR_QUERY"; profile_stale_outputs)
}
