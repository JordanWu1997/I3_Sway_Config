#!/usr/bin/env bash
# Home layout. Edit the connector names, mode and positions here.

PROFILE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$PROFILE_DIR/common.sh"

LAPTOP=eDP-1
MONITOR=HDMI-1
HOME_MODE=1920x1200_50.00
# From the old ACER 27-inch rule in i3_display_operator.sh. Change this to
# `xrandr --query`'s physical size for your home monitor if it differs.
HOME_MONITOR_SIZE=600mmx340mm

case ${1:-} in
    match)
        profile_exactly_connected "$LAPTOP" "$MONITOR" &&
            profile_physical_size_is "$MONITOR" "$HOME_MONITOR_SIZE"
        ;;
    apply)
        profile_require "$LAPTOP" "$MONITOR" || exit 1
        profile_require_modes "$LAPTOP" 1368x768 || exit 1
        if ! profile_mode_available "$MONITOR" "$HOME_MODE"; then
            xrandr --newmode "$HOME_MODE" 158.08 1920 2032 2240 2560 1200 1201 1204 1235 -HSync +Vsync 2>/dev/null || true
            xrandr --addmode "$MONITOR" "$HOME_MODE" || exit 1
        fi
        profile_require_modes "$MONITOR" "$HOME_MODE" || exit 1
        profile_other_outputs_off "$LAPTOP" "$MONITOR"
        xrandr \
            --output "$LAPTOP" --mode 1368x768 --pos 1920x432 --rotate normal \
            --output "$MONITOR" --primary --mode "$HOME_MODE" --pos 0x0 --rotate normal \
            "${PROFILE_OFF_ARGS[@]}"
        ;;
    *) printf 'Usage: %s {match|apply}\n' "$0" >&2; exit 2 ;;
esac
