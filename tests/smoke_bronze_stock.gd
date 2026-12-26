extends RefCounted
## Smoke checks for bronze step 3 (Block, 2026-12-23: "merge and star 3";
## questions 3467 to 3469; docs/roadmap/later-ages.md): the ingot mould,
## bronze ingots, bars and sheet that melt back with their tin, the bronze
## sickle that sweeps wider, and the bronze saw that saws planks.
## Own file so parallel branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")
const COLD := preload("res://tests/smoke_cold_work.gd")
const BW := preload("res://tests/smoke_bronze_working.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Bronze stock: ingots, remelting, the sickle and the saw")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for bronze stock")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_data(t)
	_ingot(t, a, site)
	_remelt(t, a, site)
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # an anvil stone
	_forge_bronze(t, a, site)
	_sickle(t, a, site)
	_saw(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _bz(item: String, cond := "cast") -> Dictionary:
	return Quality.make_stack(item, 1, [{"material": "bronze", "condition": cond, "q": 60.0}])


static func _data(t) -> void:
	var md: Dictionary = GameData.item("ingot_mould").get("mould", {})
	t.check(str(md.get("casts", "")) == "copper_cake" and absf(float(md.get("kg", 0.0)) - Smelting.lot_kg()) < 0.0001
		and str(GameData.item("unfired_ingot_mould").get("greenware", {}).get("fires_into", "")) == "ingot_mould",
		"the ingot mould, stone or clay, casts one 0.5 kg ingot (Q3467)")
	var names := []
	for it in ["copper_cake", "copper_bar", "copper_sheet", "copper_wire"]:
		names.append(ItemDefs.stack_name(_bz(it)))
	t.check(names == ["Bronze ingot", "Bronze bar", "Bronze sheet", "Bronze wire"], "bronze stock is named bronze (%s)" % ", ".join(names))
	t.check(StoneLooks.key_for("copper_bar", "bronze") != "copper_bar", "bronze stock is drawn in bronze")


## Bronze poured into the ingot mould sets as a bronze ingot.
static func _ingot(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	cr["cu_kg"] = 0.9
	cr["sn_kg"] = 0.1
	cr["cu_q"] = 60.0
	cr["t"] = 1100.0
	a.give(1, "copper_tongs", 1)
	var ms := Quality.make_stack("ingot_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms)
	var r := CT._click(t, a, "ingot_mould", fid)
	var out: Dictionary = r.get("output", {})
	t.check(r.get("action", "") == "pour" and str(out.get("item", "")) == "copper_cake" and ItemDefs.stack_name(out) == "Bronze ingot",
		"bronze poured into the ingot mould sets as a bronze ingot (%s)" % r.get("reason", ""))
	t.check(absf(Smelting.tin_in(out) - 0.1) < 0.0001, "the ingot keeps the tin share it was poured at (%.3f)" % Smelting.tin_in(out))
	var other := out.duplicate(true)
	other["tin"] = 0.05
	t.check(Inventory.same_kind(out, out.duplicate(true)) and not Inventory.same_kind(out, other), "ingots of the same pour stack; of different tin shares they stay apart")
	t.entities.remove(fid)
	t._clear_inv()
	BW._clear_site(t, a, site, -1)


## A bronze ingot charged into a crucible melts back as bronze, tin and all,
## and comes back out as bronze if lifted out before it melts.
static func _remelt(t, a: GameAuthority, site: Vector3i) -> void:
	t.check(Smelting.remelt_metal(_bz("copper_sheet")) == "bronze" and Smelting.remelt_metal(Quality.make_stack("copper_sheet")) == "",
		"bronze stock melts back as bronze, copper as copper")
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	var axe := _bz("copper_axe", "work_hardened")
	a.give_stack(1, axe.duplicate(true))
	var refused := CT._click(t, a, "copper_axe", fid)
	t.check(not refused.get("ok", true) and str(refused.get("reason", "")).contains("bronze tool") and (cr["charge"] as Array).is_empty()
		and a.count_item(1, "copper_axe") == 1 and Inventory.held(a.inventory(1)) == axe,
		"the crucible refuses a finished bronze axe and leaves it intact in hand")
	var ingot := _bz("copper_cake")
	ingot["q"] = 57.3
	a.give_stack(1, ingot.duplicate(true))
	var r := CT._click(t, a, "copper_cake", fid)
	var ch: Dictionary = (cr["charge"] as Array)[0] if (cr["charge"] as Array).size() == 1 else {}
	var tin := Smelting.tin_in(ingot)
	t.check(r.get("action", "") == "charge" and absf(float(ch.get("sn", 0.0)) - 0.5 * tin) < 0.0001 and absf(float(ch.get("cu", 0.0)) - 0.5 * (1.0 - tin)) < 0.0001,
		"a bronze ingot goes in as copper and its tin (%s)" % r.get("reason", ""))
	# Lifted out before it melts, it is still a bronze ingot.
	e["stage"] = "out"
	cr["t"] = 20.0
	a.request_interact(1, {"kind": "entity", "id": fid})
	var back := []
	for it in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		var st: Dictionary = it.get("stack", {})
		if str(st.get("item", "")) == "copper_cake":
			back.append(st)
	for ad in Inventory.addresses(a.inventory(1)):
		var s = Inventory.get_slot(a.inventory(1), ad)
		if s != null and str(s["item"]) == "copper_cake":
			back.append(s)
	t.check(back.size() == 1 and Inventory.same_kind(back[0], ingot) and absf(float(back[0]["q"]) - 57.3) < 0.0001 and int(back[0]["count"]) == 1,
		"lifted out unmelted, the bronze ingot comes back just as it went in")
	t.entities.remove(fid)
	t._clear_inv()
	BW._clear_site(t, a, site, -1)
	# Melted down, the bath is bronze of the same mix, with no ore to reduce.
	fid = CT._fire(t, site, "fuel")
	e = a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	cr = Smelting.crucible_of(e)
	a.give_stack(1, _bz("copper_cake"))
	CT._click(t, a, "copper_cake", fid)
	a.give_stack(1, _bz("copper_sheet", "work_hardened"))
	CT._click(t, a, "copper_sheet", fid)
	var h := CT._hours_to_melt(a, fid)
	t.check(Smelting.molten(cr) and (cr["charge"] as Array).is_empty() and absf(Smelting.bath_kg(cr) - 1.0) < 0.001
		and absf(Smelting.tin_share(cr) - tin) < 0.001 and Smelting.melt_material(cr) == "bronze",
		"a bronze ingot and sheet melt down to 1 kg of bronze, one part tin in ten (%.2f h, %.3f tin)" % [h, Smelting.tin_share(cr)])
	t.entities.remove(fid)
	t._clear_inv()
	BW._clear_site(t, a, site, -1)
	# Low- and high-tin bronze melts back with exactly its own tin: no tin made or lost.
	for share in [0.03, 0.25]:
		fid = CT._fire(t, site, "fuel")
		e = a.entities.get_entity(fid)
		a.give(1, "crucible", 1)
		CT._click(t, a, "crucible", fid)
		cr = Smelting.crucible_of(e)
		var piece := _bz("copper_bar", "work_hardened")
		piece["tin"] = share
		a.give_stack(1, piece)
		CT._click(t, a, "copper_bar", fid)
		CT._hours_to_melt(a, fid)
		t.check(absf(float(cr.get("sn_kg", 0.0)) - 0.5 * share) < 0.00001 and absf(float(cr.get("cu_kg", 0.0)) - 0.5 * (1.0 - share)) < 0.00001,
			"a bar of %d%% tin bronze melts back with just its own tin (%.4f kg)" % [roundi(share * 100.0), float(cr.get("sn_kg", 0.0))])
		t.entities.remove(fid)
		t._clear_inv()
		BW._clear_site(t, a, site, -1)


static func _lay(t, a: GameAuthority, site: Vector3i, st: Dictionary) -> int:
	a.give_stack(1, st)
	t._select(str(st["item"]))
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	return int(a.request_place(1, "", tgt).get("id", -1))


## A bronze ingot forged hot is a bronze bar, then bronze sheet.
static func _forge_bronze(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := COLD._fire(t, site)
	t._clear_inv()
	var lot := _bz("copper_cake")
	lot["tin"] = 0.07
	var wid := _lay(t, a, site, lot)
	a.request_craft_choose(1, wid, "forge_copper_bar")
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
	var bar: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and ItemDefs.stack_name(bar) == "Bronze bar", "a bronze ingot forges into a bronze bar (%s %s)" % [ItemDefs.stack_name(bar), r.get("reason", "")])
	t.check(absf(float(bar.get("tin", -1.0)) - 0.07) < 0.00001, "and the bar keeps the ingot's tin share")
	BW._clear_site(t, a, site, wid)
	t._clear_inv()
	wid = _lay(t, a, site, bar if not bar.is_empty() else _bz("copper_bar"))
	a.request_craft_choose(1, wid, "forge_copper_sheet")
	r = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
	t.check(r.get("completed", false) and ItemDefs.stack_name(r.get("output", {})) == "Bronze sheet", "and the bronze bar into bronze sheet (%s)" % r.get("reason", ""))
	BW._clear_site(t, a, site, wid)
	t.entities.remove(fid)
	t._clear_inv()


## Question 3468 (a): the sickle mould takes bronze only; the bronze sickle
## sweeps wider than the stone one, wears far slower and is whetted.
static func _sickle(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	cr["cu_kg"] = 1.0
	cr["cu_q"] = 60.0
	cr["t"] = 1150.0
	a.give(1, "copper_tongs", 1)
	var ms := Quality.make_stack("sickle_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms)
	var r := CT._click(t, a, "sickle_mould", fid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("too soft") and absf(Smelting.bath_kg(cr) - 1.0) < 0.001,
		"copper won't pour into a sickle mould (%s)" % r.get("reason", ""))
	cr["cu_kg"] = 0.9
	cr["sn_kg"] = 0.1
	r = CT._click(t, a, "sickle_mould", fid)
	var blade: Dictionary = r.get("output", {})
	t.check(r.get("action", "") == "pour" and str(blade.get("item", "")) == "cast_sickle_blade" and ItemDefs.stone_of(blade) == "bronze",
		"bronze pours into a sickle blade (%s)" % r.get("reason", ""))
	t.entities.remove(fid)
	t._clear_inv()
	BW._clear_site(t, a, site, -1)
	a.give(1, "haft", 1)
	a.give(1, "cordage", 1)
	var wid := _lay(t, a, site, blade if not blade.is_empty() else _bz("cast_sickle_blade"))
	a.request_craft_choose(1, wid, "bronze_sickle")
	r = t._work_with(wid, {"hammer": "copper_hammer", "": ToolDefs.HAND, "carve": "chert_flake"})
	r = load("res://tests/hand_join_helper.gd").haft(t, a, r, "bronze_sickle")
	var sk: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(sk.get("item", "")) == "bronze_sickle" and ColdWork.metal_part(sk).get("condition", "") == "work_hardened",
		"the blade is hammered hard and hafted into a bronze sickle (%s)" % r.get("reason", ""))
	BW._clear_site(t, a, site, wid)
	t.check(Reaping.reaps_with("bronze_sickle") and Reaping.sweep("bronze_sickle", "across") > Reaping.sweep("sickle", "across")
		and Reaping.sweep("bronze_sickle", "most") > Reaping.sweep("sickle", "most") and Reaping.sweep("bronze_sickle", "reach_m") > Reaping.sweep("sickle", "reach_m"),
		"the bronze sickle sweeps wider than the stone one")
	var stone := Quality.make_stack("sickle", 1)
	Durability.init(stone)
	if sk.is_empty():
		sk = _bz("bronze_sickle", "work_hardened")
		Durability.init(sk)
	t.check(Durability.max_of(sk) > 3 * Durability.max_of(stone), "and lasts far longer (%d vs %d)" % [Durability.max_of(sk), Durability.max_of(stone)])
	t.check(Whetting.whettable(sk), "a bronze sickle is whetted on a whetstone")
	# A wider sweep of tall grass: more blocks across than the stone sickle.
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = sk
	var wide := Reaping.across(a, 1, Vector3i(site.x, site.y, site.z)).size()
	inv["hotbar"][0] = stone
	var narrow := Reaping.across(a, 1, Vector3i(site.x, site.y, site.z)).size()
	t.check(wide > narrow, "a stroke of the bronze sickle reaches more tall grass across (%d vs %d)" % [wide + 1, narrow + 1])
	t._clear_inv()


## Question 3469 (a): the saw is cut from bronze sheet (copper sheet doesn't
## offer it) and saws raw timber into four planks with no wedge.
static func _saw(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var wid := _lay(t, a, site, Quality.make_stack("copper_sheet"))
	var e := a.entities.get_entity(wid)
	var rows := CraftChoices.entries(a, 1, e).map(func(x: Dictionary) -> String: return str(x["rid"]))
	t.check(not rows.has("bronze_saw") and not a.request_craft_choose(1, wid, "bronze_saw").get("ok", false), "a copper sheet won't make a saw")
	BW._clear_site(t, a, site, wid)
	var fid := COLD._fire(t, site)
	a.give(1, "haft", 1)
	a.give(1, "copper_rivets", 2)
	wid = _lay(t, a, site, _bz("copper_sheet", "annealed"))
	e = a.entities.get_entity(wid)
	rows = CraftChoices.entries(a, 1, e).map(func(x: Dictionary) -> String: return str(x["rid"]))
	t.check(rows.has("bronze_saw") and a.request_craft_choose(1, wid, "bronze_saw").get("ok", false), "a bronze sheet can be made into a saw")
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "hammer": "copper_hammer", "carve": "copper_knife", "": ToolDefs.HAND})
	var saw: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(saw.get("item", "")) == "bronze_saw" and a.count_item(1, "copper_rivets") == 0,
		"the sheet is cut, toothed and riveted into a bronze saw (%s)" % r.get("reason", ""))
	BW._clear_site(t, a, site, wid)
	t.entities.remove(fid)
	t._clear_inv()
	var timber := Quality.make_stack("billet", 1)
	wid = _lay(t, a, site, timber)
	var ch := a.request_craft_choose(1, wid, "saw_planks")
	t.check(ch.get("ok", false), "raw timber can be sawn into planks (%s)" % ch.get("reason", ""))
	for i in 4:
		t._hold_last("chert_flake")
		t.tick(5000)
		if a.request_swing(1, t._fire_at(wid)).get("stage_done", false):
			break   # the lines are scored
	t._hold_last("wooden_wedge")
	t.tick(5000)
	var r0: Dictionary = a.request_swing(1, t._fire_at(wid))
	t.check(not r0.get("ok", false), "only a saw saws (%s)" % r0.get("reason", ""))
	r = t._work_with(wid, {"saw": "bronze_saw", "carve": "chert_flake", "": ToolDefs.HAND})
	var out: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(out.get("item", "")) == "plank" and int(out.get("count", 0)) == 4,
		"a bronze saw cuts raw timber into 4 planks, no wedge (%s)" % r.get("reason", ""))
	BW._clear_site(t, a, site, wid)
	t._clear_inv()
