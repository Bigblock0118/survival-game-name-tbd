extends RefCounted
## Smoke checks for the wildwood's leaf litter floor wearing into trails and
## creeping back each autumn (Block, question 3307 (a), 2026-12-24): litter
## trodden enough becomes trail earth like grass; bare ground under beeches
## and lindens takes litter again, not grass, and only in autumn. Kept in its
## own file; run from smoke_test.gd with `t` = the smoke test. Sets up what it
## needs itself (the first map has no wildwood, so it lays the litter block and
## a beech by hand), so it passes run alone (--only).


static func run(t, site: Vector3i) -> void:
	print("-- leaf litter trails")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the litter trail tests")
	if site == Vector3i(-1, -1, -1):
		return
	var ff := Trails.litter()
	t.check(ff == BlockRegistry.id("forest_floor") and Trails.wears(ff) and Trails.wears(VoxelDefs.GRASS) and not Trails.wears(VoxelDefs.SAND),
		"leaf litter wears like grass, sand doesn't")
	var saved_hours: float = a.clock.hours
	var saved_trails: Dictionary = a.trails
	var saved_bare: Dictionary = a.grass["bare"]
	a.trails = Trails.new_state()
	a.trails["seeded"] = true
	var b := Vector3i(site.x + 2, site.y, site.z + 2)
	var k := Vector2i(b.x, b.z)
	var kept_top := w.ground_block(b.x, b.y, b.z)
	w.set_ground(b.x, b.y, b.z, ff)

	# Wearing: a few passes leave litter, enough of them make trail earth.
	Trails.tread(a, b, Trails.stage_at("trodden") + 1.0)
	t.check(w.ground_block(b.x, b.y, b.z) == ff, "lightly trodden leaf litter stays litter")
	Trails.tread(a, b, Trails.stage_at("bare"))
	t.check(w.ground_block(b.x, b.y, b.z) == Trails.trail_earth(), "leaf litter walked into a trail becomes trail earth")

	# A trail still in use keeps it bare, autumn or not.
	_set_season(a, "autumn")
	a.grass["bare"] = {k: a.clock.hours}
	var tree_at := Vector3(b.x + 3.5, b.y + 1.0, b.z + 0.5)
	var tid := ents.add({"type": "tree", "species": "beech", "pos": tree_at, "radius": 0.35, "height": 18.0}, true)
	PlantSpread.creep_grass(a, 24.0 * 20.0)
	t.check(w.ground_block(b.x, b.y, b.z) == Trails.trail_earth(), "a trail in use stays bare under the beeches")

	# Left unused under a beech: no grass creeps in through spring and summer,
	# even with grass right beside it.
	(a.trails["wear"] as Dictionary).erase(k)
	t.check(PlantSpread.litter_ground(a, k), "ground beside a beech is litter ground")
	var side := Vector3i(b.x - 1, b.y, b.z)
	var kept_side := w.ground_block(side.x, side.y, side.z)
	w.set_ground(side.x, side.y, side.z, VoxelDefs.GRASS)
	_set_season(a, "summer")
	a.grass["bare"] = {k: a.clock.hours}
	PlantSpread.creep_grass(a, 24.0 * 20.0)
	t.check(w.ground_block(b.x, b.y, b.z) == Trails.trail_earth() and (a.grass["bare"] as Dictionary).has(k),
		"under a beech no grass creeps back in summer, and the ground stays watched")
	# In autumn the falling leaves cover it.
	_set_season(a, "autumn")
	var turned := 0
	for i in 40:
		turned += PlantSpread.creep_grass(a, 24.0)
		a.clock.hours += 1.0
		if w.ground_block(b.x, b.y, b.z) == ff:
			break
	t.check(w.ground_block(b.x, b.y, b.z) == ff and not (a.grass["bare"] as Dictionary).has(k),
		"in autumn leaf litter creeps back over the unused trail (%d turned)" % turned)

	# With no beech or linden near (and no generated litter floor) grass comes back as before.
	ents.remove(tid)
	t.check(not PlantSpread.litter_ground(a, k), "away from beeches and lindens it is not litter ground")
	w.set_ground(b.x, b.y, b.z, VoxelDefs.DIRT)
	a.grass["bare"] = {k: a.clock.hours}
	_set_season(a, "summer")
	for i in 200:
		PlantSpread.creep_grass(a, 24.0)
		a.clock.hours += 1.0
		if w.ground_block(b.x, b.y, b.z) == VoxelDefs.GRASS:
			break
	t.check(w.ground_block(b.x, b.y, b.z) == VoxelDefs.GRASS, "bare dirt away from the wildwood still greens over with grass")

	w.set_ground(b.x, b.y, b.z, kept_top)
	w.set_ground(side.x, side.y, side.z, kept_side)
	a.grass["bare"] = saved_bare
	a.trails = saved_trails
	a.clock.hours = saved_hours


## Move the clock forward to the start of `season` plus a few days.
static func _set_season(a: GameAuthority, season: String) -> void:
	for i in 120:
		if Calendar.season(a.clock.hours) == season:
			return
		a.clock.hours += 24.0
