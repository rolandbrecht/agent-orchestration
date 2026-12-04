# Models and effort

Model IDs, effort and review rules for a coordinator run; in that run it replaces parallel-goal-fleet's model and effort defaults. The table holds the defaults the example run used, as written on 16 Nov 2026, with that run's reasons. They are an example, not a ranking: put in the models your account offers, and change a row when a run has shown how a model does, never just because a newer one came out. `hc` launch lines: `references/herdr.md` §0.

## Overrides

- The user's explicit choice wins: a model for one lane, or a policy for the run ("Opus for every review"). Write it in the run record with where it came from.
- Write the model and effort each lane actually starts on in a `LANE` line of the run record, and append a new `LANE` line if the lane restarts on another.
- A fallback (end of "Reaching each model") goes in the record with its reason; never swap models silently.

## Defaults (example run, 16 Nov 2026; rows marked as user choices, 2 Dec 2026)

| Work | Model / effort | Why |
| --- | --- | --- |
| Coder: the standard for every writer lane | Claude Opus 5.5 (`claude-opus-5-5`), medium | User choice, 2 Dec 2026. The rows below raise the model or effort only for their kind of work. |
| Front end, design drafts, UI polish, logo, motion | Claude Opus 5.5 (`claude-opus-5-5`), high; xhigh for design drafts or the judging lane | Opus writes the design directly from the first step; Codex never edits front-end files. |
| Back end, SQL, migrations, payments, MCP, when hard or risky | Codex `gpt-6.1-sol`, xhigh or high | Strong at back-end work. |
| Review of risky changes or difficult cross-module diagnosis | Codex `gpt-6-astra`, xhigh when warranted | Raise effort for money, sign-in or permissions, outbound messages, durable writes to external systems or production, privacy, or costly cross-module failures. Name the exact head, affected paths and shared callers, and why they need deeper review. |
| Routine code review: a panel of three reviewers on three vendors | Codex `gpt-6.1-sol`, medium; PI with `litellm/gemini-4-neon`, no effort setting (fallback `google/gemini-4-neon`); Claude Opus 5.5 (`claude-opus-5-5`), medium | User choice, 2 Dec 2026. Each writes its own review file; all three count as review lanes. Brief, alignment and rounds: Review, "Review panel". |
| Test-only follow-ups, scans, audits | Codex `gpt-6.1-sol`, high | Start here. Apply the risk row if a test change alters the evidence for a required check on a sensitive path. Codex may review front-end lanes; it never edits them. |
| Gates, ship lane, mechanical follow-ups | Codex `gpt-6.1-sol`, medium (Opus 5.5 medium for front-end files) | Long, mechanical work. |
| Lists, extraction, formatting | Claude Sonnet 5.5 (`claude-sonnet-5-5`), medium | Cheap volume. |
| Reader for what users see and read (Review, below) | Gemini through an approved [pay-per-use API](#gemini-routes) | Report only. Another vendor's read of the screenshots and words, beside code review. |

Fable is not in the table. `max` only when the user asks; an Opus max round took over an hour on a loaded machine.

For money and auth, the example run used two reviewers on different models because each caught a serious defect the other missed. Adopt that per run when the stakes justify it.

Codex flags inherit the host's sandbox and network settings. No Codex sandbox mode blocks reads: `-s workspace-write` with `--add-dir` limits where it writes, not what it reads, and `-s read-only` also blocks the review file. So "read-only" for reviewers and the reader is something the brief asks for and the coordinator checks in the diff. A reviewer from another vendor starts in `<run-dir>/prompts/` (the Codex reviewer row in `references/herdr.md` §0), so that the files in its working directory are only the brief and the patch.

## Review

**Who counts as a reviewer.** Define three review jobs for the run and map each to a model and effort your runtime can start: a routine code review lane (the routine row above), a higher-effort lane for risky changes (the risk row), and an independent second code reviewer on another model when the change calls for one (money and auth, above). Start the selected reviewer as a lane, with a brief and a review file. Write its role in its `LANE` line beside the model and effort it actually ran on; its review file names the revision it reviewed and its findings. A harness helper (a subagent, a quick second opinion) can assist your own checks, but it never stands in for a review lane, and the record never lists it as a reviewer. The reader below adds evidence beside code review; it is not a code review.

**Review panel.** A routine code review uses the three reviewers of the routine row (Codex, PI, Claude). They align as in the `council` skill:
- **One brief, one candidate.** Write one `<run-dir>/prompts/review-<lane>.md` for all three (outside the `review-*.md` glob that `watch-ready.sh` reads): the request in the user's original words, the pinned head and base, the paths in scope, the decisions already made, and the output format (blocking findings first, each with `file:line` and its scores, then Later). Save the diff to `<run-dir>/prompts/review-<lane>-N.patch`, and start the Codex and PI reviewers with `--cwd <run-dir>/prompts` (`git diff --merge-base <base> <head>`, minus every file that holds a secret: Secrets in review input), because the PI reviewer gets no shell, and all three must read the same diff. Put the facts you checked (CLI output, versions) into the brief as text, so that a reviewer does not report them as guesses.
- **Independent reads.** Start the three at the same time. No reviewer reads another's file before it writes its own. Each writes `<run-dir>/review-<lane>-<reviewer>-N.md` (reviewer `codex`, `pi` or `claude`; `N` is the round) and ends `REVIEW <lane>-<reviewer> rN <verdict>` (grammar: `templates/lane-brief.md`, Completion lines). Nobody edits the candidate while a reviewer still reads it.
- **Merge the findings.** Check each finding against the candidate as soon as it arrives, while the others still run. Merge duplicates and name every reviewer that found it. When the reviewers disagree on a finding or a verdict, write both positions and your decision with its evidence. The candidate can merge only when no checked finding blocks; one reviewer's "can merge" does not outvote another's checked blocker.
- **Rounds.** Each full pass of the panel is one round. From round 2, the brief adds the fixes since the last round (`<run-dir>/prompts/review-<lane>-fixes-N.patch`) and the findings you rejected, with reasons. It asks two things only: do the fixes solve the earlier blocking findings, and do they cause a new blocking finding. A finding below the threshold from round 2 on goes into the record, not into a new round. Do not start a round to fix wording, line references or style.
- **Maximum rounds**, by the size of the candidate against its base (`git diff --shortstat <base> <head>`, added plus removed lines, tests and generated files not counted):

  | Changed lines | Maximum rounds |
  | --- | --- |
  | Docs, config text or tests only | 1 |
  | 1 to 100 | 2 |
  | 101 to 500 | 3 |
  | More than 500 | Split the change into smaller lanes before review. If it cannot be split, 3 rounds, and tell the user before round 1. |

  Stop when no checked finding blocks, or when the maximum is reached, whichever comes first. If a blocking finding remains at the maximum, do not start another round: report it to the user with the reviewers' positions and ask. A repair that grows the candidate into a larger row does not raise its maximum.
- **Record.** Write one `DECISION coordinator` line per round in the run record and a table in the PR description with one row per reviewer (model that actually ran, verdict per round), as the `council` skill does. Write "no verdict" when a reviewer gives none.

**Secrets in review input.** Never send a raw diff of a file that holds a secret to a reviewer from another vendor: a hunk header or a context line can carry the secret (on 2 Dec 2026 a full `git diff` nearly sent a New Relic licence line to OpenAI). List the files that hold secrets for the project in `common.md` (for example `docker/php/conf.d/30-newrelic.ini`). Leave each out of the saved diff with `git diff <base> <head> -- . ':(exclude)<file>'`. If a reviewer needs its change, add the changed lines only, without hunk headers, and read them before you add them: `git diff -U0 <base> <head> -- <file> | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) '`. Tell the reviewer not to open those files. As a last check only, run `grep -n -i -E 'licen[cs]e|password|secret|token|api[_-]?key'` on the saved patch before any reviewer starts; a secret without such a word passes it, so the exclude list is the protection.

**Review scores.** Every review brief, on any model, asks the reviewer to rate each finding from 1 to 10 for how often it would happen and how bad it would be, and to multiply the two. Set a threshold for the project: 15 is a starting point to try, then tune it. A finding below the threshold goes into the record or an issue for later, not into the repair message, and does not block the merge. A confirmed finding involving money, privacy or sign-in with a severity of 8 or more is always fixed, whatever its product. The score only ranks extra findings: a failed required check, a broken stated requirement or a crossed release boundary blocks whatever its score (`references/pipeline.md`, What blocks a review). Before dispatching a repair, verify the triggering path and the scores: a frequency above 2 needs evidence of a path users take, not a setting the project doesn't use or a fault injected by hand. The rule comes from a [Copybook tip](https://copybook.page/t/bug-score-rule-for-astras-code-reviews) that stops a loop in which a reviewer flags a case that almost never happens, the builder fixes it, and the next round flags another. The tip starts at 5. At 5, rare cases of middling severity kept changes in review for several rounds, which is why 15 is the one to try; its effect has not been measured yet.

**Reader for what users see and read.** When a change affects what users see or read, use a report-only reader from another vendor beside code review. Use a provider approved for the run and send only the evidence approved for that provider. Give the reader before and after screenshots at the changed widths and themes, or the old and new text in each changed language, and both when both change. Do the same for visual drafts the user will choose between. Ask the reader again when the evidence changes. Skip the reader for back-end, test-only and tooling changes with no screen or words. Save the reader's report to `<run-dir>/review-<lane>-reader.md`, ending `REVIEW <lane>-reader rN <verdict>`. Check each finding against the screenshot or text it names; a confirmed finding gets a score and goes into the repair message like any reviewer's, and a wrong one is dropped. You own the merge recommendation: the reader never approves or blocks a merge alone. When no approved reader is available, write "Reader skipped: <reason>" in the record and go on.

## Quota

Weekly quotas are shared by every project on the machine. Claude Code usage shows on a worker's status line or `/usage`; Codex shows `weekly NN% left`. For unattended runs ask the user for a stop threshold.

Some plans keep running on paid credits once the quota is used up. Before an unattended run, agree with the user whether lanes may use credits and where they stop (an amount, or none at all), and write it with the run's grant. Once a run is on credits, say so in the record and in progress reports.

## Reaching each model

Launch lines for Claude, Codex, the Codex reviewer and PI: `references/herdr.md` §0.

PI reaches Gemini through the LiteLLM provider first, the same route as the `council` skill. When `litellm/gemini-4-neon` is out of reach (the lane exits with a provider error, or `pi --list-models neon` does not list it), start the PI lane again with `--model google/gemini-4-neon` and write the fallback in the record. Give the PI reviewer only read tools plus `write` for its review file. PI gets no `--thinking` flag: pi has no thinking control for this model (`council` skill).

When a model is out of reach (quota, outage, provider disabled): Codex Astra review → Codex Sol xhigh plus a second Claude reviewer, flagged in the record; reader for what users see and read → another approved pay-per-use Gemini route if available, else a second Claude reviewer, flagged in the record as the same vendor, else decide alone and mark the decision for the user's confirmation; front-end work never falls back to Codex.

**A CLI that is not installed.** At run start, run `command -v claude codex pi` on each machine that gets lanes (remote: `hc exec --on <machine> command -v claude codex pi`) and write the result in the run record header. Do not install a CLI unless the user asks. A missing CLI counts as a model out of reach: tell the user, take the fallback below and write it in the record.
- No `codex`: Codex lanes (back end, tests, mechanical work) run on Opus 5.5 with the same effort. Astra review → Opus 5.5 xhigh plus a second Claude reviewer (Sonnet 5.5, high), flagged in the record as without a second vendor.
- No `pi`: the routine review panel runs with Codex and Opus; for a risky change add a second Claude reviewer. The reader for what users see and read follows the Gemini fallback above.
- No `codex` and no `pi`: every lane and reviewer runs on Claude. Tell the user that no review has a second vendor.

## Gemini routes

Use a pay-per-use API for every Gemini read. Do not run Antigravity (`agy`) as a worker lane or any other lane. [Google's FAQ](https://antigravity.google/docs/faq) explains the risk of suspension when third-party agents use an Antigravity login.

Ask the Gemini reader to check wording and tone in the languages used for a copy review. For a visual review, give the reader the screenshots and the brief, and use a model that accepts images. Give the reader the applicable rules and the run's taste notes (`<run-dir>/taste.md`).

- **Vercel AI Gateway.** The default route uses the bundled `scripts/gemini.mjs` with `AI_GATEWAY_API_KEY`. Set `GEMINI_MODEL` to [`google/gemini-4-argon`](https://vercel.com/ai-gateway/models/google/gemini-4-argon) for images or [`google/gemini-4-neon`](https://vercel.com/ai-gateway/models/google/gemini-4-neon) for words alone. Run `node <skill>/scripts/gemini.mjs <prompt.md> <run-dir>/review-<lane>-reader.md [images…]`.
- **Gemini API key.** If you already have a paid Gemini API key, send the prompt and any images directly using the [Gemini API quickstart](https://aistudio.google.com/docs/get-started).
- **Google Cloud pay-as-you-go.** If you already have a billed Google Cloud project, send the prompt and any images directly using Application Default Credentials and the [Google Cloud quickstart](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/start).

Keep every call report-only with no tools. Use a route only when the user agreed to the cost. Ask the reader to end its report with `REVIEW <lane>-reader rN <verdict>` and save the response to `<run-dir>/review-<lane>-reader.md` whichever route you use.

## Images

Follow the image-review rule the run sets. The example run had Claude and Gemini both pass each generated image before it went on the site; if one of them couldn't review, the image waited. Generation costs credits: stay inside the budget the user gave. Generate through the project's own image account, never another product's; if a lane used the wrong one, save the outputs, delete what it created there, and switch.
