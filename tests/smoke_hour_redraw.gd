extends RefCounted
## Smoke checks for the hour's redraw of the tree and plant tiles (the tree
## stutter in Block's F10 run, 2026-12-25; docs/report/2026-12-26-hour-redraw.md).
## Every game hour EntityViews draws its built tiles again so plants move
## through their stages. Each near tile rebuilt that way used to ask for every
## model near the camera to be found again, about 10 ms a frame for the first
## frames after the hour. Now the hour asks for the near models once, and a
## tile drawn again only for the hour (or the tide) doesn't ask again; a tile
## whose things changed still does. Found and run by tests/step_finder.gd.


static func run(t) -> void:
	print("-- the hour's redraw of the tree tiles")
	var em: EntityManager = t.entities
	var site: Vector3i = t._find_flat_site(120, 140)
	var focus := Node3D.new()
	t.root.add_child(focus)
	focus.global_position = Vector3(site)
	var clock := GameClock.new()
	clock.hours = floorf(GameClock.START_HOUR + 30.0) + 0.5
	var ev := EntityViews.new(em)
	t.root.add_child(ev)
	ev.clock = clock
	ev.set_view_distance(96.0)
	ev.focus_node = focus
	ev._on_reset()
	ev.build_near_now()
	ev._focus = focus.global_position   # as a camera there would set it
	ev._built_far = true
	# Settle: the first frame takes the clock's hour, then drain what it marked.
	var guard := 0
	ev._process(0.0)
	while (not ev._dirty_tiles.is_empty() or ev._models_dirty) and guard < 400:
		ev._process(0.0)
		guard += 1
	t.check(ev._dirty_tiles.is_empty() and ev._restyle_tiles.is_empty() and not ev._models_dirty and ev._tiles.size() > 0,
		"the tree tiles settle with nothing left to draw (%d tiles built)" % ev._tiles.size())
	var near_r := maxf(EntityViews.MODEL_FAR_M, ev._built_near_m) + EntityViews.MODEL_REFOCUS_M + EntityViews.MODEL_JITTER_M
	var k := EntityViews.tile_of(focus.global_position)
	t.check(ev._tiles.has(k) and EntityViews._tile_dist(k, ev._focus) <= near_r, "the tile under the player is built and near the camera")

	# The hour turns: every built tile is drawn again, the near models found once.
	clock.hours += 1.0
	ev._process(0.0)
	var not_restyle := 0
	for d in ev._dirty_tiles:
		if not ev._restyle_tiles.has(d):
			not_restyle += 1
	t.check(not ev._models_dirty and not_restyle == 0 and ev._restyle_tiles.size() == ev._dirty_tiles.size(),
		"after the hour turns every tile still to draw is drawn for the hour only (%d left) and the near models were found once" % ev._dirty_tiles.size())
	var asked := false
	guard = 0
	while not ev._dirty_tiles.is_empty() and guard < 400:
		ev._rebuild_tiles()
		asked = asked or ev._models_dirty
		guard += 1
	t.check(ev._dirty_tiles.is_empty() and ev._restyle_tiles.is_empty() and not asked,
		"drawing the tiles again for the hour doesn't find the near models again for each tile")
	# The near tile itself, drawn for the hour only: no new search.
	ev._dirty_tiles[k] = true
	ev._restyle_tiles[k] = true
	ev._models_dirty = false
	ev._build_tile(k)
	ev._dirty_tiles.erase(k)
	t.check(not ev._models_dirty and not ev._restyle_tiles.has(k), "a near tile drawn again for the hour only leaves the near models as they are")

	# A thing near the player changes: its tile still asks for the near models.
	var near: Array = em.within_xz(focus.global_position, 30.0, ["tree", "plant"])
	var e: Dictionary = {}
	for n in near:
		if EntityViews.tile_of(n["pos"]) == k:
			e = n
			break
	t.check(not e.is_empty(), "a tree or plant stands in the tile under the player")
	if not e.is_empty():
		ev._restyle_tiles[k] = true   # marked for the hour, then something in it changes
		em.changed(int(e["id"]))
		t.check(ev._dirty_tiles.has(k) and not ev._restyle_tiles.has(k), "a change to a thing in a tile marked for the hour makes it a real change")
		ev._models_dirty = false
		ev._build_tile(k)
		ev._dirty_tiles.erase(k)
		t.check(ev._models_dirty, "a near tile whose things changed still finds the near models again")
	ev.queue_free()
	focus.queue_free()
	clock.free()
