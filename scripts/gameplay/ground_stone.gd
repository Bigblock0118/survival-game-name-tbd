class_name GroundStone
extends RefCounted
## Ground stone axes and adzes (M5 leftovers, first draft; ROADMAP M5 "Ground
## and polished stone axes and adzes"). A knapped axe head or roughed-out adze
## head is laid on a sandstone slab and worked as a steps recipe: pecked with a
## hammerstone, then ground smooth and to an edge (`grind_axe_head`,
## `grind_adze_head` in data/recipes.json; their only surface is "sandstone").
## The ground head hafts into a ground stone axe, which outlasts the knapped
## one, or a stone adze, the best hewing tool (the `hew` action of the adze
## form in data/tool_forms.json).
##
## Sandstone slabs lie on the gravel bars at the fords (`place_slabs`, run per
## chunk column from `WorldGenerator.entities_for_column`). A slab is
## carried as an item and right-clicked down as the `sandstone_slab` shape
## block (Shapes keeps the item); a workpiece laid on its top face lies on
## the "sandstone" surface (`slab_spot`, from Workpieces.surface_at).

const SLABS_PER_FORD := 1
const SLAB_TOP := 3.0 / 16.0   # the stone_slab shape's height in blocks


static func is_slab(m: int) -> bool:
	return m >= 0 and m == GameData.voxel_id("SANDSTONE_SLAB")


## Where a workpiece lies on a sandstone slab aimed at, or {} when the target
## isn't the top of one.
static func slab_spot(a: GameAuthority, mc: Vector3i, target: Dictionary) -> Dictionary:
	var b := GameAuthority.block_of(mc)
	if not is_slab(a.world.get_block(b.x, b.y, b.z)):
		return {}
	if target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return {"error": "Lay it on top of the slab."}
	var above := b + Vector3i.UP
	if a.world.in_bounds_block(above.x, above.y, above.z) and VoxelDefs.solid(a.world.get_block(above.x, above.y, above.z)):
		return {"error": "No room on top."}
	var c := Vector3(b) + Vector3(0.5, 0.0, 0.5)
	var hit: Vector3 = target.get("position", c)
	return {"pos": Vector3(clampf(hit.x, c.x - 0.25, c.x + 0.25), b.y + SLAB_TOP, clampf(hit.z, c.z - 0.2, c.z + 0.2)),
		"surface": "sandstone", "where": "on the sandstone slab"}


## One sandstone slab on the gravel bar of each ford (world generation).
static func place_slabs(gen: WorldGenerator, fords: PackedInt32Array, ford_rx: PackedInt32Array, river: FastNoiseLite, r: Rect2i) -> Array:
	var out: Array = []
	for fi in fords.size():
		if fords[fi] + 4 < r.position.y or fords[fi] - 4 >= r.end.y:
			continue
		for j in SLABS_PER_FORD:
			var fz: int = fords[fi]
			var fk := WorldGenerator.ford_key(fz, ford_rx[fi])
			var side := 1 if WorldGenerator.hash3(fk, 60, j, gen.seed) < 0.5 else -1
			var z := fz - 3 + int(WorldGenerator.hash3(fk, 61, j, gen.seed) * 7.0)
			var x := int(floor(WorldGenerator.river_center(z, gen.seed, river, ford_rx[fi]) \
				+ side * (WorldGenerator.RIVER_HALF_WIDTH + 0.6 + WorldGenerator.hash3(fk, 62, j, gen.seed) * (WorldGenerator.BAR_WIDTH - 1.2))))
			if not r.has_point(Vector2i(x, z)):
				continue
			var g := gen._ground(x, z, 0.5, 0.5)
			if g == Vector3.INF:
				continue
			var cond := "weathered" if WorldGenerator.hash3(fk, 63, j, gen.seed) < 0.3 else "sound"
			out.append(WorldGenerator._item(Gathering.stack_of("sandstone_slab", "sandstone", cond), g))
	return out


## One sandstone slab on the gravel bar of each drainage basin ford in r
## (WorldGenerator._bfords_of: {"pos", "dir", "hw", "key"}).
static func place_basin_slabs(gen: WorldGenerator, fords: Array, r: Rect2i) -> Array:
	var out: Array = []
	for f in fords:
		var fp: Vector2 = f["pos"]
		if not Rect2(r).grow(12.0).has_point(fp):
			continue
		var fd: Vector2 = f["dir"]
		var nrm := Vector2(-fd.y, fd.x)
		var fk: int = f["key"]
		for j in SLABS_PER_FORD:
			var side := 1.0 if WorldGenerator.hash3(fk, 60, j, gen.seed) < 0.5 else -1.0
			var q := fp + fd * (WorldGenerator.hash3(fk, 61, j, gen.seed) * 7.0 - 3.5) \
				+ nrm * side * (float(f["hw"]) + 0.6 + WorldGenerator.hash3(fk, 62, j, gen.seed) * (WorldGenerator.BAR_WIDTH - 1.2))
			var x := floori(q.x)
			var z := floori(q.y)
			if not r.has_point(Vector2i(x, z)):
				continue
			var g := gen._ground(x, z, 0.5, 0.5)
			if g == Vector3.INF:
				continue
			var cond := "weathered" if WorldGenerator.hash3(fk, 63, j, gen.seed) < 0.3 else "sound"
			out.append(WorldGenerator._item(Gathering.stack_of("sandstone_slab", "sandstone", cond), g))
	return out
