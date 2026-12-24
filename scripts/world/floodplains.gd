class_name Floodplains
## Finding a floodplain for the F6 panel's "To the nearest floodplain"
## (testing pull request 582). The plain lies only where the land beside a
## basin river is low (WorldGenerator.FLOOD_W), so this walks the nearest
## basin rivers, makes the land at each place it tries, and asks the soil.

const REACH_REGIONS := 3   # regions out from the player's to look for basin rivers
const STEP_M := 96.0       # metres between places tried along a river
const TRIES := 14          # places made and asked at most (each makes its land)
const SIDE_M := [24.0, 40.0, 56.0]   # metres out from the river's line, both sides


## A point on a floodplain near `from`, or Vector2.INF when the nearest
## basin rivers have none. Makes the land at each place it tries (slow, main
## thread: a debug action only).
static func nearest(world: VoxelWorld, from: Vector2) -> Vector2:
	var gen: WorldGenerator = world.gen
	var r0 := Vector2i(floori(from.x / WorldGenerator.REGION), floori(from.y / WorldGenerator.REGION))
	# Points along every basin river nearby, with the river's direction there.
	var pts := PackedVector2Array()
	var dirs := PackedVector2Array()
	var seen := {}
	for dz in range(-REACH_REGIONS, REACH_REGIONS + 1):
		for dx in range(-REACH_REGIONS, REACH_REGIONS + 1):
			for ch in gen._chans_of(r0 + Vector2i(dx, dz)):
				if int(ch["kind"]) != Basins.RIVER:
					continue
				var key: int = hash(ch["pts"])
				if seen.has(key):
					continue
				seen[key] = true
				var cp: PackedVector2Array = ch["pts"]
				var left := 0.0
				for i in cp.size() - 1:
					var a := cp[i]
					var ab := cp[i + 1] - a
					var len := ab.length()
					while left < len:
						Crumb.n = 136
						var p := a + ab * (left / maxf(len, 0.001))
						if world.in_map_xz(floori(p.x), floori(p.y)) and not Basins.in_first(p, 0.0):
							pts.append(p)
							dirs.append(ab / maxf(len, 0.001))
						left += STEP_M
					left -= len
	# Nearest first.
	var order: Array = range(pts.size())
	order.sort_custom(func(i: int, j: int) -> bool: return pts[i].distance_squared_to(from) < pts[j].distance_squared_to(from))
	for k in mini(TRIES, order.size()):
		var p := pts[order[k]]
		var side := Vector2(-dirs[order[k]].y, dirs[order[k]].x)
		world.ensure_regions_near([Vector3(p.x, 0.0, p.y)], 96.0)
		for m in SIDE_M:
			for sgn in [1.0, -1.0]:
				var q: Vector2 = p + side * float(m) * float(sgn)
				if WorldGenerator.on_floodplain(world, floori(q.x), floori(q.y)):
					return q
	return Vector2.INF
