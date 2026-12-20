extends RefCounted
## Smoke checks for tall grass drawn as scattered tufts (Block, 2026-12-20:
## grass should spread over its block, placement looked too uniform, and
## sparse areas and a transition from one block to the next were missing;
## and it must not cost more to draw). GrassTufts cuts each clump into tufts
## and sets out the spots they stand on; TallGrass.thick_at says how full a
## stand is drawn; TallGrassView lays the tufts out. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- tall grass: scattered tufts")
	_pieces(t)
	_scatter(t)
	_thickness(t)
	_drawn(t)


## Each clump cut into tufts: every tuft stands on the ground by itself.
static func _pieces(t) -> void:
	var names := TallGrassView.shape_names()
	var cut := 0
	var whole_ok := true
	var grounded := true
	var footed := true
	var kept := true
	var reach := 0.0
	for i in names.size():
		if not TallGrassView.is_voxel_shape(i):
			continue
		var tc := TallGrassView.tuft_cells(i)
		var pieces: Array = tc["pieces"]
		var clump: Dictionary = VoxelItems.scene_cells(names[i].trim_prefix(VoxelItems.PATH))["cells"]
		whole_ok = whole_ok and pieces.size() == TallGrassView.shape_tufts(i) and pieces.size() >= 2
		var cells := 0
		for p: Dictionary in pieces:
			cut += 1
			cells += p.size()
			grounded = grounded and not p.is_empty() and _hanging(p) == 0
			# Its foot (the lowest rows) is on the middle, where the view sets it down.
			var sum := Vector2.ZERO
			var n := 0
			for k: Vector3i in p:
				if k.y <= 2:
					sum += Vector2(float(k.x) + 0.5, float(k.z) + 0.5)
					n += 1
			footed = footed and n > 0 and (sum / float(maxi(n, 1))).length() <= 1.0
			# A tuft is a part of the clump: clearly smaller, never most of it.
			kept = kept and p.size() < clump.size() * 3 / 4
			reach = maxf(reach, GrassTufts.reach_of(p, float(tc["v"])))
		# Together the tufts are about the clump (stems added, scraps dropped).
		kept = kept and cells > clump.size() * 7 / 10 and cells < clump.size() * 13 / 10
	t.check(cut >= 8 and whole_ok, "every voxel grass clump is cut into the tufts data/plants.json names (%d tufts)" % cut)
	t.check(grounded, "no tuft has a part left hanging in the air by the cut")
	t.check(footed, "every tuft's foot stands on the middle of its frame")
	t.check(kept, "a clump's tufts are parts of it: each well under the whole, together about its cells")
	var c := GrassTufts.cfg()
	var widest := float((c.get("width", [1.0, 1.0]) as Array)[1])
	t.check(reach * widest < 0.75, "a tuft's blades reach under %.2f m from its foot, so they lean over the next block at most (%.2f m)" % [0.75, reach * widest])
	t.check(GrassTufts.pieces({Vector3i(0, 0, 0): Color.WHITE}, 1, 3, c).size() == 1 and GrassTufts.pieces({}, 3, 3, c).size() == 1,
		"a clump asked for one tuft, or an empty one, comes back whole")
	var same := TallGrassView.tuft_cells(0)
	var again := TallGrassView.tuft_cells(0)
	t.check((same["pieces"] as Array).hash() == (again["pieces"] as Array).hash(), "a clump is cut the same way every time")


## How many of tuft p's parts (cells touching, corners too) don't reach the
## ground.
static func _hanging(p: Dictionary) -> int:
	var seen := {}
	var hanging := 0
	for k0: Vector3i in p:
		if seen.has(k0):
			continue
		var part: Array[Vector3i] = [k0]
		seen[k0] = true
		var low := k0.y
		var at := 0
		while at < part.size():
			var k := part[at]
			at += 1
			low = mini(low, k.y)
			for dz in range(-1, 2):
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var q := k + Vector3i(dx, dy, dz)
						if p.has(q) and not seen.has(q):
							seen[q] = true
							part.append(q)
		if low > 1:
			hanging += 1
	return hanging


## The spots tufts stand on: off the block grid, never crowding.
static func _scatter(t) -> void:
	var sc := GrassTufts.scatter()
	var tile := int(sc["tile"])
	var per := int(sc["per"])
	var pts: PackedVector2Array = sc["pts"]
	var rnd: PackedFloat32Array = sc["rnd"]
	var c := GrassTufts.cfg()
	var edge := clampf(float(c.get("edge_m", 0.14)), 0.0, 0.45)
	t.check(per == maxi(1, int(c.get("most", 5))) and pts.size() == tile * tile * per and rnd.size() == pts.size() * GrassTufts.RANDOMS,
		"the scatter holds %d spots a block over a %d m tile" % [per, tile])
	var inside := true
	var off_centre := 0.0
	var cols := {}   # a block's first spot, to a tenth of a block: a grid would use few of these
	for b in tile * tile:
		for i in per:
			var p := pts[b * per + i]
			inside = inside and p.x >= edge - 0.0001 and p.x <= 1.0 - edge + 0.0001 and p.y >= edge - 0.0001 and p.y <= 1.0 - edge + 0.0001
		off_centre += (pts[b * per] - Vector2(0.5, 0.5)).length()
		cols[Vector2i(int(pts[b * per].x * 10.0), int(pts[b * per].y * 10.0))] = true
	off_centre /= float(tile * tile)
	t.check(inside, "every spot keeps %.2f m from its block's sides, so a tuft's foot stays on its own block" % edge)
	t.check(off_centre > 0.12 and cols.size() >= 30,
		"a block's first tuft stands off the middle, somewhere else on every block (%.2f m off on average, %d different places)" % [off_centre, cols.size()])
	# Nearest neighbour, across block edges and the tile's own edge.
	var first_near := INF
	var all_near := INF
	var random_near := INF
	for b in tile * tile:
		var bx := b % tile
		var bz := b / tile
		for i in per:
			var p := pts[b * per + i]
			for oz in range(-1, 2):
				for ox in range(-1, 2):
					var nb := posmod(bx + ox, tile) + posmod(bz + oz, tile) * tile
					for j in per:
						if nb == b and j == i:
							continue
						var q := pts[nb * per + j] + Vector2(ox, oz)
						var dist := p.distance_to(q)
						all_near = minf(all_near, dist)
						if i == 0 and j == 0:
							first_near = minf(first_near, dist)
		# The same number of spots thrown down blindly, for comparison.
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				var nb2 := posmod(bx + ox, tile) + posmod(bz + oz, tile) * tile
				if nb2 == b:
					continue
				var a := Vector2(WorldGenerator.hash3(b, 1, 5, 77), WorldGenerator.hash3(b, 2, 5, 77))
				var q2 := Vector2(WorldGenerator.hash3(nb2, 1, 5, 77), WorldGenerator.hash3(nb2, 2, 5, 77)) + Vector2(ox, oz)
				random_near = minf(random_near, a.distance_to(q2))
	t.check(first_near > 0.3 and first_near > random_near * 3.0,
		"lone tufts on blocks side by side never crowd each other across the block edge (nearest %.2f m; thrown down blindly %.2f m)" % [first_near, random_near])
	t.check(all_near > 0.1, "no two tufts of a thick stand, or of two side by side, stand on one spot (nearest %.2f m)" % all_near)
	var made := GrassTufts.make_scatter(tile, per, edge)
	t.check((made["pts"] as PackedVector2Array) == pts and (made["rnd"] as PackedFloat32Array) == rnd and GrassTufts.scatter() == sc,
		"the scatter is the same every time, and made once")
	# How many tufts a stand shows.
	var most := per
	var mono := true
	var seen := {}
	for ri in 5:
		var r := float(ri) / 5.0
		var last := 0
		for ti in 21:
			var n := GrassTufts.count_for(float(ti) / 20.0, r, most, float(c.get("count_curve", 1.0)))
			mono = mono and n >= last and n >= 1 and n <= most
			last = n
			seen[n] = true
	t.check(mono and seen.size() == most and GrassTufts.count_for(0.0, 0.0, most) == 1 and GrassTufts.count_for(1.0, 0.0, most) == most
		and GrassTufts.count_for(-3.0, 0.99, most) >= 1 and GrassTufts.count_for(9.0, 0.99, most) == most,
		"a stand shows one tuft on the thinnest ground and %d on the thickest, never fewer where grass is thicker" % most)


## Sparse stretches, and thickness that changes gradually from block to block.
static func _thickness(t) -> void:
	var ws: int = t.world.world_seed
	var c := GrassTufts.cfg()
	var keep := float(c.get("sparse_keep", 0.2))
	var sparse := 0
	var n := 0
	var follows := true
	var steps := 0
	var big_steps := 0
	var hmin := INF
	var hmax := -INF
	for z in range(0, 600, 2):
		for x in range(0, 600, 2):
			var full := TallGrass.thick_at(ws, x, z, 0.95)
			n += 1
			if full < (1.0 + keep) * 0.5:
				sparse += 1
			var mid := TallGrass.thick_at(ws, x, z, 0.6)
			var low := TallGrass.thick_at(ws, x, z, 0.2)
			follows = follows and low <= mid + 0.0001 and mid <= full + 0.0001 and low >= 0.0 and full <= 1.0
			# From one block to the next the thickness steps a little, not all at once.
			steps += 1
			if absf(TallGrass.thick_at(ws, x + 1, z, 0.95) - full) > 0.34:
				big_steps += 1
			var h := TallGrass.height_at(ws, x, z)
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
	var share := float(sparse) / float(n)
	var want := float(c.get("sparse_share", 0.0))
	t.check(absf(share - want) < 0.1 and share > 0.1, "about %.0f%% of the land is a sparse stretch, where even thick swaths show thin grass (%.0f%%)" % [want * 100.0, share * 100.0])
	t.check(follows and TallGrass.thick_at(ws, 5, 5, 0.0) == 0.0, "grass is drawn thinner where fewer blocks carry a stand, down to one tuft")
	t.check(float(big_steps) / float(steps) < 0.02, "a sparse stretch eases in over a few blocks: thickness seldom jumps between blocks side by side (%.1f%% of pairs)" % [100.0 * float(big_steps) / float(steps)])
	var swing := float(c.get("height_swing", 0.0))
	t.check(hmin >= 1.0 - swing - 0.001 and hmax <= 1.0 + swing + 0.001 and hmax - hmin > swing,
		"grass grows taller and shorter in patches (%.2f to %.2f of its height)" % [hmin, hmax])


## A real piece of meadow as the view lays it out and draws it.
static func _drawn(t) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var ws := w.world_seed
	var c := GrassTufts.cfg()
	var most := maxi(1, int(c.get("most", 5)))
	var far_most := maxi(1, int(c.get("far_most", 99)))
	var edge := clampf(float(c.get("edge_m", 0.14)), 0.0, 0.45)
	var wall := clampf(float(c.get("wall_m", 0.3)), 0.0, 0.5)
	var site: Vector3i = t._find_flat_site(700, 240)
	if site.x < 0:
		t.check(false, "found a grass site for the tuft checks")
		return
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(site.x, site.y + 1, site.z)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	var c0 := Vector2i(floori(float(site.x) / VoxelDefs.CHUNK), floori(float(site.z) / VoxelDefs.CHUNK))
	var cols: Array[Vector2i] = []
	for oz in range(-1, 2):
		for ox in range(-1, 2):
			var cc := c0 + Vector2i(ox, oz)
			if not w.in_map_column(cc.x, cc.y):
				continue
			view._job = view._new_job(cc)
			while not view._scan_rows(Time.get_ticks_usec()):
				pass
			view._draw(cc)
			cols.append(cc)
	var stands := 0
	var tufts := 0
	var counts_ok := true
	var feet_ok := true
	var far_ok := true
	var by_count := {}       # tufts on a stand -> [stands, summed height scale of their tufts, tufts]
	var yaws := {}
	var heights := {}
	var new_tris := 0
	var old_tris := 0
	var whole_tris := {}     # clump shape -> the whole clump's triangles
	var names := TallGrassView.shape_names()
	var shape_of := TallGrassView.model_shapes()
	var nodes := 0
	for cc in cols:
		var col: Dictionary = view._cols[cc]
		var refs_by: Dictionary = col["tufts"]
		var lods: Array = col["lods"]
		nodes += (col["nodes"] as Array).size()
		var far_used := {}
		for at: Vector2i in refs_by:
			var refs: PackedInt32Array = refs_by[at]
			var n := refs.size() / 3
			stands += 1
			tufts += n
			counts_ok = counts_ok and n >= 1 and n <= most
			var e: Array = by_count.get(n, [0, 0.0, 0])
			var far_n := 0
			var d := TallGrass.site_density(w, at.x, at.y)
			var base := float(col["bases"][at])
			for i in range(0, refs.size(), 3):
				var slot := refs[i] if refs[i] >= 0 else -1 - refs[i]
				var buf: PackedFloat32Array = col["base"][slot]
				var o := refs[i + 1] * 16
				var px := buf[o + 3]
				var pz := buf[o + 11]
				feet_ok = feet_ok and px >= float(at.x) + edge - 0.001 and px <= float(at.x) + 1.0 - edge + 0.001 \
					and pz >= float(at.y) + edge - 0.001 and pz <= float(at.y) + 1.0 - edge + 0.001 and is_equal_approx(buf[o + 7], base)
				e[1] = float(e[1]) + buf[o + 5] * view._clump_h[slot]
				e[2] = int(e[2]) + 1
				yaws[int(atan2(buf[o + 2], buf[o]) * 8.0)] = true
				heights[int(buf[o + 5] * view._clump_h[slot] * 40.0)] = true
				new_tris += _tris((lods[slot][0] as MultiMeshInstance3D).multimesh.mesh)
				if refs[i + 2] >= 0:
					far_n += 1
					var fbuf: PackedFloat32Array = col["far"][slot]
					var fo := refs[i + 2] * 16
					far_ok = far_ok and not far_used.has([slot, refs[i + 2]]) and fbuf.slice(fo, fo + 16) == buf.slice(o, o + 16)
					far_used[[slot, refs[i + 2]]] = true
			far_ok = far_ok and far_n == mini(n, far_most)
			e[0] = int(e[0]) + 1
			by_count[n] = e
			# What the one whole clump on this block was, before tufts.
			var m := mini(TallGrass.model_at(ws, at.x, at.y), shape_of.size() - 2)
			var old_shape := shape_of[shape_of.size() - 1] if TallGrass.seeds_at(ws, at.x, at.y, m) else shape_of[m]
			if not whole_tris.has(old_shape):
				whole_tris[old_shape] = _tris(TallGrassView.pack_mesh(names[old_shape]))
			old_tris += int(whole_tris[old_shape])
			if d <= 0.0:
				counts_ok = false   # a stand where no grass grows
	t.check(stands > 300, "the tuft checks look at a real piece of meadow (%d stands on %d chunk columns)" % [stands, cols.size()])
	t.check(counts_ok and by_count.size() >= 2, "every stand is drawn as 1 to %d tufts, and the meadow mixes thin and thick stands (%s)" % [most, str(_count_shares(by_count))])
	t.check(feet_ok, "every tuft's foot stands on its own block, on the ground")
	t.check(far_ok, "far off a stand is drawn as its first %d tufts, the same ones as near" % far_most)
	t.check(yaws.size() >= 20 and heights.size() >= 12, "tufts are turned every way and stand at many heights (%d turns, %d heights)" % [yaws.size(), heights.size()])
	if by_count.has(1) and by_count.has(most):
		var thin_h := float(by_count[1][1]) / float(by_count[1][2])
		var thick_h := float(by_count[most][1]) / float(by_count[most][2])
		t.check(thin_h < thick_h * 0.95, "thin grass is shorter than thick grass: it steps down toward bare ground (%.2f m against %.2f m on average)" % [thin_h, thick_h])
	# The cost (Block: keep the effect on graphics minimal).
	t.check(nodes <= cols.size() * names.size() * TallGrassView.LOD_CUBES.size(),
		"a chunk column draws one mesh per clump shape and detail level, as before, and tussock and turf now share one (%d shapes)" % names.size())
	t.check(new_tris <= old_tris, "the tufts of this meadow are no more triangles up close than its whole clumps were (%d against %d)" % [new_tris, old_tris])

	# Blades don't lean into a wall: beside a block that isn't open, tufts keep back.
	var cc0 := cols[0]
	var spot := Vector3i(-1, -1, -1)
	for s in (view._cols[cc0]["stands"] as Array):
		var sx := int(s[0])
		var sz := int(s[2])
		if posmod(sx, VoxelDefs.CHUNK) in range(2, 14) and posmod(sz, VoxelDefs.CHUNK) in range(2, 14):
			var sy := TallGrass.stand_y(w, sx, sz)
			if sy >= 0 and not w.is_half_block(sx, sy, sz) and view._closed(sx, sy, sz, false, cc0) == 0:
				spot = Vector3i(sx, sy, sz)
				break
	if spot.x < 0:
		t.check(false, "found an open stand to wall in")
	else:
		var ld := TallGrass.local_density(ws, spot.x, spot.z)
		var d := TallGrass.site_density_from(w, spot.x, spot.z, ld)
		var was := w.get_block(spot.x + 1, spot.y + 1, spot.z)
		w.set_block(spot.x + 1, spot.y + 1, spot.z, VoxelDefs.GRANITE)
		var walled := view._closed(spot.x, spot.y, spot.z, false, cc0)
		var job := view._new_job(cc0)
		view._add_stand(job, spot.x, spot.y, spot.z, ld, d)
		w.set_block(spot.x + 1, spot.y + 1, spot.z, was)
		var back := true
		var laid := 0
		for buf: PackedFloat32Array in job["base"]:
			for o in range(0, buf.size(), 16):
				laid += 1
				back = back and buf[o + 3] <= float(spot.x) + 1.0 - wall + 0.001 and buf[o + 3] >= float(spot.x) + edge - 0.001
		t.check(walled == 2 and laid >= 1 and back and not TallGrassView.open_beside(w, (spot.x + 1) << 20, spot.y, spot.z, false),
			"beside a wall a stand's tufts keep %.2f m back, so no blade leans into it; ground no one has filled counts as closed" % wall)

	# A stand pulled and growing back; the scan's own layout is left as it was.
	var first: Vector2i = (view._cols[cc0]["tufts"] as Dictionary).keys()[0]
	for at: Vector2i in view._cols[cc0]["tufts"]:
		if ((view._cols[cc0]["tufts"][at]) as PackedInt32Array).size() >= 6:
			first = at
			break
	var laid_out: Array = []
	for buf: PackedFloat32Array in view._cols[cc0]["base"]:
		laid_out.append(buf.duplicate())
	var full_h := view.stand_height(cc0, first)
	var all_before := view.stands_drawn(cc0)
	var had = a.grass["cut"].get(first)
	a.grass["cut"][first] = a.clock.hours   # pulled this moment
	view._draw(cc0)
	var gone := view.stand_height(cc0, first)
	a.grass["cut"][first] = a.clock.hours - TallGrass.regrow_hours(a.grass, first.x, first.y) * 0.5
	view._draw(cc0)
	var half := view.stand_height(cc0, first)
	var growing: bool = view._cols[cc0]["growing"]
	var untouched := true
	for i in laid_out.size():
		untouched = untouched and (view._cols[cc0]["base"][i] as PackedFloat32Array) == (laid_out[i] as PackedFloat32Array)
	if had == null:
		a.grass["cut"].erase(first)
	else:
		a.grass["cut"][first] = had
	view._draw(cc0)
	t.check(full_h > 0.0 and gone == 0.0 and half > full_h * 0.3 and half < full_h * 0.7 and growing,
		"a pulled stand's tufts are gone and grow back together (%.2f, then %.2f of %.2f)" % [gone, half, full_h])
	t.check(untouched and is_equal_approx(view.stand_height(cc0, first), full_h) and view.stands_drawn(cc0) == all_before and not bool(view._cols[cc0]["growing"]),
		"a redraw changes only the stands that aren't standing full, and grown back they stand as the scan laid them out")
	view.queue_free()
	follow.queue_free()


static func _tris(m: Mesh) -> int:
	if m == null:
		return 0
	var n := 0
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		if arr[Mesh.ARRAY_INDEX] != null:
			n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		else:
			n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


## Share of stands by how many tufts they show, for the check's message.
static func _count_shares(by_count: Dictionary) -> Dictionary:
	var total := 0
	for n in by_count:
		total += int(by_count[n][0])
	var out := {}
	var keys: Array = by_count.keys()
	keys.sort()
	for n in keys:
		out[n] = "%d%%" % roundi(100.0 * float(by_count[n][0]) / float(maxi(total, 1)))
	return out
