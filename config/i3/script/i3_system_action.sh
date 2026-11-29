#!/usr/bin/env bash

# System actions selected from System mode.
if [[ ${1:-} == unmount ]]; then
    icon="$HOME/.config/i3/share/64x64/notification.png"
    if output=$(udiskie-umount --all 2>&1); then
        notify-send -a 'i3 System' -u low 'Unmount complete' \
            "${output:-Unmount finished for available devices}" --icon="$icon" || true
    else
        notify-send -a 'i3 System' -u critical 'Unmount failed' \
            "${output:-Could not unmount one or more devices}" --icon="$icon" || true
        exit 1
    fi
    exit 0
fi

# Confirm session-ending actions.
case ${1:-} in
    reboot)  prompt='Reboot this computer?'; label='Reboot now' ;;
    poweroff) prompt='Power off this computer?'; label='Power off now' ;;
    exit)    prompt='Exit i3 and end this session?'; label='Exit i3 now' ;;
    *) exit 2 ;;
esac

choice=$(printf 'Cancel\n%s\n' "$label" | rofi -dmenu -no-custom \
    -selected-row 0 -p "$prompt" -mesg 'Unsaved work may be lost') || exit 0
[[ $choice == "$label" ]] || exit 0

case $1 in
    reboot) exec systemctl reboot ;;
    poweroff) exec systemctl poweroff ;;
    exit) exec i3-msg exit ;;
esac
