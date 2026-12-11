#!/usr/bin/env bash

THEME_TEMPLATE_DIR="$HOME/.config/i3/theme/templates"
WAL_DIR="$HOME/.cache/wal"
FILE_NAME_LIST=( \
    colors \
    colors.sh \
    colors.Xresources \
    colors.json \
    colors-kitty.conf \
    colors-rofi-dark.rasi \
)
ICON="$HOME/.config/i3/share/64x64/paint_palette.png"

show_available_theme_templates () {
    echo Available Templates:
    for THEME in $(command ls -D ${THEME_TEMPLATE_DIR}/); do
        echo "  $THEME"
    done
}

verify_input_template () {
    if [[ ! $(command ls -D ${THEME_TEMPLATE_DIR/}) =~ $1 ]]; then
        show_available_theme_templates
        false
    else
        true
    fi
}

replace_all_wal_color_files () {
    # Replace Files
    for file in ${FILE_NAME_LIST[@]}; do
        echo "${THEME_TEMPLATE_DIR}/$1/${file}"
        command cp "${THEME_TEMPLATE_DIR}/$1/${file}" "${WAL_DIR}/" || return 1
    done
}

reload_after_replacement () {
    # Reload Xresources
    xrdb -load ~/.Xresources || return 1
    # Reload i3
    i3-msg reload >/dev/null || return 1
}

# Main
if [ -z $1 ]; then
    THEME=$(command ls -D ${THEME_TEMPLATE_DIR}/ | rofi -dmenu -i -p "Theme Templates")
    # Cancelled: exit 130 (not 0) so callers such as
    # `i3_wal_operator.sh disable_wal_and_apply_template` stop instead of going on
    if [[ -z ${THEME} ]]; then
        exit 130
    fi
    if replace_all_wal_color_files "$THEME" && reload_after_replacement; then
        notify-send -a 'i3 Theme' -u low 'Theme applied' "$THEME" --icon="$ICON"
    else
        notify-send -a 'i3 Theme' -u critical 'Theme change failed' "$THEME" --icon="$ICON"
        exit 1
    fi
else
    if verify_input_template $1; then
        if replace_all_wal_color_files "$1" && reload_after_replacement; then
            notify-send -a 'i3 Theme' -u low 'Theme applied' "$1" --icon="$ICON"
        else
            notify-send -a 'i3 Theme' -u critical 'Theme change failed' "$1" --icon="$ICON"
            exit 1
        fi
    fi
fi
