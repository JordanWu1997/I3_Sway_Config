#!/usr/bin/env bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_spotifyd_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [playing]: show current playing"
    echo "  [status]: show current spotifyd status"
    echo "  [enable]: enable spotifyd"
    echo "  [disable]: disable spotifyd"
    echo "  [reload]: reload spotifyd"
    echo "  [attach]: attach spotifyd to spt"
    echo "  [reload_and_attach]: reload spotifyd and attach it to spt"
    echo "  [enable_track_repeat]: enable track repeat with spt"
    echo "  [disable_track_repat]: disable track repeat with spt"
}

spotifyd_operation () {
    ICON="$HOME/.config/i3/share/64x64/spotify.png"
    NOTIFY_ID=70920199
    case $1 in
        "status")
            if [[ -n $(pgrep -f ^spotifyd) ]]; then
                notify-send -a "Spotifyd" 'Service status' 'Running' --icon="$ICON"
            else
                notify-send -a "Spotifyd" 'Service status' 'Stopped' --icon="$ICON"
            fi
            ;;
        "playing")
            PODCAST=$(spt playback --device 'spotifyd' --format "%h")
            if [[ $PODCAST == 'None' ]]; then
                PLAYING=$(spt playback --device 'spotifyd' --format "Title: %t\nArtist: %a\nAlbum: %a")
            else
                PLAYING=$(spt playback --device 'spotifyd' --format "Title: %t\nPublisher: %a\nPodcast: %h")
            fi
            notify-send -a "Spotifyd" -u low -r "$NOTIFY_ID" 'Now playing' "${PLAYING:-No playback details available}" --icon="$ICON"
            ;;
        "enable")
            spotifyd || { notify-send -a 'Spotifyd' -u critical 'Service start failed' 'Could not start spotifyd' --icon="$ICON"; return 1; }
            notify-send -a "Spotifyd" 'Service status' 'Started' --icon="$ICON"
            ;;
        "disable")
            if pgrep -u "$USER" -x spotifyd >/dev/null; then
                killall spotifyd || { notify-send -a 'Spotifyd' -u critical 'Service stop failed' 'Could not stop spotifyd' --icon="$ICON"; return 1; }
            fi
            notify-send -a "Spotifyd" 'Service status' 'Stopped' --icon="$ICON"
            ;;
        "attach")
            spt playback --transfer spotifyd || { notify-send -a 'Spotifyd' -u normal 'Transfer failed' 'Could not move playback to spotifyd' --icon="$ICON"; return 1; }
            notify-send -a "Spotifyd" 'Playback transferred' 'spt is now using spotifyd' --icon="$ICON"
            ;;
        "reload")
            killall spotifyd 2>/dev/null || true
            spotifyd || { notify-send -a 'Spotifyd' -u critical 'Service restart failed' 'Could not start spotifyd again' --icon="$ICON"; return 1; }
            notify-send -a "Spotifyd" 'Service status' 'Restarted' --icon="$ICON"
            ;;
        "reload_and_attach")
            killall spotifyd 2>/dev/null || true
            spotifyd || { notify-send -a 'Spotifyd' -u critical 'Service restart failed' 'Could not start spotifyd again' --icon="$ICON"; return 1; }
            sleep 1.5
            spt playback --transfer spotifyd || { notify-send -a 'Spotifyd' -u normal 'Transfer failed' 'spotifyd restarted, but playback could not be moved' --icon="$ICON"; return 1; }
            notify-send -a "Spotifyd" 'Service status' 'Restarted; spt playback moved to spotifyd' --icon="$ICON"
            ;;
        "enable_track_repeat")
            ps -aux | grep "bash ${I3_SCRIPT}/i3_spt_track_repeat.sh" | \
                awk 'NR==1 {print $2}' | xargs -I {} kill {}
            notify-send -a "Spotifyd" -u low 'Track repeat' 'Starting repeat' --icon="$ICON"
            i3_spt_track_repeat.sh
            ;;
        "disable_track_repeat")
            ps -aux | grep "bash ${I3_SCRIPT}/i3_spt_track_repeat.sh" | \
                awk 'NR==1 {print $2}' | xargs -I {} kill {}
            notify-send -a "Spotifyd" -u low 'Track repeat' 'Stopped repeat' --icon="$ICON"
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac

}

# Main
spotifyd_operation $1
