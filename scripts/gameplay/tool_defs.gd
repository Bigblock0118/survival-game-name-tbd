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

static func reach_m() -> float:
	return float(GameData.survival_cfg("equipment")["reach_m"])


static func tool_data(tool_id: String) -> Dictionary:
	if tool_id == HAND:
		return GameData.bare_hands().get("tool", {})
	var d := GameData.item(tool_id)
	var own: Dictionary = d.get("tool", {})
	var fm: Dictionary = GameData.form(str(d.get("form", ""))).get("tool", {}) if d.has("form") else {}
	if fm.is_empty():
		return own
	var out := fm.duplicate()
	for k in own:
		out[k] = own[k]   # the item's own numbers override its form's
	return out


static func is_tool_item(item_id: String) -> bool:
	return not tool_data(item_id).is_empty()


## The tool form of an item ("" if none): tool_forms.json.
static func form_of(item_id: String) -> String:
	return str(GameData.item(item_id).get("form", ""))


## Durability multiplier from the material of the form's edge part:
## edge_retention / edge_ref (chert = 1.0). 1.0 without an edge part. A
## role with "wear" weighs those traits instead, against its "wear_ref"
## (a chopping edge counts toughness too; Block, question 3130).
static func edge_mult(st: Dictionary) -> float:
	var mat := edge_material(st)
	if mat == "":
		return 1.0
	var traits: Dictionary = GameData.material(mat).get("traits", {})
	if not traits.has("edge_retention"):
		return 1.0
	var cfg := GameData.form("")
	var rd := GameData.role(str(GameData.form(form_of(st.get("item", ""))).get("edge_role", "")))
	var er := float(traits["edge_retention"])
	var ref := float(cfg["edge_ref"])
	var wear: Dictionary = rd.get("wear", {})
	if not wear.is_empty():
		er = 0.0
		for t in wear:
			er += float(wear[t]) * float(traits.get(t, 0.0))
		ref = float(rd["wear_ref"])
	return clampf(er / ref, float(cfg.get("edge_mult_min", 0.3)), float(cfg.get("edge_mult_max", 2.0)))


## Whether a part role is a tool's edge: a blade's or a chopping head's.
static func is_edge_role(role: String) -> bool:
	return role == "cutting_edge" or role == "chopping_edge"


## The material of the form's edge part ("" without one): the stone of a
## flake or knife, the bone of an awl. A tool saved before its head's role
## changed (axes were cutting edges until question 3130) still finds its edge.
static func edge_material(st: Dictionary) -> String:
	var fm := GameData.form(form_of(st.get("item", "")))
	var role := str(fm.get("edge_role", ""))
	if role == "":
		return ""
	var parts: Array = st.get("state", {}).get("parts", [])
	for p in parts:
		if p.get("role", "") == role:
			return str(p.get("material", ""))
	if is_edge_role(role):
		for p in parts:
			if is_edge_role(str(p.get("role", ""))):
				return str(p.get("material", ""))
	for p in GameData.item(st["item"]).get("parts", []):
		if p.get("role", "") == role:
			return str(p.get("default", ""))
	return ""


## How much faster the edge's material cuts (butchery, hide scraping,
## carving and cutting cord): obsidian's glassy edge (`cut_speed` in
## data/materials.json; Block, question 1040). 1.0 for every other edge.
static func cut_speed(st) -> float:
	if st == null or typeof(st) != TYPE_DICTIONARY:
		return 1.0
	var mat := edge_material(st)
	return float(GameData.material(mat).get("cut_speed", 1.0)) if mat != "" else 1.0


## The actions a sharper edge speeds up (see cut_speed).
const CUT_ACTIONS := ["carve", "scrape"]


static func label(tool_id: String) -> String:
	if tool_id == HAND:
		return GameData.bare_hands().get("name", "Bare hands")
	var d := GameData.item(tool_id)
	if d.has("stage"):
		return "%s (%s)" % [d["name"], GameData.stage_name(d["stage"])]
	return d.get("name", tool_id)


## Which step a material needs next: "loosen", "break", "scoop" or "".
static func action_for(material: int) -> String:
	match VoxelDefs.harvest_class(material):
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
	return tool_data(tool_id).has("cut") and cut_yield(block_material) != ""


## The intact item a spade cuts out of block material m, or "": CUT_YIELD,
## and a worn path's top as the ground it was (trails: trodden grass gives a
## sod block, trail earth a dirt block).
static func cut_yield(m: int) -> String:
	if CUT_YIELD.has(m):
		return CUT_YIELD[m]
	if m == Trails.trodden():
		return "sod_block"
	if m == Trails.trail_earth():
		return "dirt_block"
	return ""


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
	return int(ceil(VoxelDefs.toughness(material) / float(p["damage"]) - 0.0001))


## Swings for a spade to cut a whole block out intact.
static func cut_swings(tool_id: String, block_material: int) -> int:
	return int(ceil(float(tool_data(tool_id)["cut"]["swings"]) * VoxelDefs.toughness(block_material) - 0.0001))
