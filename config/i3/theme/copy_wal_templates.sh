#!/usr/bin/env bash
# Download pywal's bundled color schemes and create local 16-color source files.
set -euo pipefail

theme_dir=${1:-$HOME/.config/i3/theme}
source_dir="$theme_dir/pywal/pywal/colorschemes"
template_dir="$theme_dir/templates"

command -v git >/dev/null || { printf 'git is required to download pywal themes\n' >&2; exit 1; }
command -v python3 >/dev/null || { printf 'python3 is required to read pywal themes\n' >&2; exit 1; }
mkdir -p -- "$theme_dir" "$template_dir"
if [[ ! -d $source_dir/dark || ! -d $source_dir/light ]]; then
    [[ ! -e $theme_dir/pywal ]] || { printf 'Incomplete pywal download at %s\n' "$theme_dir/pywal" >&2; exit 1; }
    git clone --depth 1 https://github.com/dylanaraps/pywal.git "$theme_dir/pywal"
fi

python3 - "$source_dir" "$template_dir" <<'PY'
import json
import pathlib
import re
import sys

source_dir = pathlib.Path(sys.argv[1])
template_dir = pathlib.Path(sys.argv[2])
count = 0
for variant in ("dark", "light"):
    for source in sorted((source_dir / variant).glob("*.json")):
        name = source.stem if variant == "dark" else "light-" + source.stem
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", name):
            continue
        target_dir = template_dir / name
        target = target_dir / (name + "_colors")
        if target.exists():
            continue  # Keep any locally edited source palette.
        colors = json.loads(source.read_text())["colors"]
        palette = [colors[f"color{i}"] for i in range(16)]
        if any(not re.fullmatch(r"#[0-9A-Fa-f]{6}", color) for color in palette):
            raise ValueError(f"Invalid colors in {source}")
        target_dir.mkdir(parents=True, exist_ok=True)
        target.write_text("".join(json.dumps(color) + "\n" for color in palette))
        count += 1
print(f"Prepared {count} new pywal palette sources in {template_dir}")
PY
