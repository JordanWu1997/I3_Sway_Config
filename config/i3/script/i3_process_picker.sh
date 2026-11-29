#!/usr/bin/env bash

# Shared process picker for System mode and Omnisearch.
# Usage: i3_process_picker.sh mine|all

scope=${1:-mine}
case $scope in
    mine|all) ;;
    *) printf 'Usage: %s mine|all\n' "$0" >&2; exit 2 ;;
esac

icon="$HOME/.config/i3/share/64x64/window.png"
rofi_config="$HOME/.config/rofi/config_omnisearch.rasi"
rofi_theme='#window { fullscreen: true; padding: 1.5% 2%; } #listview { columns: 1; lines: 24; }'

notice() {
    command -v notify-send >/dev/null 2>&1 || return 0
    notify-send -a 'i3 Process manager' -u "$1" -t 6000 "$2" "$3" --icon="$icon"
}

if [[ $scope == mine ]]; then
    process_list=$(ps -u "$(id -u)" -o pid=,ppid=,user:32=,args= --sort=pid) || {
        notice critical 'Process list unavailable' 'Could not read your processes'
        exit 1
    }
    prompt='Stop my processes'
    scope_hint='Showing your processes'
else
    process_list=$(ps -e -o pid=,ppid=,user:32=,args= --sort=pid) || {
        notice critical 'Process list unavailable' 'Could not read the process list'
        exit 1
    }
    prompt='Stop processes · all users'
    scope_hint='Showing all users; some processes require permission'
fi

declare -a rows=() pids=() selected_pids=()
while read -r pid ppid owner command; do
    [[ $pid =~ ^[0-9]+$ && $ppid =~ ^[0-9]+$ ]] || continue
    pids+=("$pid")
    printf -v row '%-10s │ %7s │ %7s │ %s' "${owner:0:10}" "$ppid" "$pid" "$command"
    rows+=("$row")
done <<< "$process_list"

if ((${#rows[@]} == 0)); then
    notice normal 'No processes found' "$scope_hint"
    exit 0
fi

selection=$(printf '%s\n' "${rows[@]}" |
    rofi -dmenu -i -multi-select -no-custom -format i \
        -config "$rofi_config" -theme-str "$rofi_theme" \
        -kb-move-word-back 'Control+Left' -kb-custom-6 'Alt+b' -p "$prompt" \
        -mesg "Owner │ PPID │ PID │ Command · $scope_hint · Shift+Enter: mark multiple · Enter: continue · Esc: back") || exit 0

while IFS= read -r index; do
    [[ $index =~ ^[0-9]+$ && -n ${pids[index]:-} ]] || continue
    selected_pids+=("${pids[index]}")
done <<< "$selection"
((${#selected_pids[@]})) || exit 0

count=${#selected_pids[@]}
choice=$(printf '%s\n' 'Cancel' 'Stop normally (SIGTERM)' 'Force stop (SIGKILL)' |
    rofi -dmenu -no-custom -selected-row 0 -config "$rofi_config" \
        -p "Stop $count process(es)?" \
        -mesg 'Normal stop lets apps clean up; force stop ends them immediately') || exit 0
case $choice in
    'Stop normally (SIGTERM)') signal=TERM ;;
    'Force stop (SIGKILL)') signal=KILL ;;
    *) exit 0 ;;
esac

sent=0 failed=0
for pid in "${selected_pids[@]}"; do
    if kill -s "$signal" "$pid" 2>/dev/null; then
        ((sent += 1))
    else
        ((failed += 1))
    fi
done

if ((failed)); then
    notice normal 'Some processes could not be stopped' \
        "Sent SIG$signal to $sent; failed for $failed. They may have exited or require permission."
    exit 1
fi
notice low 'Process stop requested' "Sent SIG$signal to $sent process(es)"
