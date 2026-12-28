class_name FishHabits
extends RefCounted
## Where in the water each fish and shellfish lives, like its real-life
## counterpart (asked for by Kyle, 2026-12-24: "move the cod deeper", "check
## the rest of the sea fish", "the fish is swimming where there is barely any
## water", "we should have all the fish behave like their real life
## counterparts"). Read from each water species in data/animals.json, all
## optional (a species without them keeps its old ways):
##   depth_m [min, max]  the water over the bed it spawns in and swims into,
##                       now, with the tide (max may be left out); a fish in
##                       water the tide makes too shallow goes out with it
##                       (TideStrand). Without it: spawn.min_water_depth_m.
##   swim_at [day, night] how high in the water a swimming fish keeps, as a
##                       share of the depth (0 the bed, 1 the surface); 0.5
##                       when left out. Herring come up at night.
##   beds [...]          the beds a bottom species keeps to: "sand", "gravel",
##                       "rock", "mud" (left out: any).
## Fish that live in the dark ("active" hours) rest by day as before.

## How far up the water a fresh-water depth is looked for (metres); sea
## depth comes from the generator's column data (any depth).
const FRESH_SCAN_M := 8.0
## Day for swim_at runs from this hour to NIGHT_FROM.
const DAY_FROM := 6.0
const NIGHT_FROM := 20.0


static func _s(species: String) -> Dictionary:
	return Animals.spec(species)


## The water standing over the bed at (x, z) now, in metres, and the bed's
## height: Vector2(depth, bed). The sea's depth follows the tide.
static func water_here(a: GameAuthority, x: float, z: float, from_y := INF) -> Vector2:
	var top_y := float(a.world.size_blocks.y) - 1.0 if from_y == INF else from_y
	var sea := Sea.at(a.world, floori(x), floori(z))
	var bed := sea_bed(a.world, x, z, top_y) if sea else -1.0
	if bed < 0.0:
		bed = a.world.ground_height_at(x, z, top_y)
	if sea:
		var d := Sea.depth_generated(a.world, Vector3(x, bed, z))
		return Vector2(d.y, bed)
	var top := bed
	while top < bed + FRESH_SCAN_M and a.world.get_micro(floori(x * 2.0), floori((top + 0.25) * 2.0), floori(z * 2.0)) == VoxelDefs.WATER:
		top += 0.5
	return Vector2(top - bed, bed)


## A swimmer at sea goes down with the tide: it keeps at least UNDER_M under
## the surface as it stands now (or half way down thinner water). Each keeps
## the height it was placed at, so a falling tide left jellyfish hanging over
## the water until their whole cell had drained (Kyle, 2026-12-28). Those that
## rise to breathe or cruise at the top have their own heights (SeaSurfacing).
const UNDER_M := 0.4


static func sink_with_tide(a: GameAuthority, e: Dictionary) -> void:
	var s := _s(e["species"])
	if str(s.get("habitat", "")) != "water" or bool(s.get("bottom", false)) or s.has("surfaces") or s.has("cruises"):
		return
	var pos: Vector3 = e["pos"]
	if pos.y < float(Basins.SEA_LEVEL + 1) + a.world.tide_m - UNDER_M - 0.5 or not Sea.at(a.world, floori(pos.x), floori(pos.z)):
		return   # well under any surface: no column looked up
	var wh := water_here(a, pos.x, pos.z, pos.y + 1.0)
	if wh.x <= 0.0:
		return   # left dry: TideStrand takes it back to the water
	var y := wh.y + wh.x - minf(UNDER_M, wh.x * 0.5)
	if pos.y > y + 0.02:
		e["pos"] = Vector3(pos.x, y, pos.z)
		a.entities.moved(int(e["id"]))


## The sea's bed at (x, z) where it still lies as it was generated and
## under `from_y`, or -1 (then the cells are looked down through): the
## generator's height, checked against the two cells at it. Looking down
## through 20 to 70 m of sea cell by cell, for each half metre of every way
## a fish might swim, took 0.1 to 0.4 ms a look and held frames 50 to 230 ms
## when porpoises fled (Kyle, 2026-12-28: "running very slow in the ocean").
static func sea_bed(world: VoxelWorld, x: float, z: float, from_y: float) -> float:
	var bx := floori(x)
	var bz := floori(z)
	if not world.filled.has(Vector2i(bx >> 4, bz >> 4)):
		return -1.0
	var g := world.gen_height(bx, bz)
	if g < 0 or from_y < g + 1.0:
		return -1.0
	var mx := floori(x * 2.0)
	var mz := floori(z * 2.0)
	if world.get_micro(mx, g * 2 + 2, mz) != VoxelDefs.WATER or not world.is_solid_micro(mx, g * 2 + 1, mz):
		return -1.0   # dug, built on or filled in here
	return g + 1.0


## The depth range a species lives in: Vector2(min, max).
static func depth_range(species: String) -> Vector2:
	var dm: Array = _s(species).get("depth_m", [])
	var lo := float(Animals.cfg("spawn")["min_water_depth_m"]) if dm.is_empty() else float(dm[0])
	var hi := INF if dm.size() < 2 else float(dm[1])
	# A sea fish of deep water (adult cod, 20 m) in a world whose sea isn't
	# that deep keeps to shallow_sea_m instead (main's sea is 12 m at its
	# deepest; the deep sea of pull request 663 reaches 74 m).
	var sh := float(_s(species).get("shallow_sea_m", -1.0))
	if sh > 0.0 and sea_deepest_m() < lo * DEEP_ROOM:
		lo = sh
	return Vector2(lo, hi)


## A sea must be this many times a fish's depth at its deepest for the fish
## to keep its own depth (so there is room for it beyond the shelf).
const DEEP_ROOM := 1.5


## About the deepest the sea can be in this world: sea level over bedrock.
static func sea_deepest_m() -> float:
	return float(Basins.SEA_LEVEL - 1)


static func depth_fits(species: String, depth: float) -> bool:
	var r := depth_range(species)
	return depth >= r.x and depth <= r.y


## The bed at (x, z) as "sand", "gravel", "rock" or "mud".
static func bed_kind(a: GameAuthority, x: float, z: float, bed: float) -> String:
	var m := a.world.get_micro(floori(x * 2.0), floori((bed - 0.1) * 2.0), floori(z * 2.0))
	var nm := VoxelDefs.material_name(m).to_lower()   # display names: "Sand", "Gravel"
	if nm.contains("gravel"):
		return "gravel"
	if nm.contains("sand") and not nm.contains("sandstone"):
		return "sand"
	if VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE or nm.contains("rubble"):
		return "rock"
	return "mud"


static func bed_fits(a: GameAuthority, species: String, x: float, z: float, bed: float) -> bool:
	var beds: Array = _s(species).get("beds", [])
	return beds.is_empty() or beds.has(bed_kind(a, x, z, bed))


## How high in the water (share of the depth) the species swims at hour h.
static func swim_share(species: String, hour: float) -> float:
	var sa: Array = _s(species).get("swim_at", [])
	if sa.is_empty():
		return 0.5
	var night := not Animals.in_hours(hour, DAY_FROM, NIGHT_FROM)
	return float(sa[1 if night and sa.size() > 1 else 0])


## A swimming spot w (Animals.water_spot) checked against the species' depth
## and bed, and set at its height in the water; null when it doesn't suit.
static func place(a: GameAuthority, species: String, w: Vector3) -> Variant:
	var wh := water_here(a, w.x, w.z)
	if not depth_fits(species, wh.x):
		return null
	if bool(_s(species).get("bottom", false)):
		if not bed_fits(a, species, w.x, w.z, wh.y):
			return null
		return w
	var share := clampf(swim_share(species, a.clock.hour_of_day()), 0.05, 0.95)
	var y := wh.y + wh.x * share
	if _s(species).has("cruises"):
		y = SeaSurfacing.cruise_y(species, wh)   # just under the surface (basking shark)
	var p := Vector3(w.x, y, w.z)
	if not Animals._water_at(a, p):
		return w   # the tide's top cell or a thin layer: keep the old mid-water spot
	return p


## May a fish at `from` swim on to `to`? Into water it lives in, or out of
## water that has grown too shallow (or too deep) toward better water.
static func step_ok(a: GameAuthority, species: String, from: Vector3, to: Vector3) -> bool:
	var s := _s(species)
	if not s.has("depth_m") and not s.has("beds"):
		return true
	var dt := water_here(a, to.x, to.z, to.y + 1.0)
	var r := depth_range(species)
	if dt.x < r.x or dt.x > r.y:
		var df := water_here(a, from.x, from.z, from.y + 1.0)
		var miss_to := maxf(r.x - dt.x, dt.x - r.y)
		var miss_from := maxf(r.x - df.x, df.x - r.y)
		return miss_to < miss_from   # only toward the depth it wants
	if bool(s.get("bottom", false)) and s.has("beds") and not bed_fits(a, species, to.x, to.z, dt.y):
		var df2 := water_here(a, from.x, from.z, from.y + 1.0)
		return not bed_fits(a, species, from.x, from.z, df2.y)   # off its bed: it may wander back
	return true


## Is a fish at pos in water too shallow for it now (the tide fell)?
static func too_shallow(a: GameAuthority, species: String, pos: Vector3) -> bool:
	if not _s(species).has("depth_m"):
		return false
	return water_here(a, pos.x, pos.z, pos.y + 1.0).x < depth_range(species).x
