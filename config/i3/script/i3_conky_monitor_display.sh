#!/usr/bin/env bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_conky_monitor_display.sh [options]"
    echo ""
    echo "OPTIONS"
    echo "  [all]: conky shows on the internal and the first external display"
    echo "  [primary]: conky shows on primary display"
    echo "  [primary_only]: conky only shows on primary display"
    echo "  [eDP1]: conky shows on the internal display (eDP/LVDS)"
    echo "  [default]: same as [primary]"
}

# Output names differ by driver (eDP1/eDP-1, HDMI1/HDMI-1): detect them
INTERNAL=$(xrandr --query | awk '$2 == "connected" && $1 ~ /^(eDP|LVDS)/ {print $1; exit}')
EXTERNAL=$(xrandr --query | awk -v internal="$INTERNAL" '$2 == "connected" && $1 != internal {print $1; exit}')

conky_display () {
    case $1 in
        "all")
            # One display only: show conky there instead of starting it twice
            [[ -n $INTERNAL && -n $EXTERNAL ]] || { conky_display primary_only; return; }
            killall conky
            xrandr --output "$INTERNAL" --primary --left-of "$EXTERNAL"
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey &> /dev/null'
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system &> /dev/null'
            sleep 2
            xrandr --output "$EXTERNAL" --primary --right-of "$INTERNAL"
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey &> /dev/null'
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system &> /dev/null'
            i3-msg restart
            ;;
        "primary")
            killall conky
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey &> /dev/null'
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system &> /dev/null'
            i3-msg restart
            ;;
        "primary_only")
            killall conky
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey &> /dev/null'
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system &> /dev/null'
            i3-msg restart
            ;;
        "eDP1")
            # One display only: show conky there instead of starting it twice
            [[ -n $INTERNAL && -n $EXTERNAL ]] || { conky_display primary_only; return; }
            killall conky
            xrandr --output "$INTERNAL" --primary --left-of "$EXTERNAL"
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey &> /dev/null'
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system &> /dev/null'
            sleep 2
            xrandr --output "$EXTERNAL" --primary --right-of "$INTERNAL"
            i3-msg restart
            ;;
        "default")
            killall conky
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_bindkey &> /dev/null'
            i3-msg 'exec --no-startup-id conky -c ~/.config/conky/conky_config_system &> /dev/null'
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
conky_display $1
