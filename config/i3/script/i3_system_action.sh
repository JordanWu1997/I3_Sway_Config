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
message='Unsaved work may be lost'
case ${1:-} in
    reboot)  prompt='Reboot this computer?'; label='Reboot now' ;;
    poweroff) prompt='Power off this computer?'; label='Power off now' ;;
    hibernate) prompt='Hibernate this computer?'; label='Hibernate now' ;;
    suspend) prompt='Lock and suspend this computer?'; label='Suspend now'
        message='Your work stays open; unlock to resume' ;;
    exit)    prompt='Exit i3 and end this session?'; label='Exit i3 now' ;;
    *) exit 2 ;;
esac

choice=$(printf 'Cancel\n%s\n' "$label" | rofi -dmenu -no-custom \
    -selected-row 0 -p "$prompt" -mesg "$message") || exit 0
[[ $choice == "$label" ]] || exit 0

case $1 in
    reboot) exec systemctl reboot ;;
    poweroff) exec systemctl poweroff ;;
    suspend)
        # Lock with a blurred screenshot of the desktop, then suspend. i3lock forks
        # (no -n), so the lock is up before the suspend starts; with -n xss-lock's
        # sleep lock would have to be unlocked first.
        image="/tmp/i3lock_screen.png"
        gnome-screenshot --file="$image" &> /dev/null
        convert "$image" -blur 0x12 "$image"
        i3lock -t -f -i "$image"
        output=$(systemctl suspend 2>&1)
        status=$?
        # i3lock has already loaded the image
        rm -f "$image"
        if (( status != 0 )); then
            notify-send -a 'i3 System' -u critical 'Suspend failed' \
                "${output:-Could not suspend this computer}" \
                --icon="$HOME/.config/i3/share/64x64/notification.png" || true
            exit 1
        fi
        ;;
    hibernate)
        # Often not set up (needs swap at least as large as RAM): say so if refused
        if ! output=$(systemctl hibernate 2>&1); then
            notify-send -a 'i3 System' -u critical 'Hibernate failed' \
                "${output:-Hibernation is not available on this system}" \
                --icon="$HOME/.config/i3/share/64x64/notification.png" || true
            exit 1
        fi
        ;;
    exit) exec i3-msg exit ;;
esac
