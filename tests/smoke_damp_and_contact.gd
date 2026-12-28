extends RefCounted
## Smoke checks for the damp band on the ground beside water (ShoreDamp) and
## the dark ring at the foot of trunks and stones (ContactShade), both asked
## for by Block, 2026-12-28 (docs/design/textures-and-models.md).

const UP := 226   # blocks up: open sky over the test world's land


static func run(t) -> void:
	print("-- damp banks and contact shade")
	var w: VoxelWorld = t.world
	check_damp(t, w)
	check_contact(t, w)


## How near water the vertex at `at` (chunk space) of a top face says it is.
static func _damp_at(a: Array, at: Vector3) -> int:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in v.size():
		if n[i].y > 0.9 and v[i].is_equal_approx(at):
			return int(roundf(fposmod(uv[i].x * 32.0, 1.0) * 4.0))
	return -1


## A one block pool in a floor of dirt: the floor is damp at the pool's edge
## and dry a metre from it, and dry everywhere once the pool is filled in.
static func check_damp(t, w: VoxelWorld) -> void:
	var cc := Vector3i(6, UP >> 4, 7)
	var o := cc * 16
	for x in range(3, 13):
		for z in range(3, 13):
			w.set_block(o.x + x, o.y + 4, o.z + z, VoxelDefs.DIRT)
	w.set_block(o.x + 7, o.y + 4, o.z + 7, VoxelDefs.WATER)
	var a: Array = ChunkMesher.build(w.snapshot_for_mesh(cc))["opaque"]
	var edge := [_damp_at(a, Vector3(7, 5, 7)), _damp_at(a, Vector3(8, 5, 8)), _damp_at(a, Vector3(7, 5, 8))]
	t.check(edge == [2, 2, 2], "the ground is damp at a pool's edge %s" % str(edge))
	t.check(_damp_at(a, Vector3(6, 5, 7)) == 0 and _damp_at(a, Vector3(10, 5, 10)) == 0, "and dry a metre from it")
	w.set_block(o.x + 7, o.y + 4, o.z + 7, VoxelDefs.DIRT)
	a = ChunkMesher.build(w.snapshot_for_mesh(cc))["opaque"]
	t.check(_damp_at(a, Vector3(7, 5, 7)) == 0, "with the pool filled in the ground is dry again")
	for x in range(3, 13):
		for z in range(3, 13):
			w.set_block(o.x + x, o.y + 4, o.z + z, VoxelDefs.AIR)


## The ring stops where the level ground does.
static func check_contact(t, w: VoxelWorld) -> void:
	var b := Vector3i(6 * 16 + 8, UP, 8 * 16 + 8)
	for x in range(-2, 3):
		for z in range(-2, 3):
			if x <= 0:
				w.set_block(b.x + x, b.y, b.z + z, VoxelDefs.DIRT)
	var at := Vector3(b.x + 0.6, b.y + 1.0, b.z + 0.5)
	var c := ContactShade.level_reach(w, at, 0.8)
	t.check(t._approx(c.y, 0.4, 0.01) and c.x == ContactShade.WALL_M and c.z == ContactShade.WALL_M and c.w == ContactShade.WALL_M,
		"a trunk 0.4 m from a step's edge has its ring cut off there and nowhere else %s" % str(c))
	var ents := EntityManager.new()
	ents.add({"type": "tree", "species": "oak", "pos": at, "radius": 0.3, "height": 9.0})
	ents.add({"type": "tree", "species": "oak", "pos": at + Vector3(200, 0, 0), "radius": 0.3, "height": 9.0})
	var ring := ContactShade.new()
	ring.place(w, ents, at, 6.0)
	t.check(ring.multimesh.instance_count == 1, "only the trunk near the camera has a ring (%d)" % ring.multimesh.instance_count)
	ring.free()
	# The roots spread wider than the trunk, by as much as the models show:
	# a ring sized to the trunk alone lies hidden under them.
	for sp: String in ["oak", "birch", "beech", "spruce"]:
		var path := str((BlockTextures.model(VoxelTrees.model_key(sp, 0))["near"] as Array)[0])
		var tr := TreeGirth.trunk_of(path)
		var ds: Array[float] = []
		for v in VoxelTrees.trunk_points(path):
			if v.y > -0.05 and v.y < 0.15:   # what shows, not the buried roots
				ds.append(Vector2(v.x, v.z).distance_to(tr["c"]))
		ds.sort()
		var k: float = ds[int(ds.size() * 0.8)] / float(tr["r"]) if not ds.is_empty() else 0.0
		t.check(absf(k - ContactShade.foot_of(sp)) < 0.2, "the %s's foot is as wide as its ring takes it to be (%.2f times its trunk)" % [sp, k])
	for x in range(-2, 3):
		for z in range(-2, 3):
			w.set_block(b.x + x, b.y, b.z + z, VoxelDefs.AIR)
