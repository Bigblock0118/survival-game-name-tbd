extends RefCounted
## Smoke checks for the copper pick, adze and copper-jawed tongs (Block's
## copper tool order, step 3) and the bowl furnace (fireclay lining and
## tuyere; question 690). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Copper pick, adze, tongs and the bowl furnace (M9)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for copper tools")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	_data(t)
	_pick(t, a)
	_finish(t, a, site, "cast_pick_head", "copper_pick", {"haft": 1, "cordage": 1})
	_finish(t, a, site, "cast_adze_head", "copper_adze", {"haft": 1, "cordage": 1})
	_finish(t, a, site, "cast_tong_jaws", "copper_tongs", {"stick": 2, "cordage": 1})
	_furnace(t, a, site)
	_shaft(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	for k in ["pick", "adze", "tong_jaws"]:
		var md: Dictionary = GameData.item(k + "_mould").get("mould", {})
		t.check(not GameData.item(str(md.get("casts", ""))).is_empty() and absf(float(md.get("kg", 0.0)) - Smelting.lot_kg()) < 0.0001,
			"the %s mould casts a real item from one 0.5 kg lot (Q631)" % k)
		t.check(str(Pottery.gdef("unfired_%s_mould" % k).get("fires_into", "")) == k + "_mould", "a clay %s mould pit-fires into the mould" % k)
		t.check(not GameData.recipe(k + "_mould").is_empty() and not GameData.recipe("unfired_%s_mould" % k).is_empty(), "%s moulds are carved from sandstone or shaped in clay" % k)
	for it in ["copper_pick", "copper_adze", "copper_tongs"]:
		t.check(not GameData.recipe(it).is_empty() and str(GameData.item(it).get("category", "")) == "tool", "%s is a tool with a recipe" % it)
	for it in ["reedge_copper_pick", "reedge_copper_adze"]:
		t.check(str(GameData.recipe(it).get("kind", "")) == "repair", "%s re-edges by annealing and hammering" % it)
	t.check(float(ToolDefs.tool_data("copper_adze")["hew"]["speed"]) > float(ToolDefs.tool_data("hafted_stone_adze")["hew"]["speed"]), "a copper adze hews faster than a ground stone one")
	t.check(ToolDefs.form_of("copper_adze") == "adze", "a copper adze is an adze (hews and hollows like one)")
	t.check(ToolDefs.tool_data("copper_tongs").has("tongs"), "copper-jawed tongs work as tongs")
	for it in ["pick_mould", "unfired_pick_mould", "cast_pick_head", "copper_pick", "adze_mould", "cast_adze_head", "copper_adze", "tong_jaws_mould", "cast_tong_jaws", "copper_tongs",
			"unfired_furnace_lining", "furnace_lining", "unfired_tuyere", "tuyere", "unfired_furnace_shaft", "furnace_shaft", "copper_cake"]:
		t.check(BlockTextures.icon(it) != null, "%s has an icon" % it)
		t.check(CopperModels.has_model(EntityViews.shape_of(it)), "%s has a voxel model" % it)
	for it in ["furnace_lining", "tuyere", "furnace_shaft"]:
		var un: String = "unfired_" + str(it)
		t.check(str(Pottery.gdef(un).get("fires_into", "")) == it and not GameData.recipe(un).is_empty(), "a fireclay %s is shaped, then pit-fired" % it.replace("_", " "))
	var fired: Array = Pottery.fired_stacks(Quality.make_stack("unfired_furnace_lining"), false)
	t.check(str((fired[0] as Dictionary).get("item", "")) == "furnace_lining" and (fired[0] as Dictionary).has("dur"), "a fired lining wears out over its firings")


## The copper pick breaks rock up to limestone and chert, faster than the
## antler pick; sound granite still needs fire-setting first.
static func _pick(t, a: GameAuthority) -> void:
	var mc := Vector3i(0, 0, 0)
	t.check(Mining.refuse(a, "copper_pick", mc, VoxelDefs.CHERT) == "" and Mining.refuse(a, "antler_pick", mc, VoxelDefs.CHERT) != "",
		"a copper pick breaks chert, which an antler pick can't")
	t.check(Mining.refuse(a, "copper_pick", mc, VoxelDefs.GRANITE) != "", "sound granite is still too hard for a copper pick: fire-set it first")
	var cp := ToolDefs.profile_for("copper_pick", VoxelDefs.LIMESTONE)
	var ap := ToolDefs.profile_for("antler_pick", VoxelDefs.LIMESTONE)
	t.check(float(cp.get("damage", 0.0)) > float(ap.get("damage", 0.0)), "a copper pick breaks rock faster than an antler pick")


## A cast piece has its edge hammered hard, then is hafted or made up.
static func _finish(t, a: GameAuthority, site: Vector3i, cast: String, tool: String, uses: Dictionary) -> void:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack(cast, 1, [{"material": "copper", "condition": "cast", "q": 60.0}]))
	for k in uses:
		a.give(1, k, int(uses[k]))
	t._select(cast)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	var ch := a.request_craft_choose(1, wid, tool)
	var r: Dictionary = t._work_with(wid, {"hammer": "hammerstone", "": ToolDefs.HAND, "carve": "chert_flake"})
	r = load("res://tests/hand_join_helper.gd").haft(t, a, r, tool)
	var out: Dictionary = r.get("output", {})
	var cond := ""
	for p in out.get("state", {}).get("parts", []):
		if str(p.get("material", "")) == "copper":
			cond = str(p.get("condition", ""))
	t.check(r.get("completed", false) and str(out.get("item", "")) == tool and cond == "work_hardened",
		"a %s, hammered hard and made up, is a work-hardened %s (%s %s %s)" % [ItemDefs.item_name(cast).to_lower(), ItemDefs.item_name(tool).to_lower(), cond, ch.get("reason", ""), r.get("reason", "")])
	if not a.entities.get_entity(wid).is_empty():
		a.entities.remove(wid)
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))


static func _fire(t, site: Vector3i, stage: String) -> int:
	var base := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	return t.entities.add({"type": "fire", "pos": base, "stage": stage, "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 40.0, "heat_v": 100.0, "ash": 0.0, "drill": 0, "coal": 1.0})


static func _click(t, a: GameAuthority, item: String, fid: int) -> Dictionary:
	t._select(item)
	var r := a.request_place(1, "", {"kind": "entity", "id": fid})
	if r.get("action", "") == "set_crucible":
		Smelting.crucible_of(a.entities.get_entity(fid))["tried"] = true   # no crack roll here
	return r


static func _hours_to_melt(a: GameAuthority, fid: int) -> float:
	var e := a.entities.get_entity(fid)
	var h := 0.0
	while h < 12.0 and not Smelting.molten(Smelting.crucible_of(e)):
		Smelting.step(a, e, 0.05)
		h += 0.05
	return h


## The bowl furnace: a lining set into a cold pit, a tuyere through it;
## the crucible melts sooner on slower-burning fuel, the bellows blow harder
## through the tuyere, a firing wears the lining, E takes it all back out.
static func _furnace(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var hot := _fire(t, site, "fuel")
	var ls := Quality.make_stack("furnace_lining")
	Durability.init(ls)
	a.give_stack(1, ls)
	a.give(1, "tuyere", 1)
	var r := _click(t, a, "tuyere", hot)
	t.check(not r.get("ok", false), "a tuyere needs a furnace lining to go through")
	r = _click(t, a, "furnace_lining", hot)
	t.check(not r.get("ok", false) and a.count_item(1, "furnace_lining") == 1, "a lining can't be set into a burning fire")
	t.entities.remove(hot)
	# An open charcoal fire, for comparison.
	var open := _fire(t, site, "fuel")
	a.give(1, "crucible", 2)
	a.give(1, "native_copper", 34)
	_click(t, a, "crucible", open)
	for i in 17:
		_click(t, a, "native_copper", open)
	var open_h := _hours_to_melt(a, open)
	var oe := a.entities.get_entity(open)
	t.entities.remove(open)
	var fid := _fire(t, site, "out")
	r = _click(t, a, "furnace_lining", fid)
	var e := a.entities.get_entity(fid)
	t.check(r.get("action", "") == "line_furnace" and Furnace.lined(e) and a.count_item(1, "furnace_lining") == 0, "a fired lining set into a cold pit makes a bowl furnace (%s)" % r.get("reason", ""))
	r = _click(t, a, "tuyere", fid)
	t.check(r.get("action", "") == "set_tuyere" and Furnace.has_tuyere(e), "a tuyere goes through the lining")
	t.check(" ".join(Fires.describe(e)).contains("bowl furnace"), "inspecting the fire shows the furnace")
	e["stage"] = "fuel"
	t.check(Smelting.target_c(a, e) > Smelting.target_c(a, oe) and Smelting.burn_mult(a, e) < 1.0, "the lined pit runs hotter and burns its charcoal slower")
	var d0 := int(e["furnace"]["st"]["dur"])
	_click(t, a, "crucible", fid)
	for i in 17:
		_click(t, a, "native_copper", fid)
	var fur_h := _hours_to_melt(a, fid)
	t.check(Smelting.molten(Smelting.crucible_of(e)) and fur_h < open_h * 0.8, "the furnace melts copper sooner (%.2f h against %.2f h in the open)" % [fur_h, open_h])
	t.check(int(e["furnace"]["st"]["dur"]) == d0 - int(Furnace.cfg()["wear"]), "a firing to melting heat wears the lining")
	a.give(1, "fireclay", 2)
	r = _click(t, a, "fireclay", fid)
	t.check(not r.get("ok", false), "a hot furnace can't be mended")
	t.tick(5000)
	a.give(1, "leather_bellows", 1)
	_click(t, a, "leather_bellows", fid)
	var with_tuyere := Smelting.target_c(a, e)
	var tu: Dictionary = e["furnace"]["tuyere"]
	e["furnace"].erase("tuyere")
	var without := Smelting.target_c(a, e)
	e["furnace"]["tuyere"] = tu
	t.check(with_tuyere > without, "the bellows blow far hotter through a tuyere (%.0f against %.0f)" % [with_tuyere, without])
	# Cold and empty again: E draws the tuyere, then lifts the lining.
	e["stage"] = "out"
	e["blast_until"] = 0.0
	for i in 200:
		Smelting.step(a, e, 0.05)
	e["furnace"]["st"]["dur"] = 5
	r = _click(t, a, "fireclay", fid)
	t.check(r.get("action", "") == "mend_furnace" and int(e["furnace"]["st"]["dur"]) == 5 + int(Furnace.cfg()["mend_dur"]) and a.count_item(1, "fireclay") == 1,
		"a lump of fireclay mends a worn lining (Q692) (%s)" % r.get("reason", ""))
	e["furnace"]["st"]["dur"] = Durability.max_of(e["furnace"]["st"])
	r = _click(t, a, "fireclay", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "fireclay") == 1, "a sound furnace needs no mending")
	a.request_interact(1, {"kind": "entity", "id": fid})   # lifts the crucible
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_tuyere" and a.count_item(1, "tuyere") == 1, "E on a cold furnace draws the tuyere out (%s)" % r.get("action", r.get("reason", "")))
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_lining" and a.count_item(1, "furnace_lining") == 1 and not Furnace.lined(e), "then lifts the lining out")
	t.entities.remove(fid)


## The shaft furnace (question 690: both, the bowl furnace first): a shaft
## on a bowl furnace with a tuyere; ore straight in, no crucible; smelting
## heat only with the bellows; copper comes out as 0.5 kg cakes, which melt
## down again in a crucible.
static func _shaft(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := _fire(t, site, "out")
	var e := a.entities.get_entity(fid)
	var sst := Quality.make_stack("furnace_shaft")
	Durability.init(sst)
	a.give_stack(1, sst)
	var ls := Quality.make_stack("furnace_lining")
	Durability.init(ls)
	a.give_stack(1, ls)
	a.give(1, "tuyere", 1)
	var r := _click(t, a, "furnace_shaft", fid)
	t.check(not r.get("ok", false), "a shaft needs a lined pit with a tuyere under it")
	_click(t, a, "furnace_lining", fid)
	_click(t, a, "tuyere", fid)
	r = _click(t, a, "furnace_shaft", fid)
	var sh := ShaftFurnace.shaft_of(e)
	t.check(r.get("action", "") == "stack_shaft" and not sh.is_empty(), "a fired shaft stacks on the bowl furnace (%s)" % r.get("reason", ""))
	a.give(1, "crucible", 1)
	r = _click(t, a, "crucible", fid)
	t.check(not r.get("ok", false) and Smelting.crucible_of(e).is_empty(), "a shaft furnace takes no crucible")
	a.give(1, "picked_ore", 20)
	a.give(1, "crushed_ore", 1)
	r = _click(t, a, "crushed_ore", fid)
	t.check(not r.get("ok", false), "crushed ore is refused here too: wash it first")
	for i in 20:
		_click(t, a, "picked_ore", fid)
	t.check((sh["charge"] as Array).size() == 20 and absf(ShaftFurnace.charge_kg(sh) - 1.5) < 0.001, "20 picked ore go straight in: 1.5 kg of copper")
	t.check(ShaftFurnace.holds_kg(sh) > Smelting.holds_kg({"st": {"item": "crucible"}}), "a shaft smelts more at a time than a crucible holds")
	e["stage"] = "fuel"
	for i in 120:
		ShaftFurnace.step(a, e, 0.05)
	t.check(float(sh["t"]) < float(Smelting.cfg()["melt_c"]) and int(sh.get("cakes", 0)) == 0, "without the bellows the packed shaft never reaches smelting heat (%.0f C)" % float(sh["t"]))
	for i in 60:
		e["blast_until"] = a.clock.hours + 1.0   # keep the bellows going
		ShaftFurnace.step(a, e, 0.05)
	t.check(int(sh.get("cakes", 0)) == 3 and (sh["charge"] as Array).is_empty(), "with the bellows through the tuyere it smelts down into 3 copper ingots (%d)" % int(sh.get("cakes", 0)))
	t.check(" ".join(Fires.describe(e)).contains("shaft"), "inspecting the fire shows the shaft")
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "inspect" and a.count_item(1, "copper_cake") == 0, "a hot shaft can't be opened")
	e["stage"] = "out"
	e["blast_until"] = 0.0
	for i in 200:
		ShaftFurnace.step(a, e, 0.05)
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_cakes" and a.count_item(1, "copper_cake") == 3, "once cool, E breaks out the copper ingots")
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_shaft" and a.count_item(1, "furnace_shaft") == 1, "then lifts the shaft off")
	t.check(absf(float(Smelting.cfg()["charge"]["copper_cake"]) - Smelting.lot_kg()) < 0.0001, "a copper ingot melts down in a crucible as one 0.5 kg lot")
	t.entities.remove(fid)
