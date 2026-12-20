extends RefCounted
## Smoke checks for tall grass spread over its block, with varied heights and
## shapes (Block, 2026-12-20: "tall grass needs to spread more across a block,
## not be so tightly grouped; heights and density should vary to avoid
## looking copy and pasted"). Each clump shape is rebuilt as a few tufts set
## apart over the block (GrassClumps.spread) from the same cells, so it draws
## no more than before; each stand gets its own height, turn, stretch and
## lean, and shapes and seed heads mix block by block. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- tall grass: spread over the block, varied heights")
	var cfg: Dictionary = TallGrass.cfg().get("clump_spread", {})
	var within := float(cfg.get("within_m", 0.45))
	var keys: Array = []
	for m in TallGrass.cfg()["models"]:
		keys.append(String((m as Dictionary).get("mesh", "")).trim_prefix(VoxelItems.PATH))
	keys.append(String(TallGrass.cfg().get("seeded_mesh", "")).trim_prefix(VoxelItems.PATH))
	var inside := true
	var wider := true
	var lighter := true
	var tufts := true
	var info := []
	var bases := []
	for key: String in keys:
		var was := VoxelItems.scene_cells(key)
		var now := TallGrassView.clump_cells(key)
		var v := float(now["v"])
		inside = inside and GrassClumps.reach_of(now["cells"], v) <= within + 0.001
		# Where the clump meets the ground: how far apart its base spreads.
		var base_was := _base_span(was["cells"], v)
		var base_now := _base_span(now["cells"], v)
		wider = wider and base_now > base_was * 1.15
		# Separate tufts: bases not all joined into one.
		tufts = tufts and _base_groups(now["cells"]) >= 3
		var tri_was := _tris(VoxelItems.grid_mesh(was["cells"], v, Vector3.ZERO) as ArrayMesh)
		var tri_now := _tris(TallGrassView.voxel_mesh(key, 0))
		lighter = lighter and tri_now <= tri_was
		info.append("%s %d->%d" % [key.trim_prefix("grass.tall_grass_"), tri_was, tri_now])
		bases.append("%s %.2f->%.2f m, %d->%d tufts" % [key.trim_prefix("grass.tall_grass_"), base_was, base_now, _base_groups(was["cells"]), _base_groups(now["cells"])])
	t.check(wider and tufts, "each grass clump rises from a few tufts spread over its block, not one in the middle (%s)" % ", ".join(bases))
	t.check(inside, "spread clumps stay within %s of the middle, so they keep to their block whichever way they face" % Units.length(within))
	t.check(lighter, "spread clumps draw no more triangles than the clumps they came from (%s)" % ", ".join(info))
	# Heights: taller and shorter patches, and each stand its own.
	var ws: int = t.world.world_seed
	var lo := INF
	var hi := -INF
	var differ := 0
	var pairs := 0
	for z in range(0, 400, 3):
		for x in range(0, 400, 3):
			var hgt := TallGrass.height_at(ws, x, z)
			lo = minf(lo, hgt)
			hi = maxf(hi, hgt)
			if absf(TallGrass.height_at(ws, x + 1, z) - hgt) > 0.05:
				differ += 1
			pairs += 1
	t.check(hi - lo > 0.4 and lo > 0.3 and hi < 1.6, "tall grass stands grow to different heights (%.2f to %.2f of full)" % [lo, hi])
	t.check(float(differ) / pairs > 0.5, "stands side by side are seldom the same height (%.2f differ)" % [float(differ) / pairs])
	# More open ground (Block, 2026-12-20: "we need some more sparse areas"),
	# with the average share kept near 70% (Kyle, question 460), and grass
	# stepping down in height toward thin ground instead of stopping full.
	var bare := 0
	var dn2 := 0
	var sum := 0.0
	var h_thin := 0.0
	var n_thin := 0
	var h_thick := 0.0
	var n_thick := 0
	for z in range(0, 1200, 3):
		for x in range(0, 1200, 3):
			var ld := TallGrass.local_density(ws, x, z)
			sum += ld
			dn2 += 1
			if ld < 0.2:
				bare += 1
			if ld < 0.25:
				h_thin += TallGrass.height_at(ws, x, z)
				n_thin += 1
			elif ld > 0.85:
				h_thick += TallGrass.height_at(ws, x, z)
				n_thick += 1
	t.check(float(bare) / dn2 > 0.08 and absf(sum / dn2 - 0.7) < 0.04,
		"some ground opens into sparse clearings (%.2f of it under a fifth covered), the average still about 70%% (%.2f)" % [float(bare) / dn2, sum / dn2])
	t.check(n_thin > 50 and n_thick > 50 and h_thin / n_thin < 0.8 * h_thick / n_thick,
		"grass grows shorter where it thins out, so a patch steps down to bare ground (%.2f thin, %.2f thick)" % [h_thin / maxf(1, n_thin), h_thick / maxf(1, n_thick)])
	# Shapes and seed heads mix block by block, not in whole patches of one.
	var mixed := 0
	var thick := 0
	var seed_mixed := 0
	var seed_pairs := 0
	for z in range(0, 400, 2):
		for x in range(0, 400, 2):
			if TallGrass.local_density(ws, x, z) < 0.55 or TallGrass.local_density(ws, x + 1, z) < 0.55:
				continue
			thick += 1
			if TallGrass.model_at(ws, x, z) != TallGrass.model_at(ws, x + 1, z):
				mixed += 1
			var sa := TallGrass.seeds_at(ws, x, z)
			if sa or TallGrass.seeds_at(ws, x + 1, z):
				seed_pairs += 1
				if sa != TallGrass.seeds_at(ws, x + 1, z):
					seed_mixed += 1
	t.check(thick > 100 and float(mixed) / thick > 0.3, "neighbouring stands are often different clump shapes (%.2f)" % [float(mixed) / maxf(1.0, thick)])
	t.check(seed_pairs > 50 and float(seed_mixed) / seed_pairs > 0.15, "seed heads mix in block by block at a patch's edge and inside it (%.2f)" % [float(seed_mixed) / maxf(1.0, seed_pairs)])
	# Each drawn stand: turned any way, stretched, leaning, inside its block.
	var view := TallGrassView.new()
	view._lod_meshes = TallGrassView.make_lod_meshes()
	view._meshes.assign(view._lod_meshes[0])
	for m in view._meshes:
		view._mesh_h.append(maxf(m.get_aabb().size.y, 0.05))
	var h := float(TallGrass.cfg()["height_m"])
	var models: Array = TallGrass.cfg()["models"]
	var angles := {}
	var leaning := 0
	var out_of_block := 0
	var n := 0
	for i in 300:
		var x := i * 7 % 211
		var z := i * 13 % 197
		var s := [x, 10.0, z, TallGrass.column_hash(ws, x, z), TallGrass.model_at(ws, x, z), TallGrass.seeds_at(ws, x, z),
			TallGrass.fill_at(ws, x, z), TallGrass.height_at(ws, x, z)]
		var inst := view._stand_instance(s, 1.0, {}, h, models)
		var xf: Transform3D = inst[1]
		angles[int(round(rad_to_deg(atan2(xf.basis.x.z, xf.basis.x.x)))) / 10] = true
		if Vector2(xf.basis.y.x, xf.basis.y.z).length() > 0.001:
			leaning += 1
		var verts: PackedVector3Array = (view._meshes[int(inst[0])] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for k in range(0, verts.size(), 7):
			var p := xf * verts[k]
			if p.x < float(x) - 0.001 or p.x > float(x) + 1.001 or p.z < float(z) - 0.001 or p.z > float(z) + 1.001:
				out_of_block += 1
				break
		n += 1
	# Stands drawn off their block's middle, bunching into loose groups
	# (Block, 2026-12-20: "the placement is too uniform"), never further than
	# drift_m, and not toward a wall or a drop beside them.
	var most := float(TallGrass.cfg().get("drift_m", 0.0))
	var moved := 0
	var within_drift := true
	var dn := 0
	for z in range(0, 120):
		for x in range(0, 120):
			var d := TallGrass.drift_at(ws, x, z)
			within_drift = within_drift and absf(d.x) <= most + 0.0001 and absf(d.y) <= most + 0.0001
			if d.length() > 0.1:
				moved += 1
			dn += 1
	t.check(within_drift and moved > dn / 3, "tall grass clumps sit off their block's middle in loose groups, at most %s off (%d of %d well off)" % [Units.length(most), moved, dn])
	var w: VoxelWorld = t.world
	var spot := Vector3i(-1, -1, -1)
	for z in range(40, 200):
		for x in range(40, 200):
			var y := TallGrass.stand_y(w, x, z)
			var d := TallGrass.drift_at(ws, x, z)
			if y > 0 and d.x > 0.1 and absf(d.y) < 0.05 and TallGrassView.open_beside(w, x + 1, y, z):
				spot = Vector3i(x, y, z)
				break
		if spot.x >= 0:
			break
	if spot.x < 0:
		t.check(false, "found a stand drifting toward open ground to test")
	else:
		view.world = w
		var free_dx := float(view._placed(ws, spot.x, spot.y, spot.z)[1])
		var was_b := w.get_block(spot.x + 1, spot.y + 1, spot.z)
		w.set_block(spot.x + 1, spot.y + 1, spot.z, VoxelDefs.GRANITE)
		var walled_dx := float(view._placed(ws, spot.x, spot.y, spot.z)[1])
		w.set_block(spot.x + 1, spot.y + 1, spot.z, was_b)
		t.check(free_dx > 0.1 and absf(walled_dx) < 0.001, "a clump leans over open ground beside it but not into a wall (%.2f, %.2f by a wall)" % [free_dx, walled_dx])
	view.free()
	t.check(angles.size() > 20 and leaning > n / 2, "each stand is turned its own way, not by quarter turns, and most lean a little (%d headings, %d of %d leaning)" % [angles.size(), leaning, n])
	t.check(out_of_block == 0, "every drawn stand, turned, stretched and leaning, stays inside its block (%d of %d out)" % [out_of_block, n])


## How far apart the furthest two cells in the lowest rows are, in metres.
static func _base_span(cells: Dictionary, v: float) -> float:
	var base: Array[Vector2] = []
	for k: Vector3i in cells:
		if k.y <= 1:
			base.append(Vector2(k.x, k.z))
	var r := 0.0
	for a in base:
		for b in base:
			r = maxf(r, a.distance_to(b))
	return (r + 1.0) * v


## How many separate groups the bottom row's cells form (touching side or corner).
static func _base_groups(cells: Dictionary) -> int:
	var left := {}
	for k: Vector3i in cells:
		if k.y == 0:
			left[Vector2i(k.x, k.z)] = true
	var groups := 0
	while not left.is_empty():
		groups += 1
		var todo: Array = [left.keys()[0]]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			if not left.has(c):
				continue
			left.erase(c)
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if left.has(c + Vector2i(dx, dz)):
						todo.append(c + Vector2i(dx, dz))
	return groups


static func _tris(m: ArrayMesh) -> int:
	var a := m.surface_get_arrays(0)
	if a[Mesh.ARRAY_INDEX] != null:
		return (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
