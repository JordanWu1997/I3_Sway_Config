#!/usr/bin/env bash
# Known three-output desktop. Edit connector names and geometry here.

PROFILE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$PROFILE_DIR/common.sh"

LEFT=DP-1
MIDDLE=DP-2
RIGHT=HDMI-0

case ${1:-} in
    match) profile_exactly_connected "$LEFT" "$MIDDLE" "$RIGHT" ;;
    apply)
        profile_require "$LEFT" "$MIDDLE" "$RIGHT" || exit 1
        profile_require_modes "$LEFT" 1920x1080 "$MIDDLE" 1920x1200 "$RIGHT" 1920x1080 || exit 1
        profile_stale_outputs_off
        xrandr \
            --output "$LEFT" --mode 1920x1080 --pos 0x840 --rotate inverted --brightness 0.9 --primary \
            --output "$MIDDLE" --mode 1920x1200 --scale 0.8x0.8 --pos 0x1920 --rotate normal --brightness 1.0 \
            --output "$RIGHT" --mode 1920x1080 --scale-from 1536x864 --pos 1920x0 --rotate right --brightness 0.9 \
            "${PROFILE_STALE_ARGS[@]}"
        ;;
    *) printf 'Usage: %s {match|apply}\n' "$0" >&2; exit 2 ;;
esac
