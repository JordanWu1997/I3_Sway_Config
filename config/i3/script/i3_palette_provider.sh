#!/usr/bin/env bash
# Palette adapter. Other generators can replace the wal branches here while
# keeping the cache contract used by i3, dunst, conky, vis, and rofi.
set -u

cache_dir="$HOME/.cache/wal"
template_dir="$HOME/.config/i3/theme/templates"

case ${1:-} in
    wallpaper9|wallpaper16)
        mode=$1 image=${2:-}
        shift 2
        [[ -f $image ]] || { printf 'Wallpaper is missing: %s\n' "$image" >&2; exit 1; }
        if [[ $mode == wallpaper9 ]]; then
            wal --nine -i "$image" "$@"
        else
            wal -i "$image" "$@"
        fi ;;
    builtin)
        [[ $# == 2 ]] || exit 2
        wal --theme "$2" -s -t ;;
    template)
        [[ $# == 2 && -d $template_dir/$2 ]] || { printf 'Template is missing: %s\n' "${2:-}" >&2; exit 1; }
        files=(colors colors.sh colors.Xresources colors.json colors-kitty.conf colors-rofi-dark.rasi)
        for file in "${files[@]}"; do
            [[ -r $template_dir/$2/$file ]] || { printf 'Template file is missing: %s/%s\n' "$2" "$file" >&2; exit 1; }
        done
        mkdir -p -- "$cache_dir" || exit 1
        for file in "${files[@]}"; do
            cp -- "$template_dir/$2/$file" "$cache_dir/$file" || exit 1
        done
        xrdb -merge "$cache_dir/colors.Xresources" ;;
    legacy-template)
        [[ -r $cache_dir/colors.Xresources ]] || { printf 'Saved template colors are missing from %s\n' "$cache_dir" >&2; exit 1; }
        xrdb -merge "$cache_dir/colors.Xresources" ;;
    clear)
        [[ $# == 1 ]] || exit 2
        rm -rf -- "$cache_dir" ;;
    *) printf 'Unknown palette source: %s\n' "${1:-}" >&2; exit 2 ;;
esac
