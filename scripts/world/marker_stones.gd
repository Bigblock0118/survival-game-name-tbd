class_name MarkerStones
extends RefCounted
## Surface marker stones, ore lumps and rock boulders (Block, 2026-12-27;
## docs/design/marker-stones.md). Loose stones lying on open ground are the
## rock under the soil there, read from Geology.rock (the call fill_column
## makes), so a rock added to Geology.rock is read at once. Static functions
## that read the generator `gen`; they run on the main thread while a region
## is placed (GenPlacement, WorldGenerator._place_erratics).
## Numbers: data/discovery.json "markers", tuning numbers as built until a
## playtest.

const SALT := 9210
const STRETCH := [0.6, 1.5]   # how much longer than wide a boulder can be, at the least and at the most
const CONDITIONS := [["flawed", 0.1], ["weathered", 0.45], ["sound", 1.0]]


static func cfg() -> Dictionary:
	return GameData.discovery().get("markers", {})


## The knapping stone material that marks the rock block `block_name` (granite,
## limestone, sandstone, shale, ...), or "" when it has none: the entry in
## markers.rocks, else the block's own name when the knapping stone comes in
## that material.
static func stone_of(block_name: String) -> String:
	var n := str((cfg().get("rocks", {}) as Dictionary).get(block_name, block_name))
	var by: Dictionary = GameData.item("chert_nodule").get("by_material", {})
	return n if by.has(n) else ""


## The item an ore block marks (markers.ores), or "".
static func ore_item(block_name: String) -> String:
	return str((cfg().get("ores", {}) as Dictionary).get(block_name, ""))


## Height of the first rock layer under the soil of column (x, z) (the ground
## itself where there is no soil), or -1 where its data isn't made.
static func rock_top(gen: WorldGenerator, x: int, z: int) -> int:
	var h := gen.world.gen_height(x, z)
	if h < 0:
		return -1
	return h - maxi(0, gen.world.soil_at(x, z).y)


## The rock block Geology.rock gives at height y of column (x, z).
static func rock_at(gen: WorldGenerator, x: int, y: int, z: int) -> int:
	if gen._geo_main.is_empty():
		gen._geo_main = Geology.noises(gen.seed)
	var h := gen.world.gen_height(x, z)
	return Geology.rock(x, y, z, gen.seed, Geology.column(x, z, gen.seed, gen._geo_main[0], gen._geo_main[1], gen._geo_main[2]), gen._geo_ids, h)


## The rock under the soil of column (x, z), as its block state, or -1.
static func rock_under(gen: WorldGenerator, x: int, z: int) -> int:
	var y := rock_top(gen, x, z)
	return rock_at(gen, x, y, z) if y >= 0 else -1


## The item of the first ore within ore_depth blocks under the soil of column
## (x, z), or "".
static func ore_under(gen: WorldGenerator, x: int, z: int) -> String:
	var y := rock_top(gen, x, z)
	if y < 0:
		return ""
	for d in int(cfg().get("ore_depth", 6)) + 1:
		if y - d < 1:
			break
		var it := ore_item(BlockRegistry.state_name(rock_at(gen, x, y - d, z)))
		if it != "":
			return it
	return ""


static func _condition(roll: float) -> String:
	for c in CONDITIONS:
		if roll < float(c[1]):
			return str(c[0])
	return "sound"


## The marker stones and ore lumps lying in the block rectangle r. Last in a
## column's list, so the ids of everything else stay as they were.
static func place(gen: WorldGenerator, r: Rect2i) -> Array:
	var out: Array = []
	var c := cfg()
	if c.is_empty():
		return out
	var cell := maxi(2, int(c.get("cell", 8)))
	var sd := gen.seed + SALT
	var exposed: Array = c.get("exposed", [1.0])
	for gz in range(floori(r.position.y / float(cell)), floori((r.end.y - 1) / float(cell)) + 1):
		for gx in range(floori(r.position.x / float(cell)), floori((r.end.x - 1) / float(cell)) + 1):
			var x := gx * cell + int(WorldGenerator.hash3(gx, 1, gz, sd) * cell)
			var z := gz * cell + int(WorldGenerator.hash3(gx, 2, gz, sd) * cell)
			if not r.has_point(Vector2i(x, z)):
				continue
			var roll := WorldGenerator.hash3(gx, 3, gz, sd)
			var is_ore := roll < float(c.get("ore_chance", 0.0))
			var soil := maxi(0, gen.world.soil_at(x, z).y)
			var mult := float(exposed[soil]) if soil < exposed.size() else 1.0
			if not is_ore and WorldGenerator.hash3(gx, 4, gz, sd) >= float(c.get("chance", 0.0)) * mult:
				continue
			if GenPlacement.field_at(gen, x, z) > 0.0:
				continue   # a volcanic field has its basalt and obsidian stones already
			var g := gen._ground(x, z, 0.2 + WorldGenerator.hash3(gx, 5, gz, sd) * 0.6, 0.2 + WorldGenerator.hash3(gx, 6, gz, sd) * 0.6)
			if g == Vector3.INF:
				continue
			if is_ore:
				var ore := ore_under(gen, x, z)
				if ore != "" and WorldGenerator.hash3(gx, 8, gz, sd) >= float((c.get("ore_keep", {}) as Dictionary).get(ore, 1.0)):
					continue   # this ore's lumps are rarer than the others' (markers.ore_keep)
				if ore != "":
					out.append(WorldGenerator._item(Quality.make_stack(ore, 1), g))
					continue
				if WorldGenerator.hash3(gx, 4, gz, sd) >= float(c.get("chance", 0.0)) * mult:
					continue
			var mat := stone_of(BlockRegistry.state_name(rock_under(gen, x, z)))
			if mat == "":
				continue
			var cond := _condition(WorldGenerator.hash3(gx, 7, gz, sd))
			out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", mat, cond), g))
	return out


## How far a boulder of any of these classes reaches from its centre, in
## whole blocks (its largest radius, stretched by the longest ellipse, and one).
static func reach_of(classes: Array) -> int:
	var far := 1.0
	for c in classes:
		far = maxf(far, float((c["radius"] as Array)[1]) * STRETCH[1])
	return ceili(far) + 1


## Lays one boulder of block state `block` round column `at`, a blob of varied
## size and shape (Block, 2026-12-27: not just large cubes): a size class by
## its share, an ellipse turned any way, a dome of columns higher in the middle
## with a little roughness, each standing on its own ground. Kept in
## world.erratics as (first y, last y, block state) and never over another
## boulder. `gx`, `gz` and `sd` make its rolls the same every time.
static func lay_blob(gen: WorldGenerator, classes: Array, at: Vector2i, gx: int, gz: int, sd: int, block: int) -> void:
	if classes.is_empty():
		return
	var pick := WorldGenerator.hash3(gx, 10, gz, sd)
	var cl: Dictionary = classes[classes.size() - 1]
	var acc := 0.0
	for c in classes:
		acc += float(c["share"])
		if pick < acc:
			cl = c
			break
	var rad: Array = cl["radius"]
	var tl: Array = cl["tall"]
	var rx := lerpf(float(rad[0]), float(rad[1]), WorldGenerator.hash3(gx, 11, gz, sd))
	var rz := rx * lerpf(STRETCH[0], STRETCH[1], WorldGenerator.hash3(gx, 12, gz, sd))
	var ang := WorldGenerator.hash3(gx, 13, gz, sd) * PI
	var tall := lerpf(float(tl[0]), float(tl[1]), WorldGenerator.hash3(gx, 14, gz, sd))
	var ca := cos(ang)
	var sa := sin(ang)
	var cx := at.x + 0.5 + (WorldGenerator.hash3(gx, 15, gz, sd) - 0.5) * 0.8
	var cz := at.y + 0.5 + (WorldGenerator.hash3(gx, 16, gz, sd) - 0.5) * 0.8
	var reach := ceili(maxf(rx, rz))
	var cap := maxi(1, ceili(1.6 * maxf(rx, rz)))
	var world := gen.world
	for z in range(at.y - reach, at.y + reach + 1):
		for x in range(at.x - reach, at.x + reach + 1):
			var dx := x + 0.5 - cx
			var dz := z + 0.5 - cz
			var u := (dx * ca + dz * sa) / rx
			var v := (-dx * sa + dz * ca) / rz
			var d2 := u * u + v * v
			if d2 >= 1.0:
				continue
			var n := mini(roundi(tall * sqrt(1.0 - d2) + (WorldGenerator.hash3(x, 17, z, sd) - 0.5) * 0.6), cap)   # never a post: height stays within reach of the width
			var col := Vector2i(x, z)
			if n < 1 or world.erratics.has(col) or not world.in_map_xz(x, z):
				continue
			var own := gen._surface(x, z)
			var first := own if gen.gen_is_half(x, own, z) else own + 1   # a boulder replaces a half-height top block
			world.erratics[col] = Vector3i(first, own + n, block)


## Rock boulders of region r: blocks of the local rock in varied sizes (the
## classes in markers.boulders), rarer than the erratics and kept wholly
## inside the region.
static func place_boulders(gen: WorldGenerator, r: Vector2i) -> void:
	var b: Dictionary = (cfg().get("boulders", {}) as Dictionary)
	if b.is_empty():
		return
	var classes: Array = b.get("classes", [])
	var reach := reach_of(classes)
	var cell := maxi(2 * reach + 4, int(b.get("cell", 96)))
	var sd := gen.seed + SALT + 1
	var world := gen.world
	var lo := r * WorldGenerator.REGION
	var hi := Vector2i(mini(lo.x + WorldGenerator.REGION, world.size_blocks.x), mini(lo.y + WorldGenerator.REGION, world.size_blocks.z))
	for gz in range(floori(float(lo.y) / cell), ceili(float(hi.y) / cell)):
		for gx in range(floori(float(lo.x) / cell), ceili(float(hi.x) / cell)):
			if WorldGenerator.hash3(gx, 1, gz, sd) >= float(b.get("chance", 0.0)):
				continue
			var x := gx * cell + reach + int(WorldGenerator.hash3(gx, 2, gz, sd) * (cell - 2 * reach))
			var z := gz * cell + reach + int(WorldGenerator.hash3(gx, 3, gz, sd) * (cell - 2 * reach))
			if x - reach < lo.x or z - reach < lo.y or x + reach >= hi.x or z + reach >= hi.y:
				continue
			if gen._wdist(x, z) < 5.0:
				continue
			var mat := stone_of(BlockRegistry.state_name(rock_under(gen, x, z)))
			var block := BlockRegistry.id(mat) if mat != "" else -1
			if block >= 0:
				lay_blob(gen, classes, Vector2i(x, z), gx, gz, sd, block)
