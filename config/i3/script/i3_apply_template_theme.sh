#!/usr/bin/env bash
# Local template picker. The palette provider applies the selected template.
set -u
template_dir="$HOME/.config/i3/theme/templates"
script_dir="$(dirname -- "${BASH_SOURCE[0]}")"

select_template() {
    [[ -d $template_dir ]] || { printf 'No local templates at %s\n' "$template_dir" >&2; return 1; }
    local choices name
    choices=$(find "$template_dir" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | grep -E '^[[:alnum:]_.-]+$' | sort)
    [[ -n $choices ]] || { printf 'No local templates at %s\n' "$template_dir" >&2; return 1; }
    name=$(printf '%s\n' "$choices" | rofi -dmenu -i -p 'Local theme template') || return 130
    [[ -n $name ]] || return 130
    grep -Fxq -- "$name" <<< "$choices" || return 1
    printf '%s\n' "$name"
}

if [[ ${1:-} == --select ]]; then
    [[ $# == 1 ]] || exit 2
    select_template
else
    if (( $# )); then
        [[ $# == 1 ]] || exit 2
        name=$1
    else
        name=$(select_template) || exit $?
    fi
    "$script_dir/i3_theme_state.sh" validate template "$name" || exit 2
    "$script_dir/i3_palette_provider.sh" template "$name" || exit 1
    "$script_dir/i3_theme_state.sh" save template "$name" || exit 1
    i3-msg -q reload >/dev/null || exit 1
    notify-send -a 'i3 Theme' -u low 'Theme changed' "Local template: $name. Startup uses the default wallpaper." || true
fi
