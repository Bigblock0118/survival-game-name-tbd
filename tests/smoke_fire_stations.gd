extends RefCounted
## Smoke checks for what stands round a fire pit (FireStations; the second
## group of fixes from Gemini's review, Block, 2026-12-28): a wooden spade never
## fills in a pit with a station or anything else in it, no station goes up
## round another or round a full pit, a cracked core doesn't jam the pit or the
## kiln, and iron too small for a bloom or ore left in a cold bloomery comes
## back. Found by itself (`static func run(t)`).


static func run(t) -> void:
	print("-- What stands round a fire pit (from Gemini's review)")
	var site: Vector3i = t._find_flat_site(430, 280)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the fire stations")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.4))
	var at := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	_fill(t, a, at)
	_build_round(t, a, at)
	_cracked_core(t, a, at)
	_coke(t)
	_small_bloom(t, a, at)
	_ore_back(t, a, at)
	_shaft_breaks(t, a, at)
	_sweep(a, at)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _sweep(a: GameAuthority, at: Vector3) -> void:
	for kind in ["item", "fire"]:
		for e in a.entities.near(at, 3.0, kind):
			a.entities.remove(int(e["id"]))


static func _pit(a: GameAuthority, at: Vector3, with := {}) -> int:
	_sweep(a, at)
	var e := Fires.make_fire(at)
	e.merge(with.duplicate(true), true)
	return a.entities.add(e, true)


## The stations as they are kept on a fire, finished.
static func _stations() -> Dictionary:
	return {
		"kiln": {"kiln": {"bricks": int(Kiln.cfg()["bricks"]), "seal": int(Kiln.cfg()["seal"]), "chamber": [], "fired_n": 0}},
		"oven": {"oven": {"cob": int(Oven.cfg()["cob"]), "dry": 1.0, "loaves": [], "heat": 0.0}},
		"bloomery": {"bloomery": _bloomery()},
		"forge": {"forge": {"courses": int(Forge.cfg()["courses"]), "mat": "stone", "tuyere": true, "hood": true, "laid": []}},
	}


static func _bloomery() -> Dictionary:
	return {"courses": int(Bloomery.cfg()["courses"]), "tuyere": true, "air": 1, "open": false, "charge": [], "bloom": 0.0, "bloom_q": 50.0,
		"t": 20.0, "blow": 0.0, "smelts": 0, "laid": 12, "baked": true, "wet_until": 0.0}


## Things that lie in a pit with no station.
static func _contents() -> Dictionary:
	return {
		"a furnace lining": {"furnace": {"st": Quality.make_stack("furnace_lining", 1)}},
		"a crucible": {"crucible": {"st": Quality.make_stack("crucible", 1), "charge": [], "cu_kg": 0.4, "cu_q": 50.0, "pool": 0.0, "pool_q": 50.0, "t": 20.0, "set_h": 0.0}},
		"a pot": {"pot": {"stack": Quality.make_stack("clay_pot", 1), "heat_h": 0.0, "food": []}},
		"pots to fire": {"firing": [{"stack": Quality.make_stack("unfired_pot", 1), "heat_h": 0.0, "cool_h": 0.0, "packed": false, "fired": ""}]},
		"ore to roast": {"roast": [{"item": "hematite_ore", "h": 0.0}]},
	}


static func _swing(a: GameAuthority, fid: int) -> Dictionary:
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	return a.request_dig(1, {"kind": "entity", "id": fid}, false)


static func _fill(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = Quality.make_stack("wooden_spade", 1)
	t._select("wooden_spade")
	var all := _stations()
	all.merge(_contents())
	var lost := []
	var unsaid := []
	for what in all:
		var fid := _pit(a, at, all[what])
		if Fires.clear_refusal(a.entities.get_entity(fid)) == "":
			unsaid.append(what)
		var r := Fires.clear_ash(a, 1, fid, a.entities.get_entity(fid), "wooden_spade", 50.0)
		if r.get("ok", false) or a.entities.get_entity(fid).is_empty():
			lost.append(what)
	t.check(lost.is_empty(), "a wooden spade never fills in a pit with something round it or in it (%s)" % str(lost))
	t.check(unsaid.is_empty(), "and the box under the crosshair can say why (%s)" % str(unsaid))
	# Ash still comes out of a pit with a station round it.
	var kid := _pit(a, at, _stations()["bloomery"])
	a.entities.get_entity(kid)["ash"] = 1.0
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var s := Fires.clear_ash(a, 1, kid, a.entities.get_entity(kid), "wooden_spade", 50.0)
	t.check(s.get("ok", false) and Fires.ash_kg(a.entities.get_entity(kid)) < 1.0 and Bloomery.built(a.entities.get_entity(kid)),
		"ash can still be scooped out of a bloomery's hearth (%s)" % str(s.get("reason", "")))
	var bare := _pit(a, at)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var b := Fires.clear_ash(a, 1, bare, a.entities.get_entity(bare), "wooden_spade", 50.0)
	t.check(b.get("action", "") == "fill_pit" and a.entities.get_entity(bare).is_empty(), "a bare, cold pit is still filled in")


static func _build_round(t, a: GameAuthority, at: Vector3) -> void:
	var asks := {"kiln": Kiln.refusal, "oven": Oven.refusal, "bloomery": Bloomery.refusal, "forge": Forge.refusal}
	var there := _stations()
	there.merge(_contents())
	var missed := []
	for what in there:
		var fid := _pit(a, at, there[what])
		for kind in asks:
			if kind != what and (asks[kind] as Callable).call(a, fid, a.entities.get_entity(fid)) == "":
				missed.append("%s round %s" % [kind, what])
	t.check(missed.is_empty(), "no station goes up round another, or round a pit with something in it (%s)" % str(missed))
	var bare := _pit(a, at)
	var no := []
	for kind in asks:
		var why := str((asks[kind] as Callable).call(a, bare, a.entities.get_entity(bare)))
		if why != "":
			no.append("%s: %s" % [kind, why])
	t.check(no.is_empty(), "each still goes up round a bare pit (%s)" % str(no))
	var oid := _pit(a, at, _stations()["oven"])
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = Quality.make_stack("furnace_lining", 1)
	var r := Furnace.use(a, 1, oid, a.entities.get_entity(oid), "hotbar:0")
	t.check(not r.get("ok", false) and not Furnace.lined(a.entities.get_entity(oid)) and a.count_item(1, "furnace_lining") == 1,
		"a furnace lining isn't set under a clay oven (%s)" % str(r.get("reason", "")))


## A clay core gives no potsherds when it cracks: it still has to come out.
static func _cracked_core(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var done := {"stack": Quality.make_stack("unfired_clay_core", 1), "heat_h": 9.0, "cool_h": 99.0, "packed": false, "fired": "cracked"}
	t.check(Pottery.fired_stacks(done["stack"], true).is_empty(), "a cracked clay core leaves no potsherds")
	var fid := _pit(a, at, {"firing": [done]})
	var r := Pottery.take_out(a, 1, fid, a.entities.get_entity(fid))
	t.check(r.get("ok", false) and Pottery.pieces(a.entities.get_entity(fid)).is_empty(), "a cracked core comes out of the pit (%s)" % str(r.get("reason", "")))
	var with := _stations()["kiln"] as Dictionary
	(with["kiln"]["chamber"] as Array).append(done.duplicate(true))
	var kid := _pit(a, at, with)
	r = Kiln.take_out(a, 1, kid, a.entities.get_entity(kid))
	t.check(r.get("ok", false) and Kiln.chamber(a.entities.get_entity(kid)).is_empty(), "and out of the kiln (%s)" % str(r.get("reason", "")))
	t.check(a.count_item(1, "potsherd") == 0, "with nothing made of it")


## Coal baking to coke asks for its own hours of wood, not a pot's.
static func _coke(t) -> void:
	var e := Fires.make_fire(Vector3.ZERO)
	e.merge(_stations()["kiln"], true)
	var burn := float(Kiln.cfg()["burn_mult"])
	e["kiln"]["chamber"] = [{"stack": {}, "bakes": "coke", "heat_h": 0.0, "cool_h": 0.0, "fired": ""}]
	t.check(is_equal_approx(Fires.firing_hours(e), CoalFuel.coke_hours() * burn), "a kiln of coal asks for wood for the whole baking (%.1f h)" % Fires.firing_hours(e))
	e["kiln"]["chamber"] = [{"stack": {}, "heat_h": 0.0, "cool_h": 0.0, "fired": ""}]
	t.check(is_equal_approx(Fires.firing_hours(e), float(Kiln.cfg()["fire_hours"]) * burn), "and a kiln of pots for a pot firing")


static func _small_bloom(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var with := _bloomery()
	with["bloom"] = 0.5
	with["ore"] = "limonite_ore"
	var fid := _pit(a, at, {"bloomery": with})
	var e := a.entities.get_entity(fid)
	t.check(Bloomery.blooms(e) == 0 and Bloomery.describe(e).contains("too little to pull"), "half a kilo of iron is said to be too little for a bloom")
	var r := Bloomery.take_down(a, 1, fid, e)
	var per := Bloomery.charge_kg("roasted_limonite")
	var got: int = a.count_item(1, "roasted_limonite")
	t.check(r.get("ok", false) and got == floori(0.5 / per + 0.001) and got > 0 and got * per <= 0.5001,
		"knocked down, it gives that iron back as roasted ore and no more (%d lumps)" % got)
	with["bloom"] = 0.0
	fid = _pit(a, at, {"bloomery": with})
	t._clear_inv()
	Bloomery.take_down(a, 1, fid, a.entities.get_entity(fid))
	t.check(a.count_item(1, "roasted_limonite") == 0, "an empty one gives no ore")


static func _ore_back(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var with := _bloomery()
	for i in 3:
		(with["charge"] as Array).append({"item": "hematite_ore", "fe": 0.12, "q": 0.0, "h": 0.4})
	var fid := _pit(a, at, {"bloomery": with})
	var e := a.entities.get_entity(fid)
	t.check(not Bloomery.take_down(a, 1, fid, e).get("ok", false), "a bloomery with ore in it isn't knocked down")
	e["bloomery"]["t"] = 900.0
	a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(Bloomery.charge(e).size() == 3, "ore stays in while the shaft is hot")
	e["bloomery"]["t"] = 20.0
	t.check(Bloomery.rakes_ore(e), "a cold bloomery offers its ore back")
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "rake_ore" and a.count_item(1, "hematite_ore") == 3 and Bloomery.charge(e).is_empty(),
		"E rakes the ore back out, all three pieces (%s)" % str(r))
	t.check(Bloomery.take_down(a, 1, fid, e).get("ok", false), "and then it comes down")


## A shaft that cracks apart lets its ore fall out with the ingots.
static func _shaft_breaks(t, a: GameAuthority, at: Vector3) -> void:
	var st := Quality.make_stack("furnace_shaft", 1)
	st["dur"] = 1
	var sh := {"st": st, "charge": [{"item": "picked_ore", "cu": 0.075, "q": 50.0, "h": 0.0}, {"item": "picked_ore", "cu": 0.075, "q": 50.0, "h": 0.0}],
		"cakes": 1, "cake_q": 50.0, "pool": 0.0, "pool_q": 50.0, "t": 1200.0, "metal": "copper"}
	var fid := _pit(a, at, {"furnace": {"st": Quality.make_stack("furnace_lining", 1), "tuyere": Quality.make_stack("tuyere", 1), "shaft": sh}})
	for i in 50:
		if ShaftFurnace.wear_firing(a, a.entities.get_entity(fid)) != "":
			break
	var ore := 0
	var ingots := 0
	for it in a.entities.near(at, 2.5, "item"):
		var s := GameAuthority.entity_stack(it)
		if str(s["item"]) == "picked_ore":
			ore += int(s["count"])
		elif str(s["item"]) == ShaftFurnace.cake_item("copper"):
			ingots += int(s["count"])
	t.check(ore == 2 and ingots == 1, "a shaft that cracks apart lets its ore and its ingot fall out (%d ore, %d ingots)" % [ore, ingots])
