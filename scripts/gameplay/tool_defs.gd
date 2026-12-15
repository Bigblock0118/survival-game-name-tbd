class_name ToolDefs
extends RefCounted
## Tool rules. Tool profiles live in data/items.json (each tool item's "tool"
## block, plus "bare_hands"). The tool a player uses is the item in their
## main hand; anything else (or nothing) means bare hands.
##
## Digging is two stages (see VoxelDefs harvest classes):
##   loosen - break up compact ground in place (digging sticks, spade, hands)
##   break  - break stone into rubble in place (hammerstone)
##   scoop  - collect loose material as items (hands, spade). E scoops by hand
##            whatever you are holding.
## Each swing deals `damage` to the aimed cell; the step completes when the
## damage reaches the material's toughness (dirt = 1.0). Damage persists.
## Tool quality scales swing speed (Quality.tool_speed: quality 50 = x1.0).
## Playtest rule: digging a block cell by cell takes as long as, or slightly
## longer than, cutting the whole block with a tool of the same quality.

const HAND := "hands"   # bare hands (not an item)

## Spade cuts: block material -> intact item. Cut blocks are the harvested
## form (cut sod / cut dirt), never the natural block.
const CUT_YIELD := {VoxelDefs.DIRT: "dirt_block", VoxelDefs.GRASS: "sod_block",
	VoxelDefs.CUT_SOD: "sod_block", VoxelDefs.CUT_DIRT: "dirt_block"}

const REACH := 3.5   # metres from the eye


static func tool_data(tool_id: String) -> Dictionary:
	if tool_id == HAND:
		return GameData.bare_hands().get("tool", {})
	return GameData.item(tool_id).get("tool", {})


static func is_tool_item(item_id: String) -> bool:
	return not GameData.item(item_id).get("tool", {}).is_empty()


static func label(tool_id: String) -> String:
	if tool_id == HAND:
		return GameData.bare_hands().get("name", "Bare hands")
	var d := GameData.item(tool_id)
	if d.has("stage"):
		return "%s (%s)" % [d["name"], GameData.stage_name(d["stage"])]
	return d.get("name", tool_id)


## Which step a material needs next: "loosen", "break", "scoop" or "".
static func action_for(material: int) -> String:
	match VoxelDefs.HARVEST_CLASS[material]:
		VoxelDefs.CLASS_SOIL:
			return "loosen"
		VoxelDefs.CLASS_STONE:
			return "break"
		VoxelDefs.CLASS_LOOSE:
			return "scoop"
	return ""


## Profile used against a material, or {} if the tool cannot work it.
static func profile_for(tool_id: String, material: int) -> Dictionary:
	var a := action_for(material)
	if a == "":
		return {}
	return tool_data(tool_id).get(a, {})


static func can_cut(tool_id: String, block_material: int) -> bool:
	return tool_data(tool_id).has("cut") and CUT_YIELD.has(block_material)


static func can_chop(tool_id: String) -> bool:
	return tool_data(tool_id).has("chop")


## Seconds between swings for this tool (of quality q) on this material
## (0 = cannot).
static func swing_time(tool_id: String, material: int, cutting: bool, q := -1.0) -> float:
	var base: float
	if cutting:
		base = float(tool_data(tool_id)["cut"]["swing"])
	else:
		base = float(profile_for(tool_id, material).get("swing", 0.0))
	return base / Quality.tool_speed(q)


static func chop_time(tool_id: String, q := -1.0) -> float:
	return float(tool_data(tool_id).get("chop", {}).get("swing", 0.0)) / Quality.tool_speed(q)


## Swings to finish one cell's current step (loosen, break or collect).
static func hits_per_cell(tool_id: String, material: int) -> int:
	var p := profile_for(tool_id, material)
	if p.is_empty():
		return 0
	return int(ceil(VoxelDefs.TOUGHNESS[material] / float(p["damage"]) - 0.0001))


## Swings for a spade to cut a whole block out intact.
static func cut_swings(tool_id: String, block_material: int) -> int:
	return int(ceil(float(tool_data(tool_id)["cut"]["swings"]) * VoxelDefs.TOUGHNESS[block_material] - 0.0001))
