# Agent tools: repository skills and the code graph lines

Asked for by Block (2026-12-25): he chose "The recommended four" on a card, from the review of tools, skills and add-ons he asked for on 2026-12-24.
Branch `claude/project-thread-zpo2q4`, pull request 862.
This is the part of the four that is files in the repository; the hooks for PC sessions have their own pull request, and the cloud environment is a setting of Block's Claude account (`docs/roadmap/agent-tools.md`).

## What changed

- Seven skills in `.claude/skills/`, each a folder with one `SKILL.md`: `start-work`, `run-tests`, `bump-save-version`, `add-item`, `open-question`, `review-agent-pr`, `f10-benchmark`, and a `README.md` listing them.
  Each has a short description saying when it applies, then the commands in order.
  Their front matter uses only `name` and `description`, the two fields every agent that reads skills understands.
- `CLAUDE.md`, "Workflow": a bullet on the skills (they hold commands, never rules; this file wins where they differ; a pull request that changes a procedure updates its skill) and a bullet on the code graph (ask Graphify for callers, impact and linked tests before changing what other systems call, then confirm with `grep`).
- `AGENTS.md` and `CONVENTIONS.md` point Codex and the local model at the skills.
- `docs/roadmap/agent-tools.md` (new) records Block's choice and what is left.
- From Block's second card the same day: a `CLAUDE.md` line on looking Godot up through the Context7 connector before using an engine feature the repository doesn't use yet, and the one broken link a link check of `docs/` found (`docs/roadmap/maps.md` to the map concept picture).

Nothing the game reads changed: no script, data, test or workflow file.

## Why skills and not more lines in CLAUDE.md

`CLAUDE.md` is read whole at the start of every session, and it is about 500 lines.
A skill's description is one line in that start, and its steps load only when the work calls for them.
The steps were taken from `CLAUDE.md`, `.claude/rules/ci.md`, `docs/agents/handoff.md` and `docs/benchmarks/block/README.md`, plus what threads kept finding out again when running the tests in a cloud container (no Godot installed, the import before a run, judging by the four shards, staging only meant files after an import).
Nothing was taken out of `CLAUDE.md`: 21 open pull requests edit it.

## How it was tested

- Each `SKILL.md` front matter parses as YAML and its `name` matches its folder.
- The commands in `run-tests` were run in a cloud container: the Godot and gdlint install, the import, `data_keys.py`, `gdlint_changed.py`, an `--only` step (`smoke_question_numbers`: 37 passed, 0 failed) and the four shards one after another, on commit 8c072d0c: 2,437 + 1,085 + 2,511 + 4,961 passed, 0 failed, no script errors.
  The later commits change only `CLAUDE.md` and files under `docs/`.
- Not tested: that a new session lists the skills.
  A running session does not pick up a skills folder that appeared after it started, so this shows only in threads started after the merge.

## What is left

- Watch the first threads after the merge: are the skills listed, and are they used.
- The hooks for PC sessions (own pull request, waits for Kyle).
- The cloud environment with Godot 4.8 and gdlint (Block's Claude settings).
