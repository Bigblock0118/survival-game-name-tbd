extends RefCounted
## Smoke checks for the smith's forge, Iron Age step 2 (asked for by Block,
## 2026-12-27; questions 99801 to 99807; docs/roadmap/iron-forge.md): the
## raised hearth built of stone blocks on a cold pit with a tuyere and a
## hood; iron worked only on an anvil beside a blown forge; the piece's heat
## by its glow (flaws struck cold, burns, back into the fire); the iron
## anvil's fewer blows; the wooden and iron fans cranked by hand; the trip
## hammer taking iron only hot from a forge beside it; and the forge and
## anvil taken back without giving more than went in. Found by itself.


static func run(t) -> void:
	print("-- The smith's forge, anvils and fans (Block, 2026-12-27)")
	var site: Vector3i = t._find_flat_site(520, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the forge")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.4))
	var fid := int(t.entities.add(Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 0.5))))
	_build(t, a, fid)
	var anvil := _anvil(t, a, site)
	_heat(t, a, fid, anvil)
	_fans(t, a, site, fid)
	_trip(t, a, site, fid)
	_take_down(t, a, fid, anvil)
	for e in a.entities.near(Vector3(site.x + 1.5, site.y + 1, site.z + 1.0), 5.0, "item"):
		a.entities.remove(int(e["id"]))
	if not a.entities.get_entity(fid).is_empty():
		a.entities.remove(fid)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## A finished stone forge, burning and blown, on a fire at block `b`, and a
## stone anvil beside it: [fire id, anvil id]. For other steps that forge
## iron (smoke_bloomery).
static func ready_forge(t, a: GameAuthority, b: Vector3i) -> Array:
	var c := Forge.cfg()
	var fe := Fires.make_fire(Vector3(b.x + 1.5, b.y + 1, b.z + 0.5))
	var laid := []
	for i in int(c["courses"]) + int(c["hood_blocks"]):
		laid.append("stone_block")
	fe["forge"] = {"courses": int(c["courses"]), "mat": "stone", "laid": laid, "tuyere": true, "hood": true}
	var fid := int(t.entities.add(fe))
	_blow(a, t.entities.get_entity(fid))
	var aid := int(t.entities.add({"type": Anvils.TYPE, "pos": Vector3(b.x + 3.25, b.y + 1, b.z + 0.25), "yaw": 0.0,
		"stack": Quality.make_stack("stone_anvil", 1), "by": 1}))
	return [fid, aid]


static func _click(t, a: GameAuthority, item: String, target: Dictionary) -> Dictionary:
	t._select(item)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	return a.request_place(1, "", target)


static func _iron(item: String, q := 55.0) -> Dictionary:
	return Quality.make_stack(item, 1, [{"material": "wrought_iron", "condition": "annealed", "q": q}])


static func _near(a: GameAuthority, p: Vector3, item: String) -> int:
	var n := 0
	for it in a.entities.near(p, 3.0, "item"):
		if str(it.get("stack", {}).get("item", "")) == item:
			n += int(it["stack"].get("count", 1))
	return n


static func _blow(a: GameAuthority, e: Dictionary) -> void:
	e["stage"] = "fuel"
	e["coal"] = 1.0
	e["burn_h"] = 6.0
	e["blast_until"] = a.clock.hours + 50.0


static func _still(e: Dictionary) -> void:
	e["stage"] = "out"
	e["coal"] = 0.0
	e.erase("blast_until")
	e.erase("hot_until")
	e.erase("fan_until")
	e.erase("heat_c")


## Iron is worked only on an anvil; copper still on stone; the new pieces
## are registered.
static func _data(t) -> void:
	for rid in ["consolidate_bloom", "forge_iron_sheet", "forge_iron_axe_head", "iron_anvil", "iron_fan"]:
		var s: Dictionary = GameData.recipe(rid)["surfaces"]
		t.check(s.has("stone_anvil") and not s.has("stone") and float(s.get("iron_anvil", 0.0)) > float(s["stone_anvil"]),
			"%s is worked only on an anvil, better on iron (question 99803)" % rid)
	var cs: Dictionary = GameData.recipe("forge_copper_sheet")["surfaces"]
	t.check(cs.has("stone") and cs.has("stone_anvil"), "copper is still forged on stone, and on an anvil too")
	t.check(Machines.ITEMS.get("fan_blower", "") == "fan" and Machines.ITEMS.get("iron_fan", "") == "fan", "the wooden and iron fans are machines")
	t.check(Systems.types().has(Anvils.TYPE), "anvils are a registered placed system")


## Question 99801 (b): stone blocks in courses round a cold pit, a tuyere,
## then a hood; one kind of block; a hot pit refuses.
static func _build(t, a: GameAuthority, fid: int) -> void:
	var c := Forge.cfg()
	var e := a.entities.get_entity(fid)
	var tgt := {"kind": "entity", "id": fid}
	t.check(Forge.wants("stone_block", e) and not Forge.wants("tuyere", e), "a cold pit takes a stone block for a forge, not a tuyere yet")
	a.give(1, "stone_block", int(c["courses"]) + int(c["hood_blocks"]))
	a.give(1, "brick_block", 1)
	e["stage"] = "embers"
	var r := _click(t, a, "stone_block", tgt)
	t.check(not r.get("ok", false) and not Forge.built(e), "no forge goes up round a hot pit")
	e["stage"] = "out"
	r = _click(t, a, "stone_block", tgt)
	t.check(r.get("action", "") == "build_forge" and Forge.courses(e) == 1, "a stone block lays the first course (%s)" % r.get("reason", ""))
	r = _click(t, a, "brick_block", tgt)
	t.check(not r.get("ok", false) and Forge.courses(e) == 1, "a stone forge isn't built on with brick")
	for i in int(c["courses"]) - 1:
		_click(t, a, "stone_block", tgt)
	t.check(Forge.walls_done(e) and not Forge.complete(e), "%d courses make the hearth" % int(c["courses"]))
	r = _click(t, a, "stone_block", tgt)
	t.check(not r.get("ok", false) and not bool(Forge.of(e).get("hood", false)), "the hood waits for the tuyere")
	a.give(1, "tuyere", 1)
	r = _click(t, a, "tuyere", tgt)
	t.check(r.get("action", "") == "set_forge_tuyere", "a fired tuyere goes through its side (%s)" % r.get("reason", ""))
	r = _click(t, a, "stone_block", tgt)
	t.check(r.get("action", "") == "build_forge" and Forge.complete(e) and a.count_item(1, "stone_block") == 0,
		"the hood of %d blocks finishes it (%s)" % [int(c["hood_blocks"]), r.get("reason", "")])
	t.check(EntityManager.aabb_of(e).size.y > 2.0, "the hood and chimney stand well above head height")
	var look := ForgeModels.node(e)
	t.check(look != null and look.mesh != null, "the hearth is drawn round the pit")
	if look != null:
		look.free()
	t.check(not Forge.blown(a, e), "a cold forge isn't blown")
	_blow(a, e)
	t.check(Forge.blown(a, e) and FireHeat.temp_c(a, e) > float(GameData.metal_cfg("iron_heat")["work_c"]),
		"burning charcoal under a blast, it is blown hot (%.0f)" % FireHeat.temp_c(a, e))
	Forge.step(e)
	t.check(Forge.of(e).has("fired"), "once it has burned it is drawn sooty")
	_still(e)
	t._clear_inv()


## Question 99803 (a): a stone anvil set down beside the forge is a surface.
static func _anvil(t, a: GameAuthority, site: Vector3i) -> int:
	for pair in [["granite_slab", "stone_anvil_granite"], ["basalt_slab", "stone_anvil_basalt"]]:
		var slab: String = pair[0]
		var rid: String = pair[1]
		t._clear_inv()
		a.give(1, slab, 1)
		var tg: Dictionary = t._top_target(site + Vector3i(3, 0, 1))
		tg["lay"] = true
		var sr := _click(t, a, slab, tg)
		var sid := int(sr.get("id", -1))
		t.check(sid >= 0 and a.request_craft_choose(1, sid, rid).get("ok", false), "a %s laid down can be pecked into a stone anvil (%s)" % [slab, sr.get("reason", "")])
		if sid >= 0:
			a.entities.remove(sid)
	t._clear_inv()
	a.give(1, "stone_anvil", 1)
	var b := site + Vector3i(3, 0, 0)
	var r := _click(t, a, "stone_anvil", t._top_target(b))
	var id := int(r.get("id", -1))
	var e := a.entities.get_entity(id)
	t.check(r.get("action", "") == "set_anvil" and Anvils.is_anvil(e) and a.count_item(1, "stone_anvil") == 0,
		"a stone anvil is set down on the ground (%s)" % r.get("reason", ""))
	if e.is_empty():
		return -1
	var spot := Workpieces.surface_at(a, {"kind": "entity", "id": id})
	t.check(str(spot.get("surface", "")) == "stone_anvil" and absf(float((spot["pos"] as Vector3).y) - float((e["pos"] as Vector3).y) - 0.45) < 0.01,
		"work lies on its face as on a stone anvil")
	return id


## Questions 99802 and 99804: iron only beside a blown forge; heating turns
## bring it toward the forge's heat; blows cool it; cold blows add flaws;
## an empty hand puts it back in the fire; the finished piece pays for flaws.
static func _heat(t, a: GameAuthority, fid: int, anvil: int) -> void:
	if anvil < 0:
		return
	var fe := a.entities.get_entity(fid)
	t._clear_inv()
	a.give_stack(1, _iron("copper_bar", 60.0))
	var r := _click(t, a, "copper_bar", {"kind": "entity", "id": anvil, "lay": true})
	var wid := int(r.get("id", -1))
	t.check(wid >= 0 and str(a.entities.get_entity(wid).get("surface", "")) == "stone_anvil", "an iron bar is laid on the anvil (%s)" % r.get("reason", ""))
	if wid < 0:
		return
	t.check(a.request_craft_choose(1, wid, "forge_iron_sheet").get("ok", false), "an iron bar on the anvil can be forged into sheet")
	var w := a.entities.get_entity(wid)
	t._hold_last(ToolDefs.HAND)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	r = a.request_swing(1, t._fire_at(wid))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("blower"), "an unblown forge won't heat iron (%s)" % r.get("reason", ""))
	_blow(a, fe)
	var hc := GameData.metal_cfg("iron_heat")
	for i in 3:
		t.tick(5000)
		r = a.request_swing(1, t._fire_at(wid))
	var hot := IronHeat.now_c(a, w)
	t.check(int(w.get("stage", 0)) == 1 and hot > float(hc["work_c"]) and hot < FireHeat.temp_c(a, fe),
		"three turns in the fire bring it to a working heat (%.0f)" % hot)
	var glow := IronGlow.step_of(IronHeat.glow(w))
	t.check(glow >= 3, "it is drawn glowing (step %d)" % glow)
	t._hold_last("copper_hammer")
	t.tick(5000)
	r = a.request_swing(1, t._fire_at(wid))
	t.check(r.get("ok", false) and IronHeat.now_c(a, w) < hot and int(w.get("cold_flaws", 0)) == 0, "a blow cools it, struck hot no flaw")
	w["heat"] = 600.0
	w["heat_at"] = a.clock.hours
	t.tick(5000)
	var hits := int(w["hits"])
	r = a.request_swing(1, t._fire_at(wid))
	t.check(int(w.get("cold_flaws", 0)) >= 1 and int(w["hits"]) > hits, "struck too cold, a blow adds a flaw")
	t._hold_last(ToolDefs.HAND)
	t.tick(5000)
	hits = int(w["hits"])
	r = a.request_swing(1, t._fire_at(wid))
	t.check(r.get("action", "") == "reheat" and int(w["hits"]) == hits and IronHeat.now_c(a, w) > 600.0,
		"an empty hand puts it back in the fire, with no progress (%.0f)" % IronHeat.now_c(a, w))
	w["heat"] = 1250.0
	var turns := 0
	while int(w.get("burnt", 0)) == 0 and turns < 6:
		IronHeat.heat_turn(a, w)
		turns += 1
	t.check(int(w.get("burnt", 0)) >= 1, "left in a fierce fire it burns (after %d more turns)" % turns)
	w["heat"] = 1200.0
	w["burnt"] = 0
	w["cold_flaws"] = 3
	var clean := Crafting.output_stack(w, {}, "copper_hammer", 50.0, a.craft_mods(1), a.skill_level(1, "hammer"))
	var q0 := float(clean["q"])
	IronHeat.after_finish(a, 1, w, clean)
	t.check(absf(float(clean["q"]) - (q0 - 3.0 * float(hc["flaw_q"]))) < 0.01, "each flaw costs the finished piece quality (%.1f to %.1f)" % [q0, float(clean["q"])])
	w["cold_flaws"] = 0
	r = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
	t.check(r.get("completed", false) and ItemDefs.stack_name(r.get("output", {})) == "Iron sheet", "the bar is forged into an iron sheet (%s)" % r.get("reason", ""))
	t.check(Anvils.extra_blows({"surface": "iron_anvil"}, {"tool": "forge"}) == int(hc["iron_anvil_blows"]) and Anvils.extra_blows({"surface": "stone_anvil"}, {"tool": "forge"}) == 0,
		"the iron anvil takes fewer blows than stone")
	t._clear_inv()
	a.give_stack(1, _iron("copper_bar"))
	var ground: Vector3i = Vector3i(floori((fe["pos"] as Vector3).x) - 3, floori((fe["pos"] as Vector3).y) - 1, floori((fe["pos"] as Vector3).z))
	var was := a.world.get_block(ground.x, ground.y, ground.z)
	a.world.set_block(ground.x, ground.y, ground.z, VoxelDefs.GRANITE)
	var tg: Dictionary = t._top_target(ground)
	tg["lay"] = true
	r = _click(t, a, "copper_bar", tg)
	var gid := int(r.get("id", -1))
	t.check(gid >= 0 and not a.request_craft_choose(1, gid, "forge_iron_sheet").get("ok", false), "iron isn't forged on bare stone any more")
	if gid >= 0 and not a.entities.get_entity(gid).is_empty():
		a.entities.remove(gid)
	a.world.set_block(ground.x, ground.y, ground.z, was)
	for it in a.entities.near(fe["pos"], 5.0, "item"):
		a.entities.remove(int(it["id"]))
	_still(fe)
	t._clear_inv()


## Question 99805 (b): the wooden fan set with its spout to the forge, cranked
## by holding E, keeps it blasting as hot as pot bellows; the iron fan hotter.
static func _fans(t, a: GameAuthority, site: Vector3i, fid: int) -> void:
	var fe := a.entities.get_entity(fid)
	fe["stage"] = "fuel"
	fe["coal"] = 1.0
	fe["burn_h"] = 6.0
	var heats := {}
	for item in ["fan_blower", "iron_fan"]:
		t._clear_inv()
		a.give(1, item, 1)
		var r := _click(t, a, item, t._top_target(site))
		var id := int(r.get("id", -1))
		var e := a.entities.get_entity(id)
		t.check(r.get("action", "") == "set_machine" and str(e.get("kind", "")) == "fan", "the %s is set down with its spout to the forge (%s)" % [item, r.get("reason", "")])
		if e.is_empty():
			continue
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		r = a.request_hold_e(1, {"kind": "entity", "id": id})
		t.check(r.get("action", "") == "crank_fan" and Forge.blown(a, fe) and PotBellows.hot(a, fe),
			"holding E cranks the %s: the forge blows as hot as under pot bellows (%s)" % [item, r.get("reason", "")])
		t.check(not TakeUp.holds(e), "while a fire burns in front of it, hold E cranks rather than picks it up")
		heats[item] = FireHeat.temp_c(a, fe)
		_still(fe)
		fe["stage"] = "fuel"
		fe["coal"] = 1.0
		e["lit"] = false
		a.entities.remove(id)
	t.check(float(heats.get("iron_fan", 0.0)) > float(heats.get("fan_blower", 0.0)), "the iron fan blows hotter than the wooden one (%s)" % str(heats))
	_still(fe)
	t._clear_inv()


## Question 99807 (a): the trip hammer takes iron only hot from a blown
## forge beside it, and draws a bloom into an iron bar.
static func _trip(t, a: GameAuthority, site: Vector3i, fid: int) -> void:
	var fe := a.entities.get_entity(fid)
	var pos := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	var id := int(a.entities.add({"type": "machine", "kind": "trip_hammer", "pos": pos, "yaw": 0.0, "load": {}, "mid": {}, "work": 0.0, "done": [], "w": 0.0,
		"axis": "x", "stack": Quality.make_stack("trip_hammer", 1)}))
	var e := a.entities.get_entity(id)
	t._clear_inv()
	a.give_stack(1, _iron("copper_bar"))
	t._select("copper_bar")
	var r := Machines.add(a, 1, id, e, Inventory.selected_addr(a.inventory(1)))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("hot"), "cold iron isn't taken by the trip hammer (%s)" % r.get("reason", ""))
	_blow(a, fe)
	r = Machines.add(a, 1, id, e, Inventory.selected_addr(a.inventory(1)))
	t.check(r.get("ok", false) and Machines.loaded(e) == 1, "beside a blown forge it takes the iron bar (%s)" % r.get("reason", ""))
	var bar := Machines.drawn(Quality.make_stack("iron_bloom", 1, [{"material": "wrought_iron", "condition": "cast", "q": 50.0}]), "copper_bar")
	t.check(Machines.accepts("trip_hammer", "iron_bloom") and ItemDefs.stack_name(bar) == "Iron bar" and str(ColdWork.metal_part(bar).get("condition", "")) == "annealed",
		"it beats a bloom into an iron bar, drawn hot (%s)" % ItemDefs.stack_name(bar))
	a.entities.remove(id)
	_still(fe)
	t._clear_inv()


## Taking down: the forge gives back exactly its blocks and tuyere; the
## anvil comes up only with no work on it (no free items, Kyle's rule).
static func _take_down(t, a: GameAuthority, fid: int, anvil: int) -> void:
	var c := Forge.cfg()
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	_still(e)
	e["lay"] = []
	e["tinder"] = {}
	t.check(TakeUp.holds(e), "hold E takes a forge down")
	var r := Forge.take_down(a, 1, fid, e)
	var p: Vector3 = e["pos"]
	t.check(r.get("ok", false) and not Forge.built(e) and a.count_item(1, "stone_block") + _near(a, p, "stone_block") == int(c["courses"]) + int(c["hood_blocks"])
		and a.count_item(1, "tuyere") + _near(a, p, "tuyere") == 1, "taken down, it gives back exactly its blocks and tuyere")
	var ae := a.entities.get_entity(anvil)
	if ae.is_empty():
		return
	a.give_stack(1, _iron("copper_bar"))
	var wr := _click(t, a, "copper_bar", {"kind": "entity", "id": anvil, "lay": true})
	r = Anvils.take(a, 1, anvil, ae)
	t.check(not r.get("ok", false), "an anvil with work on it isn't picked up")
	if int(wr.get("id", -1)) >= 0:
		a.entities.remove(int(wr["id"]))
	t._clear_inv()
	r = Anvils.take(a, 1, anvil, ae)
	t.check(r.get("ok", false) and a.count_item(1, "stone_anvil") == 1 and a.entities.get_entity(anvil).is_empty(), "the anvil is picked up whole")
	t._clear_inv()
