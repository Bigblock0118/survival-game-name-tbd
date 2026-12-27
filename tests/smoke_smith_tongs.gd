extends RefCounted
## Smoke checks for bronze step 7 (Block, questions 4410 (a) and 4411 (c),
## 2026-12-24; docs/roadmap/later-ages.md): riveted bronze smith's tongs
## forged from two bronze bars and a rivet, hot forging with them carried
## taking fewer blows, pours hardly wearing them, only metal tongs lifting
## the large crucible; the heat a pour is made at setting the casting's
## quality, and dross from ore smelted in the crucible skimmed off with a
## stick. Own file so parallel branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")
const COLD := preload("res://tests/smoke_cold_work.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Bronze smith's tongs, pour heat and dross")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the smith's tongs")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_data(t)
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # an anvil stone
	var tongs := _make(t, a, site)
	_forge_blows(t, a, site, tongs)
	a.world.set_block(site.x, site.y, site.z, was)
	_heavy_pour(t, a, site, tongs)
	_pour_heat(t, a, site)
	_dross(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _bronze(item: String, n := 1) -> Dictionary:
	var st := Quality.make_stack(item, n, [{"material": "bronze", "condition": "annealed", "q": 60.0}])
	st["tin"] = 0.1
	return st


static func _data(t) -> void:
	var it := GameData.item("smith_tongs")
	t.check(not it.is_empty() and ToolDefs.tool_data("smith_tongs").has("tongs"), "smith's tongs are tongs (Q4410)")
	t.check(ResourceLoader.exists("res://assets/textures/items/smith_tongs.png") and CopperModels.has_model("smith_tongs") and CopperModels.has_held("smith_tongs"),
		"the smith's tongs have an icon and a model in the hand")
	var r := GameData.recipe("smith_tongs")
	t.check(str(r.get("input", "")) == "copper_bar" and (r.get("metals", []) as Array) == ["bronze", "wrought_iron"], "smith's tongs are forged from bronze or iron bars only (iron added by Block, question 98706)")
	var wear: Dictionary = Smelting.cfg()["pour_tongs"]["wear"]
	t.check(float(wear.get("smith_tongs", 9.0)) < float(wear.get("copper_tongs", 0.0)) and float(wear["copper_tongs"]) < float(wear["tongs"]),
		"the heat wears smith's tongs least of all tongs")
	t.check(MeltControl.heat_q(150.0) > MeltControl.heat_q(10.0) and MeltControl.heat_q(150.0) > MeltControl.heat_q(600.0),
		"a casting is best poured well above the melt, worse just molten or far too hot (Q4411)")
	t.check(MeltControl.heat_text(10.0).contains("just molten") and MeltControl.heat_text(150.0).contains("good") and MeltControl.heat_text(600.0).contains("gassy"),
		"the pouring heat reads as just molten, good or gassy")


## Two bronze bars, a rivet, the metal hammer and a fire make the tongs; a
## copper bar won't.
static func _make(t, a: GameAuthority, site: Vector3i) -> Dictionary:
	t._clear_inv()
	var fid := COLD._fire(t, site)
	a.give_stack(1, Quality.make_stack("copper_bar", 1, [{"material": "copper", "condition": "annealed", "q": 60.0}]))
	t._select("copper_bar")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	var no := a.request_craft_choose(1, wid, "smith_tongs")
	t.check(not no.get("ok", false) and a.request_craft_choose(1, wid, "forge_copper_sheet").get("ok", false), "a copper bar won't make smith's tongs (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	t._clear_inv()
	a.give_stack(1, _bronze("copper_bar", 2))
	a.give(1, "copper_rivets", 1)
	a.give(1, "copper_hammer", 1)
	t._select("copper_bar")
	tgt = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	wid = int(pr.get("id", -1))
	var ch := a.request_craft_choose(1, wid, "smith_tongs")
	t.check(ch.get("ok", false), "a bronze bar on the anvil stone can be forged into smith's tongs (%s)" % ch.get("reason", ""))
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "hammer": "copper_hammer", "": ToolDefs.HAND})
	var out: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(out.get("item", "")) == "smith_tongs" and ItemDefs.stone_of(out) == "bronze"
		and a.count_item(1, "copper_bar") == 0 and a.count_item(1, "copper_rivets") == 0,
		"two bronze bars and a rivet become bronze smith's tongs (%s, %s)" % [r.get("reason", ""), ItemDefs.stack_name(out)])
	_clear(t, a, site, wid)
	t.entities.remove(fid)
	if out.is_empty():
		out = _bronze("smith_tongs")
	Durability.init(out)
	return out


## Hot forging with the tongs carried takes fewer blows at the drawing stage.
static func _forge_blows(t, a: GameAuthority, site: Vector3i, tongs: Dictionary) -> void:
	t._clear_inv()
	var sg: Dictionary = Crafting.stages(GameData.recipe("forge_copper_bar"))[1]
	var without := SmithTongs.blows(a, 1, sg)
	a.give_stack(1, tongs.duplicate(true))
	var with_t := SmithTongs.blows(a, 1, sg)
	t.check(without == int(sg["hits"]) and with_t < without, "with smith's tongs a hot drawing stage takes fewer blows (%d to %d)" % [without, with_t])
	var hold: Dictionary = Crafting.stages(GameData.recipe("forge_copper_bar"))[0]
	t.check(SmithTongs.blows(a, 1, hold) == int(hold["hits"]), "the tongs don't change a stage that isn't hot forging")
	# Forged for real: the drawing stage takes that many swings.
	var fid := COLD._fire(t, site)
	a.give(1, "copper_hammer", 1)
	a.give_stack(1, Quality.make_stack("copper_cake", 1, [{"material": "copper", "condition": "cast", "q": 60.0}]))
	t._select("copper_cake")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "forge_copper_bar")
	var forge_swings := 0
	var r := {}
	for i in 40:
		var e := a.entities.get_entity(wid)
		if e.is_empty():
			break
		var cur := Crafting.current_stage(e)
		var tool := "copper_hammer" if str(cur.get("tool", "")) == "forge" else ToolDefs.HAND
		t._hold_last(tool)
		t.tick(5000)
		r = a.request_swing(1, t._fire_at(wid))
		if r.get("ok", false) and tool == "copper_hammer":
			forge_swings += 1
		if r.get("completed", false):
			break
	t.check(r.get("completed", false) and forge_swings == with_t, "the bar is drawn in %d blows with the tongs carried (%s)" % [forge_swings, r.get("reason", "")])
	_clear(t, a, site, wid)
	t.entities.remove(fid)
	t._clear_inv()


## The large crucible is too heavy for wooden tongs; smith's tongs lift it
## and hardly wear.
static func _heavy_pour(t, a: GameAuthority, site: Vector3i, tongs: Dictionary) -> void:
	t._clear_inv()
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "large_crucible", 1)
	CT._click(t, a, "large_crucible", fid)
	var cr := Smelting.crucible_of(e)
	cr["cu_kg"] = 1.0
	cr["cu_q"] = 60.0
	cr["t"] = Smelting.melt_point(cr) + 150.0
	t.check(SmithTongs.heavy(cr), "the large crucible is a heavy one")
	var wooden := Quality.make_stack("tongs", 1)
	Durability.init(wooden)
	a.give_stack(1, wooden)
	var ms := Quality.make_stack("axe_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms)
	var r := CT._click(t, a, "axe_mould", fid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("too heavy") and absf(float(cr["cu_kg"]) - 1.0) < 0.0001,
		"wooden tongs can't lift the large crucible to pour (%s)" % r.get("reason", ""))
	a.give_stack(1, tongs.duplicate(true))
	r = CT._click(t, a, "axe_mould", fid)
	var held = null
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "smith_tongs":
			held = pair[1]
	t.check(r.get("action", "") == "pour" and held != null and int(held["dur"]) == int(tongs["dur"]) and float(held.get("wear_acc", 0.0)) > 0.0,
		"smith's tongs lift it and pour, the heat hardly wearing them (%s)" % r.get("reason", ""))
	var sm: Dictionary = Smelting.cfg()["pour_tongs"]
	var wd := int(wooden["dur"])
	t.check(Smelting.pour_tongs(a.inventory(1)) != "" and str(Inventory.get_slot(a.inventory(1), Smelting.pour_tongs(a.inventory(1)))["item"]) == "smith_tongs"
		and float(sm["wear"]["smith_tongs"]) < float(sm["wear"]["tongs"]) and wd > 0, "the smith's tongs are the pair picked for a pour")
	t.entities.remove(fid)
	t._clear_inv()


## The same melt into the same mould: best poured well above the melt.
static func _pour_heat(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	a.give(1, "copper_tongs", 1)
	var qs := {}
	for over in [10.0, 150.0, 600.0]:
		cr["cu_kg"] = 0.5
		cr["cu_q"] = 60.0
		cr["t"] = Smelting.melt_point(cr) + over
		var ms := Quality.make_stack("axe_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
		Durability.init(ms)
		a.give_stack(1, ms)
		var line := Smelting.describe(e)
		var r := CT._click(t, a, "axe_mould", fid)
		qs[over] = float(r.get("output", {}).get("q", 0.0))
		t.check(r.get("action", "") == "pour" and line.contains(MeltControl.heat_text(over)),
			"poured %.0f degrees over the melt, the crucible said so (%s)" % [over, line])
		for pair in Inventory.stacks(a.inventory(1)):
			if str(pair[1]["item"]) == "axe_mould":
				Inventory.take_item(a.inventory(1), "axe_mould", 9)
	t.check(qs[150.0] > qs[10.0] and qs[150.0] > qs[600.0],
		"a good pouring heat casts better than just molten or far too hot (%.1f, %.1f, %.1f)" % [qs[10.0], qs[150.0], qs[600.0]])
	t.entities.remove(fid)
	t._clear_inv()


## Ore smelted in the crucible leaves dross; a stick skims it off and the
## next casting is better. Native copper leaves none.
static func _dross(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	var per := float(Smelting.cfg()["charge"]["picked_ore"])
	var n := ceili(2.0 * Smelting.lot_kg() / per - 0.0001)
	a.give(1, "picked_ore", n)
	for i in n:
		CT._click(t, a, "picked_ore", fid)
	CT._hours_to_melt(a, fid)
	for i in 40:
		if (cr["charge"] as Array).is_empty():
			break
		Smelting.step(a, e, 0.05)
	t.check(Smelting.molten(cr) and float(cr["cu_kg"]) + 0.0001 >= 2.0 * Smelting.lot_kg() and MeltControl.dross_share(cr) > 0.9,
		"copper smelted from ore in the crucible carries dross (%.2f)" % MeltControl.dross_share(cr))
	t.check(Smelting.describe(e).contains("Dross"), "the crucible's line says to skim it")
	a.give(1, "copper_tongs", 1)
	var t_ok := Smelting.melt_point(cr) + 150.0
	cr["t"] = t_ok
	cr["cu_q"] = 60.0
	var ms := Quality.make_stack("axe_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms.duplicate(true))
	var r := CT._click(t, a, "axe_mould", fid)
	var q_dross := float(r.get("output", {}).get("q", 0.0))
	t.check(r.get("action", "") == "pour" and str(r.get("output", {}).get("item", "")) == "cast_axe_head", "the drossy melt still pours (%s)" % r.get("reason", ""))
	# Skim with a stick.
	a.give(1, "stick", 2)
	t._select("stick")
	t.tick(5000)
	var sk := a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(sk.get("action", "") == "skim" and MeltControl.dross_share(cr) == 0.0 and a.count_item(1, "stick") == 1 and (e.get("lay", []) as Array).is_empty(),
		"a stick skims the dross off and chars away, not laid as fuel (%s)" % sk.get("reason", ""))
	t._select("stick")
	t.check(not MeltControl.wants_skim("stick", e), "a clean melt has nothing to skim: a stick is fuel again")
	cr["t"] = t_ok
	cr["cu_q"] = 60.0
	Inventory.take_item(a.inventory(1), "axe_mould", 9)
	a.give_stack(1, ms.duplicate(true))
	r = CT._click(t, a, "axe_mould", fid)
	var q_clean := float(r.get("output", {}).get("q", 0.0))
	t.check(q_clean > q_dross, "the skimmed melt casts better (%.1f against %.1f)" % [q_clean, q_dross])
	t.entities.remove(fid)
	# Native copper is clean.
	t._clear_inv()
	fid = CT._fire(t, site, "fuel")
	e = a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	cr = Smelting.crucible_of(e)
	var nn := ceili(Smelting.lot_kg() / float(Smelting.cfg()["charge"]["native_copper"]) - 0.0001)
	a.give(1, "native_copper", nn)
	for i in nn:
		CT._click(t, a, "native_copper", fid)
	CT._hours_to_melt(a, fid)
	for i in 40:
		if (cr["charge"] as Array).is_empty():
			break
		Smelting.step(a, e, 0.05)
	t.check(Smelting.molten(cr) and MeltControl.dross_share(cr) == 0.0, "native copper melts clean, with no dross")
	t.entities.remove(fid)
	t._clear_inv()


static func _clear(t, a: GameAuthority, site: Vector3i, wid: int) -> void:
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))
