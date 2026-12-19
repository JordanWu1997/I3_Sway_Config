#!/usr/bin/env bash
# Register an additional X11 login entry that prepares wal before starting i3.
set -e
repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
sudo install -m 755 "$repo_dir/config/i3/share/i3-themed-session" /usr/local/bin/i3-themed-session
sudo install -m 644 "$repo_dir/config/i3/share/i3-themed.desktop" /usr/share/xsessions/i3-themed.desktop
printf 'Installed i3 (themed). Select it at the login screen for first-frame colors.\n'
"$repo_dir/config/i3/theme/install.sh" "$HOME/.config/i3/theme" "$repo_dir/config/i3/theme/color_files"
