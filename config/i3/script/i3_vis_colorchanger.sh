#!/usr/bin/env bash
# Render Vis colors from the active palette and refresh running Vis instances.
set -euo pipefail

palette="$HOME/.cache/wal/colors.sh"
output="$HOME/.config/vis/colors/wal"
[[ -r $palette ]] || { printf 'Palette is missing: %s\n' "$palette" >&2; exit 1; }

# Pywal's colors.sh defines color0..color15 for the active palette.
source "$palette"
mkdir -p -- "${output%/*}"
printf '%s\n' "$color1" "$color2" "$color3" "$color4" "$color5" "$color6" \
    "$color7" "$color8" "$color9" "$color10" "$color11" "$color12" > "$output"

# A palette update should still succeed when Vis is not running.
if pgrep -u "$(id -u)" -x vis >/dev/null 2>&1; then
    pkill -u "$(id -u)" -USR1 -x vis
fi
