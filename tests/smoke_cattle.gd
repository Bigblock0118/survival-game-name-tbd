extends RefCounted
## Smoke checks for cattle, step one (Block, 2026-12-28 "Cattle first" and
## question 333: aurochs tamed over generations; Cattle): feeding, driving
## into pens and pits, breeding, tameness passed to calves, and milk.
## A found step (tests/step_finder.gd): it finds its own site.


static func run(t) -> void:
	print("-- Cattle: aurochs fed, driven, bred and tamer each generation")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the cattle tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var before := {}
	for e in a.entities.typed("animal"):
		before[int(e["id"])] = true
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 2.5, w.surface_block_y(site.x + 2, site.z + 2) + 1.0, site.z + 2.5)
	t._stand(at)
	_feed(t, a, at)
	_breed(t, a, w, site, at)
	_milk(t, a, at)
	_carry(t, a, site, w)
	_drive(t, a, at)
	for e in a.entities.typed("animal"):
		if not before.has(int(e["id"])):
			a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## A kept grown aurochs with these numbers, added to the world.
static func _kept(a: GameAuthority, at: Vector3, tame: float, bred: float) -> Dictionary:
	var e := Animals.make("aurochs", at)
	Herding.make_kept(a, e, 1)
	e["fed"] = 0.9
	e["born_h"] = a.clock.hours - 2000.0
	e["bred"] = bred
	e["tame"] = tame
	return a.entities.get_entity(a.entities.add(e))


static func _feed(t, a: GameAuthority, at: Vector3) -> void:
	var calf := _kept(a, at + Vector3(1, 0, 0), 0.0, 0.0)
	calf["young"] = true
	var id := int(calf["id"])
	calf["fed"] = 0.1
	a.give(1, "cut_grass", 3)
	t._select("cut_grass")
	var r := a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(r.get("ok", false) and float(calf["fed"]) > 0.1 and Cattle.tame(calf) > 0.0,
		"a kept aurochs calf eats cut grass and grows a little tamer (%s)" % str(r))
	t.check(float(calf["fed"]) < 0.1 + float(Husbandry.cfg()["portion"]), "so big an animal needs more than one portion to fill it")
	t.check(Husbandry.describe(calf).contains("% tame"), "the target box shows how tame it is (%s)" % Husbandry.describe(calf))
	for i in 200:
		Cattle.on_fed(calf, 0.2)
	t.check(is_equal_approx(Cattle.tame(calf), float(Cattle.cfg()["reach"])), "a wild-born one only gets part way tame (%.2f)" % Cattle.tame(calf))
	t.check(Cattle.on_fed(calf, 0.2).contains("calves will start"), "and feeding it then says its calves will start from there")
	var goat := {"species": "goat", "fed": 0.5}
	t.check(Cattle.on_fed(goat, 0.2) == "" and not goat.has("tame") and Cattle.portion_mult(goat) == 1.0, "goats are not touched by any of it")
	a.entities.remove(id)
	t._clear_inv()


static func _breed(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, at: Vector3) -> void:
	var husb: GDScript = load("res://tests/smoke_husbandry_answers.gd")
	var old: Dictionary = husb._pen(w, site)
	var reach := float(Cattle.cfg()["reach"])
	var every := float((Husbandry.cfg()["breed_days"] as Dictionary)["aurochs"]) * 24.0
	var tame := reach
	var names: Array[String] = []
	var bred: Array[float] = []
	# Generation after generation, each one fed by hand as far as it will go.
	for gen in 3:
		var cow := _kept(a, at, tame, maxf(0.0, tame - reach))
		var bull := _kept(a, at + Vector3(1, 0, 1), tame, maxf(0.0, tame - reach))
		cow["bred_h"] = a.clock.hours - every - 1.0
		cow["need_h"] = a.clock.hours - 1.0
		Husbandry.step(a, int(cow["id"]), cow)
		var calf := {}
		for e in a.entities.typed("animal"):
			if Cattle.is_line(e) and Husbandry.is_kept(e) and Husbandry.is_young(e):
				calf = e
		t.check(not calf.is_empty() and is_equal_approx(Cattle.bred(calf), tame) and is_equal_approx(Cattle.tame(calf), tame),
			"generation %d: the calf starts where its parents got to (%.2f)" % [gen + 1, Cattle.tame(calf)])
		if calf.is_empty():
			break
		names.append(Husbandry.name_of(calf))
		bred.append(Cattle.bred(calf))
		calf["born_h"] = a.clock.hours - 24.0 * 11.0
		calf["need_h"] = a.clock.hours - 1.0
		Husbandry.step(a, int(calf["id"]), calf)
		t.check(not Husbandry.is_young(calf), "it grows up")
		tame = Cattle.most(calf)
		for e in [cow, bull, calf]:
			a.entities.remove(int(e["id"]))
	t.check(names.size() == 3 and names[0] == "Young aurochs" and names[1] == "Calf" and bred[2] >= 0.99,
		"the first calves are aurochs, the second are cattle, the third are fully tame (%s, %s)" % [str(names), str(bred)])
	# A neglected herd gets nowhere, and the calf takes after the tamest mate.
	var y := {"species": "aurochs"}
	Cattle.on_born(y, {"species": "aurochs", "tame": 0.0}, [{"species": "aurochs", "tame": 0.0}])
	t.check(Cattle.tame(y) == 0.0, "a herd never fed by hand has wild calves")
	Cattle.on_born(y, {"species": "aurochs", "tame": 0.2}, [{"species": "aurochs", "tame": 0.0}, {"species": "aurochs", "tame": 0.4}])
	t.check(is_equal_approx(Cattle.tame(y), 0.3), "a calf takes after its mother and the tamest mate")
	# One that got out and is caught again keeps its line, not what it learnt.
	var e2 := {"species": "aurochs", "pos": at, "tame": 0.9, "bred": 0.6}
	Herding.make_kept(a, e2, 1)
	t.check(is_equal_approx(Cattle.tame(e2), 0.6), "one caught again after running off starts from what it was born with")
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))


static func _milk(t, a: GameAuthority, at: Vector3) -> void:
	var cow := _kept(a, at + Vector3(1, 0, 0), 0.2, 0.0)
	var id := int(cow["id"])
	cow["birth_h"] = a.clock.hours - 10.0
	cow["milk_l"] = 3.0
	a.give(1, "clay_pot", 1)
	var pot: String = "clay_pot" if a.count_item(1, "clay_pot") == 1 else "birch_bark_container"
	if pot != "clay_pot":
		a.give(1, pot, 1)
	t._select(pot)
	var r := a.request_farm_work(1, "squeeze", {"kind": "entity", "id": id})
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("tame"), "a barely tame aurochs won't stand to be milked (%s)" % str(r))
	cow["tame"] = 0.6
	r = load("res://tests/smoke_husbandry_answers.gd").milk_dry(a, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "milk" and float(r.get("litres", 0.0)) > 0.0, "a tamer one is milked into a container (%s)" % str(r))
	cow["milk_l"] = 0.0
	cow["fed"] = 0.9
	Husbandry._make_milk(a, cow, 100.0)
	t.check(is_equal_approx(float(cow["milk_l"]), float((Husbandry.milk_cfg()["max_l_of"] as Dictionary)["aurochs"])), "she holds more milk than a goat (%.1f l)" % float(cow["milk_l"]))
	a.entities.remove(id)
	t._clear_inv()


## Picked up and let out again, a calf keeps what it was born with.
static func _carry(t, a: GameAuthority, site: Vector3i, w: VoxelWorld) -> void:
	var b := Vector3i(site.x + 3, w.surface_block_y(site.x + 3, site.z + 2), site.z + 2)
	var calf := _kept(a, Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5), 0.75, 0.7)
	calf["young"] = true
	var r := a.request_interact(1, {"kind": "entity", "id": int(calf["id"])})
	t.check(r.get("action", "") == "pick_up_kept" and a.count_item(1, "aurochs_calf") == 1, "E picks up a kept calf (%s)" % str(r))
	t._select("aurochs_calf")
	r = a.request_place(1, "", t._top_target(b))
	var out := a.entities.get_entity(int(r.get("id", -1)))
	t.check(is_equal_approx(Cattle.bred(out), 0.7) and is_equal_approx(Cattle.tame(out), 0.75) and Cattle.is_cattle(out),
		"let out again, it is as tame as before (%s)" % str(r))
	if not out.is_empty():
		a.entities.remove(int(out["id"]))


## Driven like goats and sheep (Block, question 1323 (c)).
static func _drive(t, a: GameAuthority, at: Vector3) -> void:
	t.check(Animals.turned_by_fence("aurochs") and Herding.herded("aurochs") and Herding.pit_live("aurochs"),
		"drive fences turn aurochs, and pens and pits keep them alive")
	var base: Dictionary = Traps.kind_cfg("pit_cover")["catch"]
	t.check(base.has("aurochs") and not Traps.driven_catch(base, 1).has("aurochs") and Traps.driven_catch(base, 2).has("aurochs"),
		"only a pit with two fence arms takes one")
	t.check(not Traps.lives_here(a, "aurochs", at), "and only in the wildwood, where they live")
	t.check(Herding.plural("aurochs") == "aurochs" and Herding.plural("wild goat") == "wild goats", "two of them are 'aurochs'")
	var tp := {"type": "trap", "kind": "pit_cover", "pos": at + Vector3(2, 0, 0), "stack": Quality.make_stack("pit_cover"),
		"catch": "aurochs", "caught_h": a.clock.hours, "rolled_h": a.clock.hours}
	var id := a.entities.add(tp)
	var r := a.request_interact(1, {"kind": "entity", "id": id})
	var e := a.entities.get_entity(int(r.get("id", -1)))
	t.check(r.get("action", "") == "haul_out" and Husbandry.is_kept(e) and Cattle.tame(e) == 0.0, "E hauls an aurochs out of a pit, kept and wild as ever (%s)" % str(r))
	a.entities.remove(id)
