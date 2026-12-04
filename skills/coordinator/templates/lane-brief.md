# Lane <name> (<model>, <effort>)

Read <run-dir>/common.md (the rules every lane shares) first.

## Goal
<one paragraph; the user's words quoted where they set the target>

## References the user gave (use each; say where in the hand-over)
- <link or saved file> — <what the user said about it>

## Boundaries
- May edit: <paths>. Must not touch: <other lanes' paths>, production settings, migrations on any hosted database, paid generation, account settings.
- Base: <sha> (do not rebase onto anything newer unless told). Make sure dependencies are installed at that head, through `heavy.sh` if anything is still missing.

## Done means
- <exact checks, scoped>; evidence paths for each; for UI: shots at <widths> in every theme from the PR preview or a local dev server.

## Delivery
- Branch <branch>, draft PR, never merge.
- Hand-over <run-dir>/handover-<name>.md: what changed, checks with commands and real results, evidence paths, open questions. For each missing input, unavailable tool or skipped check, say what remains unverified.
- Its last line, at the start of a line: `READY <name> <head> <PR or -> [URGENT]` (add URGENT only if the run has an urgent-release grant and users are hit now). Use a READY line only for a result.
- A question to the coordinator is its own line, at the start of a line: `ASK <name> <n> <question>` (n counts up from 1 per lane). Then stop and wait for the answer. Never write a question as a READY line.
- The line in the file is the event. An `hc send` to the coordinator, if any, only names the file and the line; it never repeats the news.

## Delivery (review lanes, instead of the above)
- State what blocks this review (`references/pipeline.md`, Gate) and which checks the project requires. Rate each finding from 1 to 10 for how often it would happen and how bad it would be, and give both scores and their product; below <threshold>, put it under Later, unless it involves money, privacy or sign-in with a severity of 8 or more (`references/models.md`, Review). The score only ranks extra findings: a failed required check, a broken stated requirement or a crossed release boundary blocks whatever its score. Put other findings under Later.
- No branch or PR. Review file <run-dir>/review-<name>.md (for the routine panel: <run-dir>/review-<lane>-<reviewer>-<round>.md, one brief `<run-dir>/prompts/review-<lane>.md` for all three reviewers, `references/models.md`, Review panel), in this order: can merge or cannot merge, with every blocking finding (or "no blocking finding"); the scope actually reviewed (heads, paths, checks run); what was left unchecked; other findings under Later, most serious first.
- Review only the saved diff and the files it names. Never open a file the brief marks as holding a secret, and never quote a secret in the review file.
- Its last line, at the start of a line: `REVIEW <name> r<round> <verdict>` (round from 1; verdict `merge` or `no-merge`).

## Delivery (standing monitor lanes, instead of the above)
- Signals file <run-dir>/signals/<name>.md, one line per signal: `SIGNAL <name> <n> <signature> <URL> <first seen UTC>` (n counts up from 1 per lane). A signature is new only when it is in no file under <run-dir>/signals/ and in no `SIGNATURE` or `DECISION` line of the run record. Count a known signature in your log; do not signal it again.
- Re-read this brief or common.md only when a tick names it.
- At about 40 % context, write <run-dir>/monitor/handover-<name>.md from `templates/monitor-handover.md` and end it with `ROTATE <name> <n>`. Then stop.
- Never change a production or vendor setting. Only the coordinator writes the run record.

## Completion lines (the one grammar; the coordinator's scripts and run record use it)

Every completion line starts a line and has the form `<KIND> <lane> <revision> [rest]`. `<lane>` is the hc terminal name (`a-z 0-9 - _`). The first three fields are the key: write a new revision for each new result, never the same line twice.
| Kind | Line | Revision | Written by, where |
| --- | --- | --- | --- |
| READY | `READY <lane> <head> <PR or -> [URGENT]` | the commit head (7–40 hex) | coder, ship and other lanes: handover-<lane>.md |
| ASK | `ASK <lane> <n> <question>` | question count, from 1 | any lane: its hand-over, review or signals file |
| REVIEW | `REVIEW <lane> r<N> <verdict>` | review round | reviewer: review-<lane>.md; a panel reviewer uses the lane `<lane>-<reviewer>`, the reader `<lane>-reader` |
| SIGNAL | `SIGNAL <lane> <n> <signature> <URL> <first seen UTC>` | signal count | monitor: signals/<lane>.md |
| ROTATE | `ROTATE <lane> <n>` | rotation count | monitor: monitor/handover-<lane>.md |
| GATE | `GATE <lane> <n> <PASS or FAIL> <head> …` | gate run count of that gate lane | gate lane: under `## Done` in gate/queue.md |
