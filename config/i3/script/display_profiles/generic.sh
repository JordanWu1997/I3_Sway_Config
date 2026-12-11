#!/usr/bin/env bash
# Last-resort auto layout for unfamiliar outputs. Never turn off a connected
# external display; enable newly connected ones to the right of active outputs.

PROFILE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$PROFILE_DIR/common.sh"

internal=$(profile_internal_output)

extend_new_outputs() {
    local state anchor output
    state=$(xrandr --query) || return 1
    anchor=$(awk '$2 == "connected" && match($0, /[0-9]+x[0-9]+\+[0-9]+\+[0-9]+/) {
        split(substr($0, RSTART, RLENGTH), g, /[x+]/)
        if (anchor == "" || g[1] + g[3] > right) { right = g[1] + g[3]; anchor = $1 }
    } END { print anchor }' <<< "$state")
    while read -r output; do
        if [[ -n $anchor ]]; then
            xrandr --output "$output" --auto --right-of "$anchor" || return 1
        else
            xrandr --output "$output" --auto --primary || return 1
        fi
        anchor=$output
    done < <(awk '$2 == "connected" && $0 !~ /[0-9]+x[0-9]+\+[0-9]+\+[0-9]+/ { print $1 }' <<< "$state")
}

case ${1:-} in
    match) exit 0 ;;
    apply)
        # Give the laptop panel a moment to reappear after a RandR event. If it
        # stays disconnected, use the connected external outputs below.
        if [[ -n $internal ]] && ! profile_connected "$internal"; then
            for ((attempt=0; attempt<5; attempt++)); do
                sleep 0.2
                profile_refresh || exit 1
                profile_connected "$internal" && break
            done
        fi
        # Drop unplugged outputs first, so new ones are not placed next to them
        profile_stale_outputs_off
        if (( ${#PROFILE_STALE_ARGS[@]} )); then
            xrandr "${PROFILE_STALE_ARGS[@]}" || exit 1
            profile_refresh || exit 1
        fi
        if [[ -n $internal ]] && profile_connected "$internal"; then
            mapfile -t externals < <(profile_connected_externals "$internal")
            if (( ${#externals[@]} == 0 )); then
                xrandr --output "$internal" --auto --preferred --primary --pos 0x0 --rotate normal --scale 1x1
            elif (( ${#externals[@]} == 1 )); then
                xrandr --output "$internal" --auto --output "${externals[0]}" --auto --primary --right-of "$internal"
            else
                xrandr --output "$internal" --auto && extend_new_outputs
            fi
        else
            # Keep a visible primary if possible; otherwise activate the first connected output.
            primary=$(awk '$2 == "connected" && $3 == "primary" { print $1; exit }' <<< "$XRANDR_QUERY")
            [[ -n $primary ]] || primary=$(awk '$2 == "connected" { print $1; exit }' <<< "$XRANDR_QUERY")
            [[ -n $primary ]] || { printf 'No connected outputs\n' >&2; exit 1; }
            xrandr --output "$primary" --auto --primary && extend_new_outputs
        fi
        ;;
    *) printf 'Usage: %s {match|apply}\n' "$0" >&2; exit 2 ;;
esac
