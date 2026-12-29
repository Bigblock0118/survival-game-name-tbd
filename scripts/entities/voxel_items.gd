class_name VoxelItems
extends RefCounted
## Items lying in the world drawn as the same chunky box model as their
## voxel icon (asked for by Block, 2026-12-18: the world look matches the
## approved icon art). The boxes come from assets/models/voxel_items.json,
## which the art generator's export_voxel_items.py writes from the icon
## generators (pottery, paints, husbandry, rain capes, racks, woodwork):
## [x0, y0, z0, x1, y1, z1, r, g, b] in metres, y up, base at 0, centred.
## Each colour is drawn in square pixels (voxel_pixel.gdshader), about 16
## across the piece like the icon. Look only. Main thread.

const FILE := "res://assets/models/voxel_items.json"
## More box models in the same format, merged over FILE: one entry a line,
## so parallel branches don't edit FILE's single line. Written by the tools
## that make them (tools/items/bee_raider_art.py: the badger and bear pelts,
## honeycomb and brood comb, 2026-12-21).
const FILE_MORE := "res://assets/models/voxel_items_more.json"
## Cell models (question 580): the pack tools hand-built in Block's sheet 12
## voxel style by the art generator's tools_voxel.py, in the pack model's
## frame: id -> {"v": cell m, "o": origin, "c": cells, "lie", "src"}.
const VOXELIZED := "res://assets/models/voxelized.json"
## More cell models in the same format, merged with VOXELIZED (Kyle,
## 2026-12-19): held models of the ground axe, adze and panning dish
## ("held.<id>", named by `held.<id>` entries in data/textures.json). Written
## by tools/items/items_voxel_extra.py; kept apart so the art generator can
## rewrite voxelized.json without losing them.
const VOXELIZED_EXTRA := "res://assets/models/voxel_items_extra.json"
## The wild plants' voxel models, one per growth stage and look (Block,
## 2026-12-20: plants must be easy to tell apart), in the same format and
## merged the same way. Made by tools/plants/plants_voxel.py.
const VOXEL_PLANTS := "res://assets/models/voxel_plants.json"
## The mill items lying on the ground (millstones, the waterwheel mill and
## post windmill kits), same format. Made by tools/items/mill_art.py.
const VOXEL_MILLS := "res://assets/models/voxel_items_mills.json"
## Shafts, gear boxes, pulleys and the powered machines lying on the ground,
## same format. Made by tools/items/power_art.py.
const VOXEL_POWER := "res://assets/models/voxel_items_power.json"
## Weapons, shields, armour, their cast parts and moulds, same format as
## VOXEL_POWER (Kyle, 2026-12-28). Made by tools/items/weapons_art.py.
const VOXEL_WEAPONS := "res://assets/models/voxel_weapons.json"
## Automation step 2's drive parts lying on the ground, same format. Made by tools/items/drive_parts_art.py.
const VOXEL_DRIVE_PARTS := "res://assets/models/voxel_items_drive_parts.json"
## The grindstones on the ground, same format. Made by tools/items/grindstone_art.py.
const VOXEL_GRINDSTONE := "res://assets/models/voxel_items_grindstone.json"
## The big water mill's overshot wheel and the powered winch on the ground, same format. Made by tools/items/water_mill_art.py.
const VOXEL_WATER_MILL := "res://assets/models/voxel_items_water_mill.json"
## Box models (same format as FILE_MORE) for the threshing and grain follow-ups. Made by tools/items/grain_art.py.
const VOXEL_GRAIN := "res://assets/models/voxel_items_grain.json"
## Box models (same format) for what the granite moor gives. Made by tools/items/moor_art.py.
const VOXEL_MOOR := "res://assets/models/voxel_items_moor.json"
const VOXEL_TAIGA := "res://assets/models/voxel_items_taiga.json"   # what the taiga gives (tools/items/taiga_art.py)
## Box models (same format) of the class tunics lying folded (Classes). Made by tools/items/class_tunic_art.py.
const VOXEL_CLASSES := "res://assets/models/voxel_items_classes.json"
## Box models (same format) for the sea life items: crabs, lobster, seaweeds. Made by tools/items/sea_life_art.py.
const VOXEL_SEA := "res://assets/models/voxel_items_sea.json"
## Box models (same format) for the fishing items: chum. Made by tools/items/fishing_art.py.
const VOXEL_FISHING := "res://assets/models/voxel_items_fishing.json"
## Box models (same format) for the coast's beachcombing and salt items: driftwood, shell hooks and beads, salt pans. Made by tools/items/coast_art.py.
const VOXEL_COAST := "res://assets/models/voxel_items_coast.json"
const VOXEL_MUD_SUBSOIL := "res://assets/models/voxel_items_mud_subsoil.json"   # subsoil and mud heaps (tools/ground/mud_subsoil_models.py)
const VOXEL_ROUGH_LOG := "res://assets/models/voxel_items_rough_log.json"   # the rough log block (tools/items/rough_log_art.py)
const VOXEL_PLANKS := "res://assets/models/voxel_items_planks.json"   # the plank building parts (tools/items/plank_parts_art.py)
const VOXEL_TIMBER := "res://assets/models/voxel_items_timber.json"   # the framed walls (tools/items/timber_frame_art.py)
const VOXEL_SLATE_ROOF := "res://assets/models/voxel_items_slate_roof.json"   # the roofing slate (tools/items/slate_roof_art.py)
const VOXEL_IRON_SLATE := "res://assets/models/voxel_items_iron_slate.json"   # iron ores and slate (tools/items/iron_slate_art.py)
const VOXEL_BOG_IRON := "res://assets/models/voxel_items_bog_iron.json"   # bog iron (tools/items/bog_iron_art.py)
const VOXEL_DOMESTICATION := "res://assets/models/voxel_items_domestication.json"   # emmer and domestic barley items (tools/items/domestication_art.py)
const VOXEL_FRUIT_PRESERVES := "res://assets/models/voxel_items_fruit_preserves.json"   # crab apple and cherry jam (tools/items/fruit_preserves_art.py)
const VOXEL_CART := "res://assets/models/voxel_items_cart.json"   # the ox cart's bed and wheel (tools/items/cart_art.py)
const VOXEL_NECKLACE := "res://assets/models/voxel_items_necklace.json"
const VOXEL_CATTLE := "res://assets/models/voxel_items_cattle.json"   # the halter, the yoke and the calf (tools/items/cattle_art.py)
const VOXEL_SAWDUST := "res://assets/models/voxel_items_sawdust.json"   # sawdust (tools/items/sawdust_art.py)
## The spade shoe, bracket and strap fittings (boxes) and the iron-shod
## spade (cells), tools/items/iron_tools_art.py.
const VOXEL_IRON_TOOLS := "res://assets/models/voxel_items_iron_tools.json"
const VOXEL_IRON_SPADE := "res://assets/models/voxel_items_iron_spade.json"
const VOXEL_TREADLE_WHEEL := "res://assets/models/voxel_items_treadle_wheel.json"   # the treadle wheel and iron flyer (tools/items/treadle_wheel_art.py)
const VOXEL_ARSENIC := "res://assets/models/voxel_items_arsenic.json"   # grey copper ore (tools/items/grey_ore_art.py)
const VOXEL_STONE_BRICK := "res://assets/models/voxel_items_stone_brick_ladder.json"   # the cut-stone block, fired-brick block and wooden ladder (tools/items/stone_brick_ladder_art.py)
const VOXEL_BLOOMERY := "res://assets/models/voxel_items_bloomery.json"   # straw-tempered clay, roasted ore, the iron bloom (tools/items/bloomery_art.py)
const VOXEL_FORGE := "res://assets/models/voxel_items_forge.json"   # the stone and iron anvils and the fan blower (tools/items/forge_art.py)
const VOXEL_CHUTES := "res://assets/models/voxel_items_chutes.json"   # hoppers, chutes, the sorting gate, belt conveyor and bucket elevator (tools/items/chute_art.py)
const VOXEL_CHALK := "res://assets/models/voxel_items_chalk.json"   # chalk rubble, powder and paints (tools/items/chalk_items_voxel.py)
const VOXEL_COAL := "res://assets/models/voxel_items_coal.json"   # coal and coke (tools/items/coal_art.py)
## Fen and bog items (ChatGPT's art, handed over by Kyle; docs/roadmap/fen-and-bog.md).
const VOXEL_BOG := "res://assets/models/voxel_items_bog.json"
## The sea animals' items (blubber, shark liver; tools/items/sea_animal_art.py).
const VOXEL_SEA_ANIMALS := "res://assets/models/voxel_items_sea_animals.json"
## The seals', walrus' and otter's skins and the walrus tusk (tools/items/seal_art.py).
const VOXEL_SEALS := "res://assets/models/voxel_items_seals.json"
## Sea animals that hurt you (Kyle, 2026-12-24): the dead jellyfish.
const VOXEL_SEA_DANGERS := "res://assets/models/voxel_items_sea_dangers.json"
## Pelts, eagle feathers and the turtle shell (Kyle, 2026-12-28; tools/items/land_animal_art.py).
const VOXEL_LAND_ANIMALS := "res://assets/models/voxel_items_land_animals.json"
## Squid and octopus (Kyle, 2026-12-24): squid ink.
const VOXEL_SQUID := "res://assets/models/voxel_items_squid.json"
## Box models (same format) for the soaking jar and oak bark (question 3534 (b)). Made by tools/items/soaking_jar_art.py.
const VOXEL_SOAKING := "res://assets/models/voxel_items_soaking.json"
## Box models (same format) for the puffball, parasol and dried mushrooms (Block, questions 2025 and 2029). Made by tools/items/meadow_mushrooms_art.py.
const VOXEL_FUNGI := "res://assets/models/voxel_items_fungi.json"
## Box models for reworked tool parts (the notched stone axe head, question 92305), merged over FILE. Made by tools/items/notched_axe_head_art.py.
const VOXEL_TOOLS := "res://assets/models/voxel_items_tools.json"
## Voxel scenes (questions 701-702): the last smooth art packs (wild barley
## and einkorn stages, campfire stages, travois and sledge, tall grass
## clumps, the pack birch and oak) rebuilt by the art generator's
## scenes_voxel.py in their pack's frame, with the pack's part names and
## marker points: key -> {"v", "parts": {name: {"c", "tag"}}, "points",
## "standard"}. Drawn through "voxel:<key>" model paths (ModelMeshes).
const SCENES := "res://assets/models/voxel_scenes.json"
const VOXEL_PULSES := "res://assets/models/voxel_items_pulses.json"   # peas, lentils and farm flax seed (tools/items/pulse_art.py)
const PLANTS_PULSES := "res://assets/models/voxel_plants_pulses.json"   # their plants (tools/plants/pulse_models.py)
const SCENES_DOMESTICATION := "res://assets/models/voxel_scenes_domestication.json"   # emmer and domestic barley crop scenes (tools/items/domestication_art.py)
## Prefix of the ground-item model paths EntityViews draws through these.
const PATH := "voxel:"
## Voxel meshes are stored indexed (a corner shared by the faces meeting
## there) and with packed points and normals: about a quarter of the bytes
## of one corner per triangle point in floats, the same triangles drawn.
## Every item is built behind the loading screen, so this was about 100 MB
## of video memory (the video memory pass, 2026-12-21).
const PACKED := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
const META := "survival_voxel_items"
const SHADER := "res://scripts/entities/voxel_pixel.gdshader"
## Icon colours are drawn lit; in the world the sun adds its own light.
const SEEN := 0.66


## An icon colour (sRGB) dimmed to the tone of a voxel ground item, still in
## sRGB: what VoxelItems.material hands the shader as `albedo` (a
## `source_color` uniform, turned linear there) and what VoxelItems.grid_mesh
## takes for a placed piece (it turns cell colours linear itself).
static func seen(c: Color) -> Color:
	return Color(c.r * SEEN, c.g * SEEN, c.b * SEEN, c.a)



static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {}
		var f := FileAccess.get_file_as_string(FILE)
		var parsed = JSON.parse_string(f) if f != "" else null
		d["boxes"] = parsed if parsed is Dictionary else {}
		for box_file in [FILE_MORE, VOXEL_NECKLACE, VOXEL_ARSENIC, VOXEL_GRAIN, VOXEL_MOOR, VOXEL_CLASSES, VOXEL_SEA, VOXEL_SOAKING, VOXEL_FUNGI, VOXEL_FISHING, VOXEL_BOG, VOXEL_SEA_ANIMALS, VOXEL_SEALS, VOXEL_LAND_ANIMALS, VOXEL_SEA_DANGERS, VOXEL_SQUID, VOXEL_COAST, VOXEL_TAIGA, VOXEL_TOOLS, VOXEL_PLANKS, VOXEL_ROUGH_LOG, VOXEL_TIMBER, VOXEL_STONE_BRICK, VOXEL_MUD_SUBSOIL, VOXEL_IRON_SLATE, VOXEL_SLATE_ROOF, VOXEL_BLOOMERY, VOXEL_FORGE, VOXEL_CHALK, VOXEL_BOG_IRON, VOXEL_CHUTES, VOXEL_COAL, VOXEL_FRUIT_PRESERVES, VOXEL_SAWDUST, VOXEL_CATTLE, VOXEL_IRON_TOOLS, VOXEL_TREADLE_WHEEL, VOXEL_DOMESTICATION, VOXEL_PULSES]:
			var fm := FileAccess.get_file_as_string(box_file) if FileAccess.file_exists(box_file) else ""
			var more = JSON.parse_string(fm) if fm != "" else null
			if more is Dictionary:
				for k in more:
					if not String(k).begins_with("_"):
						(d["boxes"] as Dictionary)[k] = more[k]
		var f2 := FileAccess.get_file_as_string(VOXELIZED) if FileAccess.file_exists(VOXELIZED) else ""
		var vx = JSON.parse_string(f2) if f2 != "" else null
		d["cells"] = vx if vx is Dictionary else {}
		for extra in [VOXELIZED_EXTRA, VOXEL_PLANTS, VOXEL_MILLS, VOXEL_POWER, VOXEL_WEAPONS, VOXEL_DRIVE_PARTS, VOXEL_GRINDSTONE, VOXEL_IRON_SPADE, VOXEL_CART, PLANTS_PULSES, VOXEL_WATER_MILL]:
			var f4 := FileAccess.get_file_as_string(extra) if FileAccess.file_exists(extra) else ""
			var ex = JSON.parse_string(f4) if f4 != "" else null
			if ex is Dictionary:
				for k in ex:
					if not String(k).begins_with("_"):
						(d["cells"] as Dictionary)[k] = ex[k]
		var f3 := FileAccess.get_file_as_string(SCENES) if FileAccess.file_exists(SCENES) else ""
		var sc = JSON.parse_string(f3) if f3 != "" else null
		d["scenes"] = sc if sc is Dictionary else {}
		for sc_file in [SCENES_DOMESTICATION]:
			var fs := FileAccess.get_file_as_string(sc_file) if FileAccess.file_exists(sc_file) else ""
			var more_sc = JSON.parse_string(fs) if fs != "" else null
			if more_sc is Dictionary:
				for k in more_sc:
					if not String(k).begins_with("_"):
						(d["scenes"] as Dictionary)[k] = more_sc[k]
		d["meshes"] = {}
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


static func has_model(item_id: String) -> bool:
	item_id = StoneLooks.split(item_id)[0]   # "<item>~<stone>": the item's model, recoloured
	return item_id != "" and not item_id.begins_with("_") and ((_cache()["boxes"] as Dictionary).has(item_id) or is_voxelized(item_id))


## True when item_id's model is a voxel stand-in of a smooth pack model. Its
## cells keep the pack model's frame (so its lie and grip still fit).
static func is_voxelized(item_id: String) -> bool:
	item_id = StoneLooks.split(item_id)[0]
	return item_id != "" and not item_id.begins_with("_") and (_cache()["cells"] as Dictionary).has(item_id)


## Every item with a voxel model.
static func ids() -> Array:
	var out := []
	for k in (_cache()["boxes"] as Dictionary):
		if not String(k).begins_with("_"):
			out.append(k)
	for k in (_cache()["cells"] as Dictionary):
		if not String(k).begins_with("_") and not out.has(k):
			out.append(k)
	return out


## Items lying on the ground drawn as a whole voxel scene: the haulers, as
## they stand when set down (2026-12-19; they were a bare rod and box).
const ITEM_SCENES := {"travois": "hauler.travois", "plank_sledge": "hauler.wooden_sled"}


## The voxel scene key item_id is drawn as on the ground, or "".
static func item_scene(item_id: String) -> String:
	var k := str(ITEM_SCENES.get(item_id, ""))
	return k if has_scene(k) else ""


## True when key ("fire.campfire_burning", "tree.oak", ...) is a voxel scene.
static func has_scene(key: String) -> bool:
	return key != "" and not key.begins_with("_") and (_cache()["scenes"] as Dictionary).has(key)


## Every voxel scene key.
static func scene_keys() -> Array:
	var out := []
	for k in (_cache()["scenes"] as Dictionary):
		if not String(k).begins_with("_"):
			out.append(k)
	return out


## A new node for voxel scene key, laid out like the pack model it stands
## in for: a MeshInstance3D per named part and a Node3D per marker point.
## Null when there is none. Part meshes are built once and shared.
static func scene(key: String) -> Node3D:
	if not has_scene(key):
		return null
	var d: Dictionary = (_cache()["scenes"] as Dictionary)[key]
	var meshes: Dictionary = _cache()["meshes"]
	var root := Node3D.new()
	root.name = key.replace(".", "_")
	var parts: Dictionary = d.get("parts", {})
	for pname in parts:
		var mk := "%s#%s" % [key, pname]
		if not meshes.has(mk):
			var p: Dictionary = parts[pname]
			var cd := {"v": d.get("v", 0.025), "o": [0, 0, 0], "c": p.get("c", [])}
			# The haulers are items too (and their placed model is this scene):
			# toned like the other ground items. Plants, fire, grass and trees
			# keep the colours their own passes tuned.
			meshes[mk] = _cells_mesh(cd, bool(d.get("standard", false)), str(p.get("tag", "")), key.begins_with("hauler."), DrearyDays.keep_of(mk))
		var m: Mesh = meshes[mk]
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = String(pname)
		mi.mesh = m
		root.add_child(mi)
	var pts: Dictionary = d.get("points", {})
	for pn in pts:
		var a: Array = pts[pn]
		var n := Node3D.new()
		n.name = String(pn)
		n.position = Vector3(float(a[0]), float(a[1]), float(a[2]))
		root.add_child(n)
	return root


## The cells of voxel scene `key`, every part together: {"v": the cell size
## in metres, "cells": Vector3i -> Color (sRGB)}, or {} when there is no such
## scene. For views that build a lighter copy of a scene themselves
## (TallGrassView's far clumps).
static func scene_cells(key: String) -> Dictionary:
	if not has_scene(key):
		return {}
	var d: Dictionary = (_cache()["scenes"] as Dictionary)[key]
	var cells := {}
	var parts: Dictionary = d.get("parts", {})
	for pname in parts:
		for c in (parts[pname] as Dictionary).get("c", []):
			cells[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = Color8(int(c[3]), int(c[4]), int(c[5]))
	return {"v": float(d.get("v", 0.025)), "cells": cells}


## The boxes of item_id's model (see the header), or [] when it has none.
static func boxes(item_id: String) -> Array:
	var sp := StoneLooks.split(item_id)
	var bx: Array = (_cache()["boxes"] as Dictionary).get(sp[0], [])
	if sp[1] == "" or bx.is_empty():
		return bx
	# A tool knapped from another stone: its chert boxes in that stone.
	var out := []
	for b in bx:
		var c := StoneLooks.recolour_for(sp[0], Color8(int(b[6]), int(b[7]), int(b[8])), sp[1])
		out.append([b[0], b[1], b[2], b[3], b[4], b[5], c.r8, c.g8, c.b8])
	return out


## The cell model of a voxelized item (see VOXELIZED), its chert recoloured
## for a "<item>~<stone>" key; {} when it has none.
static func cells(item_id: String) -> Dictionary:
	var sp := StoneLooks.split(item_id)
	var d: Dictionary = (_cache()["cells"] as Dictionary).get(sp[0], {})
	if sp[1] == "" or d.is_empty():
		return d
	var out := d.duplicate()
	var cs := []
	for c in d.get("c", []):
		var col := StoneLooks.recolour_for(sp[0], Color8(int(c[3]), int(c[4]), int(c[5])), sp[1])
		cs.append([c[0], c[1], c[2], col.r8, col.g8, col.b8])
	out["c"] = cs
	return out


## How far to lift a voxelized standing model (a pack tool, head up +Y) once
## it is turned to lie flat on the ground, or -1 when it isn't one.
static func lie(item_id: String) -> float:
	if not is_voxelized(item_id):
		return -1.0
	item_id = StoneLooks.split(item_id)[0]
	return float(((_cache()["cells"] as Dictionary)[item_id] as Dictionary).get("lie", -1.0))


## The pack model file (under res://assets/models/) a stand-in was made from.
static func source(item_id: String) -> String:
	if not is_voxelized(item_id):
		return ""
	item_id = StoneLooks.split(item_id)[0]
	return str(((_cache()["cells"] as Dictionary)[item_id] as Dictionary).get("src", ""))


## A node drawing key's voxel stand-in in its pack model's frame, for the
## held view (HeldModels); null when there is none.
static func node(key: String) -> Node3D:
	if not is_voxelized(key):
		return null
	var root := Node3D.new()
	root.name = "voxel_" + key
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(key)
	root.add_child(mi)
	return root


## One mesh of item_id's model, a surface per colour; null when it has none.
static func mesh(item_id: String) -> Mesh:
	var meshes: Dictionary = _cache()["meshes"]
	if meshes.has(item_id):
		return meshes[item_id]
	if has_scene(item_id):
		return ModelMeshes.merged(PATH + item_id)   # a scene, its parts in one mesh
	if is_voxelized(item_id):
		var vm := _cells_mesh(cells(item_id), false, "", true, DrearyDays.keep_of(item_id))
		meshes[item_id] = vm
		return vm
	var out := _boxes_mesh(boxes(item_id), item_id)
	meshes[item_id] = out
	return out


## item_id's box model with every colour moved `amount` of the way toward
## `tint` (food browning on a fire, raw dough: CookViews). Built once per
## look and shared; its materials are shared per colour like mesh()'s. A
## voxelized (cell) model is tinted the same way, cell by cell (charred food,
## Q1292); a scene, or none, comes back as mesh() gives it.
static func tinted_mesh(item_id: String, tint: Color, amount: float) -> Mesh:
	if amount <= 0.0 or has_scene(item_id):
		return mesh(item_id)
	var key := "%s|%s|%.2f" % [item_id, tint.to_html(false), amount]
	var meshes: Dictionary = _cache()["meshes"]
	if meshes.has(key):
		return meshes[key]
	if is_voxelized(item_id):
		var cd := cells(item_id).duplicate()
		var tc := []
		for c in cd.get("c", []):
			var col := Color8(int(c[3]), int(c[4]), int(c[5])).lerp(tint, amount)
			tc.append([c[0], c[1], c[2], col.r8, col.g8, col.b8])
		cd["c"] = tc
		var vm := _cells_mesh(cd, false, "", true, DrearyDays.keep_of(item_id))
		meshes[key] = vm
		return vm
	var bx := []
	for b in boxes(item_id):
		var c := Color8(int(b[6]), int(b[7]), int(b[8])).lerp(tint, amount)
		bx.append([b[0], b[1], b[2], b[3], b[4], b[5], c.r8, c.g8, c.b8])
	var out := _boxes_mesh(bx, item_id)
	meshes[key] = out
	return out


## The bounds of item_id's box model, or an empty AABB when it has none.
static func box_bounds(item_id: String) -> AABB:
	var bx := boxes(item_id)
	if bx.is_empty():
		return AABB()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b in bx:
		lo = lo.min(Vector3(b[0], b[1], b[2]))
		hi = hi.max(Vector3(b[3], b[4], b[5]))
	return AABB(lo, hi - lo)


## The cells ([x, y, z, r, g, b]) of one named part of voxel scene `key`,
## or [] (CookViews reads where a campfire's stones are).
static func part_cells(key: String, part: String) -> Array:
	if not has_scene(key):
		return []
	var parts: Dictionary = ((_cache()["scenes"] as Dictionary)[key] as Dictionary).get("parts", {})
	return (parts.get(part, {}) as Dictionary).get("c", [])


## The cell size of voxel scene `key` (0 when there is none).
static func scene_cell(key: String) -> float:
	if not has_scene(key):
		return 0.0
	return float(((_cache()["scenes"] as Dictionary)[key] as Dictionary).get("v", 0.025))


## One mesh of boxes (see the header), a surface per colour; null for none.
# Flint already has its bands in the original boxes. The other three
# have the same struck face orientation on the raw stone and its core.
const RIPPLES := {"chert_nodule": 0.27, "chert_core": 0.27,
	"obsidian_lump": 0.32, "obsidian_core": 0.32,
	"quartzite_cobble": 0.32, "quartzite_core": 0.32}


static func _boxes_mesh(bx: Array, item_id := "") -> ArrayMesh:
	return _boxes_commit(_boxes_surfaces(bx, item_id), DrearyDays.keep_of(item_id))


## The surfaces of a box model, worked out without touching the renderer or
## anything shared, so `prewarm` can run it on worker threads:
## [the model's longest side, [[colour, surface arrays], ...], its struck
## face rings (RIPPLES)], or [] for no boxes. Corners are shared (PACKED).
static func _boxes_surfaces(bx: Array, item_id := "") -> Array:
	if bx.is_empty():
		return []
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b in bx:
		lo = lo.min(Vector3(b[0], b[1], b[2]))
		hi = hi.max(Vector3(b[3], b[4], b[5]))
	var size := maxf(hi.x - lo.x, maxf(hi.y - lo.y, hi.z - lo.z))
	var rings := Vector2.ZERO
	if RIPPLES.has(item_id):
		rings = Vector2(hi.y * 0.96, RIPPLES[item_id])
	var by_col := {}   # Color -> SurfaceTool
	for b in bx:
		var c := Color8(int(b[6]), int(b[7]), int(b[8]))
		if not by_col.has(c):
			var st0 := SurfaceTool.new()
			st0.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_col[c] = st0
		_add_box(by_col[c], Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))
	var surfaces: Array = []
	for c in by_col:
		var st: SurfaceTool = by_col[c]
		st.index()   # corners shared (PACKED)
		surfaces.append([c, st.commit_to_arrays()])
	return [size, surfaces, rings]


## The mesh of `_boxes_surfaces`' answer, with its shared materials (main
## thread); null for none.
static func _boxes_commit(made: Array, keep := 0.0) -> ArrayMesh:
	if made.is_empty():
		return null
	var out := ArrayMesh.new()
	var rings: Vector2 = made[2] if made.size() > 2 else Vector2.ZERO
	for sf in made[1]:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sf[1], [], {}, PACKED)
		out.surface_set_material(out.get_surface_count() - 1, material(sf[0], float(made[0]), rings, keep))
	return out


## Build the meshes of these items now, behind the loading screen
## (EntityViews.prewarm_models): the surfaces are worked out on every worker
## thread and only handed to the renderer here. The 850 or so models are
## about 4.4 million corners, added one call at a time, which took 3 s of a
## 4 s loading step on one thread (the loading pass, asked for by Kyle,
## 2026-12-24). The meshes are the same ones `mesh` builds one at a time.
## `from` and `to`: this job's share of the loading step (LoadProgress).
static func prewarm(item_ids: Array, from := 0.0, to := 1.0) -> void:
	var meshes: Dictionary = _cache()["meshes"]
	var cached_items := ModelCache.load_items()
	var jobs: Array = []   # [item id, true for a cell model, its boxes or cells]
	var outs: Array = []   # a Dictionary per job, filled by its worker
	var from_cache: Array = []   # [item id, true for a cell model, made, cell v]
	for id in item_ids:
		var item_id := String(id)
		if meshes.has(item_id):
			continue
		if has_scene(item_id):
			mesh(item_id)   # a scene's parts, merged (ModelMeshes)
			continue
		var cell_model := is_voxelized(item_id)
		if cached_items.has(item_id):
			var entry: Variant = cached_items[item_id]
			if entry is Array and (entry as Array).size() == 2 and bool((entry as Array)[0]) == cell_model and (entry as Array)[1] is Array:
				var cell_v := float(cells(item_id).get("v", 0.02)) if cell_model else 0.0
				from_cache.append([item_id, cell_model, (entry as Array)[1], cell_v])
				continue
		jobs.append([item_id, cell_model, cells(item_id) if cell_model else boxes(item_id)])
		outs.append({})
	var build_from := from
	if not from_cache.is_empty():
		var cache_to := to if jobs.is_empty() else lerpf(from, to, 0.35)
		build_from = cache_to
		for i in from_cache.size():
			LoadProgress.at(lerpf(from, cache_to, float(i) / from_cache.size()))
			var fc: Array = from_cache[i]
			if bool(fc[1]):
				meshes[fc[0]] = _grid_commit(fc[2] as Array, float(fc[3]), false, "", true, DrearyDays.keep_of(fc[0]))
			else:
				meshes[fc[0]] = _boxes_commit(fc[2] as Array, DrearyDays.keep_of(fc[0]))
	if jobs.is_empty():
		return
	if jobs.size() > 1 and WorkerThreads.count() > 1:
		var gid := WorkerThreadPool.add_group_task(_prewarm_job.bind(jobs, outs), jobs.size(), WorkerThreads.count(), true, "voxel items")
		LoadProgress.wait_group(gid, jobs.size(), build_from, lerpf(build_from, to, 0.85))
	else:
		for i in jobs.size():
			_prewarm_job(i, jobs, outs)
	var built := {}
	for i in jobs.size():
		LoadProgress.at(lerpf(lerpf(build_from, to, 0.85), to, float(i) / jobs.size()))
		var job: Array = jobs[i]
		var made: Array = (outs[i] as Dictionary)["made"]
		built[job[0]] = [bool(job[1]), made]
		if job[1]:
			meshes[job[0]] = _grid_commit(made, float((job[2] as Dictionary).get("v", 0.02)), false, "", true, DrearyDays.keep_of(job[0]))
		else:
			meshes[job[0]] = _boxes_commit(made, DrearyDays.keep_of(job[0]))
	ModelCache.store_items(built)


## One of `prewarm`'s jobs, on a worker thread: reads its own job, fills its
## own Dictionary.
static func _prewarm_job(i: int, jobs: Array, outs: Array) -> void:
	var job: Array = jobs[i]
	var out: Dictionary = outs[i]
	if job[1]:
		var d: Dictionary = job[2]
		var o_arr: Array = d.get("o", [0, 0, 0])
		out["made"] = _grid_arrays(_cells_filled(d, true), float(d.get("v", 0.02)), Vector3(float(o_arr[0]), float(o_arr[1]), float(o_arr[2])), true)
	else:
		out["made"] = _boxes_surfaces(job[2], String(job[0]))


## A new node showing item_id's model, or null.
static func build(item_id: String) -> Node3D:
	var m := mesh(item_id)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Voxel_" + item_id
	mi.mesh = m
	return mi


## Colour c (as in the icon) in square pixels (voxel_pixel.gdshader), about
## 16 across the piece like the icon. Shared per colour, pixel size and what
## it keeps of its colour on a dreary day (DrearyDays.keep_of).
static func material(c: Color, size: float, rings := Vector2.ZERO, keep := 0.0) -> Material:
	var texel := snappedf(maxf(size, 0.05) / 16.0, 0.001)
	var mats: Dictionary = _cache().get_or_add("mats", {})
	var key := "%s|%s" % [c.to_html(false), texel]
	if rings.y > 0.0:
		key += str(rings)
	if keep > 0.0:
		key += "|keep%s" % keep
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	var a := c * SEEN
	a.a = 1.0
	m.set_shader_parameter("albedo", a)
	m.set_shader_parameter("texel", texel)
	if rings.y > 0.0:
		m.set_shader_parameter("rings", rings)
	if keep > 0.0:
		m.set_shader_parameter("keep", keep)
	mats[key] = m
	return m


## A voxel stand-in: one cube per cell with its own colour (vertex colour,
## linear), faces between two filled cells left out, in square pixels two
## to a cell. `dim` draws the icon colours in the tone of the flat-colour
## ground items (SEEN; asked for by Block, 2026-12-21: items all shaded
## alike). A standard one (the voxel trees) gets a plain vertex-colour
## StandardMaterial3D named by tag instead, which the tree views swap for
## their own shader ("leaf" marks the leaves that follow the season).
static func _cells_mesh(d: Dictionary, standard: bool = false, tag: String = "", dim: bool = false, keep := 0.0) -> Mesh:
	var v := float(d.get("v", 0.02))
	var o_arr: Array = d.get("o", [0, 0, 0])
	var o := Vector3(float(o_arr[0]), float(o_arr[1]), float(o_arr[2]))
	return grid_mesh(_cells_filled(d, dim), v, o, standard, tag, true, keep)


## A cell model's cells as grid_mesh takes them (Vector3i -> Color, sRGB).
static func _cells_filled(d: Dictionary, dim: bool) -> Dictionary:
	var filled := {}
	for c in d.get("c", []):
		var col := Color8(int(c[3]), int(c[4]), int(c[5]))
		filled[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = seen(col) if dim else col
	return filled


## The mesh of a grid of cells (Vector3i -> Color, in sRGB) of size v from
## origin o, as _cells_mesh draws them; VoxelShapes builds placed pieces
## through it. Null when there are no cells. Without `pack` the faces come
## six points each, unpacked, for a caller that remakes them (TallGrassView).
static func grid_mesh(filled: Dictionary, v: float, o: Vector3, standard: bool = false, tag: String = "", pack: bool = true, keep := 0.0) -> Mesh:
	return _grid_commit(_grid_arrays(filled, v, o, pack), v, standard, tag, pack, keep)


## grid_mesh's surface arrays, worked out without touching the renderer or
## anything shared (`prewarm` runs it on worker threads); [] for no cells.
static func _grid_arrays(filled: Dictionary, v: float, o: Vector3, pack: bool) -> Array:
	if filled.is_empty():
		return []
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirs := [Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for k: Vector3i in filled:
		var col: Color = (filled[k] as Color).srgb_to_linear()
		var a := o + Vector3(k) * v
		var b := a + Vector3(v, v, v)
		var faces := _faces(a, b)
		for fi in 6:
			if filled.has(k + dirs[fi]):
				continue
			var f: Array = faces[fi]
			var q: Array = f[1]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal(f[0])
				st.add_vertex(q[i])
	if pack:   # corners shared and packed (PACKED); TallGrassView reads the faces as they are
		st.index()
	return st.commit_to_arrays()


## The mesh of `_grid_arrays`' answer with its material (main thread); null
## for none.
static func _grid_commit(arrays: Array, v: float, standard: bool, tag: String, pack: bool, keep := 0.0) -> Mesh:
	if arrays.is_empty():
		return null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, PACKED if pack else 0)
	if standard:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.9
		sm.resource_name = tag
		out.surface_set_material(0, sm)
		return out
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("albedo", Color.WHITE)   # hand-built cell colours are drawn as given
	m.set_shader_parameter("texel", v)
	m.set_shader_parameter("amount", 0.08)
	if keep > 0.0:
		m.set_shader_parameter("keep", keep)
	out.surface_set_material(0, m)
	return out


static func _faces(a: Vector3, b: Vector3) -> Array:
	return [
		[Vector3.UP, [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]],
		[Vector3.DOWN, [Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z)]],
		[Vector3.RIGHT, [Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)]],
		[Vector3.LEFT, [Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z)]],
		[Vector3.BACK, [Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z)]],
		[Vector3.FORWARD, [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)]],
	]


static func _add_box(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	# Six faces, two triangles each, wound counter-clockwise seen from outside.
	var faces := [
		[Vector3.UP, [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]],
		[Vector3.DOWN, [Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z)]],
		[Vector3.RIGHT, [Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)]],
		[Vector3.LEFT, [Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z)]],
		[Vector3.BACK, [Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z)]],
		[Vector3.FORWARD, [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)]],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var q: Array = f[1]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.add_vertex(q[i])
