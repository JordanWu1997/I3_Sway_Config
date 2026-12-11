#!/usr/bin/env bash

# NOTE
# -- Source code
#   -- https://www.reddit.com/r/i3wm/comments/jct4ti/i3wm_gaps_cant_switch_ibus_method/
# -- In libpinyin, use [Ctrl]+[Shift]+[f] to switch between SC and TC
#   -- https://blog.csdn.net/shenyuan12/article/details/109485174

ICON="$HOME/.config/i3/share/64x64/language.png"
CURRENT_ENGINE=$(ibus engine)
#ENGINES=("xkb:us::eng" "chewing" "libpinyin")
ENGINES=("xkb:us::eng" "chewing")

# Check if an engine is installed
is_engine_installed () {
    ibus list-engine | grep -q "$1"
}

# Get current engine index
CURRENT_ENGINE_INDEX=-1
for i in "${!ENGINES[@]}"; do
    if [ "${ENGINES[$i]}" == "${CURRENT_ENGINE}" ]; then
        CURRENT_ENGINE_INDEX=$i
        break
    fi
done

# Find the next available engine (one pass over the list, so it cannot loop forever
# when no engine is installed or ibus is not running)
NEXT_ENGINE_INDEX=$((CURRENT_ENGINE_INDEX + 1))
NEXT_ENGINE=""
for (( tries = 0; tries < ${#ENGINES[@]}; tries++ )); do
    # When cycle to the last element
    if [ "${NEXT_ENGINE_INDEX}" -ge "${#ENGINES[@]}" ]; then
        NEXT_ENGINE_INDEX=0
    fi
    # Check if the engine is installed
    if is_engine_installed "${ENGINES[${NEXT_ENGINE_INDEX}]}"; then
        NEXT_ENGINE="${ENGINES[${NEXT_ENGINE_INDEX}]}"
        break
    fi
    NEXT_ENGINE_INDEX=$((NEXT_ENGINE_INDEX + 1))
done
if [[ -z ${NEXT_ENGINE} ]]; then
    notify-send -a 'Input method' -u normal 'Could not switch input method' \
        "None of ${ENGINES[*]} is available (is ibus running?)" --icon="$ICON"
    exit 1
fi

# Cycle to next engine
if ibus engine "${NEXT_ENGINE}"; then
    notify-send -a 'Input method' -u low 'Keyboard input changed' "$NEXT_ENGINE" --icon="$ICON"
else
    notify-send -a 'Input method' -u normal 'Could not switch input method' "$NEXT_ENGINE" --icon="$ICON"
    exit 1
fi
