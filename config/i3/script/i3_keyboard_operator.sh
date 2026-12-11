#!/bin/bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_keyboard_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [send_capslock_key]"
    echo "  [send_numlock_key]"
    echo "  [speed_up_repeat_key_rate]"
    echo "  [restore_repeat_key_rate]"
    echo "  [map_capslock_to_ctrl]"
    echo "  [swap_capslock_with_ctrl]"
    echo "  [restore_capslock]"
    echo "  [customize_tex_shinobi]"
    echo "  [enable_tex_shinobi_trackpoint]"
    echo "  [disable_tex_shinobi_trackpoint]"
    echo "  [restore_tex_shinobi]"
    echo "  [swap_backslash_with_backspace]"
    echo "  [restore_backslash_and_backspace]"
    echo "  [swap_escape_with_grave]"
    echo "  [restore_escape_and_grave]"
    echo "  [map_shift_escape_to_tilde]"
    echo "  [swap_escape_keybinding_with_grave_keybinding]"
    echo "  [restore_keyboard_layout]"
    echo "  [default]"
    echo
}

# Set the Caps Lock/Ctrl option, or clear it when called with no argument.
# `setxkbmap -option X` only adds to the current options, so drop the earlier ctrl:*
# option first and keep the other options (e.g. a layout-switch key) as they are.
set_ctrl_option () {
    local options opt args=(-option '')
    options=$(setxkbmap -query | awk '/^options:/ {print $2}')
    for opt in ${options//,/ }; do
        [[ $opt == ctrl:* ]] || args+=(-option "$opt")
    done
    [[ -n ${1:-} ]] && args+=(-option "$1")
    setxkbmap "${args[@]}"
}

# Operation
keyboard_operation () {
    ICON="$HOME/.config/i3/share/64x64/keyboard.png"
    case $1 in
        # Repeat Key Rate
        'speed_up_repeat_key_rate')
            xset r rate 220 50
            notify-send -a 'i3 Keyboard' -u low 'Key repeat' 'Faster: 220 ms delay, 50 repeats per second' --icon="$ICON"
            ;;
        'restore_repeat_key_rate')
            xset r rate 660 25
            notify-send -a 'i3 Keyboard' -u low 'Key repeat' 'Restored: 660 ms delay, 25 repeats per second' --icon="$ICON"
            ;;
        # Caps_Lock/Num_Lock
        'send_capslock_key')
            xdotool key Caps_Lock
            notify-send -a 'i3 Keyboard' -u low 'Key sent' 'Caps Lock' --icon="$ICON"
            ;;
        'send_numlock_key')
            xdotool key Num_Lock
            notify-send -a 'i3 Keyboard' -u low 'Key sent' 'Num Lock' --icon="$ICON"
            ;;
        # For non-HHKB
        'map_capslock_to_ctrl')
            set_ctrl_option "ctrl:nocaps"
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Caps Lock now acts as Ctrl' --icon="$ICON"
            ;;
        'swap_capslock_with_ctrl')
            set_ctrl_option "ctrl:swapcaps"
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Caps Lock and Ctrl swapped' --icon="$ICON"
            ;;
        'restore_capslock')
            set_ctrl_option
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Caps Lock restored' --icon="$ICON"
            ;;
        'swap_backslash_with_backspace')
            xmodmap -e 'keycode 22 = backslash bar'; xmodmap -e 'keycode 51 = BackSpace'
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Backslash and Backspace swapped' --icon="$ICON"
            ;;
        'restore_backslash_and_backspace')
            xmodmap -e 'keycode 22 = BackSpace'; xmodmap -e 'keycode 51 = backslash bar'
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Backslash and Backspace restored' --icon="$ICON"
            ;;
        # For HHKB
        'swap_escape_with_grave')
            xmodmap -e 'keycode 9 = grave asciitilde'; xmodmap -e 'keycode 49 = Escape'
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Escape and grave accent swapped' --icon="$ICON"
            ;;
        'restore_escape_and_grave')
            xmodmap -e 'keycode 9 = Escape'; xmodmap -e 'keycode 49 = grave asciitilde'
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Escape and grave accent restored' --icon="$ICON"
            ;;
        'map_shift_escape_to_tilde')
            xmodmap -e 'keycode 9 = Escape asciitilde'
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Shift+Escape now types ~' --icon="$ICON"
            ;;
        'swap_escape_keybinding_with_grave_keybinding')
            # i3 workspace
            CONFIG="$HOME/.config/i3/config.d/i3_workspace.config"
            sed -i "s/\+grave/\+tmp/g" ${CONFIG}
            sed -i "s/\+Escape/\+grave/g" ${CONFIG}
            sed -i "s/\+tmp/\+Escape/g" ${CONFIG}
            i3-msg reload
            # libinput-gestures for trackpad
            CONFIG="$HOME/.config/libinput-gestures.conf"
            sed -i "s/\+grave/\+tmp/g" ${CONFIG}
            sed -i "s/\+Escape/\+grave/g" ${CONFIG}
            sed -i "s/\+tmp/\+Escape/g" ${CONFIG}
            i3-msg -- exec --no-startup-id libinput-gestures-setup restart
            # Reload
            notify-send -a 'i3 Keyboard' -u low 'Shortcut mapping' 'Escape and grave accent shortcuts swapped' --icon="$ICON"
            ;;
        # For TEX Shinobi
        'customize_tex_shinobi')
            #DEVICE='USB-HID Keyboard Mouse' #DEVICE='TEX-BLE-KB-1 Mouse'
            DEVICE=$(xinput | grep -o 'TEX-BLE-KB-[0-9]\+ Mouse')
            xinput set-prop "${DEVICE}" 315 0
            xinput set-prop "${DEVICE}" 329 0 1 0
            xinput set-prop "${DEVICE}" 326 0.80
            notify-send -a 'i3 Keyboard' -u low 'TEX Shinobi trackpoint' 'Custom settings applied' --icon="$ICON"
            ;;
        'enable_tex_shinobi_trackpoint')
            #DEVICE='USB-HID Keyboard Mouse' #DEVICE='TEX-BLE-KB-1 Mouse'
            DEVICE=$(xinput | grep -o 'TEX-BLE-KB-[0-9]\+ Mouse')
            xinput enable "${DEVICE}" || return 1
            notify-send -a "i3 Keyboard" -u low 'TEX Shinobi trackpoint' 'Enabled' --icon="$ICON"
            ;;
        'disable_tex_shinobi_trackpoint')
            #DEVICE='USB-HID Keyboard Mouse' #DEVICE='TEX-BLE-KB-1 Mouse'
            DEVICE=$(xinput | grep -o 'TEX-BLE-KB-[0-9]\+ Mouse')
            xinput disable "${DEVICE}" || return 1
            notify-send -a "i3 Keyboard" -u low 'TEX Shinobi trackpoint' 'Disabled' --icon="$ICON"
            ;;
        'restore_tex_shinobi')
            #DEVICE='USB-HID Keyboard Mouse' #DEVICE='TEX-BLE-KB-1 Mouse'
            DEVICE=$(xinput | grep -o 'TEX-BLE-KB-[0-9]\+ Mouse')
            xinput set-prop "${DEVICE}" 315 0
            xinput set-prop "${DEVICE}" 329 1 0 0
            xinput set-prop "${DEVICE}" 326 0.0
            notify-send -a 'i3 Keyboard' -u low 'TEX Shinobi trackpoint' 'Default settings restored' --icon="$ICON"
            ;;
        'restore_keyboard_layout')
            setxkbmap -option
            setxkbmap -layout us
            notify-send -a 'i3 Keyboard' -u low 'Key mapping' 'Default keyboard layout restored' --icon="$ICON"
            ;;
        # Default behavior
        'default')
            # Map Capslock to Ctrl
            setxkbmap -option "ctrl:nocaps" || return 1
            # Map Shift+Escape to Tilde
            xmodmap -e 'keycode 9 = Escape asciitilde' || return 1
            ## Swap BackSlash with BackSpace
            #xmodmap -e 'keycode 22 = backslash bar'; xmodmap -e 'keycode 51 = BackSpace'
            #notify-send -u low "Keyboard Mode" "Swap Backslash with Baskspace" --icon=${ICON}
            # Speed up Repeat Key Rate
            xset r rate 220 50 || return 1
            # Customize TEX Shinobi Trackpoint
            TEX_DEVICE=$(xinput | grep -o 'TEX-BLE-KB-[0-9]\+ Mouse')
            if [[ -n ${TEX_DEVICE} ]]; then
                xinput set-prop "${TEX_DEVICE}" 315 0
                xinput set-prop "${TEX_DEVICE}" 329 0 1 0
                xinput set-prop "${TEX_DEVICE}" 326 0.80
            fi
            if [[ ${2:-} == notify ]]; then
                notify-send -a 'i3 Keyboard' -u low 'Keyboard defaults applied' 'Caps Lock acts as Ctrl; Shift+Escape types ~; key repeat is faster' --icon="$ICON"
            fi
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
keyboard_operation "$@"
