# Claude Code on a local Ollama model

Claude Code can run on a model on your own PC through Ollama's
Anthropic-compatible API: no account usage and nothing leaves your machine.
A 12B model such as `gemma4:12b` is far weaker than Claude on a codebase this
size, so give it small, specific jobs (one function, one data tweak, one smoke
check) and review every change before it's committed.

What the repository provides:

| File | What it does |
| --- | --- |
| `run_claude_local.bat` / `run_claude_local.sh` | Starts Claude Code on Ollama with the settings below, for that window only. |
| `CONVENTIONS.md` | The project rules, short enough for a small model. The launcher tells the model to read it first. |
| `CLAUDE.md` | The full rules. Claude Code loads it every session (about 10k tokens), unless you start lean. |

## 1. Install (once)

1. Install Ollama from ollama.com, and Claude Code
   (Windows PowerShell: `irm https://claude.ai/install.ps1 | iex`).
2. Pull the model: `ollama pull gemma4:12b` (about 8 GB).
3. Make `godot` runnable from a terminal, so the model can run the smoke test:
   add the Godot 4.8 stable folder to `PATH`, or copy the console executable
   (`Godot_v4.8-stable_win64_console.exe`) to `godot.exe` in a folder on `PATH`.

## 2. Give Ollama a big enough context window

This matters most. Claude Code's own instructions and tool list are large, and
`CLAUDE.md` adds about 10k tokens. Ollama's default window is small and silently
cuts off anything past it, so the model loses its instructions. Ollama's docs
ask for 64k or more for Claude Code.

Set these once (Windows: `setx NAME value`, then quit Ollama from the tray icon
and start it again, since it only reads them at start-up):

| Variable | Value | Why |
| --- | --- | --- |
| `OLLAMA_CONTEXT_LENGTH` | `65536` (or `32768` on a smaller GPU) | The window the model works in. |
| `OLLAMA_FLASH_ATTENTION` | `1` | Fits a big window in less memory. |
| `OLLAMA_KV_CACHE_TYPE` | `q8_0` | Halves the memory the window needs, with little quality loss. |

Then load the model once and run `ollama ps`: it should say 100% GPU. Less means
it spilled into system memory and will be very slow. If so, lower
`OLLAMA_CONTEXT_LENGTH` to 32768 and start lean (below).

## 3. Start it

From the repository folder, on your own branch (never `main`):

```
git checkout -b yourname/short-topic
run_claude_local.bat                  (macOS/Linux: ./run_claude_local.sh)
```

The launcher points Claude Code at `http://localhost:11434` and uses
`gemma4:12b` for everything, including the background tasks that would
otherwise ask for a Claude model. It also tells Claude Code the context size
(`CONTEXT`, default 65536; set it to match Ollama), turns off the Explore and
Plan sub-agents and auto memory (they eat a small model's context), and turns
off non-essential network traffic. It adds a short instruction to read
`CONVENTIONS.md` first and work in small steps. Run `/status` inside to check
that it's talking to Ollama.

- Another model: `run_claude_local.bat qwen3-coder:30b`.
- **Lean start** for a 32k window: `set LEAN=1` (or `LEAN=1 ./run_claude_local.sh`)
  and `set CONTEXT=32768`. That skips loading `CLAUDE.md`; the model then works
  from `CONVENTIONS.md` alone.

Leave permission prompts on (don't use `--dangerously-skip-permissions`): a
small model does make wrong edits, and the prompt is where you catch them.

## 4. Before you commit

Check the diff (`git diff`), then run:

```
godot --headless --path . --import
godot --headless --path . -s res://tests/smoke_test.gd    # must end "0 failed"
godot --headless --path . -s res://tests/boot_test.gd     # prints "BOOT TEST DONE"
```

If it passes, commit, update `ROADMAP.md` and `CLAUDE.md` if the change needs
it, push your branch and open a pull request for review.

## Guardrails

On 2026-12-17 a local session pushed a commit straight to `main` with a parse
error and stray files (a log, a push script, notes, helper scripts), from a
wrong guess about the bug. PR 116 reverted it. The launcher now adds these
guards:

- **Git hooks** in `.githooks/`, turned on by the launcher with
  `git config core.hooksPath .githooks` (this clone only; it stays on
  afterwards, for your own commits too):
  - `pre-commit` refuses commits on `main`, new files at the top of the
    repository other than the usual ones, and `*.log` files.
  - `pre-push` refuses pushes to `main`, then runs the smoke test's fast
    tier (`-- --fast`, about a minute; CI runs the whole suite) on the
    commit being pushed and refuses the push if it doesn't end "0 failed"
    or prints a SCRIPT ERROR. It needs `godot` on `PATH` (or `GODOT` set to
    its path), a clean working tree and the pushed branch checked out.
  - You can override a refusal yourself, after checking it, with
    `git commit --no-verify` or `git push --no-verify`. To turn the hooks
    off: `git config --unset core.hooksPath`.
- **Permission rules** in `.claude/local_ai_settings.json`, loaded with
  `--settings`. Deny rules hold in every permission mode: no pushing to
  `main`, no force pushes, no `--no-verify`, no `git -c`, no changing
  `core.hooksPath` or the global git config, no `reset --hard` or branch
  deletes. Every commit, push, merge, pull, `git add -A` and `gh` command
  asks you first.
- **The launcher refuses to start on `main`**: make a branch first.

**Branch protection on GitHub** would stop any push to `main`, but GitHub
offers it (and rulesets) for a private repository only on a paid plan
(GitHub Pro or a Team organisation); on the free plan the settings page asks
you to upgrade. If you upgrade (or make the repository public), turn it on in Settings →
Rules → Rulesets → New ruleset → New branch ruleset: name it `main`, set
Enforcement to Active, add the target "Include default branch", and tick
"Restrict deletions", "Require a pull request before merging" (required
approvals 0, so you can still merge your own), "Require status checks to
pass" (add `smoke`) and "Block force pushes". Leave the bypass list empty:
the local model pushes with your own GitHub login, so a bypass for you is a
bypass for it.

## Jobs it handles well, and what to watch

- Good: tuning numbers in `data/*.json`, a new smoke check that copies an
  existing one, a small helper function, text the player sees, explaining
  what a file does.
- Watch for:
  - a fix for a "missing" function that already exists elsewhere (check
    with `git grep`);
  - new files it didn't need to make (notes, logs, push scripts);
  - a new `request_*` without its co-op forwarding (`ReplicaAuthority`);
  - `:=` on Dictionary reads, which is a parse error in Godot 4.8;
  - Godot 3 syntax (`onready`, `yield`, `export var`);
  - edits to `game_authority.gd` beyond one forwarding line;
  - data keys renamed without updating `GameData`'s validation.

  `CONVENTIONS.md` lists these, but small models still slip.
- If it starts looping or forgetting the task, `/clear` and restate the job in
  one or two sentences, naming the files.
