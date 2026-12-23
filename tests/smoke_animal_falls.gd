extends RefCounted
## Smoke checks for animals falling and herds driven over an edge
## (AnimalFalls; Block, question 3293): the players' harm table as a share
## of each species' health; an animal at ease never goes over; a lone animal
## fleeing with the hunter close behind leaps a low bank but turns from a
## cliff; a herd running in panic goes over and the rest follow; a fall kills
## or hurts by its height; water softens it and the animal swims out, or
## drowns with no bank to reach. Own file so parallel branches don't collide
## in smoke_test.gd; run from there with `t` = the smoke test.

const DEPTH := 14


static func run(t, site: Vector3i) -> void:
	print("-- Animal falls: edges, herds driven over, harm by height")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the animal fall tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	a.survival_frozen = true
	_data(t)
	var gy := w.surface_block_y(site.x + 2, site.z + 1) + 1
	var old := _dig_pit(w, site, gy)
	t._stand(Vector3(site.x + 0.5, gy, site.z + 1.5))
	var rim := Vector3(site.x + 5.6, gy, site.z + 1.5)
	var threat := Vector3(site.x + 1.5, gy, site.z + 1.5)
	t.check(t._approx(w.ground_height_at(rim.x, rim.z, gy + 1.0), gy, 0.01), "the rim of the test pit is level ground")
	_calm_and_lone(t, a, rim, threat, gy)
	_herd(t, a, rim, threat, gy)
	_survivable(t, a, rim, gy)
	_water(t, a, w, site, rim, threat, gy)
	for e in a.entities.typed("animal"):
		if Vector2(e["pos"].x - rim.x, e["pos"].z - rim.z).length() < 30.0:
			a.entities.remove(int(e["id"]))
	for e in a.entities.typed("carcass"):
		if Vector2(e["pos"].x - rim.x, e["pos"].z - rim.z).length() < 30.0:
			a.entities.remove(int(e["id"]))
	for k in old:
		w.set_block(k.x, k.y, k.z, int(old[k]))
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## The numbers, and the players' table read for animals.
static func _data(t) -> void:
	var c := AnimalFalls.cfg()
	t.check(AnimalFalls.validate(c, GameData.animals_cfg("species")).is_empty(), "the animal falls numbers pass their checks")
	t.check(not AnimalFalls.validate({"leap_m": 1.0}, {}).is_empty(), "animal falls numbers with keys missing are refused")
	var deer6 := AnimalFalls.harm_for("red_deer", 6.0)
	var share := FallDamage.harm_for(6.0) / 100.0
	t.check(t._approx(deer6, share * 60.0, 0.01) and deer6 > 10.0 and deer6 < 25.0,
		"a 6 m fall takes the same share of a red deer's health as of a player's (%.1f of 60)" % deer6)
	t.check(AnimalFalls.harm_for("hare", 3.0) == 0.0 and AnimalFalls.harm_for("red_deer", 2.5) == 0.0,
		"a drop of 3 m or less hurts no animal (as for players)")
	t.check(AnimalFalls.harm_for("bear", 14.0) >= 160.0 and AnimalFalls.harm_for("hare", 14.0) >= 8.0,
		"a 14 m fall kills a bear as surely as a hare (question 3293: the same table)")
	t.check(not AnimalFalls.can_fall(Animals.make("trout", Vector3.ZERO)) and not AnimalFalls.can_fall(Animals.make("duck", Vector3.ZERO))
		and AnimalFalls.can_fall(Animals.make("goat", Vector3.ZERO)), "fish and flying birds never go over an edge; a goat can")
	var kid := Animals.make("goat", Vector3.ZERO)
	kid["young"] = true
	t.check(not AnimalFalls.can_fall(kid), "a young one (kept beside its mother) never goes over")


## Dig a pit DEPTH deep beyond the flat site's east end. Returns the old blocks.
static func _dig_pit(w: VoxelWorld, site: Vector3i, gy: int) -> Dictionary:
	var old := {}
	for x in range(site.x + 6, site.x + 12):
		for z in range(site.z - 4, site.z + 7):
			for y in range(gy - DEPTH, gy + 4):
				old[Vector3i(x, y, z)] = w.get_block_raw(x, y, z)
				w.set_block(x, y, z, VoxelDefs.AIR)
	return old


static func _deer(a: GameAuthority, at: Vector3, threat: Vector3) -> Dictionary:
	var id := a.entities.add(Animals.make("red_deer", at))
	var e := a.entities.get_entity(id)
	e["goal"] = at
	Animals.scare(a, e, threat, 1.0)
	return e


static func _run(a: GameAuthority, e: Dictionary, steps: int, dt := 0.1) -> void:
	var s := Animals.spec(e["species"])
	for i in steps:
		if a.entities.get_entity(int(e["id"])).is_empty():
			return
		if AnimalFalls.step(a, e, dt):
			continue
		if e["state"] == "flee":
			Animals._flee(a, e, s, dt)


## An animal at ease never goes over; a lone one fleeing turns from a cliff
## but leaps a low bank.
static func _calm_and_lone(t, a: GameAuthority, rim: Vector3, threat: Vector3, gy: int) -> void:
	var calm := Animals.make("red_deer", rim)
	var cid := a.entities.add(calm)
	calm = a.entities.get_entity(cid)
	var drop := AnimalFalls.edge_drop(a, calm, rim, Vector3(0.5, 0, 0))
	t.check(t._approx(drop, DEPTH, 0.01), "a step east off the rim is an edge %d m high (%.1f)" % [DEPTH, drop])
	t.check(AnimalFalls.edge_drop(a, calm, rim, Vector3(-0.5, 0, 0)) < 0.0, "a step back onto level ground is no edge")
	t.check(not AnimalFalls.may_go_over(a, calm) and not AnimalFalls.goes_over(a, calm, 2.0), "a deer at ease never goes over, even a low bank")
	a.entities.remove(cid)
	var lone := _deer(a, rim, threat)
	t.check(AnimalFalls.pressed(a, lone) and AnimalFalls.goes_over(a, lone, 2.5) and not AnimalFalls.goes_over(a, lone, 6.0),
		"a lone deer with the hunter close behind leaps a bank of 2.5 m but not a 6 m drop")
	_run(a, lone, 40)
	t.check(not AnimalFalls.falling(lone) and (lone["pos"] as Vector3).y > gy - 0.6,
		"a lone deer running from the hunter turns along a cliff instead of going over (y %.1f)" % (lone["pos"] as Vector3).y)
	lone["threat"] = threat + Vector3(-30, 0, 0)
	t.check(not AnimalFalls.goes_over(a, lone, 2.5), "with the hunter far behind it doesn't even leap a bank")
	a.entities.remove(int(lone["id"]))


## A herd running in panic goes over, the rest follow, and the fall kills.
static func _herd(t, a: GameAuthority, rim: Vector3, threat: Vector3, gy: int) -> void:
	var lead := _deer(a, rim, threat)
	var hid := int(lead["id"])
	lead["herd"] = hid
	var mates := []
	for dz in [-1.2, 1.2]:
		var m := _deer(a, rim + Vector3(-1.5, 0, dz), threat + Vector3(-25, 0, 0))   # further back
		m["herd"] = hid
		mates.append(m)
	t.check(AnimalFalls.stampede(a, lead), "three red deer running together are a herd that can stampede")
	t.check(not AnimalFalls.goes_over(a, mates[0], 6.0), "a herd mate with the hunter far behind doesn't go over by itself")
	var goal := Animals.flee_goal(a, lead, threat)
	t.check(goal.x > rim.x + 2.0, "the herd's leader, the hunter close behind, runs straight on toward the edge (goal x +%.1f)" % (goal.x - rim.x))
	var went := false
	for i in 30:
		_run(a, lead, 1)
		if AnimalFalls.falling(lead):
			went = true
			break
	t.check(went, "the leader runs over the edge")
	t.check(int(lead.get("driven_by", -1)) == 1, "the player behind it drove it over (for the kill)")
	t.check(AnimalFalls.following(a, mates[0]) and AnimalFalls.goes_over(a, mates[0], 14.0),
		"the rest of the herd, still running, follow it over (question 3293: driven over an edge)")
	Animals.scare(a, lead, threat, 1.0)
	t.check(AnimalFalls.falling(lead), "something scaring it in the air doesn't stop its fall")
	_run(a, lead, 60, 0.05)
	t.check(a.entities.get_entity(hid).is_empty(), "the leader is killed by the %d m fall" % DEPTH)
	var carc := {}
	for c in a.entities.typed("carcass"):
		if c["species"] == "red_deer" and absf((c["pos"] as Vector3).y - (gy - DEPTH)) < 0.6:
			carc = c
	t.check(not carc.is_empty() and (carc["pos"] as Vector3).x > rim.x + 0.4,
		"a red deer carcass lies at the foot of the drop")
	t.check(not carc.is_empty() and Butchery.describe(carc).contains("killed in a fall"), "the carcass says it was killed in a fall")
	var followed := 0
	for m in mates:
		_run(a, m, 60)
		_run(a, m, 60, 0.05)
		if a.entities.get_entity(int(m["id"])).is_empty():
			followed += 1
	t.check(followed == 2, "both herd mates followed the leader over and died (%d of 2)" % followed)


## A fall a deer lives through: hurt by the table, then running on.
static func _survivable(t, a: GameAuthority, rim: Vector3, gy: int) -> void:
	var floor_y := float(gy - DEPTH)
	var at := Vector3(rim.x + 2.5, floor_y + 6.0, rim.z)
	var e := _deer(a, at, at + Vector3(-5, 0, 0))
	AnimalFalls.start(a, e, Vector3(1, 0, 0), Vector3.ZERO)
	var hits := int(e.get("hits", 0))
	_run(a, e, 40, 0.05)
	t.check(not a.entities.get_entity(int(e["id"])).is_empty() and not AnimalFalls.falling(e), "a deer lives through a 6 m fall")
	var lost := 60.0 - float(e["hp"])
	t.check(t._approx(lost, AnimalFalls.harm_for("red_deer", 6.0), 0.6), "a 6 m fall takes about a quarter of its health (%.1f)" % lost)
	t.check(int(e.get("hits", 0)) == hits + 1 and Wounds.speed_mult(e) < 1.0, "it cries out hurt, and runs slower hurt")
	t.check(e["state"] == "flee", "still scared, it runs on after landing")
	a.entities.remove(int(e["id"]))


## Water under the drop softens it; the deer swims to a bank, or drowns.
static func _water(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, rim: Vector3, threat: Vector3, gy: int) -> void:
	for x in range(site.x + 6, site.x + 12):
		for z in range(site.z - 4, site.z + 7):
			for y in range(gy - DEPTH, gy - DEPTH + 3):
				w.set_block(x, y, z, VoxelDefs.WATER)
	var surface := float(gy - DEPTH + 3)
	# No way out first: every side of the pit is a wall 11 m high.
	var trapped := Animals.make("red_deer", Vector3(rim.x + 2.0, surface, rim.z))
	t.check(AnimalFalls.bank_near(a, trapped, Vector3(rim.x + 2.0, surface, rim.z)) == null, "a pit of water with sheer sides has no bank to climb out on")
	# A ledge along the far side, a metre over the water.
	var stone := BlockRegistry.state_of("granite")
	for z in range(site.z - 4, site.z + 7):
		for y in range(gy - DEPTH, gy - DEPTH + 4):
			w.set_block(site.x + 11, y, z, stone)
	var e := _deer(a, rim + Vector3(1.0, 0, 0), threat)
	AnimalFalls.start(a, e, Vector3(1.5, 0, 0), Vector3.ZERO)
	_run(a, e, 60, 0.05)
	t.check(not a.entities.get_entity(int(e["id"])).is_empty(), "a deer driven over into 3 m of water lives")
	t.check(t._approx(float(e["hp"]), 60.0, 0.01), "the water takes the whole %d m fall (health %.1f)" % [DEPTH - 3, float(e["hp"])])
	t.check(e.has("swim_to") or (e["pos"] as Vector3).x > site.x + 10.9, "it swims for the ledge")
	_run(a, e, 200, 0.1)
	var p: Vector3 = e["pos"]
	t.check(not e.has("swim_to") and p.x > site.x + 10.5 and absf(p.y - (surface + 1.0)) < 0.6,
		"it climbs out onto the ledge (at %.1f, %.1f)" % [p.x - site.x, p.y - surface])
	a.entities.remove(int(e["id"]))
