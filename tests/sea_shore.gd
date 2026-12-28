extends RefCounted
## A stretch of open coast for the sea's smoke checks: plain sand, open water
## straight out from it, no river mouth. The seas are wide and joined up, with
## islands, rock shelves, lagoons and muddy deltas along them (Kyle, 2026-12-28; pull
## request 1083), so the shore straight in from a sea's middle can be any of
## those, each with depths and a bed of its own and checks of its own.


const OPEN_M := 320.0   # open water at least this far out


## [the shore, the way inland from it], on the sea nearest the start: straight
## in from its middle toward the start where that will do, else the nearest
## way turned to either side that does.
static func open_shore(s: int) -> PackedVector2Array:
	var lk := Basins.lake(Basins._near_sea(s), s)
	var mid := Vector2(lk.x, lk.y)
	var first := (Vector2(512.0, 512.0) - mid).normalized()
	var w := VoxelWorld.new()
	var gen := WorldGenerator.new(w, s)
	# Straight out from the shore rather than slanting along it, if any way does.
	for steep: float in [0.85, 0.75, 0.6]:
		for turn in range(0, 64):
			@warning_ignore("integer_division")
			var toward := first.rotated(0.05 * ((turn + 1) / 2) * (1.0 if turn % 2 == 0 else -1.0))
			var shore := shore_from(mid, toward, s)
			if _plain(shore, toward, s, steep) and _no_delta(gen, shore, toward):
				w.free()
				return PackedVector2Array([shore, toward])
	w.free()
	return PackedVector2Array([shore_from(mid, first, s), first])


## The mainland's shore from `mid` out at sea along `toward`, past any island.
static func shore_from(mid: Vector2, toward: Vector2, s: int) -> Vector2:
	for i in 100:
		if Basins.sea_dist_at(mid.x + toward.x * i * 16.0, mid.y + toward.y * i * 16.0, s, false) >= 0.0:
			for k in range(maxi(i * 4 - 4, 0), i * 4 + 1):
				var p := mid + toward * (k * 4.0)
				if Basins.sea_dist_at(p.x, p.y, s, false) >= 0.0:
					return p
	return mid


static func _plain(shore: Vector2, toward: Vector2, s: int, steep: float) -> bool:
	var side := Vector2(-toward.y, toward.x)
	for k in range(-5, 6):
		var p := shore + side * (k * 8.0)
		if TidePools.rocky(p.x, p.y, s) > TidePools.ROCKY_FROM - 0.03:
			return false
	if Basins.sea_dist_at(shore.x + toward.x * 60.0, shore.y + toward.y * 60.0, s) < 30.0:
		return false   # a spit
	for c in Basins.seas_at(shore.x, shore.y, s):
		if c.w == SeaPlaces.LAGOON_W and shore.distance_to(Vector2(c.x, c.y)) < c.z + 60.0:
			return false   # a lagoon's pebble bar, with no sand
	var m := 20.0
	while m <= OPEN_M:
		var p := shore - toward * m
		if Basins.sea_dist_at(p.x, p.y, s) > -steep * m:
			return false   # an island, a bay's far side
		m += 20.0
	return true


static func _no_delta(gen: WorldGenerator, shore: Vector2, toward: Vector2) -> bool:
	var b := Basins.cell_of(shore.x, shore.y)
	var rect := Rect2(shore - Vector2(90.0, 90.0), Vector2(180.0, 180.0)).expand(shore - toward * 200.0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if not Deltas.near(gen._basin(b + Vector2i(dx, dz))["chans"], rect).is_empty():
				return false
	return true
