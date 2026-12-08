#!/usr/bin/env bash

# Wrong message
show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

# Help message
show_help_message () {
    echo "Usage:"
    echo "  i3_MPRIS_notification.sh [options]"
    echo ""
    echo "OPTIONS"
    echo "  [playing] [PLAYER]: show playing (of PLAYER when given)"
    echo "  [playing_all]: show all playing"
    echo "  [player_all]: show all players"
}

MPRIS_notification () {
    ICON="$HOME/.config/i3/share/64x64/video_player.png"
    case $1 in
        "playing")
            local player_args=()
            [[ -n ${2:-} ]] && player_args=(-p "$2")
            PLAYING=$(playerctl "${player_args[@]}" metadata --format "Title: {{ title }}\nArtist: {{ artist }}\nAlbum: {{ album }}")
            notify-send -a 'Media' -u low 'Now playing' "${PLAYING:-No media is playing}" --icon="$ICON"
            ;;
        "playing_all")
            PLAYING=$(playerctl metadata -a --format "Title: {{ title }}\nArtist: {{ artist }}\nAlbum: {{ album }}\n")
            notify-send -a 'Media' -u low 'All playing media' "${PLAYING:-No media is playing}" --icon="$ICON"
            ;;
        "player_all")
            PLAYING=$(playerctl --list-all)
            notify-send -a 'Media' -u low 'Media players' "${PLAYING:-No active media players}" --icon="$ICON"
            ;;
        "read_playing")
            PLAYING=$(playerctl metadata --format "Title: {{ title }}\nArtist: {{ artist }}\nAlbum: {{ album }}")
            notify-send -a 'Media' -u low 'Now playing' "${PLAYING:-No media is playing}" --icon="$ICON"
            if [[ -n $PLAYING ]]; then
                espeak -v zh+f3 "$(playerctl metadata --format 'Now playing: {{ title }}')"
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
MPRIS_notification "$@"
