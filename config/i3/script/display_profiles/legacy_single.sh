#!/usr/bin/env bash
# Existing one-external layouts, identified by reported physical dimensions.
# Unknown monitors are handled by generic.sh instead.

PROFILE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$PROFILE_DIR/common.sh"

LAPTOP=$(profile_internal_output)
mapfile -t EXTERNALS < <(profile_connected_externals "$LAPTOP")
EXTERNAL=${EXTERNALS[0]:-}

legacy_size() {
    local size
    for size in 520mmx290mm 600mmx340mm 0mmx0mm; do
        profile_physical_size_is "$EXTERNAL" "$size" && { printf '%s\n' "$size"; return 0; }
    done
    return 1
}

case ${1:-} in
    match)
        [[ -n $LAPTOP && -n $EXTERNAL && ${#EXTERNALS[@]} == 1 ]] &&
            profile_connected "$LAPTOP" && legacy_size >/dev/null
        ;;
    apply)
        [[ -n $LAPTOP && -n $EXTERNAL && ${#EXTERNALS[@]} == 1 ]] || exit 1
        profile_require "$LAPTOP" "$EXTERNAL" || exit 1
        size=$(legacy_size) || exit 1
        case $size in
            520mmx290mm)
                profile_require_modes "$EXTERNAL" 1920x1080 || exit 1
                xrandr --output "$EXTERNAL" --mode 1920x1080 --primary \
                    --output "$LAPTOP" --auto --left-of "$EXTERNAL"
                ;;
            600mmx340mm|0mmx0mm)
                profile_ensure_mode "$EXTERNAL" 1920x1200_50.00 \
                    158.08 1920 2032 2240 2560 1200 1201 1204 1235 -HSync +Vsync || exit 1
                profile_ensure_mode "$LAPTOP" 1440x810_60.00 \
                    95.04 1440 1512 1664 1888 810 811 814 839 -HSync +Vsync || exit 1
                if [[ $size == 600mmx340mm ]]; then
                    xrandr --output "$LAPTOP" --mode 1440x810_60.00 --pos 0x270 --rotate normal \
                        --output "$EXTERNAL" --mode 1920x1200_50.00 --pos 1440x0 --rotate normal --primary
                else
                    xrandr --output "$EXTERNAL" --mode 1920x1200_50.00 --pos 1440x0 --rotate normal --primary \
                        --output "$LAPTOP" --mode 1440x810_60.00 --pos 0x390 --rotate normal
                fi
                ;;
        esac
        ;;
    *) printf 'Usage: %s {match|apply}\n' "$0" >&2; exit 2 ;;
esac
