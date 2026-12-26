# Session hooks for Claude Code on a PC

Asked for by Block (2026-12-25): one of the four proposals he chose on a card from the tools review (`docs/roadmap/agent-tools.md`, added by pull request 862).
It runs on both developers' PCs; Kyle agreed to it running in his sessions too (2026-12-26).

## What changed

- `.claude/settings.json` (new) sets two hooks for every Claude Code session started in this repository on a PC.
- `.claude/hooks/session_start.sh` runs when a session starts or resumes: `git fetch origin main`, then a few lines for the session's context (the branch, commits behind and ahead of `origin/main`, files with uncommitted changes, and the matching line of "Pull before starting").
  It never pulls, merges, stashes or resets.
- `.claude/hooks/check_gd.sh` runs after Claude's Edit or Write of a `.gd` file: `godot --headless --path . --check-only -s FILE`, and on an error it shows the session Godot's message.
- `CLAUDE.md` and `CONVENTIONS.md` say what the hooks do and that hooks stay few, quick and read-only.

## Why

Branches started on an old copy caused most of the merge conflicts (`docs/report/2026-12-24-stale-clones.md`), and the rule against it depends on each session remembering to fetch.
Several parse errors reached pull requests because nothing checks a script between an edit and the next test run.

## What it does not do

- Cloud threads in a Claude project don't run a repository's hooks, so this helps sessions on a PC only (Remote Control threads, the desktop app, the command line).
- `--check-only` passes two of the patterns listed under "Engine and code": a typed array from a ternary, and a static function named after a built-in method.
  Both fail only when the code runs, so the smoke test stays the gate.
- With no Godot found, or before the project's first import, the check does nothing and says nothing.

## How it was tested

In a Linux cloud container with Godot 4.8, with the hook scripts fed the JSON Claude Code sends:

- A script with `var x := d["k"]`: exit 2 with Godot's "Cannot infer the type" line and its line number, in about 0.2 s.
- A valid small script: exit 0 in about 0.2 s; `scripts/gameplay/placed_things.gd`: exit 0 in about 6 s (it loads the project's classes).
- A file that is not `.gd`, and no Godot on `PATH`: exit 0, nothing printed.
- A Windows path with escaped backslashes is read from the JSON correctly.
- `session_start.sh` printed the branch, the counts and the uncommitted-changes line, and changed nothing.

Not tested: a real Claude Code session on Windows with Git Bash, on Block's or Kyle's PC.
That is the first thing to check after it merges: start a session, see the "Working copy at session start" lines, and edit a script with `GODOT` set.

## What is left

- Kyle's agreement: given 2026-12-26.
- Each developer sets `GODOT` on their PC to their Godot 4.8 console build.
- If the 6 seconds after each script edit is too slow on a PC, the hook can run in the background instead (`asyncRewake`).
