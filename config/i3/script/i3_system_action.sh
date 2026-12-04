#!/usr/bin/env bash

# System actions selected from System mode.
notify_unmount() {
    local urgency=$1 title=$2 message=$3
    notify-send -a 'i3 System' -u "$urgency" "$title" "$message" \
        --icon="$HOME/.config/i3/share/64x64/notification.png" || true
}

unmount_selected() {
    local rows_data selection index device mountpoint label output succeeded=0 failed=0
    local -a rows=() devices=() mountpoints=() failures=()
    # Use the same udiskie device tree/configuration as `udiskie-umount --all`.
    # lsblk's removable/USB flags miss mounted internal drives such as /mnt/data.
    rows_data=$(udiskie-info --all --filter is_mounted --filter is_filesystem \
        --output $'{device_file}\t{mount_path}\t{ui_label}' 2>&1) || {
        notify_unmount critical 'Unmount unavailable' "$rows_data"
        return 1
    }
    while IFS=$'\t' read -r device mountpoint label; do
        [[ -n $device && -n $mountpoint ]] || continue
        # Keep session-critical mounts out of the picker; --all retains udiskie's
        # own behavior for users who explicitly request it.
        case $mountpoint in
            /|/home|/home/*|/boot|/boot/*) continue ;;
        esac
        rows+=("${label:-${device##*/}} · $mountpoint · $device")
        devices+=("$device")
        mountpoints+=("$mountpoint")
    done <<< "$rows_data"
    if ((${#rows[@]} == 0)); then
        notify_unmount low 'Nothing to unmount' 'No mounted devices are available in the picker.'
        return 0
    fi
    selection=$(printf '%s\n' "${rows[@]}" |
        rofi -dmenu -i -multi-select -no-custom -format i \
            -config "$HOME/.config/rofi/config_singlecol.rasi" \
            -p 'Unmount devices' \
            -mesg 'Shift+Enter: mark more · Enter: unmount selected · Esc: cancel') || return 0
    local -A seen=()
    while IFS= read -r index; do
        [[ $index =~ ^[0-9]+$ && -n ${devices[index]:-} ]] || continue
        device=${devices[index]}
        [[ -z ${seen[$device]:-} ]] || continue
        seen[$device]=1
        mountpoint=${mountpoints[index]}
        if output=$(udiskie-umount "$device" 2>&1); then
            ((succeeded += 1))
        else
            ((failed += 1))
            failures+=("$mountpoint: ${output:-unmount failed}")
        fi
    done <<< "$selection"
    if ((failed)); then
        notify_unmount critical 'Unmount partly failed' \
            "$succeeded succeeded, $failed failed: $(printf '%s; ' "${failures[@]}")"
        return 1
    fi
    if ((succeeded)); then
        notify_unmount low 'Unmount complete' "$succeeded device(s) unmounted."
    fi
    return 0
}

case ${1:-} in
    unmount_select) unmount_selected; exit $? ;;
    unmount|unmount_all)
        if output=$(udiskie-umount --all 2>&1); then
            notify_unmount low 'Unmount complete' "${output:-Unmount finished for available devices}"
        else
            notify_unmount critical 'Unmount failed' "${output:-Could not unmount one or more devices}"
            exit 1
        fi
        exit 0
        ;;
esac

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
