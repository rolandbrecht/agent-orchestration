# Run record: <project> <run name>

This is the one state file of the run. If the task names its own state file, that file is the run record: give its path to the scripts as STATE_FILE. Only the coordinator writes it.
- The header is the only part you edit in place. Keep it current.
- Below the header, append only: one Log line per event, with one shell command, never an editor write, so two writers do not overwrite each other. The stamp is always UTC with the date, then the report time zone from the header:
  `printf '%s\n' "- $(date -u +%m-%dT%H:%MZ) / $(TZ=<tz> date +%H:%M) <TAG> …" >> STATE.md`
- On resume, read the header, then run `watch-ready.sh --list <run-dir>` (SKILL.md, Starting or resuming).

## Header (keep current)

- Goal and finish line: <what done means> — proved by <check>.
- Host: <Claude desktop | Claude CLI | Codex | pi | shell> · lane runtime: `hc` (`--label run=<run-label>`) · run dir: <path> · tools root: <skill>/scripts
- Report time zone: <tz, for example Europe/Berlin>.
- Base: <branch> @ <sha> (fetched <time>, or "freshness unverified").
- Lane launch mode (asked once at run start, references/herdr.md §0): <auto | user runs `! hc run …` | prompts kept> — <user's words>. Fallback if the host refuses it: <mode>.
- Rule sources in force: <global rules>, <project CLAUDE.md/AGENTS.md>, <design rule file>, <run briefs>.

## Log

Tags (a line without a tag is a plain note). For each id or lane, the latest line wins.
- `APPROVAL | <user's exact words> | <action it covers> | <target / environment> | <limits: budget, heads, SQL hash> | <source: chat time or file>`
- `HOLD <id> | <held heads> | <why held> | <releases when>` and `RELEASE <id> | <evidence or the user's yes>`
- `LANE <lane> | <kind> / <model> / <effort> | <hc address> / <session id> | <worktree / branch> | <brief> | <state>`
- `COLLECTED <KIND> <lane> <revision> | <file> | <accepted | sent back | held | answered | pending: <action>>` — the key is the first three fields of the completion line (templates/lane-brief.md). The watcher fires until this line exists.
- `OUTCOME <KIND> <lane> <revision> | <readback of the pending action>`
- `SIGNATURE <id> | <signature> | <URL example> | <first lane, first seen> | <open | fixing NNN | fixed NNN | non-error | skipped> | <fix>`
- `DECISION <user | coordinator> | <the user's exact words, or the coordinator's ruling> | <scope>`

