# agent-orchestration

An orchestration plugin for the **Herdr app** (herdr-core, CLI `hc`).

The skills start Claude, Codex and PI workers in persistent `hc` terminals and coordinate them.
They need the Herdr app. Without it, `parallel-goal-fleet` falls back to the built-in subagents of
the host, and `coordinator` cannot start lanes.

| Skill | Use |
|---|---|
| `parallel-goal-fleet` | Run Claude and Codex workers in `hc` terminals for parallel work, or get a quick second opinion from another model. |
| `coordinator` | Coordinate a delivery run: split the work into lanes, brief workers, review, gate, ship and keep the run record. Builds on `parallel-goal-fleet`. |

## Needed tools

- The Herdr app with `hc` on `PATH`. The skills use `hc` only when `HC_TERMINAL_ID` is set and a
  parent process of the shell is `herdr-core`.
- `claude` and/or `codex` CLI for the workers. `pi` is optional (Gemini reviewer).
- `git`, `jq`, `bash`.
- Optional, for some `coordinator` scripts:
  - `scripts/wait-pipeline.sh`: `twg` (Atlassian CLI) and Bitbucket Pipelines.
  - `scripts/wait-cloud-check.sh`: `gh`.
  - `scripts/gemini.mjs`: Node and `AI_GATEWAY_API_KEY` in the environment (paid per call).

> **Full access.** The launch lines start workers with full access
> (`--permission-mode bypassPermissions`, Codex `-s danger-full-access -a never`). A worker can then
> edit any file and run any command that your user account can. The skills ask once before the
> first launch. Use full access only on a machine and repositories where you accept that risk.

## Install

### Option 1: Claude Code plugin marketplace

In Claude Code:

```
/plugin marketplace add rolandbrecht/agent-orchestration
/plugin install agent-orchestration@agent-orchestration
```

The skills then show as `agent-orchestration:coordinator` and
`agent-orchestration:parallel-goal-fleet`. To get a new version:

```
/plugin marketplace update agent-orchestration
```

### Option 2: `npx skills`

Install both skills globally for Claude Code:

```sh
npx skills add rolandbrecht/agent-orchestration --skill '*' --agent claude-code -g
```

- Use `--agent '*'` to install to all detected agents (for example Codex too).
- Leave out `-g` to install into the current project only.
- Run `npx skills add rolandbrecht/agent-orchestration --list` to show the skills first.
- Run `npx skills update` to get a new version.

Install both skills. `coordinator` reads files of `parallel-goal-fleet`, see below.

## How the skills reference each other

The two skills must sit in sibling folders (`skills/coordinator/` and
`skills/parallel-goal-fleet/`). Both install methods above keep that layout.

- `coordinator/references/herdr.md` sends the agent to `../parallel-goal-fleet/` for the core `hc`
  mechanics: `SKILL.md`, `references/herdr.md`, `references/machines.md` and
  `references/cleanup.md`.
- `coordinator/references/models.md` replaces the model defaults of `parallel-goal-fleet` during a
  coordinator run.
- `parallel-goal-fleet/SKILL.md` copies its model defaults from `coordinator/references/models.md`.
- `coordinator/references/models.md` names a `council` skill as the source of the review panel
  rules. That skill is not part of this plugin. The rules are written out in full in `models.md`,
  so the plugin works without it.
- Inside each skill, paths to `references/`, `templates/` and `scripts/` are relative to the skill
  folder, not to your project.

## Change the models

The model IDs and effort levels are defaults from example runs. Change them to the models your
account offers. Keep the same IDs in all three places:

1. `skills/coordinator/references/models.md`, table "Defaults": the model and effort for each kind
   of work in a coordinator run (coder, front end, back end, review, gate, lists). The section
   "Reaching each model" holds the fallbacks.
2. `skills/parallel-goal-fleet/SKILL.md`, step 3 "Defaults by kind of work": the same defaults for a
   normal fleet run, plus the rule that a short name (Opus, Sonnet, Sol) means the newest model of
   that family.
3. `skills/coordinator/references/herdr.md`, §0 "Launch": the launch lines per provider. Change
   these only when a CLI flag changes or you add a provider (for example the PI model
   `litellm/gemini-4-neon`).

You do not always need to change the files:

- Tell the agent in the prompt: "Use Sonnet for all coder lanes" or "Opus for every review". The
  user's choice wins over the defaults, for one lane or for the whole run.
- Put a standing rule in your `CLAUDE.md` or `AGENTS.md`.

After you change the files in a fork, bump `version` in `.claude-plugin/plugin.json`, so that
installed copies update.

## Repository layout

```
.claude-plugin/
  plugin.json          plugin manifest
  marketplace.json     marketplace catalog (this repository is its own marketplace)
skills/
  coordinator/         SKILL.md, references/, scripts/, templates/
  parallel-goal-fleet/ SKILL.md, references/, agents/openai.yaml (Codex metadata)
```
