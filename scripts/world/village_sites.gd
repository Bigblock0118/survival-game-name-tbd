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
const STONE_SALT := 77   # so a stone village's place isn't a farming one's
const META := "village_sites"
## The ground looked at, in blocks between samples.
const STEP := 5


static func cfg(kind := "timber") -> Dictionary:
	return Villages.data().get("stone_sites" if kind == "stone" else "sites", {})


## "timber", or "stone" for an iron age stone village (ids "sv:rx,rz").
static func kind_of(vid: String) -> String:
	return "stone" if vid.begins_with("sv:") else "timber"


static func is_stone(s: Dictionary) -> bool:
	return kind_of(str(s["id"])) == "stone"


## What works out its shape: VillageLayout or StoneVillageLayout, which answer
## the same calls (so the result has no type: give what it returns one).
static func layout(s: Dictionary):
	return StoneVillageLayout if is_stone(s) else VillageLayout


## How far its levelled ground reaches from the middle each way.
static func reach(s: Dictionary) -> int:
	return StoneVillageLayout.R + StoneVillageLayout.EDGE if is_stone(s) else VillageLayout.R + VillageLayout.EDGE


## Whether any of `blocks` is a piece of the village or one of its beds.
static func is_piece(s: Dictionary, blocks: Array) -> bool:
	for piece: Array in layout(s).pieces(s):
		if piece[0] in blocks:
			return true
	for bed: Array in layout(s).beds(s):
		if (bed[0] as Vector3i) in blocks or (bed[0] as Vector3i) + (bed[1] as Vector3i) in blocks:
			return true
	return is_stone(s) and StoneVillages.is_gate(s, blocks)


## [{"id": "v:rx,rz", "pos": Vector3 ground point at the middle, "fwd": Vector3i toward the gate}]
static func sites_of(world: VoxelWorld) -> Array:
	return world.get_meta(META, [])


static func site(world: VoxelWorld, vid: String) -> Dictionary:
	for s in sites_of(world):
		if str(s["id"]) == vid:
			return s
	return {}


## Region r's village places, added to the world's (WorldGenerator._finish_job):
## at most a farming village's and a stone village's, apart from each other.
## `st` is stone_begin's, looked through by stone_some, when the region was made
## in the background.
static func place_region(gen: WorldGenerator, r: Vector2i, st := {}) -> void:
	_add(gen, find_region(gen, r))
	_add(gen, find_stone(gen, r, st))   # apart from the farming village too


static func _add(gen: WorldGenerator, found: Dictionary) -> void:
	if not found.is_empty():
		var all: Array = gen.world.get_meta(META, [])
		all.append(found)
		gen.world.set_meta(META, all)


static func _others(gen: WorldGenerator, r: Vector2i) -> Array:
	var out: Array = []
	for list: Array in [Camps.sites_of(gen.world), OldSites.sites_of(gen.world), Ruins.sites_of(gen.world), TinCamps.sites_of(gen.world), SettlementSites.sites_of(gen.world)]:
		out.append_array(SettlementSites._in_region(list, r))
	return out


## Region r's farming village place, or {}. The start region always tries, far
## enough from the start that it is a find.
static func find_region(gen: WorldGenerator, r: Vector2i) -> Dictionary:
	var c := cfg()
	if c.is_empty():
		return {}
	var sd: int = gen.seed + SALT
	var rk := r.x * 1013 + r.y * 919
	var first := r == Vector2i.ZERO
	if not first and WorldGenerator.hash3(1, 0, rk, sd) >= float(c.get("chance", 0.5)):
		return {}
	var start := _start()
	var from: Array = c.get("first_m", [300, 500])
	var others := _others(gen, r)
	var area := _area(c, r)
	for k in int(c.get("tries", 200)):
		var x: int
		var z: int
		if first:
			var ang := WorldGenerator.hash3(k, 2, 0, sd) * TAU
			var dist := lerpf(float(from[0]), float(from[1]), WorldGenerator.hash3(k, 3, 0, sd))
			x = floori(start.x + cos(ang) * dist)
			z = floori(start.y + sin(ang) * dist)
			if not area.has_point(Vector2i(x, z)):
				continue
		else:
			x = area.position.x + int(WorldGenerator.hash3(k, 4, rk, sd) * area.size.x)
			z = area.position.y + int(WorldGenerator.hash3(k, 5, rk, sd) * area.size.y)
		var y := _level_at(gen, x, z, c)
		if y < 0 or not _apart(others, x, z, float(c.get("spacing_m", 90.0))):
			continue
		return {"id": "v:%d,%d" % [r.x, r.y], "pos": Vector3(x + 0.5, y, z + 0.5), "fwd": _fwd(k, rk, sd)}
	return {}


static func _start() -> Vector2:
	var near: Array = SettlementSites.cfg().get("first_near", [108, 128])
	return Vector2(float(near[0]), float(near[1]))


## Where in region r a village's middle can lie.
static func _area(c: Dictionary, r: Vector2i) -> Rect2i:
	var margin := int(c.get("radius", 15)) + 8
	var span := Camps.REGION_M - 2 * margin
	return Rect2i(r.x * Camps.REGION_M + margin, r.y * Camps.REGION_M + margin, span, span)


static func _fwd(k: int, rk: int, sd: int) -> Vector3i:
	var fwds := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
	return fwds[int(WorldGenerator.hash3(k, 6, rk, sd) * 4.0) % 4]


# --- stone villages ----------------------------------------------------------------

## Looking for region r's stone village place takes too long for one frame (so
## much ground to read), so the level places are found first, over as many frames
## as it takes, and the first of them apart from every other camp is chosen last.
static func stone_begin(gen: WorldGenerator, r: Vector2i) -> Dictionary:
	var c := cfg("stone")
	var sd: int = gen.seed + SALT + STONE_SALT
	var rk := r.x * 1013 + r.y * 919
	var none := c.is_empty() or WorldGenerator.hash3(1, 0, rk, sd) >= float(c.get("chance", 0.5))
	return {"r": r, "k": int(c.get("tries", 400)) if none else 0, "level": []}


## True when every try has been looked at (or enough level places found).
static func stone_some(gen: WorldGenerator, st: Dictionary, budget_ms: float) -> bool:
	var c := cfg("stone")
	var tries := int(c.get("tries", 400))
	var t0 := Time.get_ticks_usec()
	var r: Vector2i = st["r"]
	var sd: int = gen.seed + SALT + STONE_SALT
	var rk := r.x * 1013 + r.y * 919
	var area := _area(c, r)
	var start := _start()
	var level: Array = st["level"]
	while int(st["k"]) < tries and level.size() < int(c.get("choices", 6)):
		var k := int(st["k"])
		st["k"] = k + 1
		var x := area.position.x + int(WorldGenerator.hash3(k, 4, rk, sd) * area.size.x)
		var z := area.position.y + int(WorldGenerator.hash3(k, 5, rk, sd) * area.size.y)
		if start.distance_to(Vector2(x, z)) >= float(c.get("min_m", 1000.0)):   # never near where a new game starts
			var y := _level_at(gen, x, z, c)
			if y >= 0:
				level.append([k, x, y, z])
		if budget_ms >= 0.0 and Time.get_ticks_usec() - t0 >= budget_ms * 1000.0:
			return false
	return true


## Region r's stone village place, or {}.
static func find_stone(gen: WorldGenerator, r: Vector2i, st := {}) -> Dictionary:
	if st.is_empty():
		st = stone_begin(gen, r)
		stone_some(gen, st, -1.0)
	var c := cfg("stone")
	var sd: int = gen.seed + SALT + STONE_SALT
	var others := _others(gen, r)
	others.append_array(SettlementSites._in_region(sites_of(gen.world).filter(func(s): return not is_stone(s)), r))
	for p: Array in st["level"]:
		if _apart(others, int(p[1]), int(p[3]), float(c.get("spacing_m", 90.0))):
			return {"id": "sv:%d,%d" % [r.x, r.y], "pos": Vector3(int(p[1]) + 0.5, int(p[2]), int(p[3]) + 0.5),
				"fwd": _fwd(int(p[0]), r.x * 1013 + r.y * 919, sd), "show_m": float(c.get("smoke_m", 1500.0))}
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
static func _level_at(gen: WorldGenerator, x: int, z: int, c: Dictionary) -> int:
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
