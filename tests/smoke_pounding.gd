extends RefCounted
## Smoke checks for threshing floors and crushing stones (Pounding; asked for
## by Block, 2026-12-21: "lets add juicing, threshing and crushing systems
## next"; questions 1480 beat then winnow, 1485 a crushing stone). Own file
## so parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Threshing floors and crushing stones (Q1480, Q1485)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for threshing and crushing")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	_thresh_bare(t, a, site)
	_thresh_hide(t, a, site)
	_crush(t, a, site)
	_mill_hook(t, a, site)
	_indoors(t, a, site)
	_slab_stones(t, a, site)
	_flail(t, a, site)
	_straw(t, a, site)
	_quern(t, a, site)
	_old_workpiece(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	t.check(not GameData.item("einkorn_ears").has("grinds_into") and not GameData.item("barley_ears").has("grinds_into"),
		"cereal ears no longer grind in the mortar: they are threshed (Q1480)")
	t.check(str(Pounding.how("einkorn_ears", "threshes_into").get("item", "")) == "einkorn_threshed"
		and str(Pounding.how("einkorn_threshed", "winnows_into").get("item", "")) == "einkorn_grain"
		and str(Pounding.how("barley_ears", "threshes_into").get("item", "")) == "barley_threshed"
		and str(Pounding.how("barley_threshed", "winnows_into").get("item", "")) == "barley_grain",
		"ears thresh into husked grain, which tosses into clean grain")
	t.check((Pounding.how("einkorn_ears", "threshes_into")["also"] as Dictionary).has("straw")
		and (Pounding.how("einkorn_threshed", "winnows_into")["also"] as Dictionary).has("chaff"), "threshing leaves straw, tossing chaff")
	t.check(Pounding.step_of_item(Pounding.FLOOR, "einkorn_ears") == "beat" and Pounding.step_of_item(Pounding.FLOOR, "barley_threshed") == "toss"
		and Pounding.step_of_tool(Pounding.FLOOR, "stick") == "beat" and Pounding.step_of_tool(Pounding.FLOOR, "winnowing_basket") == "toss"
		and Pounding.step_of_tool(Pounding.STONE, "stone_maul") == "crush" and Pounding.step_of_tool(Pounding.STONE, "stick") == "",
		"a stick beats, a grain-tossing basket tosses, a maul crushes")
	t.check(GameData.recipe("crushed_ore").is_empty() and str(Pounding.how("copper_ore", "crushes_into").get("item", "")) == "crushed_ore",
		"crushing copper ore moved from a recipe to the crushing stone (Q1485)")
	t.check(str(GameData.recipe("crushing_stone").get("input", "")) == "sandstone_slab"
		and str(GameData.recipe("winnowing_basket").get("input", "")) == "cut_grass", "a crushing stone is chipped from a sandstone slab; a grain-tossing basket is woven from grass")
	t.check(Pounding.is_floor_base("hare_rawhide") and Pounding.is_floor_base("woven_mat") and not Pounding.is_floor_base("stick"),
		"a threshing floor is laid on any rawhide or a reed mat")
	t.check(Farming.is_fertilizer("bone_meal") and Compost.units_of("straw") > 0 and Compost.units_of("chaff") > 0,
		"bone meal feeds a plot; straw and chaff go on the compost heap")
	var tempers := []
	for tp in Pottery.cfg().get("tempers", []):
		tempers.append(str(tp["item"]))
	t.check(tempers.has("shell_grit") and tempers.has("chaff") and tempers.has("straw"), "shell grit, chaff and straw work as clay filler")
	var w: Dictionary = Pounding.steps_of(Pounding.FLOOR)["toss"]["wind"]
	t.check(is_equal_approx(Pounding.wind_mult_at(0.0, w), float(w["still"])) and is_equal_approx(Pounding.wind_mult_at(float(w["best_ms"]), w), float(w["best"]))
		and Pounding.wind_mult_at(float(w["gale_ms"]) + 5.0, w) < Pounding.wind_mult_at(float(w["best_ms"]), w),
		"tossing the grain is slow in still air, best in a breeze, worse in a gale")
	var plain := func(_p: String, tx: String) -> String: return tx
	t.check(WorldUses.sentence("einkorn_ears", plain).contains("threshing floor") and WorldUses.sentence("bone", plain).contains("crushing stone"),
		"Leads to lines name threshing and crushing")


## The crosshair box (title, detail, actions) at entity `id`, as text.
static func hint(t, id: int) -> String:
	var c := HintCtx.new()
	c.bind(t.authority, t.entities, t.world, t.clock, 1)
	c.look(t._fire_at(id), t.authority.players[1]["pos"], false)
	return JSON.stringify(TargetHints.info(c))


## Count of an item in a place's heap.
static func heap_count(e: Dictionary, item: String) -> int:
	var n := 0
	for st in e["heap"]:
		if str(st["item"]) == item:
			n += int(st["count"])
	return n


## Swing what is held at place `id` until `want` portions of `item` lie on it.
static func work(t, id: int, item: String, want: int, n := 120) -> Dictionary:
	var r := {}
	for i in n:
		t.tick(5000)
		r = t.authority.request_swing(1, t._fire_at(id))
		if heap_count(t.authority.entities.get_entity(id), item) >= want:
			break
	return r


## Take everything off a place with E (and the place itself).
static func take_all(t, id: int) -> void:
	for i in 20:
		if t.authority.entities.get_entity(id).is_empty():
			return
		t.authority.request_interact(1, t._fire_at(id))


## Set a crushing stone down on the block at `b` (top), crush `n` of `item`
## on it with the maul and take everything (other tests' crushing).
static func crush_all(t, b: Vector3i, item: String, n: int) -> void:
	var a: GameAuthority = t.authority
	a.give(1, "crushing_stone", 1)
	t._select("crushing_stone")
	var id: int = a.request_place(1, "", t._top_target(b)).get("id", -1)
	a.give(1, item, n)
	t._select(item)
	a.request_place(1, "", t._fire_at(id))
	t._hold_last("stone_maul")
	var hw := Pounding.how(item, "crushes_into")
	work(t, id, str(hw["item"]), n / maxi(1, int(hw.get("takes", 1))) * int(hw.get("count", 1)))
	take_all(t, id)


static func _thresh_bare(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var w: VoxelWorld = t.world
	var b := site + Vector3i(1, 0, 0)
	var was := w.get_block(b.x, b.y, b.z)
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.0))
	a.give(1, "einkorn_ears", 4)
	t._select("einkorn_ears")
	t.check(not Pounding.wants_floor(a, "einkorn_ears", t._top_target(b)), "ears aren't threshed on soft grass")
	w.set_block(b.x, b.y, b.z, BlockRegistry.id("packed_earth"))
	var r := a.request_place(1, "", t._top_target(b))
	var id: int = r.get("id", -1)
	var e := a.entities.get_entity(id)
	t.check(str(r.get("action", "")) == "lay_floor" and not e.is_empty() and heap_count(e, "einkorn_ears") == 4 and a.count_item(1, "einkorn_ears") == 0,
		"right-clicking ears onto packed earth spreads them on a bare threshing floor (%s)" % str(r))
	var ears := StationMarks.lumps(e)   # the ears being beaten are drawn on their own (docs/design/stations-by-hand.md)
	t.check(ears != null and ears.mesh != null and EntityManager.aabb_of(e).size.x > 0.5, "the floor and its sheaf are drawn as voxels")
	if ears != null:
		ears.free()
	t._hold_last("winnowing_basket")
	r = a.request_swing(1, t._fire_at(id))
	t.check(not r.get("ok", false), "nothing to toss before threshing")
	t._hold_last("hammerstone")
	t.check(Pounding.swing_seconds(a, 1, e) == 0.0 and not a.request_swing(1, t._fire_at(id)).get("ok", false), "a hammerstone doesn't thresh")
	t._hold_last("stick")
	t.check(Pounding.swing_seconds(a, 1, e) > 0.0, "a stick beats the ears")
	work(t, id, "einkorn_threshed", 4)
	t.check(heap_count(e, "einkorn_threshed") == 4 and heap_count(e, "straw") == 4 and heap_count(e, "einkorn_ears") == 0,
		"beaten with a stick, 4 ears give 4 husked grain and 4 straw")
	t._hold_last("winnowing_basket")
	var box := hint(t, id)
	t.check(box.contains("Threshing floor") and box.contains("Toss in a grain-tossing basket"), "the crosshair box names the floor and says to toss (%s)" % box)
	t.check(box.contains("Only cereal ears"), "the right-click line says what a floor takes")
	work(t, id, "einkorn_grain", 4)
	t.check(heap_count(e, "einkorn_grain") == 4 and heap_count(e, "chaff") == 4 and heap_count(e, "einkorn_threshed") == 0,
		"tossed in the grain-tossing basket, the husked grain gives 4 clean grain and 4 chaff")
	var lines := Pounding.describe(e)
	t.check(lines[0].begins_with("Threshing floor"), "the target box names the threshing floor (%s)" % lines[0])
	take_all(t, id)
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "einkorn_grain") == 4 and a.count_item(1, "straw") == 4 and a.count_item(1, "chaff") == 4,
		"E takes the grain, straw and chaff; a bare floor is gone when empty")
	w.set_block(b.x, b.y, b.z, was)


static func _thresh_hide(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(3, 0, 0)
	var p := Vector3(b.x + 0.5, b.y + 1, b.z + 0.5)
	t._stand(Vector3(p.x, p.y, p.z + 1.5))
	var hid := a._spawn_item(Quality.make_stack("roe_deer_rawhide"), p)
	a.give(1, "barley_ears", 2)
	t._select("barley_ears")
	var r := a.request_place(1, "", t._fire_at(hid))
	var id: int = r.get("id", -1)
	var e := a.entities.get_entity(id)
	t.check(str(r.get("action", "")) == "lay_floor" and a.entities.get_entity(hid).is_empty() and str(e["stack"].get("item", "")) == "roe_deer_rawhide",
		"ears right-clicked onto a rawhide lying on the ground make a threshing floor on the hide (%s)" % str(r))
	t._hold_last("club")
	work(t, id, "barley_threshed", 2)
	t.check(heap_count(e, "barley_threshed") == 2, "a club threshes barley too")
	take_all(t, id)
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "roe_deer_rawhide") == 1 and a.count_item(1, "barley_threshed") == 2,
		"E takes the threshed barley and straw, then the hide")


static func _crush(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(1, 0, 1)
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.0))
	a.give(1, "crushing_stone", 1)
	t._select("crushing_stone")
	var r := a.request_place(1, "", t._top_target(b))
	var id: int = r.get("id", -1)
	var e := a.entities.get_entity(id)
	t.check(str(r.get("action", "")) == "set_down_crushing_stone" and not e.is_empty(), "a crushing stone is set down on the ground (%s)" % str(r))
	a.give(1, "stick", 1)
	t._select("stick")
	t.check(not a.request_place(1, "", t._fire_at(id)).get("ok", false), "a stick isn't crushed")
	a.give(1, "copper_ore", 4)
	t._select("copper_ore")
	r = a.request_place(1, "", t._fire_at(id))
	t.check(r.get("ok", false) and heap_count(e, "copper_ore") == 4, "copper ore goes on the stone")
	t._hold_last("stone_maul")
	t.check(hint(t, id).contains("Crush with a grooved stone maul"), "the crosshair box says to crush with the maul held (%s)" % hint(t, id))
	var swings := 0
	for i in 60:
		t.tick(5000)
		var rr := a.request_swing(1, t._fire_at(id))
		if rr.get("ok", false):
			swings += 1
		if rr.get("completed", false):
			break
	t.check(heap_count(e, "crushed_ore") == 3 and heap_count(e, "picked_ore") == 1 and heap_count(e, "copper_ore") == 0,
		"4 ore crushed with the maul: 3 crushed ore and 1 picked ore, as before (Q601; %d swings)" % swings)
	a.give(1, "bone", 1)
	a.give(1, "granite_rubble", 1)
	a.give(1, "mussel_shell", 1)
	for it in ["bone", "granite_rubble", "mussel_shell"]:
		t._select(it)
		a.request_place(1, "", t._fire_at(id))
	t._hold_last("hammerstone")
	work(t, id, "bone_meal", 1)
	work(t, id, "gravel", 1)
	work(t, id, "shell_grit", 2)
	t.check(heap_count(e, "bone_meal") == 1 and heap_count(e, "gravel") == 1 and heap_count(e, "shell_grit") == 2,
		"a hammerstone crushes a bone to bone meal, rubble to gravel and a shell to 2 shell grit")
	take_all(t, id)
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "crushing_stone") == 1 and a.count_item(1, "crushed_ore") == 3,
		"E takes everything off, then the stone")


## A mill's trip hammer (or any machine) can drive a step with no player.
static func _mill_hook(t, a: GameAuthority, site: Vector3i) -> void:
	var p := Vector3(site.x + 4.5, site.y + 1, site.z + 1.5)
	var id := a.entities.add({"type": Pounding.TYPE, "kind": Pounding.STONE, "pos": p, "stack": Quality.make_stack("crushing_stone"),
		"heap": [Quality.make_stack("bone", 1)], "work": {}}, false)
	var e := a.entities.get_entity(id)
	var r := Pounding.work_step(a, id, e, "crush", 100.0)
	t.check(r.get("completed", false) and heap_count(e, "bone_meal") == 1, "Pounding.work_step crushes with no player (a hook for mills)")
	a.entities.remove(id)


## A save with a copper-ore workpiece from the removed crushing recipe loads
## with the ore lying there instead.
## Q1488: a saddle quern grinds grain into flour with a rubbing stone, faster
## and in bigger batches than the mortar.
static func _quern(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t.check(Pounding.kinds().has(Pounding.QUERN) and Pounding.step_of_item(Pounding.QUERN, "einkorn_grain") == "rub"
		and Pounding.step_of_item(Pounding.QUERN, "acorns") == "rub" and Pounding.step_of_item(Pounding.QUERN, "cattail_root_dried") == "rub"
		and Pounding.step_of_item(Pounding.QUERN, "einkorn_ears") == "" and Pounding.step_of_tool(Pounding.QUERN, "rubbing_stone") == "rub",
		"a saddle quern rubs grain, acorns and dried cattail root with a rubbing stone")
	t.check(Pounding.is_stone_item("saddle_quern") and Pounding.stone_kind_of("saddle_quern") == Pounding.QUERN and Pounding.stone_kind_of("crushing_stone") == Pounding.STONE,
		"the quern and the crushing stone are both set-down stones")
	for rid in ["saddle_quern", "saddle_quern_granite", "saddle_quern_basalt", "rubbing_stone"]:
		t.check(str(GameData.recipe(rid).get("output", "")) == rid.trim_suffix("_granite").trim_suffix("_basalt"), "there is a recipe for %s" % rid)
	var b := site + Vector3i(2, 0, 3)
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.0))
	a.give_stack(1, Quality.make_stack("saddle_quern", 1, [{"material": "granite", "condition": "sound"}]))
	t._select("saddle_quern")
	var r := a.request_place(1, "", t._top_target(b))
	var id: int = r.get("id", -1)
	var e := a.entities.get_entity(id)
	t.check(str(r.get("action", "")) == "set_down_saddle_quern" and not e.is_empty() and PoundingVoxels.mesh(e) != null and EntityManager.aabb_of(e).size.x > 0.6,
		"a saddle quern is set down and drawn (%s)" % str(r))
	t.check(hint(t, id).contains("Saddle quern"), "the target box names the saddle quern (%s)" % hint(t, id))
	a.give(1, "barley_grain", 8)
	t._select("barley_grain")
	t.check(a.request_place(1, "", t._fire_at(id)).get("ok", false) and heap_count(e, "barley_grain") == 8, "8 grain fit in the dish")
	t._hold_last("rubbing_stone")
	t.check(hint(t, id).contains("rub with a rubbing stone"), "the box says to rub with the stone held (%s)" % hint(t, id))
	var swings := 0
	for i in 40:
		t.tick(5000)
		var rr := a.request_swing(1, t._fire_at(id))
		if rr.get("ok", false):
			swings += 1
		if rr.get("completed", false):
			break
	t.check(heap_count(e, "grain_flour") == 1 and heap_count(e, "barley_grain") == 7 and swings <= int(ceil(float(Pounding.how("barley_grain", "rubs_into")["work"]))),
		"4 rubs grind one grain into flour (%d swings)" % swings)
	t.check(float(Pounding.how("barley_grain", "rubs_into")["work"]) < float(GameData.item("barley_grain")["grind_work"]), "the quern needs less work a grain than the mortar")
	take_all(t, id)
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "saddle_quern") == 1 and a.count_item(1, "grain_flour") == 1, "E takes the flour, the grain and the quern")
	t._clear_inv()


## Q1487: straw is bedding, thatch, daub and fodder.
static func _straw(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	for rid in ["straw_bedding", "thatch_bundle_straw", "daub_straw"]:
		t.check(JSON.stringify(GameData.recipe(rid)).contains("straw") and not GameData.recipe(rid).is_empty(), "there is a straw recipe: %s" % rid)
	t.check(str(GameData.recipe("thatch_bundle_straw")["output"]) == "thatch_bundle" and str(GameData.recipe("daub_straw")["output"]) == "daub"
		and str(GameData.recipe("straw_bedding")["output"]) == "straw_bedding", "straw makes thatch bundles, daub and bedding")
	# Straw bedding lies as a two-block bed that is bedding.
	var w: VoxelWorld = t.world
	var bb := site + Vector3i(1, 0, 3)
	t._stand(Vector3(bb.x + 0.5, bb.y + 1, bb.z + 4.5))
	a.give(1, "straw_bedding", 1)
	var r := a.request_place(1, t._addr_of("straw_bedding"), t._top_target(bb))
	var s0 := w.get_block(bb.x, bb.y + 1, bb.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s0) == "straw_bed" and BlockRegistry.type_name(w.get_block(bb.x, bb.y + 1, bb.z - 1)) == "straw_bed"
		and Shapes.is_bedding(s0), "straw bedding is laid two blocks long and is a bed (%s)" % str(r))
	t.check(float(GameData.item("straw_bedding")["bedding_c"]) > 0.0 and float(GameData.item("straw_bedding")["bedding_c"]) < float(GameData.item("woven_mat")["bedding_c"]),
		"straw is warmer than bare ground but not as warm as a woven mat")
	# A kept goat eats straw, but it feeds less than a full portion.
	t._clear_inv()
	var goat := Animals.make("goat", t.authority.players[1]["pos"] + Vector3(1.0, 0, 0))
	goat["kept"] = true
	goat["owner"] = 1
	goat["fed"] = 0.2
	var gid := a.entities.add(goat)
	a.give(1, "straw", 2)
	t._select("straw")
	r = a.request_place(1, "", {"kind": "entity", "id": gid})
	var f := float(a.entities.get_entity(gid)["fed"])
	t.check(r.get("action", "") == "feed" and absf(f - 0.4) < 0.001, "a kept goat eats straw, a poor meal (fed 0.20 to %.2f)" % f)
	a.entities.remove(gid)
	t.check(not Husbandry.eats("boar").has("straw") and Husbandry.eats("sheep").has("straw"), "goats and sheep eat straw, boar do not")
	t._clear_inv()


## Q1483: a flail (two sticks joined by cordage) threshes about twice as fast.
static func _flail(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var rc := GameData.recipe("flail")
	t.check(str(rc.get("output", "")) == "flail" and JSON.stringify(rc).contains("cordage") and JSON.stringify(rc).contains("stick"),
		"a flail is made from sticks and cordage")
	t.check(Pounding.step_of_tool(Pounding.FLOOR, "flail") == "beat" and ToolDefs.is_tool_item("flail") and HeldModels.has_model("flail"),
		"a flail beats ears and has a held model")
	var b := site + Vector3i(3, 0, 1)
	var w: VoxelWorld = t.world
	var was: int = w.get_block_raw(b.x, b.y, b.z)
	w.set_block(b.x, b.y, b.z, BlockRegistry.id("packed_earth"))
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.0))
	var swings := {}
	for tool in ["stick", "flail"]:
		a.give(1, "einkorn_ears", 6)
		t._select("einkorn_ears")
		var id: int = a.request_place(1, "", t._top_target(b)).get("id", -1)
		t._hold_last(tool)
		var n := 0
		for i in 80:
			t.tick(5000)
			if a.request_swing(1, t._fire_at(id)).get("ok", false):
				n += 1
			if heap_count(a.entities.get_entity(id), "einkorn_threshed") >= 6:
				break
		swings[tool] = n
		take_all(t, id)
		t._clear_inv()
	t.check(float(swings["flail"]) <= float(swings["stick"]) * 0.6,
		"a flail threshes 6 ears in far fewer swings than a stick (%s)" % str(swings))
	w.set_block(b.x, b.y, b.z, was)


## Q1486: granite and basalt slabs make crushing stones that wear slower
## than sandstone, and a worn-out stone crumbles into rubble.
static func _slab_stones(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	for slab in ["granite_slab", "basalt_slab"]:
		var rock: String = str(slab).trim_suffix("_slab")
		t.check(GameData.has_item(slab) and str(GameData.item(slab)["places_shape"]) == rock.to_upper() + "_SLAB" and GameData.voxel_id(rock.to_upper() + "_SLAB") >= 0,
			"%s is an item that sets down as a slab block" % slab)
		t.check(Salvage.quarry_entries(GameData.item(slab))[0]["from"] == rock, "a %s slab is quarried from %s (Q1486)" % [rock, rock])
		t.check(str(GameData.recipe("crushing_stone_" + rock).get("input", "")) == slab and str(GameData.recipe("crushing_stone_" + rock).get("output", "")) == "crushing_stone",
			"a crushing stone is chipped from a %s slab too" % rock)
	var w: Dictionary = Pounding.kind_cfg(Pounding.STONE)["wear"]
	t.check(float(w["granite"]) < float(w["sandstone"]) and float(w["basalt"]) <= float(w["granite"]), "granite and basalt wear slower than sandstone")
	var b := site + Vector3i(2, 0, 1)
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.0))
	var lost := {}
	for rock in ["sandstone", "granite", "basalt"]:
		a.give_stack(1, Quality.make_stack("crushing_stone", 1, [{"material": rock, "condition": "sound"}]))
		t._select("crushing_stone")
		var r := a.request_place(1, "", t._top_target(b))
		var id: int = r.get("id", -1)
		var e := a.entities.get_entity(id)
		t.check(not e.is_empty() and Pounding.stone_material(e["stack"]) == rock and PoundingVoxels.mesh(e) != null, "a %s crushing stone is set down and drawn" % rock)
		var dur0 := int((e["stack"] as Dictionary).get("dur", 0))
		a.give(1, "granite_rubble", 8)
		t._select("granite_rubble")
		a.request_place(1, "", t._fire_at(id))
		t._hold_last("hammerstone")
		for i in 60:
			t.tick(5000)
			a.request_swing(1, t._fire_at(id))
		var left := int((a.entities.get_entity(id)["stack"] as Dictionary).get("dur", 0))
		lost[rock] = dur0 - left
		t.check(dur0 > 0 and lost[rock] > 0 and Pounding.stone_wear_frac(a.entities.get_entity(id)) > 0.0, "%s stone wore %d of %d uses" % [rock, lost[rock], dur0])
		take_all(t, id)
		t._clear_inv()
	t.check(lost["granite"] < lost["sandstone"] and lost["basalt"] <= lost["granite"], "the harder stones wear slower in the same work (%s)" % str(lost))
	# Worn through: the stone crumbles into rubble.
	a.give_stack(1, Quality.make_stack("crushing_stone", 1, [{"material": "granite", "condition": "sound"}]))
	t._select("crushing_stone")
	var id2: int = a.request_place(1, "", t._top_target(b)).get("id", -1)
	(a.entities.get_entity(id2)["stack"] as Dictionary)["dur"] = 1
	a.give(1, "bone", 3)
	t._select("bone")
	a.request_place(1, "", t._fire_at(id2))
	t._hold_last("hammerstone")
	for i in 30:
		t.tick(5000)
		a.request_swing(1, t._fire_at(id2))
		if a.entities.get_entity(id2).is_empty():
			break
	t.check(a.entities.get_entity(id2).is_empty(), "a worn-out crushing stone is gone")
	t._clear_inv()


## Q1484: a floor inside a closed room winnows in still air.
static func _indoors(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var changed: Array = []
	var f := site.y - 6
	for x in 3:
		for z in 3:
			for y in [f, f + 1]:
				changed.append([Vector3i(site.x + x, y, site.z + z), w.get_block_raw(site.x + x, y, site.z + z)])
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
	var inside := Vector3(site.x + 1.5, f, site.z + 1.5)
	t.check(Pounding.indoors(w, inside), "a floor in a closed room counts as indoors (Q1484)")
	t.check(not Pounding.indoors(w, Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)), "open ground is not indoors")
	var wd: Dictionary = Pounding.steps_of(Pounding.FLOOR)["toss"]["wind"]
	t.check(is_equal_approx(Pounding.wind_ms(a, inside), 0.0) and is_equal_approx(Pounding.wind_mult_at(Pounding.wind_ms(a, inside), wd), float(wd["still"])),
		"indoors the tossing wind is still air")
	for c in changed:
		w.set_block((c[0] as Vector3i).x, (c[0] as Vector3i).y, (c[0] as Vector3i).z, int(c[1]))


static func _old_workpiece(t, a: GameAuthority, site: Vector3i) -> void:
	var p := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	var wid := a.entities.add({"type": "workpiece", "pos": p, "recipe": "crushed_ore", "src": Quality.make_stack("copper_ore", 1)}, false)
	var n := Workpieces.drop_unknown(a)
	var found := false
	for ie in a.entities.near(p, 0.3, "item"):
		if str(ie.get("item", "")) == "copper_ore":
			found = true
			a.entities.remove(int(ie["id"]))
	t.check(n >= 1 and a.entities.get_entity(wid).is_empty() and found, "a workpiece whose recipe was removed comes back as its stock")
