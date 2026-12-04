# hc commands (herdr-core)

Use `hc` to run persistent Claude/Codex workers and reuse them across turns. Run `hc --skill` for the full `hc` manual, or `hc <command> --help` for exact flags. Ordinary local workers do not require multi-machine support.

`<t>` below means a terminal address (`t7`), a unique live name (`worker`), or a remote address (`machine/t7`). Piped output from `hc` is JSON except `run`, `exec`, `read`, and `file read` (text); pass `--json` when you want JSON in a terminal.

## Starting and resuming workers

First check `hc templates`: ready-made templates in `~/.config/herdr-core/templates/<name>.md` can be launched directly with a task:

```bash
hc run --bg --name <worker> --cwd <absolute_path> --label task=<task_id> <template> "<initial_task>"
```

Otherwise start an interactive Claude or Codex worker directly with `--bg` and a `--label` so you can track every terminal belonging to the task:

```bash
# Claude worker
hc run --bg --name <worker> --cwd <absolute_path> --label task=<task_id> -- \
  claude --session-id <task_owned_uuid> --model <claude_model> --effort <effort> --permission-mode bypassPermissions

# Codex worker (always pass --no-daemon so commands run inside hc)
hc run --bg --name <worker> --cwd <absolute_path> --label task=<task_id> -- \
  codex --no-daemon -m <codex_model> -c model_reasoning_effort=<effort> -s danger-full-access -a never
```

- Always use `--bg` for agents: without it, their whole screen streams into your output.
- Run agents interactively, never one-shot print mode for persistent workers: they must remain watchable, steerable, and available for another turn.
- Always pass `--no-daemon` to Codex (including in templates), or its commands execute outside `hc`.
- Terminals you start from inside an `hc` terminal (`$HC_TERMINAL_ID`) are your children and end when you end, unless started with `--outlive-parent`.
- You can pass the initial task directly as the final argument to `claude` or `codex` (or a template) so it is delivered on startup, or launch plain, wait for readiness (`hc wait <worker>`), and then send the task (`hc send <worker> "<task>"`). When launching with a task, check `first_message.sent` in `hc get <worker> --json`: if `false`, the task was not sent; read with `hc read <worker>`, resolve any startup dialog (e.g. `hc keys <worker> down enter`), and then send the task.

`<claude_model>`, `<codex_model>` and `<effort>` come from, in this order: the user's explicit choice; the lane assignment of a coordinator running this fleet; otherwise `SKILL.md` step 3, whose role rule also sets effort. Pin an exact model ID instead of a floating alias such as `opus`. Generate the initial Claude UUID (`uuidgen | tr A-Z a-z`, passed as `--session-id`) and record it with the task, together with the exact model and effort the worker started on. Record the Codex session ID right after the launch: it is the UUID at the end of the newest `~/.codex/sessions/YYYY/MM/DD/rollout-<timestamp>-<uuid>.jsonl` whose first line (`session_meta`) has the worker's path as `payload.cwd`. On a remote machine, read it there with `hc exec --on <machine>`. Launch Codex workers that share a working path one at a time, and record each ID before the next launch. For `codex exec`, the same ID is the `thread_id` of the first event. To resume in a fresh terminal after a restart, pass the recorded model and effort again, unless you are deliberately changing the worker's assignment or taking a recorded fallback:

```bash
hc run --bg --name <resumed_worker> --cwd <absolute_path> --label task=<task_id> -- \
  claude --resume <claude_session_id> --model <claude_model> --effort <effort> --permission-mode bypassPermissions

hc run --bg --name <resumed_worker> --cwd <absolute_path> --label task=<task_id> -- \
  codex --no-daemon resume <codex_session_id> -m <codex_model> -c model_reasoning_effort=<effort> -s danger-full-access -a never
```

For simultaneous Git writers, create a separate Git worktree before launching each worker:

```bash
git -C <repo> worktree add -b <unique_branch> <absolute_path> <base_ref>
```

These examples run workers with full access: Claude `--permission-mode bypassPermissions`; Codex `-s danger-full-access -a never` on the launch, so the user's other Codex sessions keep their own sandbox. A worker can then edit any file and run any command the user account can; use it only where you accept that. Drop those flags to keep permission prompts, and answer the prompts within the task scope. Hooks still run. If the coordinating session's own permission classifier refuses to launch a full-access worker, report it instead of working around it.

## Dispatch, waiting, and follow-up

Wait for readiness if you launched without an initial task, then send one clear goal:

```bash
hc wait <worker>
hc send <worker> "$goal_text"
```

Dispatch independent workers concurrently from the coordinator. While they work, continue useful local work. Never sleep or poll to wait for `hc` terminals—use `hc wait`:

```bash
hc wait <worker> --timeout 180        # wait for one worker to stop working or exit
hc wait --children any                # wait for next child's news or a message to you
hc wait --children all                # wait until no child is working
hc send --wait <worker> "$followup"   # send and wait for the turn this send started
hc read --lines 100 <worker>          # screen plus 100 lines of history
```

Tell workers started from an `hc` terminal to report back when done or stuck with `hc send $HC_TERMINAL_ID "<result or blocker>"` (and to write long answers to a file and send its path).

Key behaviors of `hc send`, `hc wait`, and `hc read`:

- `hc send` pastes text, presses Enter, and waits for any unfinished user draft (up to `draft_wait`, default 60 s). It refuses a terminal whose status is `blocked` unless `--force` is passed (never use `--force` to bypass a permission decision). Use `--if idle` or `--if working` when you want delivery gated on exact status.
- Do not blindly resend after a failed or timed-out `send`: it may still have arrived. Run `hc read <worker>` first.
- `hc wait` returns status only, not screen text. A timeout (default 180 s) is a check-in, not a failure; wait again if the worker is still working. `reason: message` means a message arrived for you; process it and wait again if needed.
- `hc read` (default `--lines 0`) returns only the visible screen. While status is `working`, `blocked`, or `error`, history reads (`--lines N`) return only the visible screen immediately marked incomplete; no scroll input is sent. Increasing `--lines` cannot recover output already lost from the alternate screen. Ask workers to write long results to a file and read that file.
- `hc interrupt <worker>` presses the stop key and reports what happened. `hc keys <worker> <keys...>` sends named keys (`enter`, `esc`, `tab`, `up`, `down`, `ctrl+c`, `ctrl+x`, etc.).
- `hc wait <t> --output <text>` matches plain text printed **after** the wait starts (for plain programs, not agents).

## Quick text review

For a self-contained second opinion, create a task-owned directory, put the context packet in `context.txt`, and run a one-shot CLI turn in a background `hc` terminal (so your own shell tool is not blocked). A Claude example (check installed help if flags differ):

```bash
hc run --bg --name review-r1 --cwd /absolute/task-dir --label task=<task_id> \
  'claude -p --model <claude_model> --effort <effort> --tools "" --strict-mcp-config --disable-slash-commands --output-format json --system-prompt "Give an independent, concise second opinion using only the supplied context." < /absolute/task-dir/context.txt > /absolute/task-dir/result.json 2> /absolute/task-dir/stderr.log; echo $? > /absolute/task-dir/exit-1.txt'
hc wait review-r1
```

Save the successful result's `session_id` as the model conversation ID, separately from the `hc` terminal address/name. For the next revision, use the same host and working directory and resume that exact ID; do not use an unqualified `--continue` that might select another conversation:

```bash
hc run --bg --name review-r2 --cwd /absolute/task-dir --label task=<task_id> \
  'claude -p --resume <model_session_id> --model <claude_model> --effort <effort> --tools "" --strict-mcp-config --disable-slash-commands --output-format json --system-prompt "Give an independent, concise second opinion using only the supplied context." < /absolute/task-dir/followup.txt > /absolute/task-dir/result-2.json 2> /absolute/task-dir/stderr-2.log; echo $? > /absolute/task-dir/exit-2.txt'
hc wait review-r2
```

`followup.txt` carries only the revision, latest feedback, and next question; do not prepend the initial packet again. Submit after the previous turn has completed. Check the returned session ID and actual answer before claiming continuity. Preserve separate round outputs. If resumption fails, diagnose it before falling back to a fresh conversation and disclose any context reconstruction.

This uses ordinary CLI authentication. Do not add `--bare` blindly: it changes authentication behavior and can break a working subscription login. `--no-session-persistence` disables later resumption; reserve it for explicitly disposable reviews. Removing a finished `hc` terminal (`hc rm`) does not erase persisted Claude history, but preserve the working directory and model session ID for resumption.

An output file may exist before completion. Wait for `hc wait <review>` to finish and confirm the round's exit file contains `0`, then parse the completed JSON, check `is_error`, and inspect the result text; stderr or `hc read <review>` can explain a failed launch. Remove the finished terminal with `hc rm <review>` once you have read the output. Use unique exit files per round. If the requested model reports a quota/availability failure and the user authorized a fallback, run that model once with the same context and separate output paths. Do not silently substitute models for other errors.

A Codex example. `codex exec` has no `--no-daemon` flag; it runs inside the `hc` terminal. `--ignore-user-config` skips the MCP servers in `config.toml`; authentication still works:

```bash
hc run --bg --name review-r1 --cwd /absolute/task-dir --label task=<task_id> \
  'codex exec --skip-git-repo-check --ignore-user-config -s read-only -m <codex_model> -c model_reasoning_effort=<effort> --json -o /absolute/task-dir/answer-1.txt "$(cat /absolute/task-dir/context.txt)" > /absolute/task-dir/events-1.jsonl 2> /absolute/task-dir/stderr-1.log; echo $? > /absolute/task-dir/exit-1.txt'
hc wait review-r1
```

Save `thread_id` from the first event (`thread.started`) as the model conversation ID. The turn is complete when the exit file holds `0` and the last event is `turn.completed`. For a revision, run `codex exec resume <thread_id>` with the same flags, the follow-up text, and new output paths. `resume` has no `-s` flag: pass `-c sandbox_mode=read-only` instead.

## Troubleshooting

Use `hc ls --all --label task=<task_id>`, `hc get <worker>`, or `hc read <worker>` when startup or execution fails. Do not turn these into a checklist for every worker. Report observed configuration only when actually checked.

- State is `live` or `finished`. Status comes from the program's OSC 7501 reports: `idle`, `working`, `done`, `blocked`, `error`; plain programs report none. Do not guess status from screen text.
- `blocked` means a person is needed (permission or question): read the screen (`hc read <worker>`) and answer within scope or ask your user.
- Errors are JSON `{error: {kind, message, hint}}` on stderr. Common exit codes: `3` `not_found`, `7` `needs_target`, `9` `blocked`, `10` `status_mismatch`, `11` `finished`.

For remote workers, use [machines.md](machines.md).

## Finish

Read and integrate results and run relevant checks. For an ongoing review conversation, retain its routing note, working directory, and model history. When a worker is no longer needed, stop and remove only the terminals created for this task:

```bash
hc kill <worker>
hc rm <worker>
```

Never run `hc server stop` or `hc server restart` on the user's core unless explicitly asked—it affects every terminal on the machine. Preserve the user's other live terminals (`hc ls` shows all live terminals, not just yours). For worktree removal or child processes, use [cleanup.md](cleanup.md).
