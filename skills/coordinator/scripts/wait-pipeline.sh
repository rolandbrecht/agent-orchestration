#!/bin/bash
# wait-pipeline.sh — wake when a Bitbucket pipeline ends, with one twg call per interval instead of a polling loop
# of tool calls. Start it as a background job; its exit is the wake.
# Usage: wait-pipeline.sh <workspace> <repo> <build-number> [timeout-seconds] [interval-seconds]
#        wait-pipeline.sh <workspace> <repo> --commit <sha> [timeout-seconds] [interval-seconds]
#   --commit waits for the newest pipeline that builds <sha> (full or short), for example `git rev-parse HEAD` after a
#   push. Bitbucket can take a minute to create it; until then the script keeps waiting.
# Defaults: timeout 1800 s, interval 60 s.
# Prints one line: "PIPELINE <n> <ref> COMPLETED <SUCCESSFUL|FAILED|STOPPED|…>", or "TIMEOUT: …".
WS=${1:?usage: wait-pipeline.sh <workspace> <repo> <build-number>|--commit <sha> [timeout] [interval]}
REPO=${2:?repo missing}
shift 2
SHA=; NUM=
if [ "$1" = --commit ]; then SHA=${2:?commit missing}; shift 2; else NUM=${1:?build number missing}; shift; fi
end=$((SECONDS + ${1:-1800})); interval=${2:-60}
while :; do
  if [ -n "$SHA" ]; then
    row=$(twg bb pipeline query --workspace "$WS" --repo "$REPO" --limit 20 -o json 2>/dev/null |
      jq -c --arg c "$SHA" 'first(.[] | select(.target.commit.hash // "" | startswith($c))) // empty' 2>/dev/null)
  else
    row=$(twg bb pipeline get --workspace "$WS" --repo "$REPO" --pipeline "$NUM" -o json 2>/dev/null |
      jq -c '.pipeline // .' 2>/dev/null)
  fi
  if [ -n "$row" ]; then
    line=$(printf '%s' "$row" | jq -r '"\(.build_number) \(.target.ref_name // "-") \(.state.name) \(.state.result.name // .state.stage.name // "-")"')
    case "$line" in
      *" COMPLETED "*) echo "PIPELINE $line"; exit 0 ;;
    esac
  fi
  [ "$SECONDS" -ge "$end" ] && { echo "TIMEOUT: pipeline ${NUM:-for $SHA} ${line:-not found}"; exit 0; }
  sleep "$interval"
done
