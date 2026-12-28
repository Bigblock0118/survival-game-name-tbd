class_name ItemDefs
extends RefCounted
## Convenience lookups over the item table in data/items.json (GameData).
## Bulk material is counted in loads (one 0.5 m cell = one load). Loose items
## place as single cells of their loose/rubble variant; intact cut blocks
## place as whole cut blocks.


static func item_name(id: String) -> String:
	var d := GameData.item(id)
	if d.has("mushroom"):
		return Mushrooms.shown_name(d, id)   # a look-alike goes by its look until known (question 2022)
	return d.get("name", id)


## The material of a stack's first part ("" when it has none): the stone of
## a knapping stone, the wood of a stick.
static func stone_of(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return "" if parts.is_empty() else str((parts[0] as Dictionary).get("material", ""))


## The item's by_material entry for this stack's material, or {} (the
## knapping stone is one item for every stone: 2026-12-20).
static func by_material(st: Dictionary) -> Dictionary:
	var bm: Dictionary = GameData.item(str(st.get("item", ""))).get("by_material", {})
	if bm.is_empty():
		return {}
	return bm.get(stone_of(st), {})


## A stack's own name: "Flint nodule" for a knapping stone of flint, the
## item's name otherwise.
static func stack_name(st: Dictionary) -> String:
	var bm := by_material(st)
	if bm.has("name"):
		return str(bm["name"])
	if st.has("smith"):
		return Smithing.stack_name(st)   # "Iron bar being forged: iron axe head"
	if st.has("piece"):
		return HandAssembly.piece_name(st)   # "Hafted stone axe (unfinished)" (Block, 2026-12-26)
	if st.has("meal"):
		return Stews.stack_name(st)   # "Stew of fish and wild leek"
	if SoakingJars.oak_tanned(st):
		return SoakingJars.stack_name(st)   # "Leather (oak-tanned)" (question 3534 (b))
	if st.has("prepared"):
		return "%s (ready to haft)" % item_name(str(st.get("item", "")))   # worked on the ground, hafted in the hands (HandAssembly)
	if st.has("hammered"):
		return "%s (edge hammered)" % item_name(str(st.get("item", "")))   # by a trip hammer (Machines)
	return item_name(str(st.get("item", "")))


## Every by_material look ("flint_nodule", ...) -> its item id: icons and
## voxel models are named by these as well as by item ids.
static func material_looks() -> Dictionary:
	var out := {}
	for iid in GameData.items():
		var bm: Dictionary = GameData.item(iid).get("by_material", {})
		for mat in bm:
			if (bm[mat] as Dictionary).has("look"):
				out[str(bm[mat]["look"])] = iid
	return out


## The key a stack is drawn by (its icon and voxel model): the item's
## by_material look ("flint_nodule"), a knapped stone tool's
## "<item>~<stone>" (StoneLooks recolours its stone), or the item id.
static func look_id(st: Dictionary) -> String:
	var id := str(st.get("item", ""))
	var bm := by_material(st)
	if bm.has("look"):
		return str(bm["look"])
	if st.has("smith") or id == Smithing.PIECE:
		return Smithing.piece_look(st)   # hot metal looks like its stock in lists
	if st.has("piece") or id == HandAssembly.PIECE:
		return HandAssembly.piece_look(st)   # an unfinished piece looks like its tool (HandAssembly)
	if st.has("dye") and Dyes.dyeable(id):
		return Dyes.look_key(id, st)   # stained or dyed cloth (Dyes)
	return StoneLooks.key_for(id, stone_of(st))


static func places_block(id: String) -> int:
	var d := GameData.item(id)
	return GameData.voxel_id(d["places_block"]) if d.has("places_block") else -1


static func places_cell(id: String) -> int:
	var d := GameData.item(id)
	return GameData.voxel_id(d["places_cell"]) if d.has("places_cell") else -1


## Block state of the shape this item places (a post, bedding), or -1.
static func places_shape(id: String) -> int:
	var d := GameData.item(id)
	return GameData.voxel_id(d["places_shape"]) if d.has("places_shape") else -1


static func placeable(id: String) -> bool:
	return places_block(id) >= 0 or places_cell(id) >= 0 or places_shape(id) >= 0


static func color(id: String) -> Color:
	var v := places_cell(id)
	if v < 0:
		v = places_block(id)
	if v >= 0:
		return VoxelDefs.color(v)
	var look: Dictionary = GameData.item(id).get("look", {})
	if look.has("color"):
		return Color(float(look["color"][0]), float(look["color"][1]), float(look["color"][2]))
	match GameData.item(id).get("category", ""):
		"tool":
			return Color(0.55, 0.42, 0.28)
		"container":
			return Color(0.72, 0.62, 0.45)
	return Color.MAGENTA


## "Loose dirt x3 (18 kg)"
static func describe_count(id: String, count: int) -> String:
	var d := GameData.item(id)
	var s: String = d.get("name", id)
	if count > 1:
		s += " x%d" % count
	return "%s (%s)" % [s, Units.mass(float(d.get("weight", 0.0)) * count, 0)]


## A stack that turns into another item over time (a scraped hide drying into
## rawhide, smoke setting a tan): the item changes, and each part takes the
## new item's role and condition while keeping its material and quality.
static func retype(st: Dictionary, new_id: String) -> void:
	st["item"] = new_id
	var dp: Array = GameData.item(new_id).get("parts", [])
	var parts: Array = st.get("state", {}).get("parts", [])
	for i in mini(dp.size(), parts.size()):
		parts[i]["role"] = dp[i]["role"]
		parts[i]["condition"] = dp[i]["default_condition"]
		if dp[i].has("label"):
			parts[i]["label"] = dp[i]["label"]
