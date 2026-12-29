extends RefCounted
## Smoke checks for the kept looks of the plants near the camera (PlantLooks;
## flying over a boulder reef held a frame about 30 ms every 6 m, Kyle,
## 2026-12-28): a look is found once and kept until the plant changes or the
## hour turns, a crowd of new plants is found over several frames, and a
## square of models whose plants haven't changed isn't sent again.


static func run(t) -> void:
	print("-- the kept looks of near plants")
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	views.clock = GameClock.new()
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	# A crowd of reef growth in one tile, on the ground and on a rock's side.
	var ids: Array[int] = []
	var kinds := ["anemones", "sea_sponges", "sea_fans"]
	for i in 600:
		var e := Gathering.make_plant(kinds[i % 3], Vector3(2.0 + (i % 30) * 1.0, 0, 2.0 + floori(i / 30.0) * 1.0))
		if i % 4 == 0:
			e["wall"] = i % PlantPlacement.WALL_OUT.size()
		ids.append(ents.add(e, false))
	var weed := ents.add(Gathering.make_plant("kelp", Vector3(3.5, 0, 3.5)), false)
	views._focus = Vector3(10, 0, 10)
	views._rebuild_models()
	var drawn := views._model_nodes.total()
	t.check(views._looks_left.is_empty() and drawn >= 601, "without streaming every near plant is drawn at once (%d drawn)" % drawn)
	# What is kept is what would be found now.
	var same := true
	for id in ids:
		var e := ents.get_entity(id)
		var pair := views._model_pair(e)
		var parts: Array = views._looks.near(id)[1]
		same = same and parts.size() == 2 and parts[0][0] == pair[0] and parts[1][0] == pair[1] and pair[0] != pair[1] \
			and parts[0][1][0] == views._scatter_model_xf(e, pair) and parts[0][1][2] == EntityViews.model_band(pair, pair[0]) \
			and parts[1][1][2] == EntityViews.model_band(pair, pair[1])
		var far := views._looks.far(e)
		same = same and far[1] == EntityViews.FADE_PREFIX + "plant" and far[2] == views._plant_instance(e, e["pos"], EntityViews.scatter_yaw(id))
	t.check(same, "a kept look is the one the plant has: its full and lighter model, where it stands, its bands and its sprite")
	var agree := true
	for d: float in [0.5, 4.0, 12.0, 14.5, 20.0, 21.0, 30.0, 47.0, 48.0]:
		var into := {}
		var slack := EntityViews.MODEL_REFOCUS_M + EntityViews.MODEL_JITTER_M
		var e := ents.get_entity(ids[1])
		views._place_plant(e, views._looks.near(ids[1]), d, slack, into)
		agree = agree and into.keys() == Array(EntityViews.model_paths_at(views._model_pair(e), d, slack))
	t.check(agree, "which of its models are drawn at a distance is as before (model_paths_at)")
	t.check(bool(views._looks.near(weed)[2]) and not bool(views._looks.near(ids[0])[2]), "seaweed the tide bends is known as such, reef growth isn't")
	# The camera moving on finds nothing again.
	var look: Array = views._looks.near(ids[0])
	views._focus = Vector3(13, 0, 13)
	views._rebuild_models()
	t.check(is_same(views._looks.near(ids[0]), look), "a plant's look is kept while the camera moves")
	# A change is seen, and only that plant is looked at again.
	var other: Array = views._looks.near(ids[1])
	ents.get_entity(ids[0])["pos"] = Vector3(2.5, 0, 2.0)
	ents.changed(ids[0])
	views._rebuild_models()
	var moved: Array = views._looks.near(ids[0])
	t.check(not is_same(moved, look) and (moved[1][0][1][0] as Transform3D).origin.is_equal_approx(Vector3(2.5, 0, 2.0)) and is_same(views._looks.near(ids[1]), other),
		"a plant that changed is looked at again, the others aren't")
	var far_was: Array = views._looks.far(ents.get_entity(ids[2]))
	views.clock.hours += 1.0
	views._rebuild_models()
	t.check(not is_same(views._looks.near(ids[1]), other) and int(views._looks.near(ids[1])[0]) == floori(views.clock.hours)
		and not is_same(views._looks.far(ents.get_entity(ids[2])), far_was), "and all of them once the hour has turned (growth stages)")
	ents.remove(ids[3])
	t.check(views._looks.near(ids[3]).is_empty() and not views._looks.far_ready(ids[3]), "a plant that is gone is forgotten")
	# While playing the looks come in over several frames; those not yet
	# found again are drawn as they were.
	views._rebuild_models()
	drawn = views._model_nodes.total()
	var walker := Node3D.new()
	t.get_root().add_child(walker)
	views.focus_node = walker
	views.clock.hours += 1.0
	views._rebuild_models()
	t.check(views._model_nodes.total() == drawn, "on the hour every plant stays drawn while the looks are found again (%d left)" % views._looks_left.size())
	var steps := 0
	while not views._looks_left.is_empty() and steps < 2000:
		views._step_looks()
		steps += 1
	var fresh := true
	for id in ids:
		if id != ids[3]:
			fresh = fresh and int(views._looks.near(id)[0]) == floori(views.clock.hours)
	t.check(fresh and steps < 2000, "and all are found in the next frames (%d)" % steps)
	views._rebuild_models()
	t.check(views._model_nodes.total() == drawn and views._looks_left.is_empty(), "then the models are placed once more, none left out")
	var tile := EntityViews.tile_of(Vector3(3, 0, 3))
	steps = 0
	views._tile_budget_us = 500
	while not views._warm_tile(tile, Time.get_ticks_usec()) and steps < 5000:
		steps += 1
	t.check(steps < 5000 and views._looks.far_ready(ids[1]), "a tile's plants are looked at within the frame's time too, the tile built once they are all in (%d frames)" % steps)
	# A square of models with the same plants keeps what it was sent.
	var cells := ModelNodes.new(views)
	var hold := MultiMeshInstance3D.new()
	hold.multimesh = MultiMesh.new()
	hold.multimesh.mesh = BoxMesh.new()
	var band := ModelFade.band(ModelFade.NO_FADE_IN, Vector2(30, 32))
	var at := func(x: float) -> Array: return [Transform3D(Basis(), Vector3(x, 0, 3)), Color.WHITE, band]
	var a: Array = at.call(1.0)
	cells.place_cells("p", hold, [a, at.call(20.0)])
	var mm: MultiMesh = (cells._pools["p"][Vector2i(0, 0)] as MultiMeshInstance3D).multimesh
	var mm2: MultiMesh = (cells._pools["p"][Vector2i(1, 0)] as MultiMeshInstance3D).multimesh
	mm.visible_instance_count = 0   # marks what a square sent again would lose
	mm.instance_count = 0
	cells.place_cells("p", hold, [a, at.call(20.0), at.call(21.0)])
	t.check(mm.instance_count == 0 and mm2.instance_count == 2, "a square whose plants are the same isn't sent again, one with another plant is")
	cells.place_cells("p", hold, [])
	cells.place_cells("p", hold, [a])
	t.check(cells.count("p") == 1, "a square that was dropped is sent whole when it comes back")
	hold.free()
	walker.queue_free()
	views.queue_free()
	ents.queue_free()
