# Inventory Texture Fix

## Problem
Inventory item images don't display correctly. The issue was that `_draw_icon()` in `ui/item_slot.gd` called `ItemDefs.color(id)` at line 144, but there is no `ItemDefs` class or `color()` function defined anywhere in the codebase.

## Root Cause
When items don't have textures from `textures.json`, the fallback to colored placeholders failed because `ItemDefs.color(id)` was undefined, causing rendering issues for items without image art.

## Solution
Created a proper helper function that reads item colors directly from `items.json`:

**File: scripts/data/game_data.gd** (lines 1145-1159)
```gdscript
## Color for an item (from items.json), or white if it doesn't have one.
static func color(item_id: String) -> Color:
	var d := _db()["items"].get(item_id, {})
	var look = d.get("look", {})
	if look.is_empty():
		return Color.WHITE
	var col: Array = look.get("color", [1, 1, 1])
	if typeof(col) != TYPE_ARRAY or (col as Array).size() != 3:
		return Color.WHITE
	var r := float(col[0])
	var g := float(col[1])
	var b := float(col[2])
	if r > 1.0:
		r = minf(r, 1.0)
	if g > 1.0:
		g = minf(g, 1.0)
	if b > 1.0:
		b = minf(b, 1.0)
	return Color(r, g, b)
```

**File: scripts/ui/item_slot.gd** (line 145)
Changed from:
```gdscript
var col := ItemDefs.color(id)
```
to:
```gdscript
var col := GameData.color(id)
```

## Testing
Run the game and verify:
1. Items with textures from `textures.json` display their images correctly
2. Items without textures now display colored placeholders based on their color values in `items.json`
