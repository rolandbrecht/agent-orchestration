#!/bin/bash
# watch-ready.sh — wake the coordinator when a lane, review, gate or monitor writes a completion line.
# Usage: watch-ready.sh <run-dir> [timeout-seconds] [run-label]   (one per run, as a background job; default 1200 s)
#        watch-ready.sh --list <run-dir>                           (print what is not collected yet, then exit)
# A completion line follows the grammar in templates/lane-brief.md (Completion lines): "<KIND> <lane> <revision> …",
# KIND one of READY ASK REVIEW SIGNAL ROTATE GATE, at the start of a line (a leading "- ", "* ", "> " or ` is ignored).
# Files read: <run-dir>/handover-*.md, review-*.md, signals/*.md, monitor/*.md, the "## Done" section of
# gate/queue.md, and the files that READY_GLOBS matches (space-separated globs relative to <run-dir>).
# A line is collected when the run record (STATE_FILE, default <run-dir>/STATE.md) has a line that contains
# "COLLECTED <KIND> <lane> <revision> |". The watcher keeps no state of its own. It prints CHANGED: with every line
# that is not collected, at once if there are any, so append the COLLECTED line for each before you start it again.
# Otherwise it waits until such a line is written, or prints TIMEOUT.
# With a run-label (as in `hc run --label run=<run-label>`; "all" for every live terminal), it also prints STOPPED:
# when a terminal it saw working stops without a new completion line. It skips terminals labelled role=monitor
# (they go idle after every tick) and every cycle in which hc does not answer. A lane that goes idle or done can still
# wait on its own background job, so it is reported only after it stays out of "working" for STOP_GRACE seconds
# (default 600); a lane that is blocked (dialog), finished or gone is reported at once.
# --list prints "UNCOLLECTED: <line>  (<file>)" for each line that is not collected, and "PENDING: <record line>" for
# each "COLLECTED … | pending: …" line with no "OUTCOME <KIND> <lane> <revision> |" line after it.
LIST=; [ "$1" = --list ] && { LIST=1; shift; }
RUN=${1:?usage: watch-ready.sh [--list] <run-dir> [timeout-seconds] [run-label]}
STATE=${STATE_FILE:-$RUN/STATE.md}
RUN_LABEL=$3
RE='^[-*> `]*(READY|ASK|REVIEW|SIGNAL|ROTATE|GATE) [a-z0-9][a-z0-9_-]* [A-Za-z0-9._-]+( |$)'
completion_lines() {  # <file> TAB <line>; the first file wins for a key
  local files=() globs=() g f q="$RUN/gate/queue.md"
  set -f; read -r -a globs <<< "$READY_GLOBS"; set +f
  shopt -s nullglob
  files=("$RUN"/handover-*.md "$RUN"/review-*.md "$RUN"/signals/*.md "$RUN"/monitor/*.md)
  for g in "${globs[@]}"; do files+=("$RUN"/$g); done
  shopt -u nullglob
  { for f in "${files[@]}"; do
      [ -f "$f" ] && grep -E "$RE" "$f" | awk -v f="$f" '{ sub(/^[-*> `]*/, ""); print f "\t" $0 }'
    done
    [ -f "$q" ] && awk '/^## /{ d = ($0 ~ /^## Done[[:space:]]*$/); next } d' "$q" | grep -E "$RE" |
      awk -v f="$q" '{ sub(/^[-*> `]*/, ""); print f "\t" $0 }'
  } | awk -F'\t' '{ split($2, a, " "); k = a[1] " " a[2] " " a[3] } !(k in s) { s[k] = 1; print }'
}
uncollected() {
  local f l k1 k2 k3 rest
  completion_lines | while IFS=$'\t' read -r f l; do
    read -r k1 k2 k3 rest <<< "$l"
    grep -q -F -- "COLLECTED $k1 $k2 $k3 |" "$STATE" 2>/dev/null || printf '%s\t%s\n' "$f" "$l"
  done
}
pending() {
  [ -f "$STATE" ] || return 0
  awk '
    function key(tag,   k) { k = $0; sub(".* " tag " ", "", k); sub(/ \|.*/, "", k); return k }
    / COLLECTED [A-Z]+ [^ ]+ [^ ]+ \| / { k = key("COLLECTED"); if ($0 ~ /\| *pending:/) { p[k] = $0; o[++n] = k }; next }
    / OUTCOME [A-Z]+ [^ ]+ [^ ]+ \| / { delete p[key("OUTCOME")] }
    END { for (i = 1; i <= n; i++) if (o[i] in p) { print "PENDING: " p[o[i]]; delete p[o[i]] } }' "$STATE"
}
PY='import json, sys
try: terms = json.load(sys.stdin)["terminals"]
except Exception: sys.exit(0)
print("__ok__")
for t in terms: print(t.get("name") or t.get("address", "?"), t.get("status") or t.get("state", ""))'
working() {  # "<name> <status>" per terminal that is not a monitor; fails when hc does not answer
  local sel=() mons all
  [ "$RUN_LABEL" = all ] || [ "$RUN_LABEL" = - ] || sel=(--label "run=$RUN_LABEL")
  mons=$(hc ls "${sel[@]}" --label role=monitor --json 2>/dev/null | python3 -c "$PY")
  all=$(hc ls "${sel[@]}" --json 2>/dev/null | python3 -c "$PY")
  [ "${mons%%$'\n'*}" = __ok__ ] && [ "${all%%$'\n'*}" = __ok__ ] || return 1
  printf '%s\n' "$all" | awk -v m=" $(printf '%s\n' "$mons" | awk 'NR > 1 { printf "%s ", $1 }')" \
    'NR > 1 && index(m, " " $1 " ") == 0'
}
show() { awk -F'\t' '{ print substr($2, 1, 240) "  (" $1 ")" }'; }
if [ -n "$LIST" ]; then
  uncollected | show | sed 's/^/UNCOLLECTED: /'
  pending | cut -c1-260
  exit 0
fi
end=$((SECONDS + ${2:-1200})); busy=; idle=; GRACE=${STOP_GRACE:-600}
while :; do
  fresh=$(uncollected)
  [ -n "$fresh" ] && { echo "CHANGED:"; printf '%s\n' "$fresh" | show; exit 0; }
  if [ -n "$RUN_LABEL" ] && rows=$(working); then
    nidle=
    for w in $busy; do
      st=$(printf '%s\n' "$rows" | awk -v n="$w" '$1 == n { print $2 }')
      [ "$st" = working ] && continue
      case "$st" in
        idle|done)
          t0=$(printf '%s\n' $idle | awk -F= -v n="$w" '$1 == n { print $2 }'); t0=${t0:-$SECONDS}
          [ $((SECONDS - t0)) -ge "$GRACE" ] &&
            { echo "STOPPED: $w $st for $((SECONDS - t0)) s with no new completion line (read with hc read $w)"; exit 0; }
          nidle="$nidle $w=$t0" ;;
        *) echo "STOPPED: $w ${st:-gone} with no new completion line (read with hc read $w)"; exit 0 ;;
      esac
    done
    idle=$nidle
    busy=$({ printf '%s\n' "$rows" | awk '$2 == "working" { print $1 }'; printf '%s\n' $idle | cut -d= -f1; } |
      sed '/^$/d' | sort -u | tr '\n' ' ')
  fi
  [ "$SECONDS" -ge "$end" ] && { echo "TIMEOUT: nothing new"; exit 0; }
  sleep 20
done
