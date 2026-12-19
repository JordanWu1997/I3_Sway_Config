#!/usr/bin/env bash
# Install selectable local templates from pywal's bundled dark and light themes.
set -euo pipefail

theme_dir=${1:-$HOME/.config/i3/theme}
file_templates=${2:-$(dirname -- "${BASH_SOURCE[0]}")/color_files}
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
[[ -d $file_templates ]] || { printf 'Theme file templates are missing: %s\n' "$file_templates" >&2; exit 1; }

"$script_dir/copy_wal_templates.sh" "$theme_dir"

generated=0
for palette in "$theme_dir"/templates/*/*_colors; do
    [[ -f $palette ]] || continue
    directory=${palette%/*}
    complete=1
    for file in colors colors.sh colors.Xresources colors.json colors-kitty.conf colors-rofi-dark.rasi; do
        [[ -f $directory/$file ]] || complete=0
    done
    (( complete )) && continue
    "$script_dir/generate_color_files_for_template.sh" "$palette" "$file_templates" 16 no
    (( generated += 1 ))
done
printf 'Generated %d selectable local theme templates in %s\n' "$generated" "$theme_dir/templates"
