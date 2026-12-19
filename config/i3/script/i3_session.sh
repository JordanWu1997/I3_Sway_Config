#!/usr/bin/env bash
# Select "i3 (themed)" at login to load colors before i3 reads Xresources.

[[ -r $HOME/.profile ]] && . "$HOME/.profile"
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
for dir in "$script_dir" "$HOME/.local/bin"; do
    [[ -d $dir ]] || continue
    case :$PATH: in *:"$dir":*) ;; *) PATH="$dir:$PATH" ;; esac
done
export PATH I3_SCRIPT="$script_dir"
export XDG_CURRENT_DESKTOP=i3 XDG_SESSION_DESKTOP=i3 XDG_SESSION_TYPE=x11

log="${XDG_STATE_HOME:-$HOME/.local/state}/i3/theme-startup.log"
mkdir -p -- "${log%/*}"
if "$script_dir/i3_theme_state.sh" startup >"$log" 2>&1; then
    export I3_THEME_PREPARED=1
else
    printf 'Theme preparation failed; i3 will use fallback colors. See %s\n' "$log" >&2
fi
exec i3 "$@"
