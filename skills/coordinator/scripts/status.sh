#!/bin/bash
# status.sh: a live progress board for a coordinator run. Read-only; redraws every 20 s until you press Ctrl-C.
# Usage: status.sh <run-dir> [run-label] [repo-path] [state-file]   (state-file also as STATE_FILE; default <run-dir>/STATE.md)
# BRANCHES (default "main", for example BRANCHES="main dev") names the remote branches to show when a repo path is
# given; for each branch after the first, it also shows the commit count <previous>..<branch>.
# Shows each hc worker's state (filtered by --label run=<run-label> unless run-label is empty, "-" or "all"), what
# waits for the coordinator (watch-ready.sh --list: completion lines with no COLLECTED line, and pending actions),
# the last lines under "## Done" in gate/queue.md, and the last eight log lines of the run record.
# Open it in a terminal tab the user can see. It reads files and asks git and hc; it changes nothing.
RUN=${1:?usage: status.sh <run-dir> [run-label] [repo-path] [state-file]}
RUN_LABEL=${2:-}
REPO=$3
export STATE_FILE=${4:-${STATE_FILE:-$RUN/STATE.md}}
HERE=$(cd "$(dirname "$0")" && pwd)
short() { cut -c1-140 | sed -E 's/([0-9a-f]{9})[0-9a-f]{31}/\1/g'; }
while :; do
  clear 2>/dev/null || printf '\033[2J\033[H'
  echo "$(basename "$RUN") · run=${RUN_LABEL:-all}  $(date '+%H:%M:%S')  (refreshes every 20 s, Ctrl-C to stop)"
  if [ -n "$REPO" ]; then
    line="Remote"; prev=; pb=
    for b in ${BRANCHES:-main}; do
      sha=$(git -C "$REPO" ls-remote origin "refs/heads/$b" 2>/dev/null | cut -f1)
      line="$line  $b: ${sha:0:9}"
      if [ -n "$prev" ] && [ -n "$sha" ]; then
        line="$line ($pb..$b: $(git -C "$REPO" rev-list --count "$prev..$sha" 2>/dev/null || echo "? (fetch needed)"))"
      fi
      prev=$sha; pb=$b
    done
    echo "$line"
  fi
  echo
  echo "== Workers =="
  if [ -n "$RUN_LABEL" ] && [ "$RUN_LABEL" != "-" ] && [ "$RUN_LABEL" != "all" ]; then
    HC_CMD=(hc ls --label "run=$RUN_LABEL" --json)
  else
    HC_CMD=(hc ls --json)
  fi
  "${HC_CMD[@]}" 2>/dev/null | python3 -c '
import json, sys
try:
    terms = json.load(sys.stdin).get("terminals", [])
except Exception:
    terms = []
for t in terms:
    name = t.get("name") or t.get("address", "?")
    status = t.get("status") or t.get("state", "?")
    addr = t.get("address", "")
    agent = t.get("agent", "")
    print("  %-18s %-10s %-8s %s" % (name, status, addr, agent))
if not terms:
    print("  (no matching live hc terminals)")
'
  echo
  echo "== Waiting for the coordinator =="
  out=$(bash "$HERE/watch-ready.sh" --list "$RUN" | short)
  if [ -n "$out" ]; then printf '%s\n' "$out" | sed 's/^/  /'; else echo "  (nothing)"; fi
  if [ -f "$RUN/gate/queue.md" ]; then
    echo
    echo "== Gate, last 5 =="
    awk '/^## /{ d = ($0 ~ /^## Done[[:space:]]*$/); next } d && NF' "$RUN/gate/queue.md" | tail -5 | short | sed 's/^/  /'
  fi
  echo
  echo "== $(basename "$STATE_FILE"), last 8 log lines =="
  awk '/^## Log/{ f = 1; next } /^## /{ f = 0 } f && /^- /' "$STATE_FILE" 2>/dev/null | tail -8 | short | sed 's/^/  /'
  sleep 20
done
