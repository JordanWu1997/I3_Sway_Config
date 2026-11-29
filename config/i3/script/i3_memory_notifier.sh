#!/bin/bash

# Set threshold (75% by default)
THRESHOLD=${1:-75}
[[ $THRESHOLD =~ ^[0-9]+$ ]] || { printf 'Memory threshold must be a percentage.\n' >&2; exit 2; }
THRESHOLD=$((10#$THRESHOLD))
(( THRESHOLD <= 100 )) || { printf 'Memory threshold must be at most 100%%.\n' >&2; exit 2; }
CRITICAL_THRESHOLD=$((THRESHOLD + 15))
if (( THRESHOLD < 95 && CRITICAL_THRESHOLD > 95 )); then CRITICAL_THRESHOLD=95; fi
RESET_THRESHOLD=$((THRESHOLD - 5))
(( RESET_THRESHOLD >= 0 )) || RESET_THRESHOLD=0

# Function to get memory usage percentage
get_memory_usage() {
    # Get memory information using free command
    local memory_info=$(free | grep Mem)
    local total=$(echo $memory_info | awk '{print $2}')
    local used=$(echo $memory_info | awk '{print $3}')

    # Calculate percentage
    local percentage=$(( ($used * 100) / $total ))
    echo $percentage
}

# Function to send notification
send_notification() {
    local usage=$1 level=$2 urgency=normal message="Memory use: ${usage}%"
    if (( level == 2 )); then
        urgency=critical
        message+='. Apps may slow down; close unused ones if needed.'
    fi
    notify-send -a 'Memory' -u "$urgency" -h string:x-dunst-stack-tag:memory-alert \
        -i "$HOME/.config/i3/share/64x64/notification.png" 'High memory usage' "$message"
}

# Replace a copy left running from an earlier login (see i3_single_instance.sh)
source "$(dirname "$(readlink -f "$0")")/i3_single_instance.sh"

# Main loop
notified_level=0
while true; do
    usage=$(get_memory_usage)

    # Notify once when crossing the warning threshold and once if usage becomes critical.
    # A lower reset point prevents another alert from a small fluctuation.
    if (( usage >= CRITICAL_THRESHOLD && notified_level < 2 )); then
        send_notification "$usage" 2
        notified_level=2
    elif (( usage >= THRESHOLD && notified_level < 1 )); then
        send_notification "$usage" 1
        notified_level=1
    elif (( usage < RESET_THRESHOLD )); then
        notified_level=0
    fi
    sleep 15
done
