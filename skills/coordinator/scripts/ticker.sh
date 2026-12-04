#!/bin/bash
# ticker.sh — send short tick messages to standing monitor lanes (`/loop` sent through `hc send` does not start).
# Usage: ticker.sh <run-dir> <lane:seconds> [<lane:seconds> …]   (run as a background job; stop it by its task)
# Example: ticker.sh ~/run mon-nr:180 mon-logs:180 mon-cf:900
# Skips a lane that is working. The tick text is short. It names <run-dir>/brief-<lane>.md or common.md only when
# that file changed since the lane's last delivered tick, so lanes do not re-read unchanged rules and fill their context.
# Exits with "TICKER-STOP: <lane> <reason>" when a lane is gone, blocked or in error, or when a send fails, so the end
# of the background job wakes the coordinator. Fix or close the lane, then start the ticker again.
RUN=${1:?usage: ticker.sh <run-dir> <lane:seconds> …}; shift
[ $# -gt 0 ] || { echo "usage: ticker.sh <run-dir> <lane:seconds> …" >&2; exit 2; }
ST="$RUN/tools/.ticker"; mkdir -p "$ST"
mtime() { stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo 0; }
stop() { echo "$(date -u +%H:%MZ) TICKER-STOP: $1 $2"; exit 0; }
lane_status() {  # "<status> <state>", or "gone"
  hc get "$1" --json 2>/dev/null | python3 -c 'import json, sys
try: t = json.load(sys.stdin)
except Exception: print("gone"); sys.exit(0)
print(t.get("status") or "none", t.get("state") or "none")'
}
lanes=(); every=(); next=(); n=()
for a in "$@"; do lanes+=("${a%%:*}"); every+=("${a##*:}"); next+=(0); n+=(0); done
tick() {  # $1 lane, $2 tick number
  local lane=$1 st state f key m msg i changed="" kf=() kv=()
  read -r st state <<< "$(lane_status "$lane")"
  if [ "$st" = gone ] || [ "$state" != live ]; then stop "$lane" "gone"; fi
  case $st in
    working) echo "$(date -u +%H:%MZ) skip $lane (working)"; return ;;
    blocked|error) stop "$lane" "$st (read with hc read $lane)" ;;
  esac
  for f in "$RUN/brief-$lane.md" "$RUN/common.md"; do
    [ -f "$f" ] || continue
    key="$ST/$lane.$(basename "$f").mtime"; m=$(mtime "$f")
    [ "$(cat "$key" 2>/dev/null)" = "$m" ] || { changed="$changed $f"; kf+=("$key"); kv+=("$m"); }
  done
  msg="Coordinator: tick $2. Run one tick as your brief says."
  [ -n "$changed" ] && msg="$msg Changed since your last tick, re-read:$changed."
  hc send "$lane" "$msg" >/dev/null 2>&1 || stop "$lane" "send failed ($st)"
  for i in "${!kf[@]}"; do printf '%s\n' "${kv[$i]}" > "${kf[$i]}"; done  # only after the send went through
  echo "$(date -u +%H:%MZ) tick $2 $lane${changed:+ (re-read)}"
}
while :; do
  for i in "${!lanes[@]}"; do
    if [ "$SECONDS" -ge "${next[$i]}" ]; then
      n[$i]=$((n[$i]+1)); tick "${lanes[$i]}" "${n[$i]}"; next[$i]=$((SECONDS+every[$i]))
    fi
  done
  sleep 10
done
