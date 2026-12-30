extends RefCounted
## Smoke checks for the great cavern (Block, 2026-12-30; GreatCavern). Found
## and run by itself (smoke_NAME.gd).
##
## The cavern lies further out than the test world's one map reaches, so this
## step makes a world of its own with the game's span and leaves the shared one
## alone.

const SEED := 20261215


static func run(t) -> void:
	print("-- The great cavern: the place, the way in, the hall and its vein, the crag, finding it")
	var w := VoxelWorld.new()
	var span := WorldGenerator.SPAN_REGIONS
	w.set_span(span, span, span, span)
	w.keep_m = 1.0
	w.generate(SEED, true, [Vector3(118, 100, 118)])
	var s := GreatCavern.of(w)
	t.check(not s.is_empty(), "a world of the game's size has a great cavern")
	if s.is_empty():
		w.free()
		return
	_site(t, w, s)
	var ents := EntityManager.new()
	GeneratedEntities.spawn_all(w, ents)
	w.region_built.connect(func(_r: Vector2i, list: Array) -> void: GeneratedEntities.add_region(w, ents, list, false))
	var pos: Vector3 = s["pos"]
	w.ensure_regions_near([pos], 160.0)
	var bbox: Rect2i = s["bbox"]
	for cz in range(bbox.position.y >> 4, ((bbox.end.y - 1) >> 4) + 1):
		for cx in range(bbox.position.x >> 4, ((bbox.end.x - 1) >> 4) + 1):
			for cy in w.levels(cx, cz):
				w.get_block(cx * 16, cy * 16, cz * 16)
	_way(t, w, s)
	_hall(t, w, s)
	_crag(t, w, s)
	_ground(t, w, ents, s)
	var clock := GameClock.new()
	var a := GameAuthority.new()
	a.setup(w, ents, clock)
	a.add_player(1, pos + Vector3(200, 0, 0))
	_finding(t, a, s)
	_mist(t, w, s)
	w.prefill_poll(true)
	a.free()
	clock.free()
	ents.free()
	w.free()


static func _site(t, w: VoxelWorld, s: Dictionary) -> void:
	var c := GreatCavern.cfg()
	var near: Array = SettlementSites.cfg()["first_near"]
	var pos: Vector3 = s["pos"]
	var d := Vector2(pos.x - float(near[0]), pos.z - float(near[1])).length()
	var band: Array = c["from_m"]
	t.check(d >= float(band[0]) - 2.0 and d <= float(band[1]) + 2.0, "it is %.0f m from where a new game starts" % d)
	t.check(GreatCavern.find(w.gen) == s, "the same seed gives the same place")
	var region: Vector2i = s["region"]
	var inner := Rect2i(region * WorldGenerator.REGION, Vector2i.ONE * WorldGenerator.REGION)
	t.check(inner.encloses(s["bbox"]) and GreatCavern.may_hold(region), "it lies inside one region")
	t.check(not GreatCavern.may_hold(Vector2i.ZERO), "the start region never searches for it")


## The road a cart takes: a floor that steps down a block at a time, with room
## over it.
static func _way(t, w: VoxelWorld, s: Dictionary) -> void:
	var steps_ok := true
	var room_ok := true
	var last: int = s["f0"]
	for u in range(0, int(s["len"]) + 12):
		var f := GreatCavern.floor_at(s, float(u))
		steps_ok = steps_ok and last - f >= 0 and last - f <= 1
		last = f
		for v: float in [-1.0, 0.0, 1.0]:
			var p := GreatCavern.point(s, float(u), v, 0.0)
			var x := floori(p.x)
			var z := floori(p.z)
			var here := GreatCavern.floor_at(s, float(u))
			# A column's own floor may be a step from its neighbour's.
			for y in range(here + 1, here + 3):
				room_ok = room_ok and w.get_block(x, y, z) == VoxelDefs.AIR
			room_ok = room_ok and w.get_block(x, here - 2, z) != VoxelDefs.AIR
	t.check(steps_ok and last == int(s["f"]), "the way runs down one block at a time to the hall floor")
	t.check(room_ok, "the way is open with a floor under it")
	var front := GreatCavern.point(s, -4.0, 0.0, 0.0)
	t.check(absi(w.surface_block_y(floori(front.x), floori(front.z)) + 1 - int(s["f0"])) <= 1, "the land before the mouth is level with it")


static func _hall(t, w: VoxelWorld, s: Dictionary) -> void:
	var c := GreatCavern.cfg()
	var bbox: Rect2i = s["bbox"]
	var f: int = s["f"]
	var copper := BlockRegistry.id("copper_ore")
	var grey := BlockRegistry.id("grey_copper_ore")
	var count := [0, 0, 0, 0]   # copper, grey, water, open floor
	var differ := 0
	for z in range(bbox.position.y, bbox.end.y):
		for x in range(bbox.position.x, bbox.end.x):
			for y in range(f - 2, f + int(c["hall_height"]) + 2):
				var b := w.get_block(x, y, z)
				if b == copper:
					count[0] += 1
				elif b == grey:
					count[1] += 1
				elif b == VoxelDefs.WATER:
					count[2] += 1
				elif b == VoxelDefs.AIR and y == f:
					count[3] += 1
				if b != VoxelDefs.SUBDIV and b != w.gen.gen_block(x, y, z):
					differ += 1
	var ore: int = count[0] + count[1]
	t.check(count[3] > 700, "the great hall's floor is wide (%d blocks)" % count[3])
	t.check(ore >= 220 and ore <= 520, "a band of copper ore runs round its walls (%d blocks)" % ore)
	var share := float(count[1]) / maxf(1.0, ore)
	t.check(share > 0.15 and share < 0.55, "about a third of it is grey ore (%.2f)" % share)
	t.check(count[2] >= 40, "a still pool lies in it (%d blocks of water)" % count[2])
	t.check(differ == 0, "the chunks match the generator block for block (%d differ)" % differ)


static func _crag(t, w: VoxelWorld, s: Dictionary) -> void:
	var bbox: Rect2i = s["bbox"]
	var top := 0
	for z in range(bbox.position.y, bbox.end.y):
		for x in range(bbox.position.x, bbox.end.x):
			if GreatCavern.crag_rise(s, x, z) > 0:
				top = maxi(top, w.surface_block_y(x, z) - int(s["f0"]))
	t.check(top >= 10, "a pale crag stands %d blocks over the mouth" % top)


static func _ground(t, w: VoxelWorld, ents: EntityManager, s: Dictionary) -> void:
	var mouth := GreatCavern.point(s, -4.0, 0.0, (s["pos"] as Vector3).y)
	var trees := 0
	for e: Dictionary in ents.near(mouth, 4.0, "tree"):
		if GreatCavern.keeps_clear(w, e["pos"]):
			trees += 1
	t.check(trees == 0, "no tree stands in the way in")


static func _finding(t, a: GameAuthority, s: Dictionary) -> void:
	var said: Array[String] = []
	a.feedback.connect(func(_pid, text): said.append(str(text)))
	GreatCavern.step(a, 1)
	t.check(said.is_empty(), "nothing is told from far off")
	# The elder draws it on a map that doesn't reach that far.
	var near: Array = SettlementSites.cfg()["first_near"]
	var map := Quality.make_stack("map_bark")
	Maps.settle(a, map)
	Maps.record(a, 1, map, Vector3(float(near[0]), 100.0, float(near[1])), 0.0)
	a.inventory(1)["hotbar"][7] = map
	t.check(GreatCavern.tell(a, 1), "the elder draws it on a bark map from far off")
	var signs := 0
	for pg: Dictionary in Maps.data(map)["pages"]:
		for sg: Dictionary in pg.get("signs", []):
			signs += 1 if str(sg["name"]) == str(GreatCavern.cfg()["map_name"]) else 0
	t.check(signs == 1 and not GreatCavern.tell(a, 1), "one sign, on a page of its own, and only once (%d)" % signs)
	a.players[1]["pos"] = s["pos"]
	GreatCavern.step(a, 1)
	GreatCavern.step(a, 1)
	var found := said.filter(func(x: String) -> bool: return x == str(GreatCavern.cfg()["found"]))
	t.check(found.size() == 1 and Journal.has(a, 1, GreatCavern.FOUND), "walking up to it is told once and noted in the journal")
	var line := ""
	for en: Dictionary in Journal.entries(a, 1):
		if str(en["k"]) == GreatCavern.FOUND:
			line = Journal.line(en)
	t.check(line.contains("great cavern"), "the journal line reads: %s" % line)


static func _mist(t, w: VoxelWorld, s: Dictionary) -> void:
	var pos: Vector3 = s["pos"]
	var fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var mornings := 0
	var noons := 0
	for d in 20:
		mornings += 1 if GreatCavern.mist_at(w, pos, d * 24.0 + 6.0) != null else 0
		noons += 1 if GreatCavern.mist_at(w, pos, d * 24.0 + 13.0) != null else 0
	t.check(mornings > 0 and noons == 0, "mist breathes out on cold mornings (%d of 20) and never at noon" % mornings)
	t.check(GreatCavern.mist_at(w, pos + Vector3(2000, 0, 0), 6.0) == null, "and is not drawn from far away")
	Climate.set_fixed(fixed)
