#!/bin/sh
# PostToolUse hook for Edit and Write: after a GDScript file is changed, look
# for the known traps in it (tools/lint/known_traps.py; Block, 2026-12-28) and
# have Godot parse it (--check-only), and show the session any error at once.
# The traps check finds what only fails when the code runs (a null get_meta
# default, a typed array from a ternary, a static function named after a
# built-in method) and needs only Python. Godot catches syntax errors and
# types := can't infer. The smoke test is still the gate.
#
# Godot is found as $GODOT, or godot or godot4 on PATH. On Windows point
# GODOT at the console build (..._win64_console.exe), which prints errors.
# A developer sets it on their own PC, as an environment variable or in the
# "env" block of .claude/settings.local.json, which git ignores; the path
# never goes in a committed file. With no Godot, or before the project's
# first import, the hook does nothing.

input=$(cat)
file=$(printf '%s' "$input" | tr -d '\n' | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | sed 's/\\\\/\//g')
case "$file" in
	*.gd) ;;
	*) exit 0 ;;
esac
[ -f "$file" ] || exit 0

root="${CLAUDE_PROJECT_DIR:-.}"
[ -f "$root/project.godot" ] || exit 0

# Only a report that says it found something stops the session: with no
# Python (or Windows' stand-in that only offers the store) this is skipped.
py=$(command -v python3 2>/dev/null || command -v python 2>/dev/null)
if [ -n "$py" ] && [ -f "$root/tools/lint/known_traps.py" ]; then
	traps=$("$py" "$root/tools/lint/known_traps.py" --strict --file "$file" 2>&1)
	case "$traps" in
		"known traps found"*)
			printf '%s\n' "$traps" >&2
			exit 2
			;;
	esac
fi

[ -f "$root/.godot/global_script_class_cache.cfg" ] || exit 0

godot="${GODOT:-}"
if [ -z "$godot" ]; then
	godot=$(command -v godot 2>/dev/null || command -v godot4 2>/dev/null)
fi
[ -n "$godot" ] || exit 0

out=$("$godot" --headless --path "$root" --check-only -s "$file" 2>&1)
code=$?
if [ $code -ne 0 ]; then
	echo "Godot --check-only failed for $file:" >&2
	printf '%s\n' "$out" | grep -E "SCRIPT ERROR|Parse Error|ERROR|at: " | head -12 >&2
	echo "Fix it before going on. The smoke test is still the gate." >&2
	exit 2
fi
exit 0
