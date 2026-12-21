extends RefCounted
## Smoke checks for single-node views parked far from the camera (question
## 1602, memory given back as players explore; FarNodes): logs, stumps, fire
## pits and traps beyond the view distance get no node until their tile
## comes into range, and lose it again once left far behind; the entities
## don't change. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func _log_at(p: Vector3) -> Dictionary:
	return {"type": "log", "species": "birch", "condition": "deadwood", "pos": p, "dir": Vector3(1, 0, 0), "length": 2.0, "radius": 0.12, "bark": 0}


## A log is drawn by its block's batch (LogBatches, question 1551) or, felled
## just now or of a species without bark art, by a node.
static func _drawn(views: EntityViews, id: int) -> bool:
	return views._nodes.has(id) or views._log_batches.has(id)


static func run(t) -> void:
	print("-- far logs, stumps, fire pits and traps parked without a node")
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	views.set_view_distance(96.0)
	views.focus_node = focus
	var near_id := ents.add(_log_at(Vector3(4, 0, 4)), false)
	var far_id := ents.add(_log_at(Vector3(1004, 0, 4)), false)
	views._process(0.0)
	t.check(_drawn(views, near_id) and not _drawn(views, far_id) and views._far.is_parked(far_id),
		"a log beyond the view distance is not drawn, only a place in its tile's list")
	t.check(ents.entities.has(far_id), "the log itself stays in the world")
	var before: Dictionary = (ents.get_entity(far_id) as Dictionary).duplicate(true)
	ents.changed(far_id)
	t.check(views._far.is_parked(far_id) and not _drawn(views, far_id), "a change to it far away keeps it parked")
	focus.position = Vector3(1000, 0, 0)
	for i in 3:
		views._process(0.0)
	t.check(_drawn(views, far_id) and not views._far.is_parked(far_id), "it is made once the player comes near")
	t.check(not _drawn(views, near_id) and views._far.is_parked(near_id), "and the log left far behind loses its node")
	t.check(ents.get_entity(far_id) == before, "the entity is just as it was")
	ents.remove(near_id)
	t.check(not views._far.is_parked(near_id) and not views._far.tile_of_id.has(near_id), "removing a parked log forgets it")
	focus.position = Vector3(0, 0, 0)
	var fire_id := ents.add(Fires.make_fire(Vector3(2000, 0, 4)), false)
	views._process(0.0)
	t.check(views._far.is_parked(fire_id) and not views._nodes.has(fire_id), "a far fire pit is parked too")
	# Without a focus (tests, tools) every one is made at once, as before.
	var plain := EntityViews.new(ents)
	t.get_root().add_child(plain)
	plain._on_reset()
	ents.add(_log_at(Vector3(3004, 0, 4)), false)
	t.check(plain._far.parked.is_empty(), "without a player to stream around nothing is parked")
	plain.queue_free()
	views.queue_free()
	focus.queue_free()
	ents.queue_free()
