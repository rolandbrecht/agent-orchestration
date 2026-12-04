# Cleanup when needed

Keep the machine, `hc` terminal address/name, labels, and paths of resources created for this task. A short note is enough.

- An ongoing quick-review discussion is not finished merely because one answer arrived. Retain the model conversation ID, working directory, routing note, and round outputs for follow-up; killing/removing a finished `hc` terminal is separate from deleting persisted model history. Apply final cleanup when the topic ends or the user requests it.
- Read complete worker results and preserve deliverables before killing or removing their terminals. If terminal output is incomplete, have that worker write the full result to a file and retrieve it from its host first.
- Stop and remove only terminals created for this task (`hc kill <t>` then `hc rm <t>`). Use `hc ls --all --label task=<task_id>` to verify none are left behind. Preserve the user's other live terminals and never run `hc server stop` or `hc server restart` unless explicitly asked.
- Remove a task-created Git worktree (`git -C <repo> worktree remove <path>`) once its work is integrated and the checkout is clean. Keep undelivered or modified work and report its path.
- Stop task-created child processes by their recorded identity; do not kill processes by a shared name or port alone. Note that on Unix, `hc kill` hangs up the terminal and ends its foreground job, but deliberately detached processes can survive.
- Close only task-created browser tabs/task spaces. Preserve user tabs and shared browser services.
- `hc machine rm <name>` only forgets the machine locally; remote terminals keep running there. Do remote terminal cleanup (`hc kill <machine>/<t>; hc rm <machine>/<t>`) before removing a task-created machine, and preserve pre-existing machines. See [machines.md](machines.md).
- If cleanup fails or ownership is uncertain, leave that resource in place and mention the specific leftover. Other completed work can still be delivered.

Close browser sessions your workers opened for this task; keep one open when the user needs the live page.
