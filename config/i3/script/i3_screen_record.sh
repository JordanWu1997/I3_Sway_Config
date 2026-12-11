#!/usr/bin/env bash
# Record an X11 display, region, or all displays with FFmpeg.
# Usage: i3_screen_record.sh start display|region|all [--no-overlay]
#        i3_screen_record.sh stop|toggle|status

set -u
umask 077

display_key=${DISPLAY:-unknown}
display_key=${display_key//[^[:alnum:]]/_}
state_dir="${XDG_RUNTIME_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}}/i3-screen-record-$display_key"
record_dir=${I3_RECORDING_DIR:-$HOME/Videos}
indicator_helper="$(dirname -- "$(readlink -f -- "$0")")/i3_record_indicator.py"
badge_width=176
badge_height=28

notice() {
    printf '%s: %s\n' "$1" "$2" >&2
    case $1 in
        'Recording unavailable'|'Recording failed'|'Still finalizing')
            if command -v notify-send >/dev/null 2>&1; then
                notify-send -a 'i3 Screen recording' -u critical -t 8000 \
                    --icon="$HOME/.config/i3/share/64x64/video_player.png" \
                    "$1" "$2" || true
            fi
            ;;
    esac
}

completed_notice() {
    local output=$1 elapsed=$2
    command -v notify-send >/dev/null 2>&1 || return 0
    notify-send -a 'i3 Screen recording' -u normal -t 8000 \
        --icon="$HOME/.config/i3/share/64x64/video_player.png" \
        'Recording saved' "$output"$'\n'"Duration: $elapsed" || true
}

close_countdown_notice() {
    local notification_id=${1:-}
    [[ $notification_id =~ ^[1-9][0-9]*$ ]] || return 1
    command -v dbus-send >/dev/null 2>&1 || return 1
    dbus-send --session --type=method_call --print-reply=literal --reply-timeout=500 \
        --dest=org.freedesktop.Notifications \
        /org/freedesktop/Notifications \
        org.freedesktop.Notifications.CloseNotification \
        "uint32:$notification_id" >/dev/null 2>&1
}

pending_matches() {
    local current_pid current_tick current_id
    [[ -r $state_dir/pending ]] || return 1
    read -r current_pid current_tick current_id < "$state_dir/pending"
    [[ $current_pid == "$1" && $current_tick == "$2" && $current_id == "$3" ]]
}

clean_recording_countdown() {
    local mode=$1 notification_id= updated_id= owner_pid owner_tick remaining unit
    command -v notify-send >/dev/null 2>&1 &&
        command -v dbus-send >/dev/null 2>&1 || return 1
    notification_id=$(notify-send -a 'i3 Screen recording' -u normal -t 4000 -p \
        --icon="$HOME/.config/i3/share/64x64/video_player.png" \
        'Recording starts in 3 seconds' \
        "$mode · no timer or outline · stop with Super+F12" 2>/dev/null) || return 1
    [[ $notification_id =~ ^[1-9][0-9]*$ ]] || return 1
    owner_pid=$BASHPID
    owner_tick=$(process_tick "$owner_pid") || {
        close_countdown_notice "$notification_id" || true
        return 1
    }
    printf '%s %s %s\n' "$owner_pid" "$owner_tick" "${notification_id:-0}" > "$state_dir/pending"
    flock -u 9 || {
        rm -f -- "$state_dir/pending"
        close_countdown_notice "$notification_id" || true
        return 1
    }
    for remaining in 2 1; do
        sleep 1
        flock -x 9 || return 1
        pending_matches "$owner_pid" "$owner_tick" "${notification_id:-0}" || return 130
        unit=seconds
        [[ $remaining == 1 ]] && unit=second
        updated_id=$(notify-send -a 'i3 Screen recording' -u normal -t 4000 \
            -p -r "$notification_id" \
            --icon="$HOME/.config/i3/share/64x64/video_player.png" \
            "Recording starts in $remaining $unit" \
            "$mode · no timer or outline · stop with Super+F12" 2>/dev/null) || updated_id=
        if [[ ! $updated_id =~ ^[1-9][0-9]*$ ]]; then
            rm -f -- "$state_dir/pending"
            close_countdown_notice "$notification_id" || true
            return 1
        fi
        if [[ $updated_id != "$notification_id" ]]; then
            if ! close_countdown_notice "$notification_id"; then
                rm -f -- "$state_dir/pending"
                close_countdown_notice "$updated_id" || true
                return 1
            fi
            notification_id=$updated_id
            printf '%s %s %s\n' "$owner_pid" "$owner_tick" "$notification_id" > "$state_dir/pending"
        fi
        flock -u 9 || return 1
    done
    sleep 1
    flock -x 9 || return 1
    pending_matches "$owner_pid" "$owner_tick" "${notification_id:-0}" || return 130
    # Picom fades notification windows after Dunst closes them. Its configured
    # fade takes about 0.33 s; leave a full second before the first video frame.
    if ! close_countdown_notice "$notification_id"; then
        rm -f -- "$state_dir/pending"
        return 1
    fi
    flock -u 9 || return 1
    sleep 1
    flock -x 9 || return 1
    pending_matches "$owner_pid" "$owner_tick" "${notification_id:-0}" || return 130
    rm -f -- "$state_dir/pending"
    # Only the countdown notice was closed; other notifications are untouched.
}

elapsed_time() {
    local started_at now seconds
    if [[ -r $state_dir/started_at ]]; then
        read -r started_at < "$state_dir/started_at"
    fi
    [[ ${started_at:-} =~ ^[0-9]+$ ]] || started_at=$(date +%s)
    now=$(date +%s)
    seconds=$((now - started_at))
    (( seconds < 0 )) && seconds=0
    printf '%02d:%02d:%02d\n' "$((seconds / 3600))" "$((seconds / 60 % 60))" "$((seconds % 60))"
}

usage() {
    printf 'Usage: %s start display|region|all [--no-overlay] | stop | toggle | status\n' "${0##*/}" >&2
    exit 2
}

# Verify PID and Linux process start time before sending a signal. A stale PID
# file must never stop a different process that reused the same PID.
process_tick() {
    local stat
    local -a fields
    [[ -r /proc/$1/stat ]] || return 1
    IFS= read -r stat < "/proc/$1/stat" || return 1
    read -r -a fields <<< "${stat##*) }"
    [[ ${fields[0]:-} != Z && ${fields[19]:-} =~ ^[0-9]+$ ]] || return 1
    printf '%s\n' "${fields[19]}"
}

pending_active() {
    local pid tick notification_id current_tick
    [[ -r $state_dir/pending ]] || return 1
    read -r pid tick notification_id < "$state_dir/pending" || return 1
    if [[ $pid =~ ^[0-9]+$ && $tick =~ ^[0-9]+$ ]] &&
        current_tick=$(process_tick "$pid") && [[ $current_tick == "$tick" ]]; then
        return 0
    fi
    close_countdown_notice "$notification_id"
    rm -f -- "$state_dir/pending"
    return 1
}

recording_active() {
    local current_tick
    [[ -r $state_dir/process && -r $state_dir/output ]] || return 1
    read -r recorder_pid recorder_tick < "$state_dir/process" || return 1
    [[ $recorder_pid =~ ^[0-9]+$ && $recorder_tick =~ ^[0-9]+$ ]] || return 1
    current_tick=$(process_tick "$recorder_pid") || return 1
    [[ $current_tick == "$recorder_tick" ]]
}

stop_indicator() {
    local pid tick current_tick
    if [[ -r $state_dir/indicator_process ]]; then
        read -r pid tick < "$state_dir/indicator_process"
        if [[ $pid =~ ^[0-9]+$ && $tick =~ ^[0-9]+$ ]]; then
            current_tick=$(process_tick "$pid") || current_tick=
            [[ $current_tick == "$tick" ]] && kill -TERM "$pid" 2>/dev/null || true
        fi
    fi
    rm -f -- "$state_dir/indicator_process" "$state_dir/indicator_ready"
}

clear_state() {
    stop_indicator
    rm -f -- "$state_dir/process" "$state_dir/output" "$state_dir/started_at"
}

report_unexpected_stop() {
    local output=
    [[ -r $state_dir/output ]] && read -r output < "$state_dir/output"
    clear_state
    if [[ -n $output && -s $output ]]; then
        notice 'Recording failed' "FFmpeg stopped unexpectedly. The video may be incomplete: $output. Check $state_dir/ffmpeg.log"
    else
        notice 'Recording failed' "FFmpeg stopped unexpectedly. No video was saved. Check $state_dir/ffmpeg.log"
    fi
}

watch_recording() {
    local watched_pid=$1 watched_tick=$2 current_tick current_pid saved_tick
    while current_tick=$(process_tick "$watched_pid") && [[ $current_tick == "$watched_tick" ]]; do
        sleep 1
    done
    # The stop command holds this lock until it has finalized the video and
    # cleared state. Only a matching, uncleared recording is an unexpected exit.
    exec 9>"$state_dir/lock" || return 1
    flock -x 9 || return 1
    [[ -r $state_dir/process && -r $state_dir/output ]] || return 0
    read -r current_pid saved_tick < "$state_dir/process" || return 0
    [[ $current_pid == "$watched_pid" && $saved_tick == "$watched_tick" ]] || return 0
    report_unexpected_stop
}

start_indicator() {
    local badge_x=$((indicator_x + indicator_width - badge_width - 16))
    local badge_y=$((indicator_y + indicator_height - badge_height - 16))
    local attempt tick current_tick
    (( badge_x < indicator_x )) && badge_x=$indicator_x
    (( badge_y < indicator_y )) && badge_y=$indicator_y
    if [[ -n ${I3_RECORD_INDICATOR_X:-} ]]; then
        [[ $I3_RECORD_INDICATOR_X =~ ^[0-9]+$ ]] || {
            notice 'Recording unavailable' 'I3_RECORD_INDICATOR_X must be a non-negative pixel coordinate.'
            return 1
        }
        badge_x=$((10#$I3_RECORD_INDICATOR_X))
    fi
    if [[ -n ${I3_RECORD_INDICATOR_Y:-} ]]; then
        [[ $I3_RECORD_INDICATOR_Y =~ ^[0-9]+$ ]] || {
            notice 'Recording unavailable' 'I3_RECORD_INDICATOR_Y must be a non-negative pixel coordinate.'
            return 1
        }
        badge_y=$((10#$I3_RECORD_INDICATOR_Y))
    fi
    command -v python3 >/dev/null 2>&1 && [[ -f $indicator_helper ]] || {
        notice 'Recording unavailable' 'Python 3 and the indicator helper are required.'
        return 1
    }
    rm -f -- "$state_dir/indicator_ready"
    python3 "$indicator_helper" "$badge_x" "$badge_y" "$badge_width" "$badge_height" \
        "$x" "$y" "$width" "$height" \
        "$state_dir/started_at" "$state_dir/process" "$state_dir/indicator_ready" \
        >"$state_dir/indicator.log" 2>&1 9>&- &
    local indicator_pid=$!
    tick=$(process_tick "$indicator_pid") || return 1
    printf '%s %s\n' "$indicator_pid" "$tick" > "$state_dir/indicator_process"
    for ((attempt = 0; attempt < 40; attempt++)); do
        [[ -r $state_dir/indicator_ready ]] && break
        process_tick "$indicator_pid" >/dev/null || break
        sleep 0.1
    done
    [[ -r $state_dir/indicator_ready ]] || {
        notice 'Recording unavailable' "Indicator did not start; see $state_dir/indicator.log"
        return 1
    }
    current_tick=$(process_tick "$indicator_pid") || return 1
    [[ $current_tick == "$tick" ]] || return 1
}

capture_geometry() {
    local dimensions
    case $1 in
        all)
            command -v xdpyinfo >/dev/null 2>&1 || {
                geometry_error_reported=1
                notice 'Recording unavailable' 'Install xdpyinfo (x11-utils).'
                return 1
            }
            dimensions=$(xdpyinfo | awk '/dimensions:/ { print $2; exit }') || return 1
            [[ $dimensions =~ ^([0-9]+)x([0-9]+)$ ]] || return 1
            x=0 y=0 width=${BASH_REMATCH[1]} height=${BASH_REMATCH[2]}
            ;;
        display|full)
            command -v i3-msg >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || {
                geometry_error_reported=1
                notice 'Recording unavailable' 'Install i3-msg and jq to identify the focused display.'
                return 1
            }
            local output
            output=$(i3-msg -t get_workspaces | jq -er '.[] | select(.focused) | .output') || return 1
            dimensions=$(i3-msg -t get_outputs | jq -er --arg output "$output" '
                .[] | select(.name == $output and .active) |
                [.rect.x, .rect.y, .rect.width, .rect.height] | @tsv
            ') || return 1
            read -r x y width height <<< "$dimensions"
            ;;
        region)
            command -v slop >/dev/null 2>&1 || {
                geometry_error_reported=1
                notice 'Recording unavailable' 'Install slop to select a region.'
                return 1
            }
            dimensions=$(slop -f '%x %y %w %h') || return 1
            read -r x y width height <<< "$dimensions"
            ;;
        *) usage ;;
    esac
    [[ $x =~ ^[0-9]+$ && $y =~ ^[0-9]+$ &&
       $width =~ ^[0-9]+$ && $height =~ ^[0-9]+$ ]] || return 1
    # H.264 with yuv420p needs even dimensions. Trim at most one pixel.
    width=$((10#$width / 2 * 2))
    height=$((10#$height / 2 * 2))
    (( width > 0 && height > 0 ))
}

start_recording() {
    local mode=$1 overlay=${2:-yes} output log tick sink mic_source
    geometry_error_reported=0
    if recording_active; then
        read -r output < "$state_dir/output"
        notice 'Already recording' "$output"
        return 0
    fi
    if pending_active; then
        notice 'Already preparing a recording' 'Press Super+F12 to cancel the countdown.'
        return 0
    fi
    if [[ -r $state_dir/process && -r $state_dir/output ]]; then
        report_unexpected_stop
    else
        clear_state
    fi
    [[ -n ${DISPLAY:-} ]] || { notice 'Recording unavailable' 'No X11 DISPLAY is set.'; return 1; }
    command -v ffmpeg >/dev/null 2>&1 || {
        notice 'Recording unavailable' 'Install FFmpeg.'
        return 1
    }
    if ! capture_geometry "$mode"; then
        [[ $mode != region && $geometry_error_reported == 0 ]] &&
            notice 'Recording unavailable' 'Could not read the screen geometry.'
        return 1
    fi
    if [[ $overlay == yes ]]; then
        indicator_x=$x indicator_y=$y indicator_width=$width indicator_height=$height
    fi
    if [[ $overlay == yes && $mode == all ]]; then
        command -v i3-msg >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || {
            notice 'Recording unavailable' 'Install i3-msg and jq to place the indicator on a display.'
            return 1
        }
        local indicator_dimensions
        indicator_dimensions=$(i3-msg -t get_outputs | jq -er '
            [.[] | select(.active and .rect.width > 0 and .rect.height > 0) | .rect]
            | sort_by(.x + .width, .y + .height) | last
            | [.x, .y, .width, .height] | @tsv
        ') || {
            notice 'Recording unavailable' 'Could not find an active display for the indicator.'
            return 1
        }
        read -r indicator_x indicator_y indicator_width indicator_height <<< "$indicator_dimensions"
    fi
    command -v pactl >/dev/null 2>&1 || {
        notice 'Recording unavailable' 'Install pactl for playback audio capture.'
        return 1
    }
    sink=$(pactl get-default-sink) && [[ -n $sink ]] || {
        notice 'Recording unavailable' 'Could not find the default audio output.'
        return 1
    }
    if ! pactl list short sources | awk -v monitor="${sink}.monitor" \
        '$2 == monitor { found = 1 } END { exit !found }'; then
        notice 'Recording unavailable' 'The default output has no monitor source for playback audio.'
        return 1
    fi
    mic_source=${I3_RECORD_MIC_SOURCE:-}
    if [[ -z $mic_source ]]; then
        mic_source=$(pactl get-default-source) && [[ -n $mic_source ]] || {
            notice 'Recording unavailable' 'Could not find the default microphone input.'
            return 1
        }
    fi
    if [[ $mic_source == *.monitor ]] || ! pactl list short sources | awk -v source="$mic_source" \
        '$2 == source { found = 1 } END { exit !found }'; then
        notice 'Recording unavailable' 'Select a microphone source with pactl or I3_RECORD_MIC_SOURCE.'
        return 1
    fi
    mkdir -p -- "$record_dir" || {
        notice 'Recording failed' "Could not create $record_dir"
        return 1
    }
    output="$record_dir/recording_$(date +%Y-%m-%d_%H-%M-%S_%N).mp4"
    log="$state_dir/ffmpeg.log"
    if [[ $overlay == yes ]]; then
        start_indicator || { clear_state; return 1; }
    else
        clean_recording_countdown "$mode" || {
            [[ $? == 130 ]] && { notice 'Recording cancelled' 'The countdown was stopped.'; return 0; }
            notice 'Recording failed' 'Could not complete the countdown.'
            return 1
        }
    fi
    ffmpeg -nostdin -hide_banner -loglevel error -stats \
        -f x11grab -draw_mouse 1 -framerate 30 \
        -video_size "${width}x${height}" -i "${DISPLAY}+${x},${y}" \
        -thread_queue_size 512 -f pulse -i "${sink}.monitor" \
        -thread_queue_size 512 -f pulse -i "$mic_source" \
        -filter_complex '[1:a:0][2:a:0]amix=inputs=2:duration=longest:dropout_transition=0[audio]' \
        -map 0:v:0 -map '[audio]' \
        -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
        -c:a aac -b:a 160k \
        "$output" </dev/null >"$log" 2>&1 9>&- &
    recorder_pid=$!
    tick=$(process_tick "$recorder_pid") || {
        clear_state
        notice 'Recording failed' "FFmpeg exited. Check $log"
        return 1
    }
    printf '%s %s\n' "$recorder_pid" "$tick" > "$state_dir/process"
    printf '%s\n' "$output" > "$state_dir/output"
    date +%s > "$state_dir/started_at"
    sleep 0.3
    if ! recording_active; then
        clear_state
        notice 'Recording failed' "FFmpeg exited. Check $log"
        return 1
    fi
    "$0" watch "$recorder_pid" "$tick" </dev/null >/dev/null 2>&1 9>&- &
    notice 'Recording started' "$mode · desktop + microphone audio · ${width}x${height} · $output"
}

stop_recording() {
    local output attempt elapsed pending_pid pending_tick notification_id
    if pending_active; then
        read -r pending_pid pending_tick notification_id < "$state_dir/pending"
        rm -f -- "$state_dir/pending"
        close_countdown_notice "$notification_id"
        notice 'Recording cancelled' 'The countdown was stopped.'
        return 0
    fi
    if ! recording_active; then
        if [[ -r $state_dir/process && -r $state_dir/output ]]; then
            report_unexpected_stop
            return 1
        fi
        clear_state
        notice 'No recording is running' 'Start one from Toolkit → Recording.'
        return 0
    fi
    read -r output < "$state_dir/output"
    kill -TERM "$recorder_pid" || {
        notice 'Recording failed' 'Could not stop FFmpeg.'
        return 1
    }
    # FFmpeg handles SIGTERM and finishes the MP4 metadata before exiting.
    for ((attempt = 0; attempt < 300; attempt++)); do
        recording_active || break
        sleep 0.1
    done
    if recording_active; then
        notice 'Still finalizing' "FFmpeg has not exited. Check $state_dir/ffmpeg.log"
        return 1
    fi
    elapsed=$(elapsed_time)
    clear_state
    if [[ -s $output ]]; then
        notice 'Recording saved' "$output"
        completed_notice "$output" "$elapsed"
    else
        notice 'Recording failed' "No video was saved. Check $state_dir/ffmpeg.log"
        return 1
    fi
}

mkdir -p -- "$state_dir" || { notice 'Recording failed' "Could not create $state_dir"; exit 1; }
command -v flock >/dev/null 2>&1 || { notice 'Recording unavailable' 'Install flock (util-linux).'; exit 1; }
if [[ ${1:-} == watch ]]; then
    [[ $# == 3 && $2 =~ ^[0-9]+$ && $3 =~ ^[0-9]+$ ]] || usage
    watch_recording "$2" "$3"
    exit $?
fi
exec 9>"$state_dir/lock"
flock -x 9 || exit 1

case ${1:-} in
    start)
        if [[ $# == 2 ]]; then
            start_recording "$2" yes
        elif [[ $# == 3 && $3 == --no-overlay ]]; then
            start_recording "$2" no
        else
            usage
        fi
        ;;
    stop) [[ $# == 1 ]] || usage; stop_recording ;;
    toggle)
        [[ $# == 1 ]] || usage
        if recording_active || pending_active; then stop_recording; else start_recording display; fi
        ;;
    status)
        [[ $# == 1 ]] || usage
        if pending_active; then
            printf 'Recording starts soon (press Super+F12 to cancel)\n'
        elif recording_active; then
            read -r output < "$state_dir/output"
            printf 'Recording %s: %s (PID %s)\n' "$(elapsed_time)" "$output" "$recorder_pid"
        else
            if [[ -r $state_dir/process && -r $state_dir/output ]]; then
                report_unexpected_stop
                exit 1
            fi
            clear_state
            printf 'Not recording\n'
        fi
        ;;
    *) usage ;;
esac
