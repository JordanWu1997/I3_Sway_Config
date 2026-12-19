#!/usr/bin/env bash
# Persist the chosen i3 theme and prepare Xresources before i3 parses its config.

set -u
umask 077

state_file="${XDG_STATE_HOME:-$HOME/.local/state}/i3/theme-startup"
wallpaper="$HOME/.config/i3/share/default_wallpaper"
provider="$(dirname -- "${BASH_SOURCE[0]}")/i3_palette_provider.sh"
cache_resources="$HOME/.cache/wal/colors.Xresources"

validate() {
    local mode=${1:-} value
    (( $# )) && shift
    case $mode in
        wal9|wal16)
            while (( $# )); do
                case $1 in
                    -s|-t) shift ;;
                    --saturate)
                        (( $# >= 2 )) || return 2
                        value=$2
                        [[ $value =~ ^(0\.[0-9]+|1(\.0+)?)$ ]] || return 2
                        shift 2 ;;
                    *) printf 'Unsupported wal option: %s\n' "$1" >&2; return 2 ;;
                esac
            done ;;
        builtin|template)
            (( $# == 1 )) && [[ $1 =~ ^[[:alnum:]_.-]+$ ]] || return 2 ;;
        feh|legacy-template) (( $# == 0 )) || return 2 ;;
        *) printf 'Unknown theme mode: %s\n' "$mode" >&2; return 2 ;;
    esac
}

save() {
    local mode=${1:-} temporary option
    validate "$@" || return $?
    shift
    mkdir -p -- "${state_file%/*}" || return 1
    temporary=$(mktemp "${state_file}.XXXXXX") || return 1
    {
        printf '%s' "$mode"
        for option in "$@"; do printf ' %s' "$option"; done
        printf '\n'
    } > "$temporary"
    mv -f -- "$temporary" "$state_file"
}

load_saved() {
    saved=(wal9 -s -t)
    if [[ -r $state_file ]]; then
        read -r -a saved < "$state_file" || return 1
    fi
    (( ${#saved[@]} > 0 )) || { printf 'Saved theme state is empty: %s\n' "$state_file" >&2; return 1; }
    # Older state files stored only `template`, with the colors already cached.
    [[ ${saved[0]} == template && ${#saved[@]} == 1 ]] && saved=(legacy-template)
    validate "${saved[@]}"
}

startup() {
    local -a saved
    load_saved || return 1
    [[ -n ${DISPLAY:-} ]] || { printf 'No X11 DISPLAY is set\n' >&2; return 1; }
    if [[ -r $HOME/.Xresources ]]; then
        xrdb -merge "$HOME/.Xresources" || return 1
    fi
    local mode=${saved[0]}
    case $mode in
        wal9) "$provider" wallpaper9 "$wallpaper" "${saved[@]:1}" ;;
        wal16) "$provider" wallpaper16 "$wallpaper" "${saved[@]:1}" ;;
        feh)
            [[ -r $HOME/.Xresources ]] && xrdb -load "$HOME/.Xresources" || return 1
            feh --bg-scale "$wallpaper" ;;
        builtin|template|legacy-template)
            "$provider" "$mode" "${saved[@]:1}" && feh --bg-scale "$wallpaper" ;;
    esac
}

resources() {
    local -a saved
    load_saved || return 1
    case ${saved[0]} in
        wal9|wal16|builtin|template|legacy-template)
            [[ -r $cache_resources ]] || { printf 'Saved palette resources are missing: %s\n' "$cache_resources" >&2; return 1; } ;;
    esac
    if [[ -r $HOME/.Xresources ]]; then
        xrdb -load "$HOME/.Xresources" || return 1
    elif [[ ${saved[0]} == feh ]]; then
        printf 'Base Xresources are missing: %s/.Xresources\n' "$HOME" >&2
        return 1
    fi
    case ${saved[0]} in
        wal9|wal16|builtin|template|legacy-template)
            xrdb -merge "$cache_resources" ;;
    esac
}

status() {
    local -a saved
    load_saved || return 1
    case ${saved[0]} in
        wal9|wal16) printf 'Theme | wallpaper palette (%s; startup: default wallpaper; %s)\n' "${saved[0]}" "${saved[*]:1}" ;;
        builtin) printf 'Theme | pywal built-in: %s (startup: default wallpaper)\n' "${saved[1]:-unknown}" ;;
        template)
            if (( ${#saved[@]} == 1 )); then
                printf 'Theme | cached legacy template (startup: default wallpaper)\n'
            else
                printf 'Theme | local template: %s (startup: default wallpaper)\n' "${saved[1]}"
            fi ;;
        legacy-template) printf 'Theme | cached legacy template (startup: default wallpaper)\n' ;;
        feh) printf 'Theme | wallpaper only (startup: default wallpaper)\n' ;;
        *) printf 'Theme | unknown saved source\n' ;;
    esac
}

fallback() {
    [[ ${I3_THEME_PREPARED:-} == 1 ]] && return 0
    startup || return 1
    # A stock i3 login cannot prepare resources before config parsing. Reload
    # once wal has finished so the first session still reaches the right colors.
    local attempt
    for ((attempt=0; attempt<30; attempt++)); do
        if i3-msg -q reload >/dev/null 2>&1; then return 0; fi
        sleep 0.2
    done
    printf 'Could not reload i3 after applying the theme\n' >&2
    return 1
}

case ${1:-} in
    validate) shift; validate "$@" ;;
    save) shift; save "$@" ;;
    startup) [[ $# == 1 ]] || exit 2; startup ;;
    fallback) [[ $# == 1 ]] || exit 2; fallback ;;
    resources) [[ $# == 1 ]] || exit 2; resources ;;
    status) [[ $# == 1 ]] || exit 2; status ;;
    *) printf 'Usage: %s {validate|save MODE [OPTIONS...]|startup|fallback|resources|status}\n' "$0" >&2; exit 2 ;;
esac
