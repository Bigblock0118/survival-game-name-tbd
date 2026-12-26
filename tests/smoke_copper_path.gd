extends RefCounted
## End-to-end check of the copper path (playtest readiness, asked for by
## Block, 2026-12-18): the steps a player takes from ore to a hafted copper
## axe, each through the same requests the game makes, with game time passed
## through the authority so the real fire, charcoal mound, pit firing and
## crucible all run as they do in play. The single systems have their own
## smoke files; this one checks that they join up: what one step makes is
## what the next one takes, and a real charcoal fire fed by hand melts a
## lot of copper. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Copper path end to end: ore, charcoal, crucible, mould, smelt, pour, haft")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the copper path")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours: float = a.clock.hours
	a.survival_frozen = true
	t._clear_inv()
	var w: VoxelWorld = t.world
	var anvil := site + Vector3i(0, 0, 0)
	var was := w.get_block(anvil.x, anvil.y, anvil.z)
	w.set_block(anvil.x, anvil.y, anvil.z, BlockRegistry.id("granite"))
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_find_ore(t, w)
	var ore := _ore(t, a, w, site)
	var charcoal := _charcoal(t, a, site)
	_grog(t, a, site)
	var pit := _crucible_and_mould(t, a, site)
	if not pit.is_empty():
		var cast := _smelt_and_pour(t, a, site, ore, charcoal, pit)
		if not cast.is_empty():
			_haft(t, a, site, cast)
	w.set_block(anvil.x, anvil.y, anvil.z, was)
	t._clear_inv()
	a.clock.hours = saved_hours
	a.survived_until = saved_hours
	a.update_player_position(1, saved_pos)


static func _pass(t, a: GameAuthority, h: float) -> void:
	# In game-minute steps, as play does, so fires burn through the time.
	var n := int(ceil(h / 0.25))
	for i in n:
		a.clock.hours += h / n
		a.survive_now()


## Where a new player finds copper ore: the nearest column with ore within
## a few blocks of the ground, from where the game looks for a spawn.
static func _find_ore(t, w: VoxelWorld) -> void:
	var gen: WorldGenerator = w.gen
	var ore := BlockRegistry.id("copper_ore")
	var from := Vector2(108, 128)
	var best := INF
	var cols := 0
	for z in range(2, w.size_blocks.z - 2, 4):
		for x in range(2, w.size_blocks.x - 2, 4):
			var h := w.gen_height(x, z)
			for y in range(h - 6, h + 1):
				if gen.gen_block(x, y, z) == ore:
					cols += 1
					best = minf(best, from.distance_to(Vector2(x, z)))
					break
	t.check(cols > 0, "copper ore lies within %d blocks of the ground in %d sampled columns; the nearest is %.0f m from the start" % [6, cols, best])


## Copper ore broken out with an antler pick, scooped, crushed with a maul and
## washed in the pan: what goes into the crucible.
static func _ore(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> Dictionary:
	t._clear_inv()
	var b := site + Vector3i(3, 1, 0)
	var ore_id := BlockRegistry.id("copper_ore")
	w.set_block(b.x, b.y, b.z, ore_id)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.0))
	var got := 0
	for cy in [1, 0]:
		for cz in [1, 0]:
			for cx in [0, 1]:
				var mc := b * 2 + Vector3i(cx, cy, cz)
				for k in 40:
					var r: Dictionary = t._swing("antler_pick", {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 0, 1)})
					if VoxelDefs.is_loose(w.get_micro(mc.x, mc.y, mc.z)) or not r.get("ok", false):
						break
				t._clear_inv()
				t.tick(5000)
				t._scoop(mc)   # hold E: gather the loose rubble by hand
				got += a.count_item(1, "copper_ore")
				for e in a.entities.near(Vector3(b) + Vector3(0.5, 0.5, 0.5), 3.0, "item"):
					if str(e.get("item", "")) == "copper_ore":
						got += int(e.get("count", 1))
						a.entities.remove(int(e["id"]))
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	a.settle_all()
	t.check(got >= 4, "an antler pick breaks a block of copper ore into rubble, scooped by hand as ore (%d ore)" % got)
	# Crush 4 ore with the maul: 3 crushed, 1 picked.
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	load("res://tests/smoke_pounding.gd").crush_all(t, site, "copper_ore", 4)   # a crushing stone (Q1485)
	t.check(a.count_item(1, "crushed_ore") == 3 and a.count_item(1, "picked_ore") == 1,
		"4 ore crushed with the maul on a crushing stone: 3 crushed, 1 picked")
	# Wash the crushed ore in the pan.
	var wc := (site + Vector3i(1, 1, 1)) * 2
	t.world.set_micro(wc.x, wc.y, wc.z, VoxelDefs.WATER)
	a.give(1, Panning.ITEM, 1)
	t._select(Panning.ITEM)
	for k in int(Panning.cfg()["swirls"]) * 3:
		a.request_place(1, "", {"kind": "water", "micro": wc})
	t.world.set_micro(wc.x, wc.y, wc.z, VoxelDefs.AIR)
	var grains := a.count_item(1, "malachite_grains")
	t.check(a.count_item(1, "crushed_ore") == 0 and grains >= 3, "3 panfuls wash the crushed ore into malachite grains (%d)" % grains)
	var cu := grains * float(Smelting.cfg()["charge"]["malachite_grains"]) + float(Smelting.cfg()["charge"]["picked_ore"])
	print("    copper from 4 ore: %.3f kg (%d grains + 1 picked); a lot is %.1f kg, so about %d ore per tool" % [cu, grains, Smelting.lot_kg(), ceili(4.0 * Smelting.lot_kg() / maxf(cu, 0.001))])
	var gq := -1.0
	var pq := -1.0
	for pair in Inventory.stacks(a.inventory(1)):
		var st: Dictionary = pair[1]
		if str(st["item"]) == "malachite_grains":
			gq = float(st.get("q", -1.0))
		elif str(st["item"]) == "picked_ore":
			pq = float(st.get("q", -1.0))
	print("    quality: washed grains %.0f, picked ore %.0f" % [gq, pq])
	return {"grains": grains, "picked": 1, "cu_per_4": cu, "grains_q": gq, "picked_q": pq}


## A woodpile of seasoned oak firewood charred under earth.
static func _charcoal(t, a: GameAuthority, site: Vector3i) -> int:
	t._clear_inv()
	var at := site + Vector3i(-3, 0, 0)
	t._stand(Vector3(at.x + 0.5, at.y + 1, at.z + 1.5))
	var oak := Gathering.stack_of("firewood", "oak", "seasoned")
	oak["count"] = 12
	a.give_stack(1, oak.duplicate(true))
	a.give_stack(1, oak.duplicate(true))
	t._select("firewood")
	var pid: int = a.request_place(1, "", t._top_target(at)).get("id", -1)
	for k in 23:
		a.request_place(1, "", {"kind": "entity", "id": pid})
	var pile := a.entities.get_entity(pid)
	var need := Charcoal.cover_need(a, pile)
	a.give(1, "dirt", need)
	t._select("dirt")
	for k in need:
		a.request_place(1, "", {"kind": "entity", "id": pid})
	var ember := Quality.make_stack("smouldering_amadou", 1)
	ember["ember_until"] = a.clock.hours + 3.0
	a.give_stack(1, ember)
	t._select("smouldering_amadou")
	a.request_place(1, "", {"kind": "entity", "id": pid})
	var hrs := float(pile.get("char_h", 0.0))
	a.cure_now()
	a.clock.hours += hrs + float(Charcoal.cfg()["cool_h"]) + 0.5
	a.survived_until = a.clock.hours
	a.cure_now()
	t._clear_inv()
	a.request_interact(1, {"kind": "entity", "id": pid})
	var n := a.count_item(1, "charcoal")
	t.check(n > 0, "24 seasoned oak firewood under %d loads of earth char in %.0f game hours into %d charcoal" % [need, hrs, n])
	return n


## Grog from a sound fired pot broken up on a stone (Block, 2026-12-18).
static func _grog(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	a.give(1, "clay_pot", 1)
	t._select("clay_pot")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var ch := a.request_craft_choose(1, wid, "break_clay_pot")
	var r: Dictionary = t._work_with(wid, {"crush": "hammerstone"})
	t.tick(100)
	_pick_up(a, site, "potsherd")
	t.check(ch.get("ok", false) and r.get("completed", false) and a.count_item(1, "potsherd") == 3,
		"a sound fired pot knocked apart with a hammerstone gives 3 potsherds for grog (%s %s)" % [ch.get("reason", ""), r.get("reason", "")])


## Fireclay kneaded, a crucible coiled, a clay axe mould shaped, both dried and
## pit-fired in a real wood fire.
static func _crucible_and_mould(t, a: GameAuthority, site: Vector3i) -> Dictionary:
	t._clear_inv()
	a.give(1, "clay", 3)
	a.give(1, "grog", 1)
	t._select("clay")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "fireclay")
	var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND})
	t.tick(100)
	_pick_up(a, site, "fireclay")
	t.check(r.get("completed", false) and a.count_item(1, "fireclay") == 2, "2 clay and 1 grog knead into 2 fireclay")
	# Coil the crucible.
	t._select("fireclay")
	wid = int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "unfired_crucible")
	var e: Dictionary = a.entities.get_entity(wid)
	var rc := GameData.recipe("unfired_crucible")
	var res := {}
	for k in Coiling.total(rc):
		t.tick(5000)
		res = a.request_craft_weave(1, wid, _cell(e, k, Coiling.target_half(rc, k)), true)
		if k > 0 and not res.get("completed", false):
			t.tick(5000)
			res = a.request_craft_weave(1, wid, _cell(e, k, 1), false)
	_pick_up(a, site, "unfired_crucible")
	t.check(a.count_item(1, "unfired_crucible") == 1, "a crucible coils from a lump of fireclay")
	# The clay axe mould.
	t._select("clay")
	wid = int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "unfired_axe_mould")
	r = t._work_with(wid, {"": ToolDefs.HAND, "carve": "chert_flake"})
	_pick_up(a, site, "unfired_axe_mould")
	t.check(a.count_item(1, "unfired_axe_mould") == 1, "clay shapes into an unfired axe mould (%s)" % r.get("reason", ""))
	# Dry both, carried, over game time.
	var dry_h := maxf(float(Pottery.gdef("unfired_crucible").get("dry_h", 24.0)), float(Pottery.gdef("unfired_axe_mould").get("dry_h", 24.0)))
	a.cure_now()
	a.clock.hours += dry_h + 1.0
	a.survived_until = a.clock.hours
	a.cure_now()
	var dry_ok := true
	for pair in Inventory.stacks(a.inventory(1)):
		var st: Dictionary = pair[1]
		if str(st["item"]) in ["unfired_crucible", "unfired_axe_mould"]:
			dry_ok = dry_ok and float(st.get("dry", 0.0)) >= 1.0
	t.check(dry_ok, "carried for %.0f game hours they dry" % dry_h)
	# A bare pit; set them in, pack with grass, lay and light a wood fire.
	var at := site + Vector3i(-1, 0, 3)
	var fid := _lay_fire(t, a, at)
	var f := a.entities.get_entity(fid)
	for it in ["unfired_crucible", "unfired_axe_mould"]:
		t._select(it)
		var pr := a.request_place(1, "", {"kind": "entity", "id": fid})
		t.check(pr.get("action", "") == "set_firing", "the dry %s is set in the bare pit (%s)" % [it, pr.get("reason", "")])
	a.give(1, "cut_grass", 2)
	t._select("cut_grass")
	a.request_place(1, "", {"kind": "entity", "id": fid})
	a.request_place(1, "", {"kind": "entity", "id": fid})
	_light(t, a, fid, 3)
	var hours := 0.0
	while hours < 24.0 and str(f["stage"]) != "out":   # 3 oak timber burn about 13 game hours since question 2300, then 3 h of embers
		_pass(t, a, 0.25)
		hours += 0.25
	_pass(t, a, float(Pottery.cfg()["cool_hours"]) + 0.2)
	t._clear_inv()
	for k in 4:
		a.request_interact(1, {"kind": "entity", "id": fid})
	var cru := a.count_item(1, "crucible")
	var mould := a.count_item(1, "axe_mould")
	var sherds := a.count_item(1, "potsherd")
	t.check(cru + mould + sherds > 0, "a wood fire over the pit fires them (%.1f h burning): crucible %d, axe mould %d, sherds %d" % [hours, cru, mould, sherds])
	var out := {}
	for pair in Inventory.stacks(a.inventory(1)):
		var st: Dictionary = pair[1]
		if str(st["item"]) in ["crucible", "axe_mould"]:
			out[str(st["item"])] = st.duplicate(true)
	a.entities.remove(fid)
	if out.has("axe_mould"):
		var md: Dictionary = out["axe_mould"]
		t.check(int(md.get("dur", 0)) > 0, "the pit-fired clay mould comes out with its wear to spend on pours")
	# Whatever cracked (a fair chance for an untempered clay mould), carry on
	# with a fresh one so the rest of the path runs.
	for it in ["crucible", "axe_mould"]:
		if not out.has(it):
			print("    the %s cracked in this firing; carrying on with a fresh one" % it)
			var st := Quality.make_stack(it)
			Durability.init(st)
			out[it] = st
	return out


## A bare fire pit to set greenware in or build a fire on.
static func _lay_fire(t, a: GameAuthority, at: Vector3i) -> int:
	t._stand(Vector3(at.x + 0.5, at.y + 1, at.z + 1.8))
	var f := Fires.make_fire(Vector3(at.x + 0.5, at.y + 1, at.z + 0.5))
	f["stage"] = "out"
	return a.entities.add(f, true)


## Lay tinder, three dry sticks and `billets` seasoned oak on the pit and
## light it with a fire drill.
static func _light(t, a: GameAuthority, fid: int, billets: int) -> void:
	a.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "retted"))
	t._select("tinder_bundle")
	a.request_place(1, "", {"kind": "entity", "id": fid})
	t._give_raw("stick", "birch", "deadwood", 3)
	t._select("stick")
	for i in 3:
		a.request_place(1, "", {"kind": "entity", "id": fid})
	if billets > 0:
		t._give_raw("billet", "oak", "seasoned", billets)
		t._select("billet")
		for i in billets:
			a.request_place(1, "", {"kind": "entity", "id": fid})
	var drill := Quality.make_stack("fire_drill")
	drill["q"] = 50.0
	Durability.init(drill)
	var inv := a.inventory(1)
	inv["hotbar"][Inventory.hotbar_size(inv) - 1] = drill
	inv["sel"] = Inventory.hotbar_size(inv) - 1
	var f := a.entities.get_entity(fid)
	for i in Fires.strokes_needed(f, "fire_drill", 50.0) + 2:
		t.tick(5000)
		a.request_swing(1, {"kind": "entity", "id": fid})
		if str(f["stage"]) != "laid":
			break
	t.check(str(f["stage"]) in Fires.BURNING, "the fire is lit (%s)" % f["stage"])


## Smelt picked ore, grains and nuggets in a fire fed only charcoal by hand,
## then pour into the axe mould. Counts the charcoal it takes.
static func _smelt_and_pour(t, a: GameAuthority, site: Vector3i, ore: Dictionary, charcoal: int, pit: Dictionary) -> Dictionary:
	t._clear_inv()
	var at := site + Vector3i(2, 0, 3)
	var fid := _lay_fire(t, a, at)
	var f := a.entities.get_entity(fid)
	_light(t, a, fid, 0)
	_pass(t, a, float(GameData.fire_cfg()["catch_minutes"]) / 60.0 * 1.6)
	var supply := 400
	a.give(1, "charcoal", 32)
	var used := 0
	t._select("charcoal")
	var r := a.request_place(1, "", {"kind": "entity", "id": fid})
	used += 32 - a.count_item(1, "charcoal")
	t.check(r.get("ok", false) and str(f["stage"]) in Fires.BURNING, "charcoal catches on the kindling (%s, %s)" % [r.get("reason", ""), f["stage"]])
	a.give_stack(1, pit["crucible"])
	t._select("crucible")
	r = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "set_crucible", "the fired crucible beds down in the fire (%s)" % r.get("reason", ""))
	var cr := Smelting.crucible_of(f)
	cr["tried"] = true   # the first-heat crack roll is checked in smoke_smelting
	# Charge 0.5 kg: 1 picked ore, the grains washed, and grains/picked ore as
	# from about as many more ore lumps as that takes.
	var per4 := float(ore.get("cu_per_4", 0.1))
	var lots := ceili(Smelting.lot_kg() / maxf(per4, 0.01))
	for it in [["picked_ore", lots, "picked_q"], ["malachite_grains", int(ore.get("grains", 9)) * lots, "grains_q"]]:
		var cst := Quality.make_stack(str(it[0]), int(it[1]))
		if float(ore.get(it[2], -1.0)) >= 0.0:
			cst["q"] = float(ore[it[2]])   # as good as the ore the path itself washed
		a.give_stack(1, cst)
	for it in ["picked_ore", "malachite_grains"]:
		t._select(it)
		while a.count_item(1, it) > 0:
			if not a.request_place(1, "", {"kind": "entity", "id": fid}).get("ok", false):
				break
	t.check(Smelting.charge_kg(cr) >= Smelting.lot_kg() - 0.0001, "the ore from %d lumps of copper ore charges the crucible with %s of copper" % [lots * 4, Units.mass(Smelting.charge_kg(cr))])
	# Keep it fed: a handful whenever less than a quarter hour is left burning.
	var hours := 0.0
	var min_burn := 99.0
	var gaps := 0
	a.give(1, "charcoal", supply)
	while hours < 12.0 and float(cr.get("cu_kg", 0.0)) < Smelting.lot_kg():
		if float(f["burn_h"]) < 0.25:
			t._select("charcoal")
			var before := a.count_item(1, "charcoal")
			a.request_place(1, "", {"kind": "entity", "id": fid})
			used += before - a.count_item(1, "charcoal")
		_pass(t, a, 0.1)
		hours += 0.1
		if not str(f["stage"]) in Fires.BURNING:
			gaps += 1
		min_burn = minf(min_burn, float(f["burn_h"]))
	var molten := float(cr.get("cu_kg", 0.0)) >= Smelting.lot_kg()
	t.check(molten, "fed charcoal by the handful, the crucible melts a lot in %.1f game hours (%d charcoal, fire share %.2f, %s)" % [hours, used, float(f.get("coal", 0.0)), Smelting.glow(float(cr["t"]))])
	print("    smelting one 0.5 kg lot took %.1f game hours (%.0f real minutes) and %d charcoal (a mound of 24 oak firewood gave %d); right-clicks of charcoal: %d" % [hours, hours * 2.0, used, charcoal, used / int(GameData.fire_cfg().get("charcoal_handful", 6))])
	t.check(gaps == 0, "the charcoal fire never died back while fed (%d gaps)" % gaps)
	t.check(used <= 2 * charcoal, "a lot takes no more charcoal than two mounds give (Block, 2026-12-18: %d charcoal, a mound gives %d)" % [used, charcoal])
	t.check(int(GameData.item("charcoal")["stack"]) * 2 >= used, "that much charcoal fits in two pack slots (stacks of %d)" % int(GameData.item("charcoal")["stack"]))
	if not molten:
		a.entities.remove(fid)
		return {}
	t._clear_inv()   # the spare charcoal fills the pack; make room for the casting
	# Pour, with wooden tongs carried to lift the crucible (Block, question 657).
	var tongs := Quality.make_stack("tongs")
	Durability.init(tongs)
	a.give_stack(1, tongs)
	# Skim the ore's dross off with a stick first (question 4411).
	a.give(1, "stick", 1)
	t._select("stick")
	t.tick(5000)
	var sk := a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(sk.get("action", "") == "skim" and MeltControl.dross_share(cr) == 0.0, "the copper smelted from ore is skimmed clean with a stick (%s)" % sk.get("reason", ""))
	var hq := MeltControl.heat_q(MeltControl.over_c(cr))   # a plain charcoal fire pours it only a little over the melt
	a.give_stack(1, pit["axe_mould"])
	t._select("axe_mould")
	r = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "pour" and a.count_item(1, "cast_axe_head") == 1, "pouring into the axe mould casts an axe head (%s)" % str(r))
	var cast := {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "cast_axe_head":
			cast = (pair[1] as Dictionary).duplicate(true)
	t.check(Smelting.charge_q({"item": "malachite_grains", "q": Quality.NONE}) == 50.0 and float(cast.get("q", 0.0)) >= (minf(50.0, float(pit["axe_mould"].get("q", 50.0))) - 0.5) * hq,
		"raw ore counts as middling copper, so the casting lies between it and the mould (copper %.0f, mould %.0f, cast %.0f)" % [float(cr.get("cu_q", -1.0)), float(pit["axe_mould"].get("q", -1.0)), float(cast.get("q", -1.0))])
	a.entities.remove(fid)
	return cast


## Hammer, grind and haft the cast head into a copper axe, then fell with it.
static func _haft(t, a: GameAuthority, site: Vector3i, cast: Dictionary) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	a.give_stack(1, cast)
	a.give(1, "haft", 1)
	a.give(1, "cordage", 1)
	a.give(1, "hammerstone", 1)
	a.give(1, "chert_flake", 1)
	t._select("cast_axe_head")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	var ch := a.request_craft_choose(1, wid, "copper_axe")
	t.check(ch.get("ok", false), "the cast head laid on stone takes the copper axe recipe (%s)" % ch.get("reason", ""))
	var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND, "hammer": "hammerstone", "carve": "chert_flake"})
	r = load("res://tests/hand_join_helper.gd").haft(t, a, r, "copper_axe")
	t.tick(100)
	_pick_up(a, site, "copper_axe")
	t.check(r.get("completed", false) and a.count_item(1, "copper_axe") == 1, "hammered, ground and hafted, it makes a copper flat axe (%s)" % r.get("reason", ""))
	var axe := {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "copper_axe":
			axe = pair[1]
	print("    the copper axe comes out at quality %.0f" % float(axe.get("q", -1.0)))
	t.check(ToolDefs.can_chop("copper_axe") and BlockTextures.icon("copper_axe") != null, "the copper axe chops and has an icon")
	var cs: Dictionary = ToolDefs.tool_data("copper_axe").get("chop", {})
	var ss: Dictionary = ToolDefs.tool_data("hafted_stone_axe").get("chop", {})
	t.check(float(cs.get("swing", 9.0)) <= float(ss.get("swing", 0.0)), "it chops at least as fast as a hafted stone axe (%.2f vs %.2f s a swing)" % [float(cs.get("swing", 9.0)), float(ss.get("swing", 0.0))])


static func _pick_up(a: GameAuthority, site: Vector3i, item: String) -> void:
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		if e.get("item", "") == item:
			a.give_stack(1, GameAuthority.entity_stack(e))
			a.entities.remove(int(e["id"]))


## Grid index of coil k (0 = base), half-width `half` on the right side.
static func _cell(e: Dictionary, k: int, half: int) -> int:
	var wd := int(e["w"])
	return Coiling.row_of(e, k) * wd + wd / 2 + half - 1
