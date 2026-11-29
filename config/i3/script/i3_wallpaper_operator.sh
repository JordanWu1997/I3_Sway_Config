#!/usr/bin/env bash

# Wallpaper
DEFAULT_WALLPAPER="$HOME/.config/i3/share/default_wallpaper"
DEFAULT_I3_WALLPAPER="$HOME/.config/i3/share/default_i3_wallpaper.png"
ICON="$HOME/.config/i3/share/64x64/picture.png"
ROFI_SELECTOR_CONFIG="$HOME/.config/rofi/config_singlecol.rasi"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_wallpaper_operator.sh [tools] [operations] ([input_diretory])"
    echo
    echo "TOOLS"
    echo "  [variety]: variety"
    echo "  [feh]: feh"
    echo
    echo "OPERATIONS"
    echo "  [set_default]: save current wallpaper as default wallpaper"
    echo "  [save_curreent]: save current wallpaper to favorites"
    echo "  [show_current]: show current wallpaper name"
    echo "  [random]: randomly select wallpaper from input_diretory"
    echo "  [select]: select wallpaper from input_directory"
    echo
    echo "OPERATIONS (FEH-ONLY)"
    echo "  [restore_default]: restore to default wallpaper"
    echo
    echo "OPERATIONS (VARIETY-ONLY)"
    echo "  [previous]: previous variety wallpaper"
    echo "  [next]: next variety wallpaper"
    echo "  [pause]: pause variety routine wallpaper changing"
    echo "  [resume]: resume variety routine wallpaper changing"
    echo "  [quit]: quit variety"
    echo
}

initialization () {
    # Create default wallpaper if there is none
    if [ ! -f "$DEFAULT_WALLPAPER" ]; then
        cp "$DEFAULT_I3_WALLPAPER" "$DEFAULT_WALLPAPER"
    fi
}

feh_operation () {
    FEH_WALLPAPER=$(awk -F\' 'NR==2 {print $2}' $HOME/.fehbg | xargs)
    case $2 in
        "set_default")
            initialization || return 1
            if [[  "$FEH_WALLPAPER" != "$DEFAULT_WALLPAPER" ]]; then
                cp "$FEH_WALLPAPER" "$DEFAULT_WALLPAPER" || return 1
                notify-send -a 'i3 Wallpaper' -u low 'Default wallpaper' 'Current wallpaper saved as default' --icon="$ICON"
            else
                notify-send -a 'i3 Wallpaper' -u low 'Default wallpaper' 'Current wallpaper is already the default' --icon="$ICON"
            fi
            ;;
        "save_current")
            if [[ -z ${WALLPAPERF:-} || ! -d $WALLPAPERF ]]; then
                notify-send -a 'i3 Wallpaper' -u normal 'Could not save favorite' 'The favorites folder is unavailable; check your wallpaper folder settings' --icon="$ICON"
                return 1
            fi
            cp "$FEH_WALLPAPER" "$WALLPAPERF" || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Favorite saved' "$(basename -- "$FEH_WALLPAPER")" --icon="$ICON"
            ;;
        "show_current")
            notify-send -a "i3 Wallpaper" -u low "Wallpaper Mode" "Current feh: $(echo "$FEH_WALLPAPER" | rev | cut -d\/ -f1 | rev)" --icon=${ICON}
            ;;
        "random")
            WALLPAPER=$(find "$3" -name '*.*g' | shuf -n1)
            [[ -n $WALLPAPER ]] || return 1
            feh --bg-fill "$WALLPAPER" || return 1
            notify-send -a "i3 Wallpaper" -u low 'Wallpaper changed' "Random from $(basename "$3")"$'\n'"$WALLPAPER" --icon="$ICON"
            ;;
        "select")
            WALLPAPER=$(find "$3" -name '*.*g' | rofi -config "$ROFI_SELECTOR_CONFIG" -dmenu -i -p "$(basename $3)")
            if [[ -z "$WALLPAPER" ]]; then
                return
            fi
            feh --bg-fill "$WALLPAPER" || return 1
            notify-send -a "i3 Wallpaper" -u low 'Wallpaper changed' "Selected from $(basename "$3")"$'\n'"$WALLPAPER" --icon="$ICON"
            ;;
        # Feh-ONLY
        "restore_default")
            feh --bg-fill "$DEFAULT_WALLPAPER" || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Wallpaper changed' 'Restored the default wallpaper' --icon="$ICON"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

variety_operation () {
    VARIETY_INFO="$HOME/.config/variety/wallpaper/wallpaper.jpg.txt"
    VARIETY_WALLPAPER="$(cat $VARIETY_INFO)"
    case $2 in
        "set_default")
            initialization || return 1
            if [[ "$VARIETY_WALLPAPER" != "$DEFAULT_WALLPAPER" ]]; then
                cp "$VARIETY_WALLPAPER" "$DEFAULT_WALLPAPER" || return 1
                notify-send -a 'i3 Wallpaper' -u low 'Default wallpaper' 'Current Variety wallpaper saved as default' --icon="$ICON"
            else
                notify-send -a 'i3 Wallpaper' -u low 'Default wallpaper' 'Current wallpaper is already the default' --icon="$ICON"
            fi
            ;;
        "save_current")
            variety --favorite || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Favorite saved' 'Current Variety wallpaper added to favorites' --icon="$ICON"
            ;;
        "show_current")
            notify-send -a "i3 Wallpaper" -u low "Variety Mode" "Current variety: $(echo "$VARIETY_WALLPAPER" | rev | cut -d\/ -f1 | rev)" --icon=${ICON}
            ;;
        "random")
            WALLPAPER=$(find "$3" -name '*.*g' | shuf -n1)
            [[ -n $WALLPAPER ]] || return 1
            variety --set="$WALLPAPER" || return 1
            notify-send -a "i3 Wallpaper" -u low 'Wallpaper changed' "Random from $(basename "$3")"$'\n'"$WALLPAPER" --icon="$ICON"
            ;;
        "select")
            WALLPAPER=$(find "$3" -name '*.*g' | rofi -config "$ROFI_SELECTOR_CONFIG" -dmenu -i -p "$(basename $3)")
            [[ -n $WALLPAPER ]] || return 0
            variety --set="$WALLPAPER" || return 1
            notify-send -a "i3 Wallpaper" -u low 'Wallpaper changed' "Selected from $(basename "$3")"$'\n'"$WALLPAPER" --icon="$ICON"
            ;;
        # Variety-ONLY
        "previous")
            variety --previous || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Wallpaper changed' 'Previous Variety wallpaper' --icon="$ICON"
            ;;
        "next")
            variety --next || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Wallpaper changed' 'Next Variety wallpaper' --icon="$ICON"
            ;;
        "pause")
            variety --pause || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Wallpaper rotation' 'Paused' --icon="$ICON"
            ;;
        "resume")
            variety --resume || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Wallpaper rotation' 'Resumed' --icon="$ICON"
            ;;
        "quit")
            variety --quit || return 1
            notify-send -a 'i3 Wallpaper' -u low 'Wallpaper rotation' 'Variety stopped' --icon="$ICON"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

main () {
    case $1 in
        "feh")
            feh_operation $@
            ;;
        "variety")
            variety_operation $@
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main program
main $@
