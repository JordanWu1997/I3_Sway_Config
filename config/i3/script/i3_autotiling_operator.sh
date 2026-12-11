#!/usr/bin/env bash

STARTUP_CONFIG="$HOME/.config/i3/config.d/i3_startup.config"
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

# Rewrite the autotiling startup line (commented out or not) in i3_startup.config.
# Refuses unless exactly one such line exists, so other lines are never touched.
set_startup_line () {
    local new_line=$1 count tmp
    count=$(grep -cE '^#?exec_always --no-startup-id .*autotiling' "${STARTUP_CONFIG}")
    if [[ $count -ne 1 ]]; then
        notify-send -a "i3 Layout" -u critical 'Automatic tiling' \
            "Startup default not saved: expected one autotiling line in i3_startup.config, found ${count}" --icon="$ICON"
        return 1
    fi
    tmp=$(mktemp) || return 1
    NEW_LINE="$new_line" awk '/^#?exec_always --no-startup-id .*autotiling/ { print ENVIRON["NEW_LINE"]; next } { print }' \
        "${STARTUP_CONFIG}" > "$tmp" && cat "$tmp" > "${STARTUP_CONFIG}"
    local rc=$?
    rm -f "$tmp"
    return $rc
}

AUTOTILING_STARTUP='exec_always --no-startup-id pgrep -u "$USER" -x autotiling >/dev/null || autotiling'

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
            set_startup_line "${AUTOTILING_STARTUP}" || return 1
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Dwindling layout saved as the startup default' --icon="$ICON"
            ;;
        "set_master_stack_as_default")
            set_startup_line "${AUTOTILING_STARTUP} --limit 2" || return 1
            notify-send -a "i3 Layout" -u low 'Automatic tiling' 'Master stack layout saved as the startup default' --icon="$ICON"
            ;;
        "set_no_autotiling_as_default")
            set_startup_line "#${AUTOTILING_STARTUP}" || return 1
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
