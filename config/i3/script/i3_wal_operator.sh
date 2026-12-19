#!/usr/bin/env bash
# Theme mode controller; palette generation lives in i3_palette_provider.sh.
set -u
set -o pipefail
script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
state="$script_dir/i3_theme_state.sh"
provider="$script_dir/i3_palette_provider.sh"
icon="$HOME/.config/i3/share/64x64/paint_palette.png"

notify() { notify-send -a 'i3 Theme' -u "$1" "$2" "$3" --icon="$icon" || true; }
fail() { printf '%s\n' "$1" >&2; notify critical 'Theme change failed' "$1"; exit 1; }

current_wallpaper() {
    local image
    image=$(sed -n "2s/.*'\([^']*\)'.*/\1/p" "$HOME/.fehbg" 2>/dev/null)
    [[ -f $image ]] || return 1
    printf '%s\n' "$image"
}

pick_builtin() {
    command -v wal >/dev/null || { printf 'pywal is not installed\n' >&2; return 1; }
    local choices choice
    choices=$(wal --theme | sed $'s/\033\[[0-9;]*m//g' | awk '
        /^Dark Themes:/ { show=1; next }
        /^Extra:/ { show=0 }
        show && /^ - / { sub(/^ - /, ""); sub(/ \(last used\)$/, ""); print }
    ') || return 1
    [[ -n $choices ]] || { printf 'pywal returned no built-in themes\n' >&2; return 1; }
    choice=$(printf '%s\n' "$choices" | rofi -dmenu -i -p 'Pywal built-in palette') || return 130
    [[ -n $choice ]] || return 130
    grep -Fxq -- "$choice" <<< "$choices" || { printf 'Select a palette from the list\n' >&2; return 1; }
    printf '%s\n' "$choice"
}

apply_local_template() {
    local name=$1
    "$state" validate template "$name" || fail 'Invalid local template name'
    "$provider" template "$name" || fail "Could not apply local template: $name"
    "$state" save template "$name" || fail 'Template applied, but startup choice could not be saved'
    message="Local template: $name. Current wallpaper kept; startup uses the default wallpaper."
}

operation=${1:-}
(( $# )) && shift
reload_all=0
if [[ ${1:-} == --reload-all ]]; then
    reload_all=1
    shift
fi
case $operation in
    enable_9_color_wal|enable_16_color_wal)
        mode=wal9; source=wallpaper9; colors='9 colors'
        if [[ $operation == enable_16_color_wal ]]; then mode=wal16; source=wallpaper16; colors='16 colors'; fi
        "$state" validate "$mode" "$@" || fail 'Unsupported wallpaper palette option'
        image=$(current_wallpaper) || fail 'Current wallpaper is unavailable; set it with feh first'
        "$provider" "$source" "$image" "$@" || fail 'Could not generate the wallpaper palette with pywal'
        "$state" save "$mode" "$@" || fail 'Palette applied, but startup choice could not be saved'
        message="Wallpaper palette: $colors from ${image##*/}. Startup uses the default wallpaper."
        [[ $# -gt 0 ]] && message="$message Options: $*"
        ;;
    choose_builtin)
        name=$(pick_builtin); result=$?
        (( result == 130 )) && exit 0
        (( result == 0 )) || fail 'Could not list pywal built-in palettes'
        "$state" validate builtin "$name" || fail 'Invalid built-in palette name'
        "$provider" builtin "$name" || fail "Could not apply pywal palette: $name"
        "$state" save builtin "$name" || fail 'Palette applied, but startup choice could not be saved'
        message="Pywal built-in palette: $name. Current wallpaper kept; startup uses the default wallpaper."
        ;;
    disable_wal_and_apply_template)
        [[ -d $HOME/.config/i3/theme/templates ]] || fail 'No local templates found; generate templates first'
        name=$("$script_dir/i3_apply_template_theme.sh" --select); result=$?
        (( result == 130 )) && exit 0
        (( result == 0 )) || fail 'Could not select a local template'
        apply_local_template "$name"
        ;;
    apply_template)
        (( $# == 1 )) || fail 'Specify one local template name'
        apply_local_template "$1"
        ;;
    disable_wal)
        [[ -r $HOME/.Xresources ]] && xrdb -load "$HOME/.Xresources" || fail 'Could not restore base Xresources'
        "$provider" clear || fail 'Could not clear the generated palette cache'
        "$state" save feh || fail 'Could not save wallpaper-only theme choice'
        message='Wallpaper only. Startup uses the default wallpaper.'
        ;;
    status) "$state" status; exit $? ;;
    show_status)
        status_text=$("$state" status) || fail 'Saved theme state is invalid'
        notify low 'Current theme' "$status_text"
        exit 0 ;;
    *) printf 'Usage: %s {enable_9_color_wal|enable_16_color_wal|choose_builtin|disable_wal_and_apply_template|apply_template NAME|disable_wal|status|show_status} [--reload-all]\n' "$0" >&2; exit 2 ;;
esac

i3-msg -q reload >/dev/null || fail 'Theme selected, but i3 could not reload'
if (( reload_all )); then
    "$script_dir/i3_reload_operator.sh" all || fail 'Theme applied, but one or more app reloads failed'
    message="$message Conky, i3bar, dunst, zathura, and vis refreshed."
fi
notify low 'Theme changed' "$message"
