#!/usr/bin/env sh
# Starts Claude Code on a local Ollama model for this repository
# (see docs/local_ai.md). The settings apply to this process only.
# Usage: ./run_claude_local.sh [model]     default model: gemma4:12b
#        LEAN=1 ./run_claude_local.sh      skips CLAUDE.md (32k context window)
MODEL="${1:-gemma4:12b}"
CONTEXT="${CONTEXT:-65536}"   # must match Ollama's OLLAMA_CONTEXT_LENGTH

export ANTHROPIC_BASE_URL=http://localhost:11434
export ANTHROPIC_AUTH_TOKEN=ollama
export ANTHROPIC_API_KEY=""
export ANTHROPIC_MODEL="$MODEL"
export ANTHROPIC_DEFAULT_OPUS_MODEL="$MODEL"
export ANTHROPIC_DEFAULT_SONNET_MODEL="$MODEL"
export ANTHROPIC_DEFAULT_HAIKU_MODEL="$MODEL"
export CLAUDE_CODE_MAX_CONTEXT_TOKENS="$CONTEXT"
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
export CLAUDE_CODE_DISABLE_EXPLORE_PLAN_AGENTS=1
export CLAUDE_CODE_DISABLE_AUTO_MEMORY=1
[ "$LEAN" = "1" ] && export CLAUDE_CODE_DISABLE_CLAUDE_MDS=1

cd "$(dirname "$0")" || exit 1

# Guardrails (docs/local_ai.md, "Guardrails"): the git hooks in .githooks
# refuse commits on main, stray top-level files, pushes to main and pushes
# that fail the smoke test's fast tier; the settings file blocks git commands that would
# get round them and asks before every commit, push, merge or pull.
git config core.hooksPath .githooks
BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [ "$BRANCH" = "main" ] || [ "$BRANCH" = "master" ]; then
	echo "You are on main. The local model only works on a branch:"
	echo "  git pull && git checkout -b yourname/short-topic"
	exit 1
fi

exec claude --settings .claude/local_ai_settings.json --append-system-prompt "You are a small local model working on this Godot 4.8 GDScript game. Before your first edit, read CONVENTIONS.md and follow it. Work in small steps, read a file before editing it, run the smoke test after each change, and ask before committing or pushing. Never commit or push to main, never change git config, never use --no-verify, and never add notes, logs or helper scripts to the repository. Before fixing a bug, grep for the function you think is missing or wrong and confirm the cause."
