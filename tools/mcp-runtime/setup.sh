#!/usr/bin/env bash
# Makes a throwaway copy of the game and the Godot MCP Runtime server beside it, ready to run.
#   GODOT=<path to the Godot 4.8 console executable> tools/mcp-runtime/setup.sh <new folder> [branch]
# The folder must not exist yet. Nothing outside it is touched, and nothing is installed globally.
# Steps and rules: .claude/skills/run-game-mcp/SKILL.md
set -euo pipefail

root="${1:?usage: setup.sh <new folder> [branch]}"
branch="${2:-main}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${GODOT:?set GODOT to the Godot 4.8 console executable}"
[ -e "$root" ] && { echo "$root exists already: use a new folder." >&2; exit 1; }

major="$(node -p 'process.versions.node.split(".")[0]')"
[ "$major" -ge 20 ] || { echo "Node 20 or newer is needed (found $major)." >&2; exit 1; }

origin="$(cd "$here" && git remote get-url origin)"
mkdir -p "$root/mcp"
root="$(cd "$root" && { pwd -W 2>/dev/null || pwd; })"

git clone --depth 1 --branch "$branch" "$origin" "$root/game"

# Its own save, settings and log folder, and no window grabbing focus: without this the copy shares
# the developer's real saves and logs. override.cfg is ignored by git.
cat > "$root/game/override.cfg" <<CFG
[application]
config/use_custom_user_dir=true
config/custom_user_dir_name="mcp-runtime-$(basename "$root")"

[display]
window/size/no_focus=true
CFG

(cd "$root/mcp" && npm init -y >/dev/null && npm install godot-mcp-runtime@4.0.1 --save-exact --ignore-scripts)
cp "$here/driver.mjs" "$here/call.mjs" "$root/mcp/"

"$GODOT" --headless --path "$root/game" --import

echo
echo "Ready. In $root/mcp:  GODOT_PATH='$GODOT' node driver.mjs   (leave it running)"
echo "then, from another shell there:  node call.mjs run_project '{\"projectPath\":\"$root/game\",\"background\":true}'"
