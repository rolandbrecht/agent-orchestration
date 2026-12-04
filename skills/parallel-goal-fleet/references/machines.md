# Multiple machines (`hc machine`)

Use local workers for local work. Use an available, authorized remote machine when its checkout, tools, credentials, or capacity fit the task. `hc` runs terminals, commands, and file operations on remote machines over SSH or `--via <cmd>`; it does not copy repositories, skills, credentials, or results automatically between machines.

## Configured machines

Inspect configured machines when choosing an existing remote target:

```bash
hc machine ls --json
```

A machine whose SSH login fails shows `needs_login` and retries slowly (up to every 10 minutes); `hc machine login <name>` in an interactive terminal reconnects immediately (do not run interactive password/2FA login on behalf of the user).

When the task includes adding a machine:

```bash
hc machine add <ssh-target> --name <name> --install
# Or via a custom transport (e.g. WSL, fly, custom ssh):
hc machine add --via 'ssh -p 2222 -i key user@ip' --name <name> --install
```

- Without `--name`, SSH machines use the first host label (IPs stay whole), shortened to 32 characters with `-2`, `-3`, etc. if taken or looking like a terminal ID.
- `--install` copies `hc` there when missing or too old without prompting; `--temp` marks a short-lived sandbox.
- Only manage machines within the authorized task. On Linux with systemd, `hc` tries to enable lingering; if `hc machine ls` marks `! stops at logout`, remote programs will end when the last login closes until `sudo loginctl enable-linger -- <user>` is run once on that host.

Machine maintenance:

```bash
hc machine rename <old-name> <new-name>
hc machine update <name>
hc machine rm <name>
```

`hc machine rm` forgets the machine locally and leaves remote terminals running there.

## Route commands to a remote machine

Pass `--on <machine>` when starting a remote terminal, running a command, or touching remote files. `hc run --on <machine>` returns a full address like `vps/t3`—use that full `<machine>/<t>` address in all subsequent `hc` calls (`send`, `wait`, `read`, `get`, `keys`, `interrupt`, `kill`, `rm`, `put`):

```bash
# Start a remote worker
hc run --bg --on vps --name worker --cwd /srv/app --label task=<task_id> -- \
  claude --session-id <uuid> --model <claude_model> --effort <effort> --permission-mode bypassPermissions

# Talk to, wait on, read, and clean up the remote worker using vps/<id or name>
hc wait vps/worker
hc send vps/worker "$goal_text"
hc read --lines 100 vps/worker
hc kill vps/worker && hc rm vps/worker
```

For short remote commands without a terminal (default 60 s timeout, max 600 s) and direct remote file access without shell quoting:

```bash
hc exec --on vps --cwd /srv/app git diff
hc file read --on vps /srv/app/src/x.rs --offset 200 --limit 100
hc file edit --on vps /srv/app/src/x.rs --old 'exact text' --new 'replacement'
hc file write --on vps /srv/app/src/y.rs < content.txt
hc put vps/worker /local/path/to/file
```

Remote paths start at that machine's home unless you pass `--cwd`; local paths start at your current folder. Prefer explicit absolute paths for remote work.

## Results and disconnects

Give remote workers paths that exist on their machine. For Git writers, isolate their checkouts on that host (`git worktree add`) and return the commit SHA and verification result. The coordinator retrieves the actual commits or artifacts through the project's authorized Git workflow, `hc file read`, or `hc put`, integrates them, and validates locally as appropriate. A remote path or completion message alone is not a delivered result.

If a connection drops, other machines continue running. Reconnect and inspect existing terminals (`hc ls --all` / `hc get <machine>/<t>`) before retrying or creating a replacement: the remote work may still be running. Do not resubmit a mutating task simply because a connection dropped.
