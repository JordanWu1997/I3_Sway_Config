#!/usr/bin/env bash
# vim: set fileencoding=utf-8
# Persist and query the idle-inhibitor audio/bypass mode (mic | media | off).
# Default is "mic" (fullscreen + active microphone input; plain playback still locks).

set -u
set -o pipefail
umask 077

state_file="${IDLE_INHIBIT_STATE_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/i3/idle-inhibit-mode}"
icon="$HOME/.config/i3/share/64x64/lock.png"
default_mode="mic"

valid_mode() {
    case ${1:-} in
        mic|media|off) return 0 ;;
        *) return 1 ;;
    esac
}

get_mode() {
    local mode=""
    if [[ -r $state_file ]]; then
        read -r mode < "$state_file" 2>/dev/null || mode=""
    fi
    if valid_mode "$mode"; then
        printf '%s\n' "$mode"
    else
        printf '%s\n' "$default_mode"
    fi
}

mode_description() {
    case $1 in
        mic)   printf 'fullscreen + active microphone (default)' ;;
        media) printf 'fullscreen + active microphone + media playback' ;;
        off)   printf 'disabled (always lock on idle unless Caffeine is on)' ;;
    esac
}

set_mode() {
    local mode=${1:-} tmp
    if ! valid_mode "$mode"; then
        printf 'Invalid idle inhibitor mode: %s (expected: mic | media | off)\n' "$mode" >&2
        return 2
    fi
    mkdir -p -- "${state_file%/*}" || return 1
    tmp=$(mktemp "${state_file}.XXXXXX") || return 1
    printf '%s\n' "$mode" > "$tmp" && mv -f -- "$tmp" "$state_file" || {
        rm -f -- "$tmp"
        return 1
    }
    notify-send -a 'Idle Inhibitor' -u low "Idle bypass: $mode" \
        "$(mode_description "$mode")" --icon="$icon" 2>/dev/null || true
}

# A running (not paused) recording from a real input. ".monitor" sources only
# listen to what is playing (e.g. cava), so they do not count.
in_call() {
    local monitors
    monitors=$(pactl list short sources 2>/dev/null | awk '$2 ~ /\.monitor$/ {print $1}')
    pactl list source-outputs 2>/dev/null | awk -v monitors=" $(echo "$monitors") " '
        /^Source Output #/   { source = "" }
        /^[ \t]+Source: /    { source = $2 }
        /^[ \t]+Corked: no/ && index(monitors, " " source " ") == 0 { found = 1 }
        END { exit !found }'
}

# A running (not paused) audio playback stream.
in_media() {
    pactl list sink-inputs 2>/dev/null | awk '
        /^[ \t]+Corked: no/ { found = 1; exit }
        END { exit !found }'
}

audio_active() {
    local mode=${1:-$(get_mode)}
    case $mode in
        off)   return 1 ;;
        mic)   in_call ;;
        media) in_call || in_media ;;
        *)     in_call ;;
    esac
}

notify_status() {
    local mode mic_state="idle" media_state="idle"
    mode=$(get_mode)
    in_call && mic_state="active"
    in_media && media_state="active"
    notify-send -a 'Idle Inhibitor' -u low "Idle bypass: $mode" \
        "$(mode_description "$mode")"$'\n'"Microphone: $mic_state · Media playback: $media_state" \
        --icon="$icon" 2>/dev/null || true
}

case ${1:-get} in
    get)           get_mode ;;
    set)           set_mode "${2:-}" ;;
    in_call)       in_call ;;
    in_media)      in_media ;;
    audio_active)  audio_active "${2:-}" ;;
    status)        mode=$(get_mode); printf '%s (%s)\n' "$mode" "$(mode_description "$mode")" ;;
    notify_status) notify_status ;;
    *)
        printf 'Usage: %s [get|set <mic|media|off>|in_call|in_media|audio_active [mode]|status|notify_status]\n' "$0" >&2
        exit 2 ;;
esac
