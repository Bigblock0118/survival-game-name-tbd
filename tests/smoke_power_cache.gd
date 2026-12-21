extends RefCounted
## Smoke checks for caches keyed on a few entity types (the efficiency audit,
## Block, question 1600): power networks and the wild fire list are worked
## out again when one of their own types changes, not when any entity
## anywhere is added or removed. Own file so parallel branches don't collide
## in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Power networks and wild fires kept until their own types change")
	var a: GameAuthority = t.authority
	var ents: EntityManager = a.entities
	var base: Vector3 = a.players[1]["pos"] + Vector3(40, 0, 40)
	var v0 := ents.type_version(DriveTrain.NODE_TYPES)
	var item := ents.add({"type": "item", "pos": base, "item": "stick", "stack": Quality.make_stack("stick")})
	t.check(ents.type_version(DriveTrain.NODE_TYPES) == v0, "dropping an item leaves the power types' version alone")
	ents.remove(item)
	t.check(ents.type_version(DriveTrain.NODE_TYPES) == v0, "and so does taking it away")
	var cache := {}
	DriveTrain.nets(ents, cache)
	var before: Array = cache["nets"]
	var junk := ents.add({"type": "blood", "pos": base, "h": a.clock.hours, "amount": 0.5})
	DriveTrain.nets(ents, cache)
	t.check(is_same(cache["nets"], before), "an unrelated entity added keeps the worked-out power networks")
	ents.remove(junk)
	var ids := []
	for i in 3:
		ids.append(ents.add({"type": "drive", "kind": "shaft", "axis": "x", "item": DriveTrain.SHAFT_ITEM,
			"stack": Quality.make_stack(DriveTrain.SHAFT_ITEM), "pos": base + Vector3(i, 0, 0)}))
	t.check(ents.type_version(DriveTrain.NODE_TYPES) != v0, "placing shafts changes the power types' version")
	DriveTrain.nets(ents, cache)
	var found := 0
	for id in ids:
		if (cache["net_of"] as Dictionary).has(id):
			found += 1
	t.check(found == 3 and not is_same(cache["nets"], before), "the networks are worked out again with the new shafts in them")
	var same := int((cache["net_of"] as Dictionary)[ids[0]]) == int((cache["net_of"] as Dictionary)[ids[2]])
	t.check(same, "three shafts end to end are one network")
	var v1 := ents.type_version(DriveTrain.NODE_TYPES)
	ents.bump_type(DriveTrain.TYPE)
	t.check(ents.type_version(DriveTrain.NODE_TYPES) != v1, "a belt put on or taken off (bump_type) makes them be worked out again")
	ents.remove(ids[1])
	DriveTrain.nets(ents, cache)
	t.check(int((cache["net_of"] as Dictionary)[ids[0]]) != int((cache["net_of"] as Dictionary)[ids[2]]),
		"taking out the middle shaft splits the network in two")
	for id in ids:
		ents.remove(int(id))
	# Wild fires: an unrelated add keeps the list, a new fire doesn't.
	var wf := FireSpread.wild_fires(a)
	var junk2 := ents.add({"type": "blood", "pos": base, "h": a.clock.hours, "amount": 0.5})
	t.check(is_same(FireSpread.wild_fires(a), wf), "an unrelated entity added keeps the wild fire list")
	ents.remove(junk2)
	var f := Fires.make_fire(base)
	f["wild"] = "grass"
	f["key"] = "probe"
	f["stage"] = "fuel"
	var fid := ents.add(f)
	var wf2 := FireSpread.wild_fires(a)
	var has_it := false
	for e in wf2:
		if int(e["id"]) == fid:
			has_it = true
	t.check(has_it, "a new wild fire is in the list at once")
	ents.remove(fid)
	var gone := true
	for e in FireSpread.wild_fires(a):
		if int(e["id"]) == fid:
			gone = false
	t.check(gone, "and out of it once it is gone")
