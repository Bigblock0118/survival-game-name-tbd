extends RefCounted
## Smoke checks for bronze (Block asked for the Bronze Age, 2026-12-23;
## questions 3460 and 3461; docs/roadmap/later-ages.md): a tin ingot is cut
## into pieces, pieces of tin melt into the copper in a crucible, the bath
## casts as bronze in the copper moulds with its quality set by the tin
## share, and bronze tools are the copper tools named and drawn in bronze.
## Own file so parallel branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Bronze: tin into copper, bronze castings and tools")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for bronze")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_data(t)
	_cut_tin(t, a, site)
	_alloy(t, a, site)
	_large(t, a, site)
	_tool(t, a, site)
	_granite(t, a, site)
	_looks(t)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	var cu: Dictionary = GameData.material("copper").get("traits", {})
	var bz: Dictionary = GameData.material("bronze").get("traits", {})
	t.check(str(GameData.material("bronze").get("category", "")) == "metal", "bronze is a metal material")
	t.check(float(bz.get("hardness", 0)) > float(cu.get("hardness", 0)) and float(bz.get("edge_retention", 0)) > float(cu.get("edge_retention", 0)),
		"bronze is harder than copper and holds an edge longer")
	t.check(Smelting.tin_of("tin_piece") > 0.0 and absf(Smelting.tin_of("tin_cake") - Smelting.lot_kg()) < 0.0001, "whole tin ingots and cut pieces both go into a crucible (Q3460)")
	t.check(float(GameData.item("large_crucible").get("crucible", {}).get("holds_kg", 0.0)) + 0.0001 >= 10.0 * Smelting.lot_kg(),
		"a large crucible holds nine copper ingots and one tin ingot (Q3460)")
	var best := Smelting.tin_q(0.1)
	t.check(absf(best - 1.0) < 0.001 and Smelting.tin_q(0.04) < best and Smelting.tin_q(0.2) < best and Smelting.tin_q(0.0) == 1.0,
		"bronze is best near one part tin to nine of copper, worse with less or more (Q3461: %.2f %.2f %.2f)" % [Smelting.tin_q(0.04), best, Smelting.tin_q(0.2)])
	t.check(ItemDefs.stack_name(Quality.make_stack("copper_axe", 1, [{"material": "bronze", "condition": "work_hardened", "q": 60.0}])) == "Bronze flat axe",
		"a flat axe with a bronze head is named a bronze flat axe")


## A tin ingot, worked with a blade on a stone, gives 5 pieces of tin.
static func _cut_tin(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("tin_cake", 1, [{"material": "tin", "condition": "cast", "q": 50.0}]))
	_cut_cake(t, a, site)
	t._clear_inv()


static func _cut_cake(t, a: GameAuthority, site: Vector3i) -> void:
	a.give(1, "chert_flake", 1)
	t._select("tin_cake")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	var ch := a.request_craft_choose(1, wid, "tin_pieces")
	var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND, "carve": "chert_flake"})
	t.check(r.get("completed", false) and a.count_item(1, "tin_piece") == 5 and a.count_item(1, "tin_cake") == 0,
		"a tin ingot is cut into 5 pieces of tin (%s %s, %d)" % [ch.get("reason", ""), r.get("reason", ""), a.count_item(1, "tin_piece")])
	if not a.entities.get_entity(wid).is_empty():
		a.entities.remove(wid)


## Tin melts into the copper bath; the melt pours as bronze in a copper
## mould; too much tin won't pour.
static func _alloy(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	t.check(not cr.is_empty(), "a crucible sets into the fire")
	a.give(1, "copper_cake", 4)
	for i in 4:
		CT._click(t, a, "copper_cake", fid)
	a.give(1, "tin_piece", 3)
	for i in 2:
		CT._click(t, a, "tin_piece", fid)
	t.check(a.count_item(1, "tin_piece") == 1 and (cr["charge"] as Array).size() == 6, "two pieces of tin go into the crucible with 4 copper ingots")
	var h := CT._hours_to_melt(a, fid)
	t.check(Smelting.molten(cr) and (cr["charge"] as Array).is_empty(), "the copper melts and the tin runs into it (%.2f h)" % h)
	var share := Smelting.tin_share(cr)
	t.check(absf(float(cr.get("sn_kg", 0.0)) - 0.2) < 0.001 and absf(share - 0.2 / 2.2) < 0.001, "the bath holds 2 kg of copper and 0.2 kg of tin (%.3f)" % share)
	t.check(Smelting.melt_material(cr) == "bronze" and Smelting.melt_point(cr) < float(Smelting.cfg()["melt_c"]), "the bath is bronze, which melts below copper")
	t.check(Smelting.mix_text(cr).begins_with("about 1 part tin to 10 of copper"), "the crucible tells you the mix (%s)" % Smelting.mix_text(cr))
	t.check(Smelting.describe(e).find("bronze") >= 0, "the fire's inspect line names the bronze")
	a.give(1, "copper_tongs", 1)
	var ms := Quality.make_stack("axe_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms)
	var kg0 := Smelting.bath_kg(cr)
	var r := CT._click(t, a, "axe_mould", fid)
	var out: Dictionary = r.get("output", {})
	t.check(r.get("action", "") == "pour" and ItemDefs.stone_of(out) == "bronze" and str(out.get("item", "")) == "cast_axe_head",
		"the copper axe mould casts a bronze axe head (%s)" % r.get("reason", ""))
	t.check(Journal.has(a, 1, "casting") and Journal.has(a, 1, "bronze"), "the journal notes a first casting and the first bronze (2026-12-24)")
	t.check(absf(Smelting.bath_kg(cr) - (kg0 - 0.5)) < 0.001 and absf(Smelting.tin_share(cr) - share) < 0.001,
		"a pour takes 0.5 kg of the bath and leaves its mix as it was")
	var q_bz := float(out.get("q", 0.0))
	t.check(q_bz > 0.0 and ItemDefs.stack_name(out) == "Cast bronze flat axe head", "the casting is named a cast bronze flat axe head (%s)" % ItemDefs.stack_name(out))
	# The same pour from plain copper of the same quality, from the same mould.
	var sn0 := float(cr["sn_kg"])
	var cu0 := float(cr["cu_kg"])
	var q0 := float(cr["cu_q"])
	cr["sn_kg"] = 0.0
	r = CT._click(t, a, "axe_mould", fid)
	out = r.get("output", {})
	t.check(r.get("action", "") == "pour" and ItemDefs.stone_of(out) == "copper" and float(out.get("q", 0.0)) < q_bz,
		"bronze casts better than copper from the same melt and mould (%.1f vs %.1f)" % [q_bz, float(out.get("q", 0.0))])
	cr["sn_kg"] = sn0
	cr["cu_kg"] = cu0
	cr["cu_q"] = q0
	# Far too much tin won't pour.
	cr["cu_kg"] = 0.5
	cr["sn_kg"] = 0.5
	cr["t"] = 1100.0
	r = CT._click(t, a, "axe_mould", fid)
	t.check(not r.get("ok", false) and float(cr["sn_kg"]) == 0.5, "half tin won't pour: it would shatter")
	# Lifting the crucible keeps the bronze set in it; it comes back on setting in.
	cr["sn_kg"] = 0.05
	e["stage"] = "out"
	cr["t"] = 20.0
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	var cst = null
	for ad in Inventory.addresses(a.inventory(1)):
		var s = Inventory.get_slot(a.inventory(1), ad)
		if s != null and str(s["item"]) == "crucible":
			cst = s
	t.check(r.get("action", "") == "take_crucible" and cst != null and absf(float(cst.get("sn_kg", 0.0)) - 0.05) < 0.0001, "a lifted crucible keeps the tin in the bronze set inside it")
	e["stage"] = "fuel"
	CT._click(t, a, "crucible", fid)
	cr = Smelting.crucible_of(e)
	t.check(absf(float(cr.get("sn_kg", 0.0)) - 0.05) < 0.0001 and absf(float(cr.get("cu_kg", 0.0)) - 0.5) < 0.0001, "set back in, the crucible still holds its bronze")
	t.entities.remove(fid)
	t._clear_inv()
	for it in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(it["id"]))


## A large crucible takes a whole bronze charge in ingots: nine copper and
## one tin, one part tin to nine (Q3460); the small one is full at five.
static func _large(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "large_crucible", 1)
	CT._click(t, a, "large_crucible", fid)
	var cr := Smelting.crucible_of(e)
	t.check(not cr.is_empty() and Smelting.holds_kg(cr) > 2.5, "a large crucible sets into the fire")
	a.give(1, "copper_cake", 9)
	a.give(1, "tin_cake", 1)
	for i in 9:
		CT._click(t, a, "copper_cake", fid)
	var r := CT._click(t, a, "tin_cake", fid)
	t.check(r.get("ok", false) and a.count_item(1, "copper_cake") == 0 and a.count_item(1, "tin_cake") == 0, "nine copper ingots and a whole tin ingot go in (%s)" % r.get("reason", ""))
	CT._hours_to_melt(a, fid)
	t.check(Smelting.molten(cr) and absf(Smelting.tin_share(cr) - 0.1) < 0.001 and absf(Smelting.tin_q(Smelting.tin_share(cr)) - 1.0) < 0.001,
		"it melts down to 5 kg of the best bronze, one part tin to nine (%.3f)" % Smelting.tin_share(cr))
	t.entities.remove(fid)
	t._clear_inv()
	# The small crucible takes five ingots at most.
	fid = CT._fire(t, site, "fuel")
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	a.give(1, "copper_cake", 5)
	a.give(1, "tin_cake", 1)
	for i in 5:
		CT._click(t, a, "copper_cake", fid)
	r = CT._click(t, a, "tin_cake", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "tin_cake") == 1, "a small crucible full of copper has no room for a tin ingot")
	t.entities.remove(fid)
	t._clear_inv()


## A bronze head hammered and hafted is a work-hardened bronze axe, better
## than the same work in copper.
static func _tool(t, a: GameAuthority, site: Vector3i) -> void:
	var qs := {}
	for metal in ["copper", "bronze"]:
		t._clear_inv()
		a.give_stack(1, Quality.make_stack("cast_axe_head", 1, [{"material": metal, "condition": "cast", "q": 60.0}]))
		a.give(1, "haft", 1)
		a.give(1, "cordage", 1)
		t._select("cast_axe_head")
		var tgt: Dictionary = t._top_target(site)
		tgt["lay"] = true
		var wid := int(a.request_place(1, "", tgt).get("id", -1))
		a.request_craft_choose(1, wid, "copper_axe")
		var r: Dictionary = t._work_with(wid, {"hammer": "hammerstone", "": ToolDefs.HAND, "carve": "chert_flake"})
		r = load("res://tests/hand_join_helper.gd").haft(t, a, r, "copper_axe")
		var out: Dictionary = r.get("output", {})
		var cond := ""
		for p in out.get("state", {}).get("parts", []):
			if str(p.get("material", "")) == metal:
				cond = str(p.get("condition", ""))
		t.check(r.get("completed", false) and str(out.get("item", "")) == "copper_axe" and cond == "work_hardened",
			"a cast %s axe head hammered and hafted is a work-hardened %s flat axe (%s %s)" % [metal, metal, cond, r.get("reason", "")])
		qs[metal] = ToolDefs.edge_mult(out)
		if not a.entities.get_entity(wid).is_empty():
			a.entities.remove(wid)
		for it in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
			a.entities.remove(int(it["id"]))
	t.check(float(qs.get("bronze", 0.0)) > float(qs.get("copper", 0.0)), "the bronze axe's edge lasts longer than the copper one's (wear x%.2f vs x%.2f)" % [float(qs.get("bronze", 0.0)), float(qs.get("copper", 0.0))])
	t._clear_inv()


## A bronze pick breaks sound granite, slowly; a copper one can't (Block,
## question 3462).
static func _granite(t, a: GameAuthority, site: Vector3i) -> void:
	var w := a.world
	var granite := BlockRegistry.id("granite")
	var b := site + Vector3i(0, 30, 0)
	var was := w.get_block(b.x, b.y, b.z)
	w.set_block(b.x, b.y, b.z, granite)
	t._stand(Vector3(b.x + 0.5, b.y + 1.0, b.z + 2.0))
	var mc := b * 2 + Vector3i(0, 1, 1)
	var target := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}
	var r: Dictionary = t._swing("copper_pick", target)
	t.check(not r.get("ok", true), "a copper pick can't break sound granite (%s)" % str(r))
	var inv := a.inventory(1)
	var st := Quality.make_stack("copper_pick", 1, [{"material": "bronze", "condition": "work_hardened", "q": 50.0}])
	st["q"] = 50.0
	Durability.init(st)
	inv["sel"] = 0
	inv["hotbar"][0] = st
	t.check(Mining.refuse(a, "copper_pick", mc, granite, 1) == "" and Mining.refuse(a, "copper_pick", mc, granite) != "",
		"the bronze pick's reach comes from the held stack's metal")
	var swings := 0
	var done := false
	while swings < 30 and not done:
		t.tick(5000)
		r = a.request_swing(1, target)
		if not r.get("ok", false):
			break
		swings += 1
		done = r.get("completed", false)
	var plain: float = Mining.profile(a, 1, "copper_pick", granite)["damage"]
	t.check(done, "a bronze pick breaks sound granite (%d swings, %s)" % [swings, str(r)])
	t.check(swings > int(ceil(VoxelDefs.toughness(granite) / plain)), "slowly: more swings than its damage alone would take (%d)" % swings)
	w.set_block(b.x, b.y, b.z, was)
	t._clear_inv()


## Bronze tools are drawn from the copper models with their copper
## recoloured: wood and cord stay as they are.
static func _looks(t) -> void:
	var st := Quality.make_stack("copper_axe", 1, [{"material": "bronze", "condition": "work_hardened", "q": 60.0}])
	t.check(ItemDefs.look_id(st) == "copper_axe~bronze", "a bronze axe is drawn as the copper axe in bronze (%s)" % ItemDefs.look_id(st))
	t.check(ItemDefs.look_id(Quality.make_stack("copper_axe")) == "copper_axe", "a copper axe is drawn as it was")
	var cu := Color8(193, 117, 68)
	var wood := Color8(158, 122, 81)
	t.check(StoneLooks.is_copper(cu) and StoneLooks.is_copper(Color8(153, 86, 51)) and StoneLooks.is_copper(Color8(224, 158, 102)), "the copper models' three coppers read as copper")
	t.check(not StoneLooks.is_copper(wood) and not StoneLooks.is_copper(Color8(163, 137, 96)) and not StoneLooks.is_copper(Color8(150, 144, 146)), "wood, cord and grey stone don't")
	t.check(StoneLooks.recolour(cu, "bronze") != cu and StoneLooks.recolour(wood, "bronze") == wood, "bronze recolours the copper and leaves the wood")
	var bx: Array = VoxelItems.boxes("copper_axe~bronze")
	t.check(not bx.is_empty() and bx.size() == VoxelItems.boxes("copper_axe").size(), "the bronze axe lies on the ground as the copper axe's model")
	for id in ["cast_axe_head", "cast_chisel", "cast_knife_blade", "cast_hoe_blade", "cast_pick_head", "cast_adze_head", "cast_tong_jaws",
			"copper_axe", "copper_chisel", "copper_knife", "copper_hoe", "copper_pick", "copper_adze", "copper_tongs"]:
		var s := Quality.make_stack(id, 1, [{"material": "bronze", "condition": "cast", "q": 50.0}])
		t.check(ItemDefs.stack_name(s).to_lower().find("bronze") >= 0 and StoneLooks.recolours(id, "bronze"),
			"%s cast in bronze is named and drawn as bronze (%s)" % [id, ItemDefs.stack_name(s)])
