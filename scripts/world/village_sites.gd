class_name VillageSites
extends RefCounted
## Where farming villages can stand (Block, 2026-12-29 and 30; question 2260:
## they appear when a player first sows a field, placed away from players'
## camps; docs/roadmap/settlements-and-trade.md "Villages and cart traders").
## World generation picks at most one place per region, after every other camp
## (`place_region`), from the seed and the terrain alone, so every player and
## every save agrees and old saves get them too. Nothing is built by the world:
## Villages puts the village up once farming has begun. Numbers in
## data/villages.json "sites".

const SALT := 9271
const META := "village_sites"
## The ground looked at, in blocks between samples.
const STEP := 5


static func cfg() -> Dictionary:
	return Villages.data().get("sites", {})


## [{"id": "v:rx,rz", "pos": Vector3 ground point at the middle, "fwd": Vector3i toward the gate}]
static func sites_of(world: VoxelWorld) -> Array:
	return world.get_meta(META, [])


static func site(world: VoxelWorld, vid: String) -> Dictionary:
	for s in sites_of(world):
		if str(s["id"]) == vid:
			return s
	return {}


## Region r's village place, added to the world's (WorldGenerator._finish_job).
static func place_region(gen: WorldGenerator, r: Vector2i) -> void:
	var found := find_region(gen, r)
	if not found.is_empty():
		var all: Array = gen.world.get_meta(META, [])
		all.append(found)
		gen.world.set_meta(META, all)


## Region r's village place, or {}. The start region always tries, far enough
## from the start that it is a find.
static func find_region(gen: WorldGenerator, r: Vector2i) -> Dictionary:
	var c := cfg()
	if c.is_empty():
		return {}
	var sd: int = gen.seed + SALT
	var rk := r.x * 1013 + r.y * 919
	var first := r == Vector2i.ZERO
	if not first and WorldGenerator.hash3(1, 0, rk, sd) >= float(c.get("chance", 0.5)):
		return {}
	var near: Array = SettlementSites.cfg().get("first_near", [108, 128])
	var from: Array = c.get("first_m", [300, 500])
	var others: Array = []
	for list: Array in [Camps.sites_of(gen.world), OldSites.sites_of(gen.world), Ruins.sites_of(gen.world), TinCamps.sites_of(gen.world), SettlementSites.sites_of(gen.world)]:
		others.append_array(SettlementSites._in_region(list, r))
	var margin := int(c.get("radius", 15)) + 8
	var lo := Vector2i(r.x * Camps.REGION_M + margin, r.y * Camps.REGION_M + margin)
	var span := Camps.REGION_M - 2 * margin
	for k in int(c.get("tries", 200)):
		var x: int
		var z: int
		if first:
			var ang := WorldGenerator.hash3(k, 2, 0, sd) * TAU
			var dist := lerpf(float(from[0]), float(from[1]), WorldGenerator.hash3(k, 3, 0, sd))
			x = floori(float(near[0]) + cos(ang) * dist)
			z = floori(float(near[1]) + sin(ang) * dist)
			if x < lo.x or x >= lo.x + span or z < lo.y or z >= lo.y + span:
				continue
		else:
			x = lo.x + int(WorldGenerator.hash3(k, 4, rk, sd) * span)
			z = lo.y + int(WorldGenerator.hash3(k, 5, rk, sd) * span)
		var y := _level_at(gen, x, z)
		if y < 0 or not _apart(others, x, z, float(c.get("spacing_m", 90.0))):
			continue
		var fwds := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
		var fwd: Vector3i = fwds[int(WorldGenerator.hash3(k, 6, rk, sd) * 4.0) % 4]
		return {"id": "v:%d,%d" % [r.x, r.y], "pos": Vector3(x + 0.5, y, z + 0.5), "fwd": fwd}
	return {}


static func _apart(others: Array, x: int, z: int, spacing: float) -> bool:
	for o in others:
		var p: Vector3 = o["pos"]
		if Vector2(p.x - x, p.z - z).length() < spacing:
			return false
	return true


## The level the village would be flattened to at (x, z), or -1 where the
## land is too rough, wet or bare for one. The level is the middle block's, so
## the level stays with the ground where the fire is.
static func _level_at(gen: WorldGenerator, x: int, z: int) -> int:
	var c := cfg()
	var radius := int(c.get("radius", 15))
	if not gen._inside(x, z, radius + 4) or gen._wdist(x, z) < float(c.get("from_water_m", 22.0)):
		return -1
	var y := gen._surface(x, z)
	var top := gen.gen_ground(x, y, z)
	if top != VoxelDefs.GRASS and top != VoxelDefs.DIRT:
		return -1
	var rough := int(c.get("rough_blocks", 2))
	for dz in range(-radius, radius + 1, STEP):
		for dx in range(-radius, radius + 1, STEP):
			if absi(gen._surface(x + dx, z + dz) - y) > rough or gen._wdist(x + dx, z + dz) < 3.0:
				return -1
	return y + 1
