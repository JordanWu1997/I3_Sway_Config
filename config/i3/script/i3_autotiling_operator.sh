#!/usr/bin/env bash

STARTUP_CONFIG="$HOME/.config/i3/config.d/i3_startup.config"
COL_AUTOTILING=$(awk '$0~/exec_always --no-startup-id autotiling/{print NR}' "${STARTUP_CONFIG}")
ICON="$HOME/.config/i3/share/64x64/window.png"

show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

show_help_message () {
    echo "Usage:"
    echo "  i3_autotiling_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [enable_dwindling]: enable dwindling layout"
    echo "  [enable_master_stack]: enable master-stack layout (require autotiling > 1.8)"
    echo "  [disable_dwindling]: disable dwindling layout"
    echo "  [disable_master_stack]: disable master-stack layout"
    echo "  [set_dwindling_as_default]: set dwindling layout as default"
    echo "  [set_master_stack_as_default]: set master-stack layout as default"
    echo "  [set_no_autotiling_as_default]: do not set autotiling layout as default"
}

autotiling_operation () {
    case $1 in
        "disable_autotiling")
            if pgrep -u "$USER" -x autotiling >/dev/null; then
                killall autotiling || return 1
                notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Disabled' --icon="$ICON"
            else
                notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Already off' --icon="$ICON"
            fi
            ;;
        "enable_dwindling")
            killall autotiling
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Starting the dwindling layout' --icon="$ICON"
            autotiling
            ;;
        "enable_master_stack")
            killall autotiling
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Starting the master stack layout' --icon="$ICON"
            autotiling --limit 2
            ;;
        "set_dwindling_as_default")
            sed -i "$COL_AUTOTILING s/.*/exec_always \-\-no\-startup\-id autotiling/" "${STARTUP_CONFIG}" || return 1
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Dwindling layout saved as the startup default' --icon="$ICON"
            ;;
        "set_master_stack_as_default")
            sed -i "$COL_AUTOTILING s/.*/exec_always \-\-no\-startup\-id autotiling \-\-limit 2/" "${STARTUP_CONFIG}" || return 1
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Master stack layout saved as the startup default' --icon="$ICON"
            ;;
        "set_no_autotiling_as_default")
            sed -i "$COL_AUTOTILING s/.*/\#exec_always \-\-no\-startup\-id autotiling/" "${STARTUP_CONFIG}" || return 1
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Disabled at startup' --icon="$ICON"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
autotiling_operation $1
