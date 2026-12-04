#!/usr/bin/env bash
# Whether RandR connection changes may replace a manually chosen layout.

display_key=${DISPLAY:-unknown}
display_key=${display_key//[^[:alnum:]]/_}
state_dir=${XDG_RUNTIME_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}}
state_file="$state_dir/i3-display-auto-$display_key"
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

enabled() {
    [[ ! -r $state_file ]] || [[ $(<"$state_file") == on ]]
}

set_state() {
    local value=$1 temporary
    mkdir -p -- "$state_dir" || return 1
    temporary=$(mktemp "$state_file.XXXXXX") || return 1
    printf '%s\n' "$value" > "$temporary"
    mv -f -- "$temporary" "$state_file"
}

notify_state() {
    command -v notify-send >/dev/null 2>&1 || return 0
    notify-send -a 'i3 Displays' -u low 'Automatic display layout' "$1" \
        --icon="$HOME/.config/i3/share/64x64/monitor.png" || true
}

case ${1:-} in
    enabled) enabled ;;
    status)
        if enabled; then
            printf 'Display auto layout | on · next monitor plug/unplug reapplies automatic layout\n'
        else
            printf 'Display auto layout | off (manual) · next monitor plug/unplug does not reapply auto layout\n'
        fi
        ;;
    show)
        if enabled; then
            notify_state 'On · the next monitor plug or unplug reapplies the automatic layout.'
        else
            notify_state 'Off · monitor plug/unplug will not reapply the automatic layout.'
        fi
        ;;
    enable)
        set_state on || exit 1
        "$script_dir/i3_display_operator.sh" auto "${2:-disable}" || exit $?
        notify_state 'On · the current layout was updated; the next monitor plug or unplug will reapply it.'
        ;;
    disable)
        set_state off || exit 1
        notify_state 'Off · monitor plug/unplug will not reapply the automatic layout.'
        ;;
    manual) set_state off ;;
    *) printf 'Usage: %s {enabled|status|show|enable [conky]|disable|manual}\n' "$0" >&2; exit 2 ;;
esac
