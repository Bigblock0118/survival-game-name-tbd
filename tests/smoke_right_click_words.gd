extends RefCounted
## The crosshair says what a right click does for the five uses that had no
## words (RowHints), and only when the click would do it.


static func run(t) -> void:
	print("-- words under the crosshair for right-click uses that had none")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_inv: Dictionary = a.inventory(1).duplicate(true)
	var ground := Vector3(t.main_site) + Vector3(0.5, 1.0, 0.5)
	t._stand(ground + Vector3(0, 0, -1.5))
	var c := HintCtx.new()
	c.bind(a, ents, t.world, t.clock, 1)

	# Mending at open air.
	t._clear_inv()
	a.give(1, "bone_awl", 1)
	t._select("bone_awl")
	t.check(_words(c, {}) == "", "an awl at nothing says nothing while no clothes are worn down")
	var tunic := Quality.make_stack("leather_tunic")
	tunic["dur"] = int(Durability.max_of(tunic) / 4)
	Inventory._put(a.inventory(1), Inventory.worn_addr("leather_tunic"), tunic)
	t.check(_words(c, {}).begins_with("[RMB] Mend your clothes (needs sinew") , "worn clothes and an awl: what mending needs (%s)" % _words(c, {}))
	a.give(1, "sinew", 1)
	a.give(1, "hide_scraps", 1)
	t.check(_words(c, {}) == "[RMB] Mend your clothes", "with thread and a patch: mend your clothes (%s)" % _words(c, {}))

	# Hollowing a felled log.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("hafted_stone_adze"))
	t._select("hafted_stone_adze")
	var lid := _log(ents, ground + Vector3(-1, 0, 1), 2.0, 0.3)
	t.check(_words(c, {"kind": "entity", "id": lid}) == "[RMB] Hollow the log", "an adze at a felled log (%s)" % _words(c, {"kind": "entity", "id": lid}))
	var thin := _log(ents, ground + Vector3(-2, 0, 2), 2.0, 0.12)
	var said := _words(c, {"kind": "entity", "id": thin})
	t.check(said.begins_with("[RMB] Hollow the log (too thin") and said.ends_with("(not possible)"), "a thin log says why not (%s)" % said)
	ents.remove(thin)

	# An ember at a bee tree's log smokes the bees, as the box says it does.
	t._clear_inv()
	a.give(1, "smouldering_amadou", 1)
	t._select("smouldering_amadou")
	var bees := _log(ents, ground + Vector3(-2, 0, 2), 2.0, 0.3)
	ents.get_entity(bees)["nest"] = {"combs": 1, "brood": true, "angry": true, "felled_h": a.clock.hours, "at": 1.0, "ang": 0.0}
	var done := a.request_place(1, "", {"kind": "entity", "id": bees})
	t.check(str(done.get("action", "")) == "smoke_bees" and not ents.get_entity(bees).has("char_h"),
		"an ember at a bee log smokes it rather than charring it (%s)" % str(done))
	t.tick(5000)
	done = a.request_place(1, "", {"kind": "entity", "id": bees})
	t.check(str(done.get("action", "")) == "char", "once the bees are quiet the next ember chars it (%s)" % str(done))
	ents.remove(bees)

	# Lashing it onto a hitched sledge.
	t._clear_inv()
	a.give(1, "cordage", 1)
	t._select("cordage")
	t.check(not _words(c, {"kind": "entity", "id": lid}).contains("Lash"), "cord at a log says nothing about lashing with nothing hitched")
	var had: Variant = a.players[1].get("hauling")
	var sledge := ents.add({"type": "storage", "item": {"item": "plank_sledge", "count": 1}, "pos": ground + Vector3(1, 0, 1),
		"yaw": 0.0, "hitched": 1, "slots": []}, true)
	a.players[1]["hauling"] = sledge
	said = _words(c, {"kind": "entity", "id": lid})
	t.check(said.begins_with("[RMB] Lash the log on"), "cord at a log with a sledge hitched (%s)" % said)
	ents.remove(sledge)
	ents.remove(lid)
	if had == null:
		a.players[1].erase("hauling")
	else:
		a.players[1]["hauling"] = had

	# Sealing a leaking tub.
	t._clear_inv()
	var tub := ents.add({"type": "vessel", "pos": ground + Vector3(-1, 0, 1), "stack": Quality.make_stack("bark_tub"),
		"heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	a.give(1, "spruce_pitch", 1)
	t._select("spruce_pitch")
	said = _words(c, {"kind": "entity", "id": tub})
	t.check(said.begins_with("[RMB] Seal the leak (takes 2"), "too little pitch for the tub (%s)" % said)
	a.give(1, "spruce_pitch", 1)
	t.check(_words(c, {"kind": "entity", "id": tub}) == "[RMB] Seal the leak", "enough pitch (%s)" % _words(c, {"kind": "entity", "id": tub}))
	ents.remove(tub)

	# Warping an empty loom.
	t._clear_inv()
	var loom := ents.add({"type": "storage", "item": {"item": "warp_loom", "count": 1}, "pos": ground + Vector3(-1, 0, 1),
		"yaw": 0.0, "slots": []}, true)
	a.give(1, "thread", 10)
	t._select("thread")
	t.check(_words(c, {"kind": "entity", "id": loom}) == "[RMB] Warp the loom", "thread at an empty loom (%s)" % _words(c, {"kind": "entity", "id": loom}))
	ents.remove(loom)

	a.players[1]["inventory"] = saved_inv
	a.update_player_position(1, saved_pos)


static func _log(ents: EntityManager, at: Vector3, length: float, radius: float) -> int:
	return ents.add({"type": "log", "species": "pine", "condition": "green", "pos": at + Vector3(0, radius, 0),
		"dir": Vector3(1, 0, 0), "length": length, "radius": radius}, true)


## The box's right-click action as text, "" when it has none.
static func _words(c: HintCtx, target: Dictionary) -> String:
	c.look(target, c.authority.players[1]["pos"], false)
	for act in TargetHints.info(c)[2]:
		if str(act[0]).ends_with("RMB") and str(act[0]) != "Hold RMB":
			return "[%s] %s%s" % [act[0], act[1], "" if act[2] else " (not possible)"]
	return ""
