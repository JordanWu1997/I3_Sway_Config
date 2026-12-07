#!/usr/bin/env bash
# Work layout. Edit connector names and modes here when the work dock changes.
# DP-3 is optional for the manually selected two-screen work layout.

PROFILE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$PROFILE_DIR/common.sh"

LAPTOP=eDP-1
PORTRAIT=HDMI-1
DESK=DP-3

case ${1:-} in
    match)
        profile_exactly_connected "$LAPTOP" "$PORTRAIT" "$DESK"
        ;;
    apply)
        profile_require "$LAPTOP" "$PORTRAIT" || exit 1
        if profile_connected "$DESK"; then
            profile_require_modes "$LAPTOP" 1368x768 "$PORTRAIT" 1920x1080 "$DESK" 1920x1080 || exit 1
            profile_other_outputs_off "$LAPTOP" "$PORTRAIT" "$DESK"
            xrandr \
                --output "$LAPTOP" --mode 1368x768 --pos 0x1152 --rotate normal \
                --output "$PORTRAIT" --mode 1920x1080 --pos 3288x0 --rotate left \
                --output "$DESK" --primary --mode 1920x1080 --pos 1368x420 --rotate normal \
                "${PROFILE_OFF_ARGS[@]}"
        else
            profile_require_modes "$LAPTOP" 1600x900 "$PORTRAIT" 1920x1080 || exit 1
            profile_other_outputs_off "$LAPTOP" "$PORTRAIT"
            xrandr \
                --output "$LAPTOP" --primary --mode 1600x900 --pos 1080x1020 --rotate normal \
                --output "$PORTRAIT" --mode 1920x1080 --pos 0x0 --rotate left \
                "${PROFILE_OFF_ARGS[@]}"
        fi
        ;;
    *) printf 'Usage: %s {match|apply}\n' "$0" >&2; exit 2 ;;
esac
