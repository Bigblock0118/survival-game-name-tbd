extends RefCounted
## Smoke checks for the iron-age treadle spinning wheel (Block, question 1562
## (a), 2026-12-21; docs/design/spinning-and-weaving.md): forging the iron
## flyer refuses copper and bronze bars, wrought iron forges it and builds the
## treadle wheel, it reuses SpinningWheels and spins faster and better than
## the great wheel, target hints show its actions, and taking it up gives no
## free items. Auto-discovered by step_finder.gd.

const FORGE := preload("res://tests/smoke_forge.gd")
const SMITH := preload("res://tests/smith_helper.gd")
const FREE := preload("res://tests/smoke_no_free_items.gd")


static func run(t) -> void:
	print("-- treadle spinning wheel (iron age, question 1562)")
	_data(t)
	var site: Vector3i = t._find_flat_site(520, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the treadle wheel tests")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen: bool = a.survival_frozen
	var saved_back = a.inventory(1)["back"][0]
	a.survival_frozen = true
	a.inventory(1)["back"][0] = null
	t._clear_inv()
	t._stand(Vector3(site.x + 2.0, site.y + 1, site.z + 2.0))

	_forge_gate(t, a, site)
	_craft_and_spin(t, a, ents, site)
	_no_free_items(t, a, ents, site)

	t._clear_inv()
	a.inventory(1)["back"][0] = saved_back
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen


static func _data(t) -> void:
	for id in ["iron_flyer", "treadle_wheel"]:
		t.check(not GameData.item(id).is_empty(), "item %s exists" % id)
	for rid in ["forge_iron_flyer", "treadle_wheel"]:
		t.check(not GameData.recipe(rid).is_empty(), "recipe %s exists" % rid)
	t.check(Smithing.recipe_cfg("forge_iron_flyer").has("shape"), "forge_iron_flyer has a smithing shape")
	var hub: Dictionary = GameData.recipe("treadle_wheel")["stages"][0]
	t.check(not Crafting.tool_ok(hub, "hafted_stone_adze") and Crafting.tool_ok(hub, "copper_adze"),
		"the treadle wheel hub requires a metal adze or axe, not stone")
	var flyer_rc: Dictionary = GameData.recipe("forge_iron_flyer")
	t.check(not Crafting.metal_ok(flyer_rc, _bar("copper")) and not Crafting.metal_ok(flyer_rc, _bar("bronze"))
		and Crafting.metal_ok(flyer_rc, _bar("wrought_iron")),
		"only wrought iron bars open forge_iron_flyer, not copper or bronze")
	t.check(VoxelItems.has_model("iron_flyer") and VoxelItems.has_model("treadle_wheel"),
		"iron_flyer and treadle_wheel have voxel ground models")
	t.check(GuideBook.exists("entry:treadle_wheel"), "the field guide has a treadle_wheel page")


static func _bar(mat: String) -> Dictionary:
	return Quality.make_stack("copper_bar", 1, [{"material": mat, "condition": "annealed", "q": 60.0}])


static func _forge_gate(t, a: GameAuthority, site: Vector3i) -> void:
	var ids: Array = FORGE.ready_forge(t, a, site)
	var anvil := int(ids[1])
	# Copper and bronze bars cannot choose forge_iron_flyer on the anvil.
	for bad_mat in ["copper", "bronze"]:
		t._clear_inv()
		a.give_stack(1, _bar(bad_mat))
		t._select("copper_bar")
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		var laid := a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true})
		var wid := int(laid.get("id", -1))
		if wid >= 0:
			var ch := a.request_craft_choose(1, wid, "forge_iron_flyer")
			t.check(not ch.get("ok", true), "%s bar cannot choose forge_iron_flyer" % bad_mat)
			a.entities.remove(wid)
		else:
			t.check(false, "%s bar laid on anvil to test refusal" % bad_mat)
	# Wrought iron bar forges into an iron_flyer via Smithing moves.
	t._clear_inv()
	a.give_stack(1, _bar("wrought_iron"))
	t._select("copper_bar")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var laid := a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true})
	var wid := int(laid.get("id", -1))
	t.check(wid >= 0, "iron bar laid on anvil (%s)" % laid.get("reason", ""))
	if wid >= 0:
		var ch := a.request_craft_choose(1, wid, "forge_iron_flyer")
		t.check(ch.get("ok", false), "wrought iron bar chooses forge_iron_flyer (%s)" % ch.get("reason", ""))
		var res: Dictionary = SMITH.shape(t, a, wid, "copper_hammer")
		t.check(res.get("completed", false) and a.count_item(1, "iron_flyer") == 1,
			"wrought iron bar forges into one iron_flyer (%s)" % res.get("reason", ""))
		if not a.entities.get_entity(wid).is_empty():
			a.entities.remove(wid)
	_sweep_items(a, a.entities.get_entity(anvil)["pos"])
	a.entities.remove(ids[0])
	a.entities.remove(ids[1])


static func _craft_and_spin(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	# Craft the treadle wheel through its recipe requests.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("plank", 5))
	a.give_stack(1, Quality.make_stack("pole", 2))
	a.give_stack(1, Quality.make_stack("stick", 3))
	a.give_stack(1, Quality.make_stack("iron_flyer", 1))
	a.give_stack(1, Quality.make_stack("cordage", 1))
	t._select("plank")
	var laid := a.request_place(1, "", t._top_target(site))
	var cid := int(laid.get("id", -1))
	if cid >= 0:
		var ch := a.request_craft_choose(1, cid, "treadle_wheel")
		t.check(ch.get("ok", false), "plank can choose treadle_wheel (%s)" % ch.get("reason", ""))
		var done: Dictionary = t._work_with(cid, {"hew": "copper_adze", "carve": "copper_knife", "": ToolDefs.HAND})
		t.check(done.get("completed", false) and a.count_item(1, "treadle_wheel") == 1
			and a.count_item(1, "iron_flyer") == 0 and a.count_item(1, "plank") == 0,
			"treadle_wheel is crafted consuming iron_flyer and planks (%s)" % done.get("reason", ""))
		if not ents.get_entity(cid).is_empty():
			ents.remove(cid)
	else:
		t.check(false, "plank laid down to craft treadle_wheel (%s)" % laid.get("reason", ""))

	# Set both the great wheel and the treadle wheel down side by side.
	var spot_great := _free_spot(t, a, site, 2)
	var spot_tread := _free_spot(t, a, site, 5)
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("spinning_wheel"))
	t._select("spinning_wheel")
	t._stand(Vector3(spot_great) + Vector3(0.5, 1.0, -0.7))
	var g_id := int(a.request_place(1, "", t._top_target(spot_great)).get("id", -1))
	a.give_stack(1, Quality.make_stack("treadle_wheel"))
	t._select("treadle_wheel")
	t._stand(Vector3(spot_tread) + Vector3(0.5, 1.0, -0.7))
	var tw_id := int(a.request_place(1, "", t._top_target(spot_tread)).get("id", -1))
	var ge := ents.get_entity(g_id)
	var twe := ents.get_entity(tw_id)
	t.check(SpinningWheels.is_wheel(ge) and not SpinningWheels.is_treadle(ge), "great wheel is a wheel but not treadle")
	t.check(SpinningWheels.is_wheel(twe) and SpinningWheels.is_treadle(twe), "treadle wheel is a wheel and treadle")
	if ge.is_empty() or twe.is_empty():
		return

	# Model has both Pivot and Treadle nodes.
	var model := RackModels.build(twe)
	t.check(model != null and model.find_child("Pivot", true, false) != null and model.find_child("Treadle", true, false) != null,
		"treadle wheel model builds with Pivot and Treadle nodes")
	model.free()

	# Target hint lines show spinning action and distaff placement.
	var ctx := HintCtx.new()
	ctx.bind(a, ents, a.world, a.clock, 1)
	t._clear_inv()
	ctx.look({"kind": "entity", "id": tw_id}, a.players[1]["pos"], false)
	var box := TargetHints.info(ctx)
	var summary := TargetHints.text(box)
	t.check(summary.contains("Foot-driven") and summary.contains("Hold RMB") and summary.contains("distaff"),
		"target box describes treadle wheel actions (%s)" % summary)
	t._give_raw("flax_stalks", "flax", "retted", 2)
	t._select("flax_stalks")
	var rmb: Variant = StorageHints.rmb_put(ctx, {"kind": "entity", "id": tw_id}, Inventory.held(a.inventory(1)), "flax_stalks", "flax stalks")
	t.check(rmb is Array and bool((rmb as Array)[2]) and str((rmb as Array)[1]).contains("distaff"), "held flax shows distaff hint (%s)" % str(rmb))
	a.give_stack(1, Quality.make_stack("stick", 1))
	t._select("stick")
	var rmb_bad: Variant = StorageHints.rmb_put(ctx, {"kind": "entity", "id": tw_id}, Inventory.held(a.inventory(1)), "stick", "stick")
	t.check(rmb_bad is Array and not bool((rmb_bad as Array)[2]), "held stick is refused on the distaff (%s)" % str(rmb_bad))

	# Speed comparison: treadle wheel takes fewer turns and less total stroke time.
	var g_turns := SpinningWheels.strokes_needed(ge, false)
	var tw_turns := SpinningWheels.strokes_needed(twe, false)
	var g_time := float(g_turns) * float(SpinningWheels.cfg(ge)["stroke_s"])
	var tw_time := float(tw_turns) * float(SpinningWheels.cfg(twe)["stroke_s"])
	t.check(tw_turns < g_turns and tw_time < g_time,
		"treadle wheel spins faster than great wheel (%d turns / %.2f s vs %d turns / %.2f s)" % [tw_turns, tw_time, g_turns, g_time])

	# Load identical retted flax on both wheels and spin one thread on each.
	t._clear_inv()
	t._stand(Vector3(spot_great) + Vector3(0.5, 1.0, -0.7))
	t._give_raw("flax_stalks", "flax", "retted", 2)
	t._select("flax_stalks")
	t.check(a.request_place(1, "", {"kind": "entity", "id": g_id}).get("ok", false), "flax loaded onto great wheel")
	t._hold_last(ToolDefs.HAND)
	var g_out := _spin_one(t, a, g_id, g_turns + 2)
	var g_q := _raw_q(_first_of(a, "thread"))
	t._clear_inv()

	t._stand(Vector3(spot_tread) + Vector3(0.5, 1.0, -0.7))
	t._give_raw("flax_stalks", "flax", "retted", 2)
	t._select("flax_stalks")
	t.check(a.request_place(1, "", {"kind": "entity", "id": tw_id}).get("ok", false), "flax loaded onto treadle wheel")
	t._hold_last(ToolDefs.HAND)
	var tw_out := _spin_one(t, a, tw_id, tw_turns + 2)
	var tw_q := _raw_q(_first_of(a, "thread"))
	t.check(g_out.get("action", "") == "wheel_spun" and tw_out.get("action", "") == "wheel_spun",
		"both wheels spin one flax thread (%s / %s)" % [g_out.get("reason", ""), tw_out.get("reason", "")])
	t.check(tw_q > g_q, "treadle wheel thread beats great wheel thread before stage limit (%.1f vs %.1f)" % [tw_q, g_q])
	t.check(int(ents.get_entity(tw_id).get("turns", 0)) >= tw_turns, "treadle wheel counts turns so it animates")

	# Twine plying also works on the treadle wheel.
	t._clear_inv()
	t._give_raw("thread", "flax", "retted", 2)
	t._hold_last(ToolDefs.HAND)
	var ply := _spin_one(t, a, tw_id, 6)
	t.check(ply.get("item", "") == "twine" and a.count_item(1, "twine") == 1, "treadle wheel plies two threads into twine")

	ents.remove(g_id)
	ents.remove(tw_id)
	t._clear_inv()


static func _no_free_items(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	t._clear_inv()
	var spot := _free_spot(t, a, site, 2)
	var centre := Vector3(spot) + Vector3(0.5, 1.0, 0.5)
	_sweep_items(a, centre)
	t._stand(Vector3(spot) + Vector3(0.5, 1.0, -0.7))
	a.give_stack(1, Quality.make_stack("treadle_wheel"))
	t._give_raw("flax_stalks", "flax", "retted", 2)
	var before := FREE.ledger(a, centre)
	for round_i in 3:
		t._select("treadle_wheel")
		var r := a.request_place(1, "", t._top_target(spot))
		var wid := int(r.get("id", -1))
		if wid < 0:
			t.check(false, "treadle wheel placed for free-item round %d (%s)" % [round_i, r.get("reason", "")])
			return
		t._select("flax_stalks")
		a.request_place(1, "", {"kind": "entity", "id": wid})
		var took := a.request_take_up(1, {"kind": "entity", "id": wid})
		if not took.get("ok", false):
			# A non-empty wheel asks to empty the distaff first: empty via TakeUp check / manual pull.
			var slots := Storage.contents(ents.get_entity(wid))
			for i in slots.size():
				if slots[i] != null:
					a.give_stack(1, slots[i])
					slots[i] = null
			took = a.request_take_up(1, {"kind": "entity", "id": wid})
		t.check(took.get("ok", false) and ents.get_entity(wid).is_empty(), "treadle wheel taken up in round %d (%s)" % [round_i, took.get("reason", "")])
		var after := FREE.ledger(a, centre)
		var extra := FREE.gains(before, after)
		t.check(extra.is_empty(), "taking up treadle wheel gives no free items in round %d (%s)" % [round_i, str(extra)])
	t._clear_inv()


static func _spin_one(t, a: GameAuthority, wid: int, limit: int) -> Dictionary:
	var out := {}
	for i in limit:
		t.tick(2000)
		out = a.request_wheel_spin(1, wid)
		if out.get("action", "") == "wheel_spun":
			break
	return out


static func _free_spot(t, a: GameAuthority, site: Vector3i, start_dx: int) -> Vector3i:
	for dx in range(start_dx, start_dx + 6):
		var c := site + Vector3i(dx, 0, 0)
		if Storage.free_spot(a, Storage._top_pos(t._top_target(c)["micro"])):
			return c
	return site + Vector3i(start_dx, 0, 0)


static func _sweep_items(a: GameAuthority, at: Vector3) -> void:
	for kind in ["item", "workpiece"]:
		for e in a.entities.near(at, 6.0, kind):
			a.entities.remove(int(e["id"]))


static func _raw_q(st: Variant) -> float:
	if not st is Dictionary:
		return -1.0
	var state: Dictionary = (st as Dictionary).get("state", {})
	if not state.has("parts"):
		return -1.0
	var r := Quality.compute(state["parts"], state.get("mods", []), "advanced")
	return float(r["base"]) * float(r["mod"])


static func _first_of(a: GameAuthority, item: String) -> Variant:
	var inv: Dictionary = a.inventory(1)
	for key in ["hotbar", "pack"]:
		for st in inv.get(key, []):
			if st != null and st.get("item", "") == item:
				return st
	return null
