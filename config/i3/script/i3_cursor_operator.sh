#!/usr/bin/env bash

STARTUP_CONFIG="$HOME/.config/i3/config.d/i3_startup.config"
WINDOW_CONFIG="$HOME/.config/i3/config.d/i3_window.config"
BINDKEY_CONFIG="$HOME/.config/i3/config.d/i3_bindkey.config"
CUSTOM_CONFIG="$HOME/.config/i3/config.d/i3_custom.config"
MODE_CONFIG="$HOME/.config/i3/config.d/i3_mode.config"
COL_UNCLUTTER=$(awk '$0~/exec --no-startup-id unclutter/ {print NR}' ${STARTUP_CONFIG})
COL_FOCUS=$(awk '$0~/focus_follows_mouse/ {print NR}' ${WINDOW_CONFIG})
COL_WARP=$(awk '$0~/mouse_warping/ {print NR}' ${WINDOW_CONFIG})
UNCLUTTER_OPTION="--start-hidden"
TIMEOUT=3 # Unit: second
ICON="$HOME/.config/i3/share/64x64/cursor.png"

show_wrong_usage_message () {
    echo "Wrong Usage:"
    echo "  $0"
}

show_help_message () {
    echo "Usage:"
    echo "  i3_cursor_operator.sh [operations]"
    echo ""
    echo "OPERATIONS"
    echo "  [enable_unclutter]: enable unclutter (cursor auto-hiding)"
    echo "  [disable_unclutter]: disable unclutter"
    echo "  [set_unclutter_as_default]: enable unclutter as default"
    echo "  [set_no_unclutter_as_default]: disable unclutter as default"
    echo "  [enable_focus_follows_mouse]: set i3wm focus_follows_mouse to yes"
    echo "  [disable_focus_follows_mouse]: set i3wm focus_follows_mouse to no"
    echo "  [enable_mouse_follows_focus]: move cursor after focus changes"
    echo "  [disable_mouse_follows_focus]: do not move cursor after focus changes"
    echo "  [move_cursor_inside_window]: move cursor to inside focus window"
}

move_cursor_inside_window () {
    # Source Code: https://github.com/i3/i3/issues/2971
    WINDOW=$(xdotool getwindowfocus)
    # This brings in variables WIDTH and HEIGHT
    eval `xdotool getwindowgeometry --shell $WINDOW`
    CENTER_X=`expr $WIDTH / 2`
    CENTER_Y=`expr $HEIGHT / 2`
    BLOCK_W=`expr $WIDTH / 3`
    BLOCK_H=`expr $HEIGHT / 3`
    case $1 in
        "1")
            TX=`expr $CENTER_X - $BLOCK_W`
            TY=`expr $CENTER_Y - $BLOCK_H`
            ;;
        "2")
            TX=$CENTER_X
            TY=`expr $CENTER_Y - $BLOCK_H`
            ;;
        "3")
            TX=`expr $CENTER_X + $BLOCK_W`
            TY=`expr $CENTER_Y - $BLOCK_H`
            ;;
        "4")
            TX=`expr $CENTER_X - $BLOCK_W`
            TY=$CENTER_Y
            ;;
        "5"|"")
            TX=$CENTER_X
            TY=$CENTER_Y
            ;;
        "6")
            TX=`expr $CENTER_X + $BLOCK_W`
            TY=$CENTER_Y
            ;;
        "7")
            TX=`expr $CENTER_X - $BLOCK_W`
            TY=`expr $CENTER_Y + $BLOCK_H`
            ;;
        "8")
            TX=$CENTER_X
            TY=`expr $CENTER_Y + $BLOCK_H`
            ;;
        "9")
            TX=`expr $CENTER_X + $BLOCK_W`
            TY=`expr $CENTER_Y + $BLOCK_H`
            ;;
        "top_titlebar")
            TX=$CENTER_X
            TY=`expr $CENTER_Y - $HEIGHT / 2`
            TY=`expr $TY - 10`
            ;;
        *)
            return
    esac
    xdotool mousemove -window $WINDOW $TX $TY
}

cursor_operation () {
    case $1 in
        "enable_unclutter")
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Starting' --icon="$ICON"
            unclutter --timeout ${TIMEOUT} ${UNCLUTTER_OPTION}
            ;;
        "disable_unclutter")
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Stopping' --icon="$ICON"
            killall unclutter
            ;;
        "set_unclutter_as_default")
            sed -i "${COL_UNCLUTTER} s/.*/exec \-\-no\-startup\-id unclutter \-\-timeout ${TIMEOUT} ${UNCLUTTER_OPTION}/" "${STARTUP_CONFIG}" || return 1
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Enabled at startup' --icon="$ICON"
            ;;
        "set_no_unclutter_as_default")
            sed -i "${COL_UNCLUTTER} s/.*/\#exec \-\-no\-startup\-id unclutter \-\-timeout ${TIMEOUT} ${UNCLUTTER_OPTION}/" "${STARTUP_CONFIG}" || return 1
            notify-send -a 'i3 Mouse' -u low 'Cursor auto-hide' 'Disabled at startup' --icon="$ICON"
            ;;
        "enable_focus_follows_mouse")
            sed -i "${COL_FOCUS} s/.*/focus_follows_mouse yes/" "$WINDOW_CONFIG" || return 1
            sed -i "${COL_WARP} s/.*/mouse_warping output/" "$WINDOW_CONFIG" || return 1
            i3-msg reload >/dev/null || return 1
            notify-send -a 'i3 Mouse' -u low 'Focus follows mouse' 'On' --icon="$ICON"
            ;;
        "disable_focus_follows_mouse")
            sed -i "${COL_FOCUS} s/.*/focus_follows_mouse no/" "$WINDOW_CONFIG" || return 1
            sed -i "${COL_WARP} s/.*/mouse_warping none/" "$WINDOW_CONFIG" || return 1
            i3-msg reload >/dev/null || return 1
            notify-send -a 'i3 Mouse' -u low 'Focus follows mouse' 'Off' --icon="$ICON"
            ;;
        "enable_mouse_follows_focus")
            for CONFIG in "${BINDKEY_CONFIG}" "${CUSTOM_CONFIG}" "${MODE_CONFIG}"; do
                # Change focus
                sed -i "s/Mod4+h focus left$/Mod4+h focus left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+j focus down$/Mod4+j focus down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+k focus up$/Mod4+k focus up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+l focus right$/Mod4+l focus right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left 50 px$/Mod4+Shift+h move left 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down 50 px$/Mod4+Shift+j move down 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up 50 px$/Mod4+Shift+k move up 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right 50 px$/Mod4+Shift+l move right 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left$/Mod4+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down$/Mod4+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up$/Mod4+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right$/Mod4+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Ctrl+Shift+h move left$/Mod4+Ctrl+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+j move down$/Mod4+Ctrl+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+k move up$/Mod4+Ctrl+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+l move right$/Mod4+Ctrl+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                # Resize window
                sed -i "s/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt$/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+j resize grow height 50 px or 5 ppt$/Ctrl+Mod1+j resize grow height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt$/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+l resize grow width 50 px or 5 ppt$/Ctrl+Mod1+l resize grow width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window/" ${CONFIG}
            done
            i3-msg reload
            ;;
        "disable_mouse_follows_focus")
            for CONFIG in "${BINDKEY_CONFIG}" "${CUSTOM_CONFIG}" "${MODE_CONFIG}"; do
                # Change focus
                sed -i "s/Mod4+h focus left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+h focus left/" ${CONFIG}
                sed -i "s/Mod4+j focus down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+j focus down/" ${CONFIG}
                sed -i "s/Mod4+k focus up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+k focus up/" ${CONFIG}
                sed -i "s/Mod4+l focus right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+l focus right/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+h move left 50 px/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+j move down 50 px/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+k move up 50 px/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right 50 px, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+l move right 50 px/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+h move left/" ${CONFIG}
                sed -i "s/Mod4+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+j move down/" ${CONFIG}
                sed -i "s/Mod4+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+k move up/" ${CONFIG}
                sed -i "s/Mod4+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Shift+l move right/" ${CONFIG}
                # Move window
                sed -i "s/Mod4+Ctrl+Shift+h move left, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+h move left/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+j move down, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+j move down/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+k move up, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+k move up/" ${CONFIG}
                sed -i "s/Mod4+Ctrl+Shift+l move right, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Mod4+Ctrl+Shift+l move right/" ${CONFIG}
                # Resize window
                sed -i "s/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+h resize shrink width 50 px or 5 ppt/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+j resize grow height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+j resize grow height 50 px or 5 ppt/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+k resize shrink height 50 px or 5 ppt/" ${CONFIG}
                sed -i "s/Ctrl+Mod1+l resize grow width 50 px or 5 ppt, exec --no-startup-id \$I3_SCRIPT\/i3_cursor_operator.sh move_cursor_inside_window$/Ctrl+Mod1+l resize grow width 50 px or 5 ppt/" ${CONFIG}
            done
            i3-msg reload
            ;;
        "move_cursor_inside_window")
            move_cursor_inside_window $2
            ;;
        *)
            show_wrong_usage_message
            echo
            show_help_message
            exit
    esac
}

# Main
cursor_operation "$@"
