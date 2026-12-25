#!/bin/sh
# SessionStart hook: fetch origin's main and tell the session where its copy stands.
# It only reads and reports. It never pulls, merges, stashes or resets: the
# session does that itself by "Pull before starting" in CLAUDE.md.
# What it prints is added to the session's context, so it stays short and
# names nothing but branches and counts.

cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

fetched=yes
if command -v timeout >/dev/null 2>&1; then
	timeout 25 git fetch --quiet origin main 2>/dev/null || fetched=no
else
	git fetch --quiet origin main 2>/dev/null || fetched=no
fi

branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
changed=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
behind=$(git rev-list --count HEAD..origin/main 2>/dev/null || echo "?")
ahead=$(git rev-list --count origin/main..HEAD 2>/dev/null || echo "?")

echo "Working copy at session start (.claude/hooks/session_start.sh):"
if [ "$fetched" = no ]; then
	echo "- git fetch origin main failed, so the counts below may be old."
fi
echo "- Branch $branch: $behind commits behind origin/main, $ahead ahead, $changed files with uncommitted changes."
if [ "$changed" != 0 ]; then
	echo "- There are uncommitted changes. If they are not this session's own work, leave them and tell the person; never stash, reset or rebase."
elif [ "$branch" = main ] && [ "$behind" != 0 ]; then
	echo "- On main with a clean tree: run git pull --ff-only origin main before anything else."
fi
if [ "$branch" != main ]; then
	echo "- New work starts from origin/main (git switch -c <branch> origin/main); this branch is only for its own pull request."
fi
exit 0
