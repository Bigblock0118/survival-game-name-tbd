# Using a local Ollama model with aider

[aider](https://aider.chat) is a terminal pair-programmer that edits files in
this repository. With [Ollama](https://ollama.com) it runs on a model on your
own machine: no API key, nothing leaves your PC. It is weaker than Claude on
a codebase this size, so give it small, specific jobs (one function, one
data tweak, one smoke check) and review every change.

The repository already has what aider needs:

| File | What it does |
| --- | --- |
| `CONVENTIONS.md` | The project rules, short enough for a small context window. Loaded read-only every session. |
| `.aider.conf.yml` | Loads `CONVENTIONS.md`, turns off auto-commits, keeps the repo map small. |
| `.aiderignore` | Hides art, imports and caches from aider. |
| `.aider.model.settings.yml.example` | Context-window sizes per model. Copy it to `.aider.model.settings.yml` (git-ignored) and adjust. |

## 1. Install (once)

1. Install Ollama from ollama.com (Windows, macOS or Linux).
2. Install Python 3.10 or newer, then aider:
   ```
   python -m pip install aider-install
   aider-install
   ```
3. Tell aider where Ollama listens:
   - Windows: `setx OLLAMA_API_BASE http://127.0.0.1:11434`, then open a new terminal.
   - macOS/Linux: `export OLLAMA_API_BASE=http://127.0.0.1:11434` (add it to your shell profile).
4. Make `godot` runnable from a terminal (needed for the smoke test): add the
   Godot 4.8 stable folder to `PATH`, or rename/copy the console executable
   (`Godot_v4.8-stable_win64_console.exe` on Windows) to `godot.exe` in a folder
   on `PATH`.

## 2. Pick a model by GPU memory

Download size plus a few GB for context has to fit in VRAM, or it spills to the
CPU and gets very slow. Suggestions (Dec 2026; check ollama.com for newer ones):

| GPU memory | Model | Pull |
| --- | --- | --- |
| 6–8 GB (RTX 2060/3060 Ti) | Qwen2.5-Coder 7B | `ollama pull qwen2.5-coder:7b` |
| 12–16 GB | Qwen2.5-Coder 14B | `ollama pull qwen2.5-coder:14b` |
| 24 GB | Qwen3-Coder 30B, or Devstral 24B | `ollama pull qwen3-coder:30b` |

## 3. Give it enough context

Ollama's default context window is small and silently cuts off anything past
it. Raise it, either for the server:

```
# Windows (new terminal afterwards): setx OLLAMA_CONTEXT_LENGTH 16384
OLLAMA_CONTEXT_LENGTH=16384 ollama serve
```

or per model: `copy .aider.model.settings.yml.example .aider.model.settings.yml`
and set `num_ctx` for yours. 16k is a sensible floor for this repo; more is
better if it fits.

## 4. Run it

From the repository folder, on your own branch (never `main`):

```
git checkout -b yourname/short-topic
aider --model ollama_chat/qwen2.5-coder:14b
```

Use the `ollama_chat/` prefix. Then add only the files the job touches, for
example `/add scripts/gameplay/raiders.gd data/animals.json`, and ask for one
change. `/read ROADMAP.md` is too big for a local model: paste the section you
need instead.

## 5. Before you commit

Auto-commits are off. Check the diff (`/diff` or `git diff`), then run:

```
godot --headless --path . --import
godot --headless --path . -s res://tests/smoke_test.gd    # must end "0 failed"
godot --headless --path . -s res://tests/boot_test.gd     # prints "BOOT TEST DONE"
```

If it passes, commit (`/commit` or git), update `ROADMAP.md` and `CLAUDE.md` if
the change needs it, push your branch and open a pull request for review.

## Jobs it handles well, and what to watch

- Good: tuning numbers in `data/*.json`, a new smoke check that copies an
  existing one, a small helper function, renaming text the player sees,
  explaining what a file does.
- Watch for: `:=` on Dictionary reads (a parse error in Godot 4.8), Godot 3
  syntax (`onready`, `yield`, `export var`), edits to `game_authority.gd`
  beyond one forwarding line, and changes to data keys without updating
  `GameData` validation. `CONVENTIONS.md` lists these, but small models still
  slip.
