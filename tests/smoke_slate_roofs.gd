extends RefCounted
## Smoke checks for slate roofs (Block, 2026-12-28, questions 100701 (a) and
## 100702 (a); docs/roadmap/slate-roofs.md): roofing slates split four to a
## slab with no other item, laid on the roof system like any covering, no
## heavier on the frame than thatch, fireproof, and keeping less heat in.
## Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- slate roofs (questions 100701, 100702)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world

	# Question 100701 (a): one slab splits into four slates, nothing else needed.
	var rec := GameData.recipe("roofing_slate")
	t.check(str(rec.get("input", "")) == "slate_slab" and str(rec.get("output", "")) == "roofing_slate" and int(rec.get("count", 0)) == 4,
		"a slate slab splits into four roofing slates")
	var uses := false
	for st in rec.get("stages", []):
		if (st as Dictionary).has("uses"):
			uses = true
	t.check(not uses, "splitting roofing slates needs no other item")

	# The covering, its roof piece and ridge cap.
	var cover := Roofs.cover_of("roofing_slate")
	t.check(str(cover.get("roof", "")) == "slate" and int(cover.get("per_block", 0)) == 4 and Roofs.is_cover_item("roofing_slate"),
		"roofing slate is a roof covering, four to a block")
	var roof := BlockRegistry.state_of("slate_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	var cap := BlockRegistry.state_of("slate_cap", {"axis": "x", "level": "low"})
	t.check(roof > 0 and cap > 0 and Roofs.is_roof_state(roof) and Roofs.is_roof_state(cap), "slate roof pieces and ridge caps are roof states")
	t.check(str(BlockRegistry.tables()["drops"][roof]) == "roofing_slate" and str(BlockRegistry.tables()["drops"][cap]) == "roofing_slate",
		"a slate roof piece and cap give roofing slates back")

	# Slate does not burn (a fire spreading over roofs leaves it alone).
	t.check(FireSpread.block_def(roof).is_empty() and FireSpread.block_def(cap).is_empty(), "slate roofs do not burn")
	t.check(not FireSpread.block_def(BlockRegistry.state_of("bark_roof", {"facing": "north"})).is_empty(), "bark roofs still burn")

	# A piece in the air: covered, keeps less heat in than thatch, takes layers, comes off as slates.
	var site: Vector3i = t._open_spot() if t.has_method("_open_spot") else _open_spot(w)
	t.check(site != Vector3i(-1, -1, -1), "found a site for the slate roof test")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var b := site + Vector3i(0, 3, 0)
	for y in range(site.y + 1, site.y + 5):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var stack := {"item": "roofing_slate", "count": 4, "q": 50.0,
		"state": {"parts": [{"role": "percussor", "material": "slate", "condition": "sound"}]}}
	w.set_block(b.x, b.y, b.z, roof)
	w.set_block_data(b, Shapes.DATA_KEY, stack, a.clock.hours)
	var slate_ins := Shelters.block_insulation(w, b)
	var thatch := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	w.set_block(b.x, b.y, b.z, thatch)
	w.set_block_data(b, Shapes.DATA_KEY, {"item": "thatch_bundle", "count": 2, "q": 50.0,
		"state": {"parts": [{"role": "weave", "material": "reed", "condition": "fresh"}]}}, a.clock.hours)
	var thatch_ins := Shelters.block_insulation(w, b)
	t.check(slate_ins > 0.0 and slate_ins < thatch_ins, "slate keeps less heat in than reed thatch (%.2f < %.2f)" % [slate_ins, thatch_ins])

	w.set_block(b.x, b.y, b.z, roof)
	w.set_block_data(b, Shapes.DATA_KEY, stack, a.clock.hours)
	t._stand(Vector3(b.x + 0.5, site.y + 1, b.z + 2.5))
	a.give(1, "roofing_slate", 12)
	var r := a.request_place(1, t._addr_of("roofing_slate"), t._top_target(b))
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == 1 and w.get_block(b.x, b.y, b.z) == roof and t._have("roofing_slate") == 8,
		"four slates right-clicked on a slate piece lay a second layer (%s)" % str(r.get("reason", "")))
	t.check(Shelters.block_insulation(w, b) > slate_ins, "the extra layer keeps more heat in")
	var before: int = t._have("roofing_slate")
	t.tick(5000)
	r = Roofs.take_down(a, 1, Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2))
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == 0 and t._have("roofing_slate") == before + 4,
		"a swing takes the top layer off and gives its slates back")

	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	_infill(t, site)
	_infill_ground(t, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


## Block (2026-12-28): "the roofs shouldn't have gaps". A straight roof piece
## standing on a full wall block draws the wall on up to the slab: one strip
## along the eave and a wedge at each gable end (three quads seen from both
## sides, 12 triangles); on
## nothing, or on a wall of model panels, it draws none; a post is carried up.
static func _infill(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var b := site + Vector3i(0, 3, 0)
	while (b.y & 15) == 0:
		b.y += 1
	for y in range(b.y - 2, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var cc := Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)
	var wall := BlockRegistry.state_of("dry_stone_slate", {})
	var below := b + Vector3i(0, -1, 0)
	var empty := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])   # the ground in the chunk
	for kind in ["slate", "thatch", "bark"]:
		var roof := BlockRegistry.state_of(kind + "_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
		w.set_block(b.x, b.y, b.z, roof)
		var roof_only := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		w.set_block(below.x, below.y, below.z, wall)
		var wall_only := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
		w.set_block(b.x, b.y, b.z, roof)
		var both := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
		t.check(both - roof_only - wall_only + empty == 12, "a %s roof piece on a wall block draws the wall up to its slab: eave strip and two gable wedges (%d extra triangles)" % [kind, both - roof_only - wall_only + empty])
		# Roof pieces on both sides along the ridge leave no gable end: only the eave strip.
		w.set_block(b.x + 1, b.y, b.z, roof)
		w.set_block(b.x - 1, b.y, b.z, roof)
		w.set_block(below.x + 1, below.y, below.z, wall)
		w.set_block(below.x - 1, below.y, below.z, wall)
		var run_with := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
		w.set_block(below.x + 1, below.y, below.z, VoxelDefs.AIR)
		w.set_block(below.x - 1, below.y, below.z, VoxelDefs.AIR)
		w.set_block(below.x, below.y, below.z, VoxelDefs.AIR)
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		w.set_block(b.x + 1, b.y, b.z, VoxelDefs.AIR)
		w.set_block(b.x - 1, b.y, b.z, VoxelDefs.AIR)
		t.check(run_with > 0, "a row of %s roof pieces meshes" % kind)
	# Over nothing there is nothing to carry on: no extra triangles.
	var roof2 := BlockRegistry.state_of("slate_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
	w.set_block(b.x, b.y, b.z, roof2)
	var air_below := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
	w.set_block(b.x, b.y, b.z, BlockRegistry.state_of("slate_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none", "corner": "outer"}))
	w.set_block(b.x, b.y, b.z, roof2)
	w.set_block(below.x, below.y, below.z, BlockRegistry.state_of("post", {}))
	var on_post := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
	var post_alone := 0
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	post_alone = int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
	var more := (on_post - post_alone) - (air_below - empty)
	t.check(more > 0 and more % 8 == 0, "a roof piece over a post carries the post's four sides up to its slab, and no wall (%d extra triangles)" % more)
	w.set_block(below.x, below.y, below.z, VoxelDefs.AIR)


## Kyle (2026-12-28): a roof whose foot comes down to the ground drew the
## ground on up to its slab, a sheer wall of dirt with a second grass edge a
## metre up. Natural ground and loose heaps are not walls: only a low strip of
## plain earth closes the gap under the eave. Laid earth is a wall, also once the sod on top of a turf wall has rooted into grass.
static func _infill_ground(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var b := site + Vector3i(0, 4, 0)
	while (b.y & 15) < 2 or (b.y & 15) > 14:
		b.y += 1
	for y in range(b.y - 3, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var roof := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "2_1", "part": "low", "frame": "none"})
	for nm in ["grass", "dirt", "sand", "trail_earth", "forest_floor", "limestone", "loose_dirt"]:
		var extra := _extra_tris(w, b, roof, BlockRegistry.id(nm), VoxelDefs.AIR)
		t.check(extra == 10, "a roof piece standing on %s has a low strip under its eave, no slab (%d extra triangles)" % [nm, extra])
	_strip_look(t, w, b, roof)
	for nm in ["cut_sod", "cut_dirt", "packed_earth", "cob", "brick_wall", "log_block", "framed_wall"]:
		# a type name: the log and the frame walls have a state for every wood
		var extra := _extra_tris(w, b, roof, BlockRegistry.state_of(nm), VoxelDefs.AIR)
		t.check(extra == 12, "a roof piece on a %s wall still closes the gap (%d extra triangles)" % [nm, extra])
	var rooted := _extra_tris(w, b, roof, VoxelDefs.GRASS, VoxelDefs.CUT_SOD)
	t.check(rooted == 12, "a turf wall whose top sod rooted into grass still closes the gap (%d extra triangles)" % rooted)


## The strip on grass is plain dirt, without the grass edge, and low.
static func _strip_look(t, w: VoxelWorld, b: Vector3i, roof: int) -> void:
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.GRASS)
	w.set_block(b.x, b.y, b.z, roof)
	var arr: Array = ChunkMesher.build(w.snapshot_for_mesh(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)))["opaque"]
	var tex := BlockTextures.mesh_table()
	var side: int = tex[VoxelDefs.GRASS * BlockTextures.STRIDE + ChunkMesher._face(0) * 2]
	var dirt: int = tex[VoxelDefs.DIRT * BlockTextures.STRIDE + ChunkMesher._face(0) * 2]
	var dirts: int = tex[VoxelDefs.DIRT * BlockTextures.STRIDE + ChunkMesher._face(0) * 2 + 1]
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var grassy := 0
	var earth := 0
	var top := 0.0
	for i in vs.size():
		var q := vs[i] - Vector3(b.x & 15, b.y & 15, b.z & 15)
		if q.x < -0.01 or q.x > 1.01 or q.z < -0.01 or q.z > 1.01 or q.y < -0.01 or q.y > 2.5:
			continue
		var l := int(uvs[i].x)
		if l == side and q.y > 0.01:
			grassy += 1
		elif l >= dirt and l < dirt + dirts:
			earth += 1
			top = maxf(top, q.y)
	t.check(grassy == 0 and earth == 20 and top > 0.0 and top <= 0.5,
		"the strip is plain dirt, no grass edge, and low (%d grass corners, %d dirt, %.2f m)" % [grassy, earth, top])
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.AIR)


## Triangles the roof piece at b draws beyond its own when it stands on
## `under` (over `under2`): the infill alone.
static func _extra_tris(w: VoxelWorld, b: Vector3i, roof: int, under: int, under2: int) -> int:
	var cc := Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)
	var tris: Array[int] = []
	for on in [[false, false], [true, false], [false, true], [true, true]]:
		w.set_block(b.x, b.y - 2, b.z, under2 if on[1] else VoxelDefs.AIR)
		w.set_block(b.x, b.y - 1, b.z, under if on[1] else VoxelDefs.AIR)
		w.set_block(b.x, b.y, b.z, roof if on[0] else VoxelDefs.AIR)
		tris.append(int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"]))
	for y in range(b.y - 2, b.y + 1):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	return tris[3] - tris[1] - tris[2] + tris[0]


static func _open_spot(w: VoxelWorld) -> Vector3i:
	for z in range(440, 520, 3):
		for x in range(200, 280, 3):
			var y := w.surface_block_y(x, z)
			if w.get_block(x, y + 1, z) == VoxelDefs.AIR and w.get_block(x, y + 4, z) == VoxelDefs.AIR:
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)
