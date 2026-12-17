@echo off
SETLOCAL EnableDelayedExpansion

REM Configure git user if not set already
git config --global user.name "bigblock0118"
git config --global user.email "h.irons94@gmail.com"

echo === Git Push Script ===
echo Project: %CD%
echo Committing...

git add scripts/data/game_data.gd scripts/ui/item_slot.gd FIX_INVENTORY_TEXTURES.md PUSH_CHANGES.bat
git commit -m "Fix inventory color fallback for items without textures

- Add GameData.color(item_id) to read colors from items.json
- Update _draw_icon() to use GameData.color instead of non-existent ItemDefs.color"

if /i "%~1" == "--push" (
    git push origin main
) else (
    echo Run PUSH_CHANGES.bat --push to push to remote
)
