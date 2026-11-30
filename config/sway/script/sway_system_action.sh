#!/usr/bin/env bash
# ~/.config/sway/script/sway_system_action.sh
# Ported from i3_system_action.sh for sway (i3-msg exit -> swaymsg exit).

# Confirm session-ending actions selected from System mode.
case ${1:-} in
    reboot)  prompt='Reboot this computer?'; label='Reboot now' ;;
    poweroff) prompt='Power off this computer?'; label='Power off now' ;;
    exit)    prompt='Exit sway and end this session?'; label='Exit sway now' ;;
    *) exit 2 ;;
esac

choice=$(printf 'Cancel\n%s\n' "$label" | rofi -dmenu -no-custom \
    -selected-row 0 -p "$prompt" -mesg 'Unsaved work may be lost') || exit 0
[[ $choice == "$label" ]] || exit 0

case $1 in
    reboot) exec systemctl reboot ;;
    poweroff) exec systemctl poweroff ;;
    exit) exec swaymsg exit ;;
esac
