extends RefCounted
## Smoke checks for the trails pressed into deep snow (Kyle, 2026-12-28:
## "maybe we should leave a trail in the snow"; SnowTrails, SnowTrailViews) and
## the grass that deep snow hides ("snow should not show the grass in it").
## Turns seasons on for the snow and puts the fixed climate back.


static func run(t) -> void:
	print("-- snow trails: walking presses a path into deep snow; deep snow hides the grass")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(160, 470)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the snow trail tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_h := a.clock.hours
	var saved_trails := a.trails
	a.trails = Trails.new_state()
	var b := Vector3i(site.x + 2, w.surface_block_y(site.x + 2, site.z + 2), site.z + 2)
	for dx in range(-1, 6):
		for dz in range(-1, 3):
			w.set_block(b.x + dx, b.y, b.z + dz, VoxelDefs.SAND)
			w.set_block(b.x + dx, b.y + 1, b.z + dz, VoxelDefs.AIR)
	_walk(a, "player", b, 0.0, 3.0)
	t.check(SnowTrails.all(a).is_empty(), "no snow, no trail")
	Climate.set_fixed(false)
	Snow.reset()
	var pos := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	var h := _deep_hour(a, pos)
	t.check(h >= 0.0, "a winter hour with deep snow was found")
	if h >= 0.0:
		a.clock.hours = h
		_paths(t, a, b, pos)
		_light(t, a, b)
		_fills(t, a, b, pos, h)
		_drawn(t, a, w, b, h)
		_sync(t, a, b)
		_grass(t, a, w, b, h)
	Climate.set_fixed(true)
	Snow.reset()
	a.trails = saved_trails
	a.clock.hours = saved_h


## The first hour from now, within two years, with 25 cm of snow or more.
static func _deep_hour(a: GameAuthority, pos: Vector3) -> float:
	var h := floorf(a.clock.hours)
	while h < a.clock.hours + Calendar.year_days() * 48.0:
		if Snow.lying_cm(a.world, pos, h) >= 25.0:
			return h
		h += 1.0
	return -1.0


## Walk east along the middle of the row of block b, from x0 to x1 metres past it.
static func _walk(a: GameAuthority, walker: String, b: Vector3i, x0: float, x1: float, z := 0.5) -> void:
	var at := Vector3(b.x + x0, b.y + 1.0, b.z + z)
	for i in roundi((x1 - x0) / 0.1):
		var to := at + Vector3(0.1, 0, 0)
		Trails.step(a, walker, at, to)
		at = to


static func _paths(t, a: GameAuthority, b: Vector3i, pos: Vector3) -> void:
	var depth := Snow.lying_cm(a.world, pos, a.clock.hours)
	var c := SnowTrails.cfg()
	_walk(a, "player", b, -0.5, 3.5)
	var k := Vector2i(b.x + 1, b.z)
	t.check(SnowTrails.all(a).has(k) and SnowTrails.all(a).has(k + Vector2i(1, 0)), "walking through deep snow leaves a trail on every column crossed")
	if not SnowTrails.all(a).has(k):
		return
	var on := Vector3(k.x + 0.5, b.y + 1.0, k.y + 0.5)
	var first := SnowTrails.groove_at(a, on)
	t.check(t._approx(first, depth * float(c["first"]), 0.1), "the first walk presses it down by its share (%.1f of %.1f cm)" % [first, depth])
	t.check(SnowTrails.groove_at(a, on + Vector3(0, 0, 0.45)) == 0.0 and SnowTrails.groove_at(a, on - Vector3(0, 0, 0.45)) == 0.0, "the snow either side of the path stands")
	_walk(a, "player", b, -0.5, 3.5)
	var second := SnowTrails.groove_at(a, on)
	t.check(t._approx(second - first, depth * float(c["again"]), 0.1), "walked again it goes deeper (%.1f cm)" % second)
	for i in 8:
		_walk(a, "player", b, -0.5, 3.5)
	t.check(t._approx(SnowTrails.groove_at(a, on), depth * float(c["most"]), 0.1), "but never through to the ground")
	_ease(t, a, on, depth)
	a.trails["snow"] = {}
	Trails.step(a, "player", on + Vector3(0, 1.0, 0), on + Vector3(0.5, 1.0, 0))
	t.check(SnowTrails.all(a).is_empty(), "a jump over the snow presses nothing")


## A path trodden down is easier to walk; breaking a new one isn't (Kyle, question 109702).
static func _ease(t, a: GameAuthority, on: Vector3, depth: float) -> void:
	var slow := Snow.walk_mult(a.world, on, a.clock.hours)
	var ease := SnowTrails.walk_ease(a, on, Vector3(1, 0, 0))
	var left := depth - SnowTrails.groove_at(a, on)
	t.check(ease > 1.0 and t._approx(slow * ease, Snow.depth_mult(left), 0.001) and slow * ease <= 1.0,
		"a trodden path slows only by the snow left in it (x%.2f, x%.2f beside it)" % [slow * ease, slow])
	t.check(SnowTrails.walk_ease(a, on, Vector3(0, 0, 1)) == 1.0, "stepping off it is as slow as before")
	t.check(SnowTrails.walk_ease(a, on, Vector3.ZERO) == 1.0, "standing still changes nothing")
	a.trails["snow"] = {}
	var worst := 1.0
	for way: Vector3 in [Vector3(1, 0, 0), Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 0.4).normalized()]:
		a.trails["snow"] = {}
		var at := on
		for i in 20:
			Trails.step(a, "player", at, at + way * 0.05)
			at += way * 0.05
			worst = maxf(worst, SnowTrails.walk_ease(a, at, way))
	t.check(worst == 1.0, "breaking a new path is no faster for the snow the walker's own feet press")


static func _light(t, a: GameAuthority, b: Vector3i) -> void:
	var on := Vector3(b.x + 1.5, b.y + 1.0, b.z + 0.5)
	_walk(a, "hare", b, 0.0, 3.0)
	var hare := SnowTrails.groove_at(a, on)
	a.trails["snow"] = {}
	_walk(a, "red_deer", b, 0.0, 3.0)
	var deer := SnowTrails.groove_at(a, on)
	t.check(hare > 0.0 and deer > hare * 3.0, "a deer ploughs a path, a hare hardly sinks in (%.1f and %.1f cm)" % [deer, hare])
	a.trails["snow"] = {}


static func _fills(t, a: GameAuthority, b: Vector3i, pos: Vector3, h: float) -> void:
	var k := Vector2i(b.x + 1, b.z)
	var lat := Climate.latitude_at(a.world, pos)
	var cool := Climate.cool_at(a.world, pos)
	t.check(Snow.fallen_cm(h - 200.0, h, lat, cool) >= Snow.depth_cm(h, lat, cool) - Snow.depth_cm(h - 200.0, lat, cool) - 0.01, "the snow fallen counts every rise")
	_walk(a, "player", b, -0.5, 3.5)
	var p: Array = SnowTrails.all(a)[k]
	var fresh := SnowTrails.groove(a, k, p)
	a.clock.hours = h + 10.0
	var later := SnowTrails.groove(a, k, p)
	var gone := 10.0 * float(SnowTrails.cfg()["fill_cm_per_h"]) + Snow.fallen_cm(h, h + 10.0, lat, cool) * float(SnowTrails.cfg()["new_snow_fill"])
	t.check(later < fresh and later <= maxf(0.0, fresh - gone) + 0.2, "it fills in with drift and new snow (%.1f to %.1f cm in ten hours)" % [fresh, later])
	a.clock.hours = h + 24.0 * 30.0
	t.check(SnowTrails.groove(a, k, p) == 0.0, "a month later it is gone")
	SnowTrails.fade(a)
	t.check(SnowTrails.all(a).is_empty(), "and forgotten")
	a.clock.hours = h


static func _drawn(t, a: GameAuthority, w: VoxelWorld, b: Vector3i, h: float) -> void:
	var blocks := ShaderMaterial.new()
	var water := ShaderMaterial.new()
	var sv := SnowView.new(w, blocks, water)
	var at := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	for i in 4000:
		sv.update(h, at)
		if sv._shown_edit == w.edit_count and sv._build_row < 0:
			break
	sv.update(h, at)
	t.check(sv.has_layer(b.x + 1, b.z, b.y + 1.0) and not sv.has_layer(b.x + 1, b.z, b.y + 3.0), "the raised layer stands on the site")
	_walk(a, "player", b, -0.5, 3.5)
	var v := SnowTrailViews.new()
	t.root.add_child(v)
	v.set_process(false)
	v.setup(a, null, sv)
	v.scan(at)
	t.check(v.drawn() == SnowTrails.all(a).size() and v.drawn() >= 4, "every trodden column is drawn (%d)" % v.drawn())
	t.check(v._out.count(255) == v.drawn(), "and taken out of the plain layer")
	v.scan(at + Vector3(200, 0, 0))
	t.check(v.drawn() == 0 and v._out.count(255) == 0, "none from far off")
	v.queue_free()
	sv.free()
	a.trails["snow"] = {}


static func _sync(t, a: GameAuthority, b: Vector3i) -> void:
	Trails.track_changes(a.trails)
	_walk(a, "player", b, -0.5, 1.5)
	var notes: Dictionary = Trails.take_changes(a.trails)
	Trails.stop_tracking(a.trails)
	t.check((notes["snow"] as Dictionary).has(Vector2i(b.x + 1, b.z)) and NetInterest.TRAIL_PARTS.has("snow"), "co-op: a trodden column is noted for the players near it")
	t.check(Trails.from_save(Trails.to_save(a.trails))["snow"] == a.trails["snow"], "trails in snow are saved and loaded")
	t.check((Trails.from_save({"wear": {}})["snow"] as Dictionary).is_empty(), "a save from before them loads with none")
	var most := int(SnowTrails.cfg()["max"])
	var full := {}
	for i in most:
		full[Vector2i(i, -5000)] = [1, 5.0, a.clock.hours, 1.0]
	a.trails["snow"] = full
	_walk(a, "player", b, -0.5, 0.5)
	t.check(SnowTrails.all(a).size() == most and not SnowTrails.all(a).has(Vector2i(0, -5000)), "past the cap the oldest go")
	a.trails["snow"] = {}


## A grass block with a stand on it, buried at this depth and not without snow.
static func _grass(t, a: GameAuthority, w: VoxelWorld, b: Vector3i, h: float) -> void:
	var g := Vector3i(-1, -1, -1)
	for r in range(4, 60):
		for d in range(-r, r + 1):
			for q in [Vector2i(d, -r), Vector2i(d, r), Vector2i(-r, d), Vector2i(r, d)]:
				var x: int = b.x + q.x
				var z: int = b.z + q.y
				var y := TallGrass.stand_y(w, x, z)
				if g.y < 0 and y >= 0 and not TallGrass.cleared_at(a, Vector3i(x, y, z)) and Snow.lying_cm(w, Vector3(x + 0.5, TallGrass.stand_base(w, x, y, z), z + 0.5), h) >= TallGrass.bury_cm():
					g = Vector3i(x, y, z)
		if g.y >= 0:
			break
	t.check(g.y >= 0, "found a stand of grass in the open under deep snow")
	if g.y < 0:
		return
	t.check(TallGrass.buried(a, g) and TallGrass.at_block(a, g) < 0.0, "deep snow buries it: nothing there to pull")
	t.check(not bool(TallGrass.gather(a, 1, g).get("ok", false)), "and pulling it gives nothing")
	Climate.set_fixed(true)
	t.check(not TallGrass.buried(a, g) and TallGrass.at_block(a, g) >= 0.0, "with no snow it stands there again")
	Climate.set_fixed(false)
