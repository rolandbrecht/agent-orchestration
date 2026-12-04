# hc (herdr-core) in a coordinator run

All coordinator lanes run through `hc` (herdr-core). The core mechanics live in the `parallel-goal-fleet` skill (the folder `../parallel-goal-fleet/` next to this skill's folder): its `SKILL.md`, `references/herdr.md` (starting, dispatching, waiting, reading, quick reviews), `references/machines.md` (remote machines via `hc machine` and `--on`), and `references/cleanup.md`. Read the section you need there. This page adds what a coordinator run needs on top.

## 0. Launch: providers and modes

This is the one launch table of the skill; SKILL.md and models.md link here. Tag every terminal of the run with `--label run=<run-label>`. Also give each standing monitor lane `--label role=monitor`: the watcher then does not report its idle state after each tick as STOPPED.

| Provider | Start (full access) | Notes |
| --- | --- | --- |
| Claude | `hc run --bg --name <lane> --cwd <path> --label run=<run-label> -- claude --session-id <uuid> --model <claude-id> --effort <e> --permission-mode bypassPermissions` | Status line shows `bypass permissions on`; record `<uuid>` to resume with `--resume <uuid>`. |
| Codex | `hc run --bg --name <lane> --cwd <path> --label run=<run-label> -- codex --no-daemon -m <codex-id> -c model_reasoning_effort=<e> -s danger-full-access -a never` | Always pass `--no-daemon`, or Codex commands run outside `hc`. Flags on the launch keep your other Codex sessions on their own sandbox. |
| Codex reviewer | `hc run --bg --name <lane>-codex --cwd <run-dir>/prompts --label run=<run-label> -- codex --no-daemon -m <codex-id> -c model_reasoning_effort=<e> -s workspace-write --add-dir <run-dir> -a never` | Writes only in the run directory. No Codex sandbox mode blocks reads, so the brief and `common.md` still name the files it must not open (models.md, Secrets). |
| PI (Gemini) | `hc run --bg --name <lane> --cwd <path> --label run=<run-label> -- pi --model litellm/gemini-4-neon --no-mcp --no-skills --tools read,grep,find,ls,write` | Reviewer: `--cwd <run-dir>/prompts`. Provider fallback and tools: models.md, "Reaching each model". |

`<claude-id>`, `<codex-id>` and `<e>` come from models.md. Check `hc templates` too: if a matching template exists in `~/.config/herdr-core/templates/`, you can run `hc run --bg --name <lane> --cwd <path> --label run=<run-label> <template> "<task>"`.

Launch modes. Ask the user once at run start; write the mode and its fallback in the run record header:
1. **Auto**: the coordinator runs the lines above. If the host's permission classifier refuses a launch, tell the user and use the recorded fallback. Never retry the same launch and never work around it.
2. **User runs**: the coordinator writes each full line, and the user runs it as `! hc run …` in the coordinator session. The coordinator then checks the lane with `hc get <lane> --json`.
3. **Prompts kept**: the same lines without `--permission-mode bypassPermissions`, `-s danger-full-access` (or `workspace-write`) and `-a never`. Lanes then stop at each dialog (`status: blocked`): read screens on every tick and answer within the brief's scope.

The first bypass launch of Claude Code may ask you to confirm once; read the screen (`hc read <lane>`) and answer it (`hc keys <lane> down enter`).

## 1. Startup and reconciliation

- First reconcile: `hc ls --all --label run=<run-label> --json`, the run record's `LANE` lines, and any terminals with unsent text. Reuse what is running; never touch terminals belonging to other work and never run `hc server stop` or `hc server restart` unless the user asks.
- Terminals launched from inside an `hc` terminal (`$HC_TERMINAL_ID`) are children of the coordinator and exit when the coordinator exits, unless started with `--outlive-parent`. Pass `--outlive-parent` for standing lanes or overnight lanes that should survive a coordinator session restart.
- If a worker exits or a core restart loses a process, resume from its recorded Claude UUID (`--resume <uuid>`) or Codex session ID (`codex --no-daemon resume <id>`) and re-prompt with its brief path and queue position.

## 2. Base for writer lanes

```bash
git -C <repo> fetch origin <branch>                 # read-only fetch of the intended base
BASE=$(git -C <repo> rev-parse origin/<branch>)     # or the brief's frozen base SHA
git -C <repo> worktree add -b <lane-branch> <work>/wt/<lane> "$BASE"
```

Record `BASE` in the brief and run record. Keep a deliberately frozen base when the brief pins one. If fetch fails, record "freshness unverified" and use the allowed local ref; never update or reset the shared checkout to fix it (on the example run local `main` was once a day behind `origin/main`). Install dependencies inside the worktree with the project's package manager.

## 3. Talking to a running lane

Decide first whether the message steers, queues or is held (`SKILL.md`, A lane). A held message isn't sent at all: it waits as a `HOLD` line in the run record until its evidence or the user's yes is there.

| Lane state | How to send |
| --- | --- |
| Idle | `hc send <lane> "<text>"` (or `hc send --if idle <lane> "<text>"`) |
| Busy Codex, steer | `hc send <lane> "<text>"`: pastes text and presses Enter, joining the current turn |
| Busy Codex, queue | Check with `hc read <lane>`, or wait until idle (`hc wait <lane>`) and then `hc send <lane> "<text>"`; if queuing mid-turn, paste and send `Tab` (`hc keys <lane> tab`) |
| Busy Claude Code | `hc send <lane> "<text>"` queues and reaches the worker once running tool calls finish (acts as a correction); `hc keys <lane> ctrl+x enter` marks a draft to wait its turn without interrupting |
| Dialog or menu (`status: blocked`) | `hc send` refuses a blocked terminal unless `--force` is passed (never use `--force` to bypass a permission decision); read with `hc read <lane>`, then answer within scope via `hc keys <lane> down enter` |

**Check it landed.** Read the terminal (`hc read <lane>`) after every send. The message landed when it shows in the conversation or in the CLI's queue (Claude Code shows queued messages in grey until it starts on them) and the input box is empty. Text still in the box was not sent: press the key for the mode you meant once (`hc keys <lane> enter` or `tab`). Do not blindly resend after a failed or timed-out `hc send`—read first.

**Waiting.** Never sleep or poll to wait for `hc` terminals:
- `hc wait <lane> --timeout 180` waits for one lane to stop working or exit.
- `hc wait --children any` / `hc wait --children all` waits on child terminals started from `$HC_TERMINAL_ID`.
- For background waking across a full run, use `scripts/watch-ready.sh <run-dir> 1200 <run-label>`. It prints `CHANGED:` with every completion line that has no `COLLECTED` line in the run record, `STOPPED:` when a non-monitor lane it saw working stops, or `TIMEOUT:`. It keeps no state: append the `COLLECTED` line (or `pending: <action>`) for each line before you start it again, or it fires again at once. `watch-ready.sh --list <run-dir>` prints the same lines and every pending action with no `OUTCOME` line, then exits.

**Waiting in the Claude Code REPL host.** When your own tools are `REPL` and `Poll` (file and tool calls go through `REPL` globals such as `file()`, `$` and `tools.Read`, not separate tools):
- Start the watcher as a background command and end the turn: ``await $`bash <skill>/scripts/watch-ready.sh <run-dir> 1200 <run-label>`.timeout(2000)``. The command moves to the background, and its end wakes you with the output.
- Never loop with `sleep` in a script to wait for a lane. Scripts stop at 600 s, and a loop near that limit gets cut or aborted.
- Never name a variable after a REPL global (`running`, `file`, `sleep`, `log`, `preview`, `edit`, `write`). A `const running = …` clash stops the whole script before it runs.
- For one lane, `hc wait <lane> --timeout 540` inside a script is fine: it returns before the script limit.

**Stopping a lane.** When work must stop now (wrong target, a held action about to run): `hc interrupt <lane>` (or `hc keys <lane> esc`), read with `hc read <lane>` until the turn shows as interrupted, and check the effect you were stopping did not happen (no push, no migration, no deploy) before sending anything new. Claude Code sends what was queued as soon as Esc interrupts, so look at the queue first and take back anything stale. Then `hc send <lane> "Coordinator: STOP … read <new brief>"`. A lane that stopped by itself (crash, quota, a dialog) is a stalled lane: inspect with `hc get <lane>` and `hc read <lane>`, log it, and answer the dialog or resume the worker from its recorded session ID.

Messages start `Coordinator:` and name files, PRs and heads, not chat context.

## 4. Traps and fixes

- **Codex without `--no-daemon`**: Codex executes commands outside `hc` if `--no-daemon` is omitted. Always include `--no-daemon` in direct launches and templates.
- **Codex hook-review dialog**: after `~/.codex/hooks.json` is edited, the hooks no longer match their trusted hashes in `~/.codex/config.toml`, and every new Codex terminal opens "N hooks need review" at start. The first prompt can vanish into it. Show the user the new hook commands and let them choose to trust them in one Codex TUI. Until then, read with `hc read <lane>` after each first send, `hc keys <lane> esc`, and resend.
- **Launch with initial task (`first_message.sent: false`)**: when passing an initial task directly to `hc run`, check `first_message.sent` in `hc get <lane> --json`. If `false`, the task was not sent; read with `hc read <lane>`, resolve any startup dialog, and send the task with `hc send`.
- **Terminal names**: `--name` must be unique among live terminals, 1–32 characters of `a-z`, `0-9`, `-`, `_`. Stop on a non-zero exit from `hc run` rather than waiting on a terminal that never started.
- **Name already taken**: live names are unique per core. Reuse that worker (it keeps context), pick a new name, or address by terminal ID (`t7`, `vps/t3`).
- **Brief left unsent / messages queued and never submitted / lane sitting on a dialog**: read with `hc read <lane>` after every send and on every tick.
- **Standing monitor stopped and idle**: briefs tell standing lanes to write a STOP line to the run record before stopping. The ticker skips a lane that is gone; read its screen when its ticks stop (§5).
- **Status flicker**: completion is the completion line plus your own check, never `done`/`idle`.
- **Your own text on a lane screen**: `hc read` shows the text you sent, wrapped at any column. A regex on the screen matched "End with PROD-011-READY" from the coordinator's own message, and a wrapped echo put `FIX-012-READY.` at the start of a line. Never take a completion line from `hc read`. Read the lane's file and match the grammar in `templates/lane-brief.md` (Completion lines), for example `^READY <lane> [0-9a-f]{7,40}` or `^ASK <lane> [0-9]+ `.
- **Compaction**: long lanes compact mid-task. Keep follow-ups self-contained (brief path, PR, head, exact change).
- **`rm` permission prompts** stopped auto-mode Claude workers on the example run. Even with prompts off, keep the rule: scratch output outside the worktree; never delete files.

## 5. Standing monitor lanes

Monitor lanes watch logs, an error tracker or metrics on a fixed interval for hours.
- `/loop` sent with `hc send` does not start in the lane. Tick the lanes from outside with `bash <skill>/scripts/ticker.sh <run-dir> <lane:seconds> …`, started as a background command (the REPL recipe in §3). Launch each monitor with `--label role=monitor` (§0). When a lane is gone, blocked or in error, or a send fails, the ticker prints `TICKER-STOP: <lane> <reason>` and exits, so its end wakes you. Fix or close that lane, then start the ticker again with the lanes that remain.
- Keep the tick text short. The ticker names `brief-<lane>.md` or `common.md` only when the file changed since that lane's last tick. The brief says: "Re-read your brief or common.md only when a tick names it." A tick that tells the lane to re-read both files every time took one monitor from 39k to 287k tokens in three and a half hours.
- A monitor writes a hand-over (`<run-dir>/monitor/handover-<lane>.md`: what it watches, its queries, its last checked time, open signals) at about 40 % context and ends it with `ROTATE <lane> <n>`. Then start a fresh lane from the brief, common.md and that hand-over.
- A monitor reports a signal as a line in its signals file, not as an `hc send` (lane brief, Delivery).

## 6. Closing lanes

See `SKILL.md`, A lane (Close and Sweep).
