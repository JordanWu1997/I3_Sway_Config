#!/usr/bin/env bash

COL_WAL=$(awk '$0~/Startup-Wal/{print NR + 1; exit}' ~/.config/i3/config)
ICON="$HOME/.config/i3/share/64x64/paint_palette.png"

# Parse input arguments
OPERATION=$1
shift
WAL_OPTIONS=$@
WAL_OPTIONS_ESCAPE=$(echo $WAL_OPTIONS | sed 's/\-/\\\-/g')

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_wal_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [enable_16_color_wal]: enable pywal and startup pywal in 16-color template"
    echo "  [enable_9_color_wal]: enable pywal and startup pywal in 9-color template"
    echo "  [disable_wal]: disable pywal and startup pywal"
    echo "  [disable_wal_and_apply_template]: disable startup pywal and apply theme template"
}

wal_operation () {
    # The startup wallpaper line is the one after the "Startup-Wal" marker; never
    # run the sed edits below without it (an empty line number edits every line)
    if [[ ! $COL_WAL =~ ^[0-9]+$ || $(grep -c 'Startup-Wal' "$HOME/.config/i3/config") -ne 1 ]]; then
        WAL_ERROR="No single 'Startup-Wal' marker line in ~/.config/i3/config"
        return 1
    fi
    local wallpaper
    case $OPERATION in
        "enable_16_color_wal")
            # Enable 16 color
            wallpaper=$(awk -F\' 'NR==2 {print $2}' "$HOME/.fehbg") || return 1
            [[ -f $wallpaper ]] || return 1
            wal -i "$wallpaper" ${WAL_OPTIONS} || return 1
            # Set default pywal
            sed -i "$COL_WAL s/.*/exec \-\-no\-startup\-id wal ${WAL_OPTIONS_ESCAPE} \-i \$HOME\/\.config\/i3\/share\/default_wallpaper/" "$HOME/.config/i3/config" || return 1
            WAL_MESSAGE="Auto-theme with pywal (16-color) ${WAL_OPTIONS}"
            ;;
        "enable_9_color_wal")
            # Enable 9 color
            wallpaper=$(awk -F\' 'NR==2 {print $2}' "$HOME/.fehbg") || return 1
            [[ -f $wallpaper ]] || return 1
            wal -i "$wallpaper" --nine ${WAL_OPTIONS} || return 1
            # Set default pywal
            sed -i "$COL_WAL s/.*/exec \-\-no\-startup\-id wal \-\-nine ${WAL_OPTIONS_ESCAPE} \-i \$HOME\/\.config\/i3\/share\/default_wallpaper/" "$HOME/.config/i3/config" || return 1
            WAL_MESSAGE="Auto-theme with pywal (9-color) ${WAL_OPTIONS}"
            ;;
        "disable_wal")
            # Remove pywal result
            rm -rf "$HOME/.cache/wal" || return 1
            # Set default wallpaper only
            sed -i "$COL_WAL s/.*/exec \-\-no\-startup\-id feh \-\-bg\-scale \$HOME\/\.config\/i3\/share\/default_wallpaper/" "$HOME/.config/i3/config" || return 1
            WAL_MESSAGE="Auto-theme disabled"
            ;;
        "disable_wal_and_apply_template")
            # Apply templates
            # Status 130: the template picker was cancelled
            "$I3_SCRIPT/i3_apply_template_theme.sh" || return $?
            # Set default wallpaper only
            sed -i "$COL_WAL s/.*/exec \-\-no\-startup\-id feh \-\-bg\-scale \$HOME\/\.config\/i3\/share\/default_wallpaper/" "$HOME/.config/i3/config" || return 1
            WAL_MESSAGE="Template theme applied; startup pywal disabled"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            return 2
    esac
    i3-msg reload >/dev/null || return 1
}

# Main
if wal_operation "$OPERATION"; then
    notify-send -a "i3 Theme" -u low "Theme Mode" "$WAL_MESSAGE" --icon="$ICON" || true
else
    status=$?
    # Cancelled by the user: nothing changed, nothing to report
    (( status == 130 )) && exit 0
    notify-send -a "i3 Theme" -u critical "Theme change failed" "${WAL_ERROR:-$OPERATION}" --icon="$ICON" || true
    exit "$status"
fi
