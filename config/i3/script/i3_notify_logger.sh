#!/usr/bin/env bash

# https://gitlab.com/dwt1/dotfiles/-/blob/master/.local/bin/notify-log

logfile=${1:-$HOME/.config/dunst/log.txt}
lockfile=${logfile}.lock

umask 077
mkdir -p -- "$(dirname -- "$logfile")" || exit 1
touch -- "$logfile" "$lockfile" || exit 1
chmod 600 -- "$logfile" "$lockfile" || exit 1

# Keep complete records from the last 30 days. Lock both appends and pruning so
# a notification cannot be written to an old inode during the atomic rename.
prune_log() (
  local cutoff temporary
  flock -x 9 || exit 1
  cutoff=$(date -d '30 days ago' '+%Y-%m-%d %H:%M:%S') || exit 1
  temporary=$(mktemp "${logfile}.rotate.XXXXXX") || exit 1
  if awk -v cutoff="$cutoff" '
    /^--- [0-9]/ { keep = (substr($0, 5, 19) >= cutoff) }
    keep { print }
  ' "$logfile" > "$temporary"; then
    chmod 600 -- "$temporary" && mv -f -- "$temporary" "$logfile" || exit 1
  else
    rm -f -- "$temporary"
    exit 1
  fi
) 9>>"$lockfile"

declare -a MSGBUF=()
STATE=off
MSGTIME=

printbuf() {
  [[ $STATE == on && ${#MSGBUF[@]} -gt 0 ]] || return
  JOINED=$(printf '%s' "${MSGBUF[@]}")
  JOINED=${JOINED%,}
  # v2 keeps empty Notify string arguments, so the history viewer can reliably
  # distinguish app name, icon, summary, and body. Older records stay readable.
  (
    flock -x 9 || exit 1
    printf "%s\n%s\n" "--- ${MSGTIME} v2 ---" "${JOINED}" >> "$logfile"
  ) 9>>"$lockfile"
}

procmsg() {
  if [[ "${1}" =~ member=Notify$ ]]; then
    printbuf
    STATE=on
    MSGTIME=$(date '+%Y-%m-%d %H:%M:%S')
    MSGBUF=()
  elif [[ -z $1 || $1 == method\ call* || $1 == signal* ]]; then
    printbuf
    STATE=off
  else
   if [[ "${STATE}" == "on" ]]; then
      # dbus-monitor indents arguments; drop the indent, keep the rest verbatim
      local arg=${1#"${1%%[![:space:]]*}"}
      if [[ "${arg}" =~ ^string ]]; then
        case "${arg}" in
          "string \"urgency\"") ;;
          "string \"sender-pid\"") ;;
          *)
            MSGBUF+=("${arg},")
          ;;
        esac
      fi
    fi
  fi
}

# Replace a copy left running from an earlier login (see i3_single_instance.sh)
source "$(dirname "$(readlink -f "$0")")/i3_single_instance.sh"

prune_log || exit 1
# Prune during quiet sessions too, when no new notifications arrive.
(while sleep 3600; do prune_log; done) &
janitor_pid=$!
trap 'kill "$janitor_pid" 2>/dev/null || true' EXIT

dbus-monitor "interface='org.freedesktop.Notifications'" | \
    while IFS= read -r line; do
      procmsg "$line"
    done
