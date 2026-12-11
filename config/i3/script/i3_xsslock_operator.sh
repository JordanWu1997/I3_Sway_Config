#!/usr/bin/env bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_xsslock_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [default]: start xsslock with default wallpaper"
    echo "  [current_default_wallpaper]: start xsslock with current default wallpaper"
    echo "  [current_wallpaper]: start xsslock with current wallpaper"
    echo "  [current_desktop]: start xsslock with current desktop screenshot"
}

xsslock_operation () {
    case $1 in
        "default"|"current_default_wallpaper"|"current_wallpaper"|"current_desktop")
            # Replace the running xss-lock only once the lock mode is known to be valid
            killall xss-lock
            i3-msg -- exec --no-startup-id "xss-lock -v --notifier i3_idle_dim.sh --transfer-sleep-lock -- i3_i3lock_operator.sh $1"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit 2
    esac
}

# Main
xsslock_operation "$@"
