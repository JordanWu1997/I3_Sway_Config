#!/usr/bin/env bash

# Input variable and constant
CHANGE_ITEM=$1

# Configuration files
I3_CONFIG_FILE="$HOME/.config/i3/config"
I3_STARTUP_CONFIG_FILE="$HOME/.config/i3/config.d/i3_startup.config"
KITTY_CONFIG_FILE="$HOME/.config/kitty/kitty_common.conf"
PICOM_DIR="$HOME/.config/picom"
FLASHFOCUS_DIR="$HOME/.config/flashfocus"
CONKY_DIR="$HOME/.config/conky"
DUNST_DIR="$HOME/.config/dunst"
ROFI_DIR="$HOME/.config/rofi"

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
        echo "Usage:"
        echo "  i3_default_valuechanger [options] [new_value]"
        echo ""
        echo "OPTION: NEW_VALUE (TYPE or valiable options, or use 'input' to input manually)"
        echo "  [i3_default_font]: ANYTHING, just select font on pop-up rofi menu"
        echo "  [border_width]: INTEGER"
        echo "  [outer_gap]: INTEGER"
        echo "  [inner_gap]: INTEGER"
        echo "  [titlebar_style]: pixel, normal"
        echo "  [floating_titlebar_style]: pixel, normal"
        echo "  [titlebar_fontsize]: INTEGER"
        echo "  [i3bar_height]: INTEGER"
        echo "  [i3bar_fontsize]: INTEGER"
        echo "  [i3bar_mode]: hide, dock"
        echo "  [i3bar_position]: top, bottom"
        echo "  [dunst_position]: top-left, top-center, top-right"
        echo "                    left-center, center, right-center"
        echo "                    bottom-left, bottom-center, bottom-right"
        echo "  [dunst_xoffset]: INTEGER"
        echo "  [dunst_yoffset]: INTEGER"
        echo "  [dunst_alignment]: left, center, right"
        echo "  [dunst_font]: ANYTHING, just select font on pop-up rofi menu"
        echo "  [dunst_fontsize]: INTEGER"
        echo "  [dunst_icon_position]: left, top, right, off"
        echo "  [picom]: blur, transparency"
        echo "  [flashfocus]: transparency, crystal, intermediate, blur, opaque"
        echo "  [flashfocus_default_opacity]: 0.1~1.0, normal opacity of every window"
        echo "  [flashfocus_flash_opacity]: 0.0~1.0, opacity of a window while it flashes (below its normal opacity)"
        echo "  [flashfocus_startup]: enable flashfocus at startup or not"
        echo "  [caffeine_startup]: enable caffeine at startup or not"
        echo "  [conky_style]: full, light, minimal"
        echo "  [conky_startup]: enable, disable"
        echo "  [conky_system_position]: top_left, top_right"
        echo "  [conky_bindkey_position]: bottom_left, bottom_right"
        echo "  [kitty_font]: ANYTHING, just select font on pop-up rofi menu"
        echo "  [kitty_fontsize] INTEGER"
        echo "  [rofi_font]: ANYTHING, just select font on pop-up rofi menu"
        echo "  [rofi_fontsize] INTEGER"
        echo "  [all_font]: ANYTHIN, just select font on pop-up rofi menu"
}

# Replace line LINE_NO of FILE with TEXT. Refuses (with a notification) when the
# line was not found: an empty line number would make an edit hit every line.
replace_line () {
    local file=$1 line_no=$2 text=$3 tmp
    if [[ ! $line_no =~ ^[1-9][0-9]*$ ]]; then
        notify-send -a 'i3 Settings' -u critical 'Default setting not changed' \
            "${CHANGE_ITEM//_/ }: setting line not found in ${file}" \
            --icon="$HOME/.config/i3/share/64x64/list.png"
        exit 1
    fi
    tmp=$(mktemp) || exit 1
    LINE_NO=$line_no TEXT=$text awk 'NR == ENVIRON["LINE_NO"] { print ENVIRON["TEXT"]; next } { print }' \
        "$file" > "$tmp" && cat "$tmp" > "$file"
    local rc=$?
    rm -f "$tmp"
    (( rc == 0 )) || exit 1
}

# Current flashfocus values, e.g. "window opacity 0.8, flash 0.2"
flashfocus_summary () {
    awk '/^default-opacity:/ {d=$2} /^flash-opacity:/ {f=$2} END {printf "window opacity %s, flash %s", d, f}' \
        "$FLASHFOCUS_DIR/flashfocus.yml"
}

# Input new default value
if [[ $2 == 'input' ]]; then
    case $1 in
        "flashfocus_default_opacity") PROMPT="Window opacity (0.1~1.0)" ;;
        "flashfocus_flash_opacity") PROMPT="Flash opacity (0.0~1.0, below window opacity)" ;;
        *) PROMPT="Set $1 to" ;;
    esac
    NEW_DEFAULT_VALUE=$(rofi -dmenu -i -p "$PROMPT")
    # Avoid empty input
    if [ -z ${NEW_DEFAULT_VALUE} ]; then
        exit
    fi
else
    NEW_DEFAULT_VALUE=$2
fi

# Set new default value in i3 configuration file
case $CHANGE_ITEM in
    "i3_default_font")
        FONT=$(fc-list | cut -d':' -f2 | cut -d',' -f1 | sort -u | rofi -dmenu -i -p 'i3 Default Font')
        NEW_DEFAULT_VALUE=$FONT
        if [[ -n $FONT ]]; then
            COL=$(grep -n -m 1 -w '^set $default_font' $I3_CONFIG_FILE | cut -d: -f1)
            replace_line "$I3_CONFIG_FILE" "$COL" "set \$default_font $FONT"
        fi
        i3-msg reload
        ;;
    "kitty_font")
        FONT=$(fc-list | cut -d':' -f2 | cut -d',' -f1 | sort -u | rofi -dmenu -i -p 'Kitty Font')
        NEW_DEFAULT_VALUE=$FONT
        if [[ -n ${FONT} ]]; then
            COL=$(grep -n -m 1 -w '^font_family' $KITTY_CONFIG_FILE | cut -d: -f1)
            replace_line "$KITTY_CONFIG_FILE" "$COL" "font_family $FONT"
        fi
        ;;
    "kitty_fontsize")
        COL=$(grep -n -m 1 -w '^font_size' $KITTY_CONFIG_FILE | cut -d: -f1)
        replace_line "$KITTY_CONFIG_FILE" "$COL" "font_size $NEW_DEFAULT_VALUE"
        ;;
    "rofi_font")
        FONT=$(fc-list | cut -d':' -f2 | cut -d',' -f1 | sort -u | rofi -dmenu -i -p 'Rofi Font')
        NEW_DEFAULT_VALUE=$FONT
        if [[ -n ${FONT} ]]; then
            for ROFI_FILE in $ROFI_DIR/*.rasi; do
                COL=$(grep -n -m 1 -w ' font: ' $ROFI_FILE | cut -d: -f1)
                # Theme files without a font line are left alone
                [[ -n $COL ]] || continue
                # Get fontsize
                FONTSIZE=$(grep -m 1 -w ' font' $ROFI_FILE | cut -d: -f2- | cut -d\; -f1 |cut -d \" -f2 | rev | cut -d' ' -f1 | rev)
                replace_line "$ROFI_FILE" "$COL" "    font: \"$NEW_DEFAULT_VALUE $FONTSIZE\";"
            done
        fi
        ;;
    "rofi_fontsize")
        for ROFI_FILE in $ROFI_DIR/*.rasi; do
            COL=$(grep -n -m 1 -w ' font: ' $ROFI_FILE | cut -d: -f1)
            # Theme files without a font line are left alone
            [[ -n $COL ]] || continue
            # Get font
            FONT=$(grep -m 1 -w ' font' $ROFI_FILE | cut -d: -f2- | cut -d\; -f1 |cut -d \" -f2 | rev | cut -d' ' -f2- | rev)
            replace_line "$ROFI_FILE" "$COL" "    font: \"$FONT $NEW_DEFAULT_VALUE\";"
        done
        ;;
    "outer_gap")
        COL_OUTER_GAP_WIDTH=$(awk '$0~/default_outer_gap/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_OUTER_GAP_WIDTH" "set \$default_outer_gap $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "inner_gap")
        COL_INNER_GAP_WIDTH=$(awk '$0~/default_inner_gap/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_INNER_GAP_WIDTH" "set \$default_inner_gap $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "border_width")
        COL_BORDER_WIDTH=$(awk '$0~/default_border_width/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_BORDER_WIDTH" "set \$default_border_width $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "titlebar_style")
        COL_TITLEBAR_STYLE=$(awk '$0~/default_titlebar_style/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_TITLEBAR_STYLE" "set \$default_titlebar_style $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "floating_titlebar_style")
        COL_FLOATING_TITLEBAR_STYLE=$(awk '$0~/default_floating_titlebar_style/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_FLOATING_TITLEBAR_STYLE" "set \$default_floating_titlebar_style $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "titlebar_fontsize")
        COL_TITLEBAR_FONTSIZE=$(awk '$0~/default_titlebar_fontsize/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_TITLEBAR_FONTSIZE" "set \$default_titlebar_fontsize $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "i3bar_height")
        COL_I3BAR_HEIGHT=$(awk '$0~/default_i3bar_height/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_I3BAR_HEIGHT" "set \$default_i3bar_height $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "i3bar_fontsize")
        COL_I3BAR_FONTSIZE=$(awk '$0~/default_i3bar_fontsize/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_I3BAR_FONTSIZE" "set \$default_i3bar_fontsize $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "i3bar_mode")
        COL_I3BAR_MODE=$(awk '$0~/default_i3bar_mode/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_I3BAR_MODE" "set \$default_i3bar_mode $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "i3bar_position")
        COL_I3BAR_POS=$(awk '$0~/default_i3bar_position/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_I3BAR_POS" "set \$default_i3bar_position $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "picom")
        # -f replaces the link in one step (also works when it is missing)
        ln -sfn "$PICOM_DIR/picom_$NEW_DEFAULT_VALUE.conf" "$PICOM_DIR/picom.conf"
        i3-msg reload
        ;;
    "flashfocus")
        # -f replaces the link in one step (also works when it is missing).
        # A preset also resets the flash opacity to the preset's own value.
        ln -sfn "$FLASHFOCUS_DIR/flashfocus_$NEW_DEFAULT_VALUE.yml" "$FLASHFOCUS_DIR/flashfocus.yml"
        i3-msg -- exec --no-startup-id "$HOME/.config/i3/script/i3_flashfocus_operator.sh restart"
        NEW_DEFAULT_VALUE="$NEW_DEFAULT_VALUE ($(flashfocus_summary))"
        ;;
    "flashfocus_default_opacity"|"flashfocus_flash_opacity")
        # default-opacity: every window's normal opacity; flash-opacity: the
        # opacity a window dims to when it gets focus, before fading back
        if [[ $CHANGE_ITEM == flashfocus_default_opacity ]]; then
            KEY=default-opacity; WHAT='Window opacity'
        else
            KEY=flash-opacity; WHAT='Flash opacity'
        fi
        FLASHFOCUS_FILE="$FLASHFOCUS_DIR/flashfocus.yml"
        ICON="$HOME/.config/i3/share/64x64/list.png"
        if [[ ! $NEW_DEFAULT_VALUE =~ ^(0|0?\.[0-9]+|1|1\.0+)$ ]]; then
            notify-send -a 'i3 Settings' -u normal "$WHAT not changed" \
                "'$NEW_DEFAULT_VALUE' is not a number from 0.0 to 1.0" --icon="$ICON"
            exit 1
        fi
        [[ $NEW_DEFAULT_VALUE == .* ]] && NEW_DEFAULT_VALUE="0$NEW_DEFAULT_VALUE"
        # Below 0.1 every window would be (nearly) invisible
        if [[ $KEY == default-opacity ]] && (( $(echo "$NEW_DEFAULT_VALUE < 0.1" | bc -l) )); then
            notify-send -a 'i3 Settings' -u normal "$WHAT not changed" \
                "Use 0.1 or more; $NEW_DEFAULT_VALUE would make windows invisible" --icon="$ICON"
            exit 1
        fi
        [[ -e $FLASHFOCUS_FILE ]] || ln -sfn "$FLASHFOCUS_DIR/flashfocus_transparency.yml" "$FLASHFOCUS_FILE"
        if [[ $(grep -c "^$KEY:" "$FLASHFOCUS_FILE") -ne 1 ]]; then
            notify-send -a 'i3 Settings' -u critical "$WHAT not changed" \
                "Expected one '$KEY:' line in $FLASHFOCUS_FILE" --icon="$ICON"
            exit 1
        fi
        # flashfocus.yml may be a link to a tracked preset: replace it with a copy
        # first, so the preset files themselves never change
        if [[ -L $FLASHFOCUS_FILE ]]; then
            cp --remove-destination "$(readlink -f "$FLASHFOCUS_FILE")" "$FLASHFOCUS_FILE" || exit 1
        fi
        # Top-level key only (per-window rules are indented and stay as they are)
        sed -i "s/^$KEY:.*/$KEY: $NEW_DEFAULT_VALUE/" "$FLASHFOCUS_FILE" || exit 1
        i3-msg -- exec --no-startup-id "$HOME/.config/i3/script/i3_flashfocus_operator.sh restart"
        # The flash dims the window: at or above the window opacity it is invisible
        DEFAULT_OPACITY=$(awk '/^default-opacity:/ {print $2; exit}' "$FLASHFOCUS_FILE")
        FLASH_OPACITY=$(awk '/^flash-opacity:/ {print $2; exit}' "$FLASHFOCUS_FILE")
        if [[ -n $DEFAULT_OPACITY && -n $FLASH_OPACITY ]] && (( $(echo "$FLASH_OPACITY >= $DEFAULT_OPACITY" | bc -l) )); then
            notify-send -a 'i3 Settings' -u normal 'Flash will not be visible' \
                "Flash opacity $FLASH_OPACITY is not below the window opacity $DEFAULT_OPACITY" --icon="$ICON"
        fi
        NEW_DEFAULT_VALUE=$(flashfocus_summary)
        ;;
    "flashfocus_startup")
        echo $NEW_DEFAULT_VALUE
        # Refuse unless exactly one startup line exists (commented out or not)
        COUNT=$(grep -cE '^#?exec --no-startup-id .*i3_flashfocus_operator\.sh start' "$I3_STARTUP_CONFIG_FILE")
        if [[ $COUNT -ne 1 ]]; then
            notify-send -a 'i3 Settings' -u critical 'Flashfocus startup not changed' \
                "Expected one flashfocus start line in i3_startup.config, found ${COUNT:-0}" \
                --icon="$HOME/.config/i3/share/64x64/list.png"
            exit 1
        fi
        if [[ $NEW_DEFAULT_VALUE == "enable" ]]; then
            sed -i 's/^#\(exec --no-startup-id .*i3_flashfocus_operator\.sh start\)/\1/' "$I3_STARTUP_CONFIG_FILE"
        elif [[ $NEW_DEFAULT_VALUE == "disable" ]]; then
            sed -i 's/^exec --no-startup-id .*i3_flashfocus_operator\.sh start/#&/' "$I3_STARTUP_CONFIG_FILE"
        else
            echo Unknown option for flashfocus_startup
        fi
        ;;
    "caffeine_startup")
        echo "$NEW_DEFAULT_VALUE"
        if [[ $NEW_DEFAULT_VALUE == "enable" ]]; then
            # Uncomment (if commented) and set argument to enable_caffeine
            sed -i 's/^\(#\?\)\(exec --no-startup-id .*i3_toolkit_operator\.sh \).*/\2enable_caffeine/' "$I3_STARTUP_CONFIG_FILE"
        elif [[ $NEW_DEFAULT_VALUE == "disable" ]]; then
            # Uncomment (if commented) and set argument to disable_caffeine
            sed -i 's/^\(#\?\)\(exec --no-startup-id .*i3_toolkit_operator\.sh \).*/\2disable_caffeine/' "$I3_STARTUP_CONFIG_FILE"
        else
            echo "Unknown option for caffeine_startup: $NEW_DEFAULT_VALUE"
        fi
        ;;
    "conky_style")
        rm "$CONKY_DIR/conky_config_bindkey"
        rm "$CONKY_DIR/conky_config_system"
        ln -s "$CONKY_DIR/$NEW_DEFAULT_VALUE/conky_config_bindkey" "$CONKY_DIR/conky_config_bindkey"
        ln -s "$CONKY_DIR/$NEW_DEFAULT_VALUE/conky_config_system" "$CONKY_DIR/conky_config_system"
        killall conky
        i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey'
        i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system'
        ;;
    "conky_startup")
        COL_CONKY_STARTUP=$(awk '$0~/default_conky_startup/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_CONKY_STARTUP" "set \$default_conky_startup $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "conky_system_position")
        COL_CONKY_SYSTEM_POS=$(awk '$0~/default_conky_system_alignment/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_CONKY_SYSTEM_POS" "set \$default_conky_system_alignment $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "conky_bindkey_position")
        COL_CONKY_BINDKEY_POS=$(awk '$0~/default_conky_bindkey_alignment/ {print NR}' $I3_CONFIG_FILE | awk 'NR==1')
        replace_line "$I3_CONFIG_FILE" "$COL_CONKY_BINDKEY_POS" "set \$default_conky_bindkey_alignment $NEW_DEFAULT_VALUE"
        i3-msg reload
        ;;
    "dunst_position")
        COL_DUNST_POS=$(awk '$0~/ origin/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
        replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_POS" "    origin = $NEW_DEFAULT_VALUE"
        $I3_SCRIPT/i3_dunst_operator.sh reload
        ;;
    "dunst_xoffset")
        COL_DUNST_OFFSET=$(awk '$0~/ offset/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
        DEFAULT_DUNST_XOFFSET=$(awk '$0~/offset =/{print $3}' $DUNST_DIR/dunstrc | cut -dx -f1)
        DEFAULT_DUNST_YOFFSET=$(awk '$0~/offset =/{print $3}' $DUNST_DIR/dunstrc | cut -dx -f2)
        replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_OFFSET" "    offset = ${NEW_DEFAULT_VALUE}x${DEFAULT_DUNST_YOFFSET}"
        $I3_SCRIPT/i3_dunst_operator.sh reload
        ;;
    "dunst_yoffset")
        COL_DUNST_OFFSET=$(awk '$0~/ offset/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
        DEFAULT_DUNST_XOFFSET=$(awk '$0~/offset =/{print $3}' $DUNST_DIR/dunstrc | cut -dx -f1)
        DEFAULT_DUNST_YOFFSET=$(awk '$0~/offset =/{print $3}' $DUNST_DIR/dunstrc | cut -dx -f2)
        replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_OFFSET" "    offset = ${DEFAULT_DUNST_XOFFSET}x${NEW_DEFAULT_VALUE}"
        $I3_SCRIPT/i3_dunst_operator.sh reload
        ;;
    "dunst_alignment")
        COL_DUNST_ALIGN=$(awk '$0~/ alignment = / {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
        replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_ALIGN" "    alignment = $NEW_DEFAULT_VALUE"
        $I3_SCRIPT/i3_dunst_operator.sh reload
        ;;
    "dunst_font")
        FONT=$(fc-list | cut -d':' -f2 | cut -d',' -f1 | sort -u | rofi -dmenu -i -p 'Dunst Font')
        NEW_DEFAULT_VALUE=$FONT
        if [[ -n ${FONT} ]]; then
            COL_DUNST_FONT=$(awk '$0~/ font/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
            FONTSIZE=$(grep -m 1 -w ' font =' $DUNST_DIR/dunstrc | cut -d: -f2- | cut -d \" -f2 | rev | cut -d' ' -f1 | rev)
            replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_FONT" "    font = \"$NEW_DEFAULT_VALUE $FONTSIZE\""
            $I3_SCRIPT/i3_dunst_operator.sh reload
        fi
        ;;
    "dunst_fontsize")
        COL_DUNST_FONT=$(awk '$0~/ font/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
        FONT=$(grep -m 1 -w ' font =' $DUNST_DIR/dunstrc | cut -d: -f2- | cut -d \" -f2 | rev | cut -d' ' -f2- | rev)
        replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_FONT" "    font = \"$FONT $NEW_DEFAULT_VALUE\""
        $I3_SCRIPT/i3_dunst_operator.sh reload
        ;;
    "dunst_icon_position")
        COL_DUNST_ICON_POS=$(awk '$0~/ icon_position/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
        replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_ICON_POS" "    icon_position = $NEW_DEFAULT_VALUE"
        $I3_SCRIPT/i3_dunst_operator.sh reload
        ;;
    "all_font")
        FONT=$(fc-list | cut -d':' -f2 | cut -d',' -f1 | sort -u | cut -c 2- | rofi -dmenu -i -p 'i3 Default Font')
        NEW_DEFAULT_VALUE=$FONT
        if [[ -n $FONT ]]; then
            # I3
            COL=$(grep -n -m 1 -w '^set $default_font' $I3_CONFIG_FILE | cut -d: -f1)
            replace_line "$I3_CONFIG_FILE" "$COL" "set \$default_font $FONT"
            i3-msg reload
            # Kitty
            COL=$(grep -n -m 1 -w '^font_family' $KITTY_CONFIG_FILE | cut -d: -f1)
            replace_line "$KITTY_CONFIG_FILE" "$COL" "font_family $FONT"
            # Dunst
            COL_DUNST_FONT=$(awk '$0~/ font/ {print NR}' $DUNST_DIR/dunstrc | awk 'NR==1')
            FONTSIZE=$(grep -m 1 -w ' font =' $DUNST_DIR/dunstrc | cut -d: -f2- | cut -d \" -f2 | rev | cut -d' ' -f1 | rev)
            replace_line "$DUNST_DIR/dunstrc" "$COL_DUNST_FONT" "    font = \"$NEW_DEFAULT_VALUE $FONTSIZE\""
            $I3_SCRIPT/i3_dunst_operator.sh reload
            # Rofi
            for ROFI_FILE in $ROFI_DIR/*.rasi; do
                COL=$(grep -n -m 1 -w ' font: ' $ROFI_FILE | cut -d: -f1)
                # Theme files without a font line are left alone
                [[ -n $COL ]] || continue
                # Get fontsize
                FONTSIZE=$(grep -m 1 -w ' font' $ROFI_FILE | cut -d: -f2- | cut -d\; -f1 |cut -d \" -f2 | rev | cut -d' ' -f1 | rev)
                replace_line "$ROFI_FILE" "$COL" "    font: \"$NEW_DEFAULT_VALUE $FONTSIZE\";"
            done
        fi
        ;;
    *)
        show_wrong_usage_message
        echo
        show_help_message
        exit
        ;;
esac

# Send notification
ICON="$HOME/.config/i3/share/64x64/list.png"
if [[ -n ${NEW_DEFAULT_VALUE:-} ]]; then
    notify-send -a 'i3 Settings' -u low 'Default setting changed' "${CHANGE_ITEM//_/ } → $NEW_DEFAULT_VALUE" --icon="$ICON"
fi
