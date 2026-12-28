extends RefCounted
## Smoke checks for the wild animals Kyle picked on 2026-12-28 (raven, adder,
## wolverine, pine marten, mountain hare, red squirrel, white-tailed eagle and
## pond turtle; docs/design/more-wild-animals.md): their models, ravens over a
## carcass, the eagle's fish, the adder's bite and what stops it, the wolverine
## cornered and at the stores and traps, squirrels up trees, the hare's winter
## coat, the turtle slipping under, and what their furs and feathers make.
## Run from smoke_test.gd with `t` = the smoke test.

const KINDS := ["raven", "adder", "wolverine", "pine_marten", "mountain_hare", "red_squirrel", "white_tailed_eagle", "pond_turtle"]
const NOON := 24.0 * 40.0 + 12.0


static func run(t) -> void:
	print("-- wild animals: raven, adder, wolverine, marten, hare, squirrel, eagle, turtle")
	var a: GameAuthority = t.authority
	var pl: Dictionary = a.players[1]
	var was_pos: Vector3 = pl["pos"]
	var was_h: float = a.clock.hours
	var was_vitals: Dictionary = (pl["vitals"] as Dictionary).duplicate(true)
	var was_worn: Array = (a.inventory(1).get("worn", []) as Array).duplicate(true)
	a.clock.hours = NOON
	var at := _flat(a, was_pos)
	t.check(at != Vector3.ZERO, "found level dry ground for the wild animals")
	if at != Vector3.ZERO:
		_data(t)
		_ravens(t, a, at)
		_eagle(t, a, at)
		_adder(t, a, at)
		_wolverine(t, a, at)
		_thief(t, a, at)
		_climbs(t, a, at)
		_coat(t, a, at)
		_turtle(t, a, at)
	a.inventory(1)["worn"] = was_worn
	pl["vitals"] = was_vitals
	pl["pos"] = was_pos
	pl["sneak"] = false
	a.clock.hours = was_h


## Level dry ground 8 m each way near `from`, or ZERO.
static func _flat(a: GameAuthority, from: Vector3) -> Vector3:
	for r in range(0, 60, 4):
		for k in 12:
			var x := floorf(from.x + cos(k * TAU / 12.0) * r) + 0.5
			var z := floorf(from.z + sin(k * TAU / 12.0) * r) + 0.5
			var g := a.world.ground_height_at(x, z, 200.0)
			var ok := true
			for dx in range(-8, 9, 2):
				for dz in range(-8, 9, 2):
					var p = Animals.land_spot(a, x + dx, z + dz, g)
					if p == null or absf((p as Vector3).y - g) > 1.0:
						ok = false
						break
				if not ok:
					break
			if ok:
				return Vector3(x, g, z)
	return Vector3.ZERO


static func _put(a: GameAuthority, sp: String, at: Vector3) -> Dictionary:
	var id := a.entities.add(Animals.make(sp, at))
	return a.entities.get_entity(id)


static func _away(a: GameAuthority, at: Vector3) -> void:
	a.players[1]["pos"] = at + Vector3(300.0, 0.0, 0.0)


## Step one animal for `seconds`, the clock going with it.
static func _steps(a: GameAuthority, e: Dictionary, seconds: float, done := Callable()) -> void:
	for i in int(seconds / 0.1):
		a.clock.hours += WildFliers._s(0.1)
		Animals.step(a, e, 0.1)
		if done.is_valid() and bool(done.call()):
			return


static func _data(t) -> void:
	var ok := true
	for sp: String in KINDS:
		var s := Animals.spec(sp)
		if s.is_empty() or not AnimalModels.has_model(sp) or not ResourceLoader.exists(LandModels.DIR + sp + ".scn") \
				or Butchery.carcass_cfg(str(s["carcass"])).is_empty():
			ok = false
			print("   missing: ", sp)
	t.check(ok, "all eight have a species, a small-voxel model and a carcass")
	t.check(ResourceLoader.exists(LandModels.DIR + "mountain_hare_white.scn"), "the mountain hare has a white winter model")
	t.check(Bowls.is_bowl("turtle_shell"), "a turtle shell serves as a bowl")
	var best := 0.0
	for r in ["wolverine_hide", "marten_hide"]:
		best = maxf(best, float((GameData.material(r)["traits"] as Dictionary).get("warmth", 0.0)))
	t.check(best > float((GameData.material("deer_hide")["traits"] as Dictionary).get("warmth", 0.0)), "wolverine and marten fur are warmer than deer")
	for id in ["fur_hat_wolverine", "fur_hat_marten", "fur_mitts_squirrel"]:
		t.check(not GameData.recipe(id).is_empty(), "the recipe %s is there" % id)


static func _ravens(t, a: GameAuthority, at: Vector3) -> void:
	_away(a, at)
	var cid := a.entities.add(Butchery.make(Animals.make("red_deer", at)))
	var carc := a.entities.get_entity(cid)
	carc["spoil"] = 0.1
	a.players[1]["pos"] = at + Vector3(40.0, 0.0, 0.0)
	WildFliers.gather(a)
	var birds := []
	for e in a.entities.typed_shared("animal"):
		if str(e["species"]) == "raven" and int(e.get("over", -1)) == cid:
			birds.append(e)
	t.check(birds.size() >= 1, "ravens fly in to a dead deer (%d)" % birds.size())
	if birds.is_empty():
		a.entities.remove(cid)
		return
	var n := birds.size()
	WildFliers.gather(a)
	var n2 := 0
	for e in a.entities.typed_shared("animal"):
		if str(e["species"]) == "raven" and int(e.get("over", -1)) == cid:
			n2 += 1
	t.check(n2 == n, "no more keep coming while they are there")
	var b: Dictionary = birds[0]
	b["soar_until_h"] = a.clock.hours + 1.0
	_steps(a, b, 20.0)
	var p: Vector3 = b["pos"]
	var flat := Vector2(p.x - at.x, p.z - at.z).length()
	t.check(WildFliers.in_air(b) and flat < 20.0 and p.y > at.y + 6.0, "a raven circles high over the carcass (%.0f m off, %.0f m up)" % [flat, p.y - at.y])
	t.check(Animals.describe(a, b).contains("circling over something"), "and aiming at it says so")
	var y0 := float(carc.get("yield", 1.0))
	a.players[1]["pos"] = at + Vector3(300.0, 0.0, 0.0)
	b["soar_until_h"] = a.clock.hours
	_steps(a, b, 60.0, func() -> bool: return str(b["state"]) == "feed")
	t.check(str(b["state"]) == "feed" and float(carc.get("yield", 1.0)) < y0, "with nobody near, it lands and pecks some of the meat away (%s, %.2f of %.2f left)" % [b["state"], float(carc.get("yield", 1.0)), y0])
	a.players[1]["pos"] = (b["pos"] as Vector3) + Vector3(5.0, 0.0, 0.0)
	Animals.step(a, b, 0.1)
	t.check(WildFliers.in_air(b), "it takes off when someone walks up")
	_steps(a, b, 6.0)
	var shot := Butchery.make(b)
	t.check((b["pos"] as Vector3).y > at.y + 3.0 and absf((shot["pos"] as Vector3).y - at.y) < 2.0, "one shot in the air falls to the ground")
	for e in birds:
		a.entities.remove(int(e["id"]))
	a.entities.remove(cid)
	# A find: a deer something else killed, with ravens over it.
	a.players[1]["pos"] = at
	var before := {}
	for e in a.entities.typed_shared("animal"):
		before[int(e["id"])] = true
	var fid := -1
	for salt in 6:
		fid = WildFliers.find_near(a, 1, salt)
		if fid >= 0:
			break
	if fid >= 0:
		var f := a.entities.get_entity(fid)
		var over := 0
		for e in a.entities.typed_shared("animal").duplicate():
			if int(e.get("over", -1)) == fid:
				over += 1
			if not before.has(int(e["id"])):
				a.entities.remove(int(e["id"]))
		t.check(over >= 1 and float(f["yield"]) < 0.7 and (f["pos"] as Vector3).distance_to(at) > 30.0, "ravens circle over a deer to be found (%d over it, %.0f m off)" % [over, (f["pos"] as Vector3).distance_to(at)])
		a.entities.remove(fid)
	else:
		t.check(true, "no wood for a deer near this site: no find to check")


static func _eagle(t, a: GameAuthority, at: Vector3) -> void:
	_away(a, at)
	var e := _put(a, "white_tailed_eagle", at)
	WildFliers.take_off(a, e, WildFliers.cfg("white_tailed_eagle"))
	e["soar_until_h"] = a.clock.hours + 1.0
	_steps(a, e, 10.0)
	t.check((e["pos"] as Vector3).y > at.y + 8.0, "an eagle climbs to circle")
	var fish := _put(a, "trout", at)
	var fc: Dictionary = WildFliers.cfg("white_tailed_eagle")["fish"]
	var was := float(fc["catch"])
	fc["catch"] = 1.0
	e["soar_until_h"] = a.clock.hours
	_steps(a, e, 90.0, func() -> bool: return str(e["state"]) == "feed")
	fc["catch"] = was
	t.check(a.entities.get_entity(int(fish["id"])).is_empty() and str(e["state"]) == "feed" and str(e.get("fish", "")) == "trout", "it comes down on a fish near the surface and carries it ashore (%s)" % e["state"])
	var ep: Vector3 = e["pos"]
	a.players[1]["pos"] = ep + Vector3(4.0, 0.0, 0.0)
	Animals.step(a, e, 0.1)
	var left := 0
	for c in a.entities.near(ep, 3.0, "carcass"):
		if str(c["species"]) == "trout":
			left += 1
			a.entities.remove(int(c["id"]))
	t.check(WildFliers.in_air(e) and left == 1 and not e.has("fish"), "driven off, it leaves the one fish lying (%d)" % left)
	a.entities.remove(int(e["id"]))
	if not a.entities.get_entity(int(fish["id"])).is_empty():
		a.entities.remove(int(fish["id"]))


static func _fresh(a: GameAuthority) -> Dictionary:
	var v := a.vitals(1)
	v["health"] = 100.0
	v.erase(SeaDangers.KEY)
	a.players[1]["sneak"] = false
	return v


static func _adder(t, a: GameAuthority, at: Vector3) -> void:
	var inv := a.inventory(1)
	inv["worn"] = []
	a.players[1]["pos"] = at
	var said: Array[String] = []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	var v := _fresh(a)
	var e := _put(a, "adder", at + Vector3(2.2, 0.0, 0.0))
	SeaDangers.touch(a, e)
	t.check(Survival.health(v) == 100.0 and said.size() == 1 and said[0].contains("hisses"), "an adder hisses before you reach it, and doesn't bite yet")
	a.entities.remove(int(e["id"]))
	e = _put(a, "adder", at + Vector3(0.3, 0.0, 0.0))
	SeaDangers.touch(a, e)
	var fx := SeaDangers.effect(v)
	t.check(Survival.health(v) < 100.0 and str(fx.get("name", "")).contains("Adder") and float(fx.get("speed", 1.0)) < 1.0, "treading on it barefoot, it bites and you limp (health %.0f)" % Survival.health(v))
	var hours := float(SeaDangers.kind("adder")["hours"])
	SeaDangers.step(v, hours * 0.5)
	t.check(SeaDangers.hurting(v), "half a day on it still hurts")
	SeaDangers.step(v, hours)
	t.check(not SeaDangers.hurting(v), "and in about a day it has healed")
	a.entities.remove(int(e["id"]))
	inv["worn"] = [{"item": "foot_wraps", "count": 1}]
	v = _fresh(a)
	e = _put(a, "adder", at + Vector3(0.3, 0.0, 0.0))
	SeaDangers.touch(a, e)
	t.check(Survival.health(v) == 100.0 and not SeaDangers.hurting(v), "in shoes the bite doesn't get through")
	a.entities.remove(int(e["id"]))
	inv["worn"] = []
	a.players[1]["sneak"] = true
	e = _put(a, "adder", at + Vector3(1.0, 0.0, 0.0))
	SeaDangers.touch(a, e)
	t.check(Survival.health(v) == 100.0 and str(e["state"]) == "flee", "sneaking up, it slides off instead")
	a.entities.remove(int(e["id"]))
	a.feedback.disconnect(hear)
	_fresh(a)


static func _wolverine(t, a: GameAuthority, at: Vector3) -> void:
	a.clock.hours = NOON + 8.0
	a.players[1]["pos"] = at
	var v := _fresh(a)
	var e := _put(a, "wolverine", at + Vector3(6.0, 0.0, 0.0))
	Animals.scare(a, e, at, 0.2)
	Animals.step(a, e, 0.1)
	t.check(str(e["state"]) == "flee", "a wolverine runs from you")
	e["pos"] = at + Vector3(1.0, 0.0, 0.0)
	e["state"] = "flee"
	_steps(a, e, 4.0)
	t.check(Survival.health(v) < 100.0, "caught up with, it turns and bites (health %.0f)" % Survival.health(v))
	a.entities.remove(int(e["id"]))
	_fresh(a)
	# Only a thief where it lives.
	var here := Animals.in_biome(Animals.spec("wolverine")["biome"], Wind.biome_at(a.world, at.x, at.z))
	var seen := false
	for id in range(1, 400):
		if Raiders.raider_for(id, 20, 0.2, a, at) == "wolverine":
			seen = true
	t.check(seen == here, "a wolverine raids stores only in its northern woods (here: %s)" % here)


## The wolverine at a trap: tried with its country widened to everywhere.
static func _thief(t, a: GameAuthority, at: Vector3) -> void:
	a.clock.hours = NOON + 8.0
	var spec := Animals.spec("wolverine")
	var biome: Variant = spec["biome"]
	var tc: Dictionary = Raiders.cfg()["trap_thief"]
	var per := float(tc["per_h"])
	tc["per_h"] = 1.0
	var trap := {"type": "trap", "kind": "snare", "pos": at, "catch": "", "rolled_h": a.clock.hours, "caught_h": 0.0, "stack": {"item": "snare", "count": 1}}
	var id := a.entities.add(trap)
	var e := a.entities.get_entity(id)
	_away(a, at)
	spec["biome"] = ["nowhere"]
	Traps.caught(e, "hare", a.clock.hours)
	a.clock.hours += 3.0
	Traps.step(a, id, e)
	t.check(str(e["catch"]) == "hare", "outside its country a waiting catch is safe from it")
	spec.erase("biome")
	Traps.caught(e, "hare", a.clock.hours)
	a.players[1]["pos"] = at + Vector3(3.0, 0.0, 0.0)
	a.clock.hours += 3.0
	Traps.step(a, id, e)
	t.check(str(e["catch"]) == "hare", "nor while someone stands by the trap")
	_away(a, at)
	a.clock.hours += 3.0
	t.check(Traps.step(a, id, e) and str(e["catch"]) == "", "with nobody near, the wolverine takes the hare out of the snare")
	t.check(Traps.describe(e).contains("wolverine"), "and the trap says who was there: %s" % Traps.describe(e))
	Traps.caught(e, "hare", a.clock.hours)
	t.check(not Traps.describe(e).contains("wolverine"), "the next catch clears that")
	spec["biome"] = biome
	tc["per_h"] = per
	a.entities.remove(id)


static func _climbs(t, a: GameAuthority, at: Vector3) -> void:
	a.clock.hours = NOON
	var tid := a.entities.add({"type": "tree", "species": "oak", "pos": at + Vector3(4.0, 0.0, 0.0), "height": 9.0, "radius": 0.25, "yaw": 0.0, "hits": 0, "stage": 1.0})
	a.players[1]["pos"] = at + Vector3(-3.0, 0.0, 0.0)
	var e := _put(a, "red_squirrel", at)
	Animals.scare(a, e, a.players[1]["pos"], 0.3)
	_steps(a, e, 8.0, func() -> bool: return float(e.get("up_m", 0.0)) > 2.0)
	t.check(Climbers.on_trunk(e) and (e["pos"] as Vector3).y > at.y + 1.5, "a scared squirrel runs up the nearest trunk (%s)" % e["state"])
	_steps(a, e, 3.0)
	# Whichever tree it chose (one the world grew may stand nearer than the oak).
	var tree := a.entities.get_entity(int(e["tree"]))
	var from_you: Vector3 = (tree["pos"] as Vector3) - (a.players[1]["pos"] as Vector3)
	var from_trunk: Vector3 = (e["pos"] as Vector3) - (tree["pos"] as Vector3)
	var side := Vector2(from_you.x, from_you.z).normalized().dot(Vector2(from_trunk.x, from_trunk.z).normalized())
	t.check(side > 0.7, "and keeps to the far side of it from you (%.2f, the oak: %s)" % [side, int(e["tree"]) == tid])
	t.check(absf((Butchery.make(e)["pos"] as Vector3).y - at.y) < 1.5, "shot up there, it falls to the foot of the tree")
	_away(a, at)
	e["scared_h"] = a.clock.hours
	_steps(a, e, 6.0)
	t.check(not Climbers.on_trunk(e) and (e["pos"] as Vector3).y < at.y + 1.1, "once it's quiet it comes down again")
	a.entities.remove(int(e["id"]))
	a.entities.remove(tid)


static func _coat(t, a: GameAuthority, at: Vector3) -> void:
	var months: Array = Animals.spec("mountain_hare")["winter_coat"]
	var h := NOON
	var white_h := -1.0
	var brown_h := -1.0
	for d in 400:
		h += 24.0
		if Animals.in_months(months, Calendar.month(h)):
			white_h = h
		else:
			brown_h = h
	a.clock.hours = white_h
	var w := Animals.make("mountain_hare", at)
	Animals.winter_coat(a, w)
	t.check(LandModels.look(w) == "mountain_hare_white" and LandModels.look(Butchery.make(w)) == "mountain_hare_white", "a mountain hare is white in winter, alive and dead")
	a.clock.hours = brown_h
	var b := Animals.make("mountain_hare", at)
	Animals.winter_coat(a, b)
	t.check(LandModels.look(b) == "mountain_hare", "and brown in summer")
	var c := Animals.make("hare", at)
	a.clock.hours = white_h
	Animals.winter_coat(a, c)
	t.check(not c.has("white"), "the brown hare keeps its coat")
	a.clock.hours = NOON


static func _turtle(t, a: GameAuthority, at: Vector3) -> void:
	# A small pool beside it: a hole 1 m deep filled with water.
	var x := floori(at.x)
	var z := floori(at.z) + 3
	var old := []
	for dx in 2:
		for dz in 2:
			# The top block of each column, which may stand a little higher or lower.
			var y := ceili(a.world.ground_height_at(x + dx + 0.5, z + dz + 0.5, 200.0)) - 1
			old.append([Vector3i(x + dx, y, z + dz), a.world.get_block_raw(x + dx, y, z + dz)])
			a.world.set_block(x + dx, y, z + dz, VoxelDefs.WATER)
	_away(a, at)
	var e := _put(a, "pond_turtle", at)
	_steps(a, e, 1.0)
	t.check(str(e["state"]) != "dive", "with nobody about, a pond turtle lies in the sun")
	var bask: Vector3 = e["pos"]
	a.players[1]["pos"] = bask + Vector3(0.0, 0.0, -1.5)
	Animals.step(a, e, 0.1)
	t.check(str(e["state"]) == "dive", "it makes for the water when you come close (%s)" % e["state"])
	_steps(a, e, 15.0)
	t.check(Animals._water_at(a, (e["pos"] as Vector3) + Vector3(0.0, 0.3, 0.0)), "and slips under")
	_away(a, at)
	a.clock.hours = float(e.get("back_h", a.clock.hours)) + 0.01
	_steps(a, e, 90.0, func() -> bool: return str(e["state"]) != "dive")
	t.check(str(e["state"]) != "dive" and (e["pos"] as Vector3).distance_to(bask) < 0.5, "later it climbs out again where it lay (%s)" % e["state"])
	a.entities.remove(int(e["id"]))
	for o in old:
		var c: Vector3i = o[0]
		a.world.set_block(c.x, c.y, c.z, int(o[1]))
