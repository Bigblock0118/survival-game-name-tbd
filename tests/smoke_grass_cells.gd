extends RefCounted
## Smoke checks for the tall grass triangle cut (asked for by Block,
## 2026-12-21: grass was the largest triangle load). A near column keeps its
## tufts cell by cell and each detail level's nodes are given only the cells
## that level can draw, so the graphics card is no longer sent every tuft of
## a column at every level to draw most of them as nothing; and the full
## tufts' faces share their corners. Nothing may look different: the checks
## hold the new meshes to the old triangles, and the nodes to every tuft
## their level can draw, standing and walking. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- tall grass sent by cell")
	_rules(t)
	_meshes(t)
	var site: Vector3i = t._find_flat_site(700, 240)
	if site.x < 0:
		t.check(false, "found a grass site for the grass cell checks")
		return
	_walk(t, site)


## Cells, their order and the masks.
static func _rules(t) -> void:
	var c := VoxelDefs.CHUNK
	var seen := {}
	var rows := true
	for z in range(-c, c):
		for x in range(-c, c):
			var cell := TallGrassView.cell_of(x, z)
			seen[cell] = true
			rows = rows and cell == (posmod(z, c) * TallGrassView.CELLS / c) * TallGrassView.CELLS + posmod(x, c) * TallGrassView.CELLS / c
	t.check(rows and seen.size() == TallGrassView.CELL_COUNT and TallGrassView.CELL_COUNT <= 30 and c % TallGrassView.CELLS == 0,
		"a chunk column is %d cells of %d m, whichever side of the map's middle it lies" % [TallGrassView.CELL_COUNT, c / TallGrassView.CELLS])
	# Stands in scan order come out cell by cell, each cell's in scan order.
	var fi := PackedInt32Array()
	for z in c:
		for x in c:
			if (x * 7 + z * 3) % 5 != 0:
				fi.append_array([x - 32, 9, z + 48, 0])
	var order := TallGrassView.cell_order(fi)
	var sorted := order.size() == fi.size() / 4
	var used := {}
	for i in order.size():
		used[order[i]] = true
		if i > 0:
			var was := TallGrassView.cell_of(fi[order[i - 1] * 4], fi[order[i - 1] * 4 + 2])
			var now := TallGrassView.cell_of(fi[order[i] * 4], fi[order[i] * 4 + 2])
			sorted = sorted and (now > was or (now == was and order[i] > order[i - 1]))
	t.check(sorted and used.size() == order.size(), "a column's stands are laid out cell by cell, every one once")
	# A slice is the cells asked for, in order.
	var src := PackedFloat32Array()
	var at := PackedInt32Array()
	for cell in TallGrassView.CELL_COUNT:
		at.append(src.size())
		for k in (cell % 3) * 16:
			src.append(float(cell))
	at.append(src.size())
	var cells := (1 << 1) | (1 << 2) | (1 << 7) | (1 << (TallGrassView.CELL_COUNT - 1))
	var part := TallGrassView.cells_slice(src, at, cells)
	var right := TallGrassView.cells_slice(src, at, TallGrassView.ALL_CELLS) == src and TallGrassView.cells_slice(src, at, 0).is_empty()
	var want := PackedFloat32Array()
	for cell: int in [1, 2, 7, TallGrassView.CELL_COUNT - 1]:
		for k in (cell % 3) * 16:
			want.append(float(cell))
	t.check(right and part == want, "a level's nodes are given the tufts of its cells and no others")
	# The masks: a cell is held by every level one of its spots can be drawn at.
	var cam := Vector3(8.3, 41.7, 5.1)
	var gaps := 0
	var spare := 0
	var held := 0
	var reach := TallGrassView.LOD_JITTER_M + TallGrassView.CELLS_MARGIN_M
	var size := float(c) / float(TallGrassView.CELLS)
	for cz in range(-3, 4):
		for cx in range(-3, 4):
			var cc := Vector2i(cx, cz)
			var masks := TallGrassView.cell_masks(cc, 38.0, 40.5, cam)
			for cell in TallGrassView.CELL_COUNT:
				var lo := Vector3(cx * c + (cell % TallGrassView.CELLS) * size, 38.0, cz * c + (cell / TallGrassView.CELLS) * size)
				var can := 0
				for k in 64:
					var p := lo + Vector3(size * float(k % 4) / 3.0, 2.5 * float((k / 4) % 4) / 3.0, size * float(k / 16) / 3.0)
					can |= TallGrassView.levels_between(p.distance_to(cam) - TallGrassView.CELLS_MARGIN_M + TallGrassView.LOD_MARGIN_M,
						p.distance_to(cam) + TallGrassView.CELLS_MARGIN_M - TallGrassView.LOD_MARGIN_M)
				for lv in TallGrassView.LOD_CUBES.size():
					var has := (masks[lv] & (1 << cell)) != 0
					if has:
						held += 1
					if (can & (1 << lv)) != 0 and not has:
						gaps += 1
					# Held with no spot of it within the cell's own size of the level's distances.
					if has and (TallGrassView.levels_between(maxf(0.0, lo.distance_to(cam) - size * 2.0 - reach), lo.distance_to(cam) + size * 2.0 + reach) & (1 << lv)) == 0:
						spare += 1
	t.check(gaps == 0 and spare == 0 and held > 100 and held < 49 * TallGrassView.CELL_COUNT * 2,
		"each level holds the cells a tuft of it can stand in, with the camera free to move %.1f m, and none far from its distances (%d cell levels of %d held)" % [TallGrassView.CELLS_MARGIN_M, held, 49 * TallGrassView.CELL_COUNT * 3])
	t.check(TallGrassView.CELLS_FORCE_M + 0.15 <= TallGrassView.CELLS_MARGIN_M and TallGrassView.CELLS_STEP_M < TallGrassView.CELLS_FORCE_M
		and TallGrassView.NEAR_M >= TallGrassView.LOD_DISTANT_M.y + TallGrassView.LOD_JITTER_M + TallGrassView.CELLS_MARGIN_M,
		"a column's cells are found again before the camera has moved the %.1f m they allow for" % TallGrassView.CELLS_MARGIN_M)


## The full tufts: the triangles of VoxelItems.grid_mesh, corners shared.
static func _meshes(t) -> void:
	var names := TallGrassView.shape_names()
	var same := true
	var verts_now := 0
	var verts_was := 0
	var tris := 0
	for i in names.size():
		var tc := TallGrassView.tuft_cells(i)
		if tc.is_empty():
			continue
		for piece: Dictionary in tc["pieces"]:
			# Unpacked, six points a face, as TallGrassView asks for them (VoxelItems.PACKED).
			var plain := VoxelItems.grid_mesh(piece, float(tc["v"]), Vector3.ZERO, false, "", false).surface_get_arrays(0)
			var mesh := TallGrassView.cells_mesh(piece, float(tc["v"]), 0)
			var arr := mesh.surface_get_arrays(0)
			var pv: PackedVector3Array = plain[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = plain[Mesh.ARRAY_NORMAL]
			var pc: PackedColorArray = plain[Mesh.ARRAY_COLOR]
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			if arr[Mesh.ARRAY_INDEX] == null or plain[Mesh.ARRAY_INDEX] != null:
				same = false
				continue
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			same = same and idx.size() == pv.size() and v.size() * 6 == pv.size() * 4
			verts_now += v.size()
			verts_was += pv.size()
			tris += idx.size() / 3
			# Triangle by triangle, corner by corner, what the plain mesh draws.
			for k in mini(idx.size(), pv.size()):
				var j := idx[k]
				if v[j] != pv[k] or not col[j].is_equal_approx(pc[k]) or n[j].distance_to((pn[k] * 0.35 + Vector3.UP).normalized()) > 0.01:
					same = false
					break
	t.check(same and verts_was > 0 and verts_now * 3 == verts_was * 2,
		"the full tufts are the same triangles with corners shared: %d vertices for %d triangles, where each triangle had its own three (%d)" % [verts_now, tris, verts_was])


## The view run as the game runs it, standing then walking, running and
## jumping far: at every step each level's nodes hold every tuft that level
## can draw from where the camera is, as the drawn buffers have it; and they
## hold far fewer than all the column's tufts, which is what was sent before.
static func _walk(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(site.x + 0.5, site.y + 2.6, site.z + 0.5)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	_settle(view)
	var first := _held(view, follow.position)
	t.check(String(first["why"]) == "" and int(first["tufts"]) > 500 and int(first["near"]) >= 9,
		"standing in a meadow, each level's nodes hold every tuft it can draw (%d tufts in %d near columns%s)" % [first["tufts"], first["near"], first["why"]])
	t.check(float(first["sent"]) < float(first["whole"]) * 0.75 and float(first["sent_verts"]) < float(first["whole_verts"]) * 0.75,
		"the graphics card is sent %.2f M triangles of laid-out tufts where whole columns were %.2f M, and %.2f M vertices for %.2f M" % [
			float(first["sent"]) / 1.0e6, float(first["whole"]) / 1.0e6, float(first["sent_verts"]) / 1.0e6, float(first["whole_verts"]) / 1.0e6])
	# Standing still, or only looking round, no cell is looked at again.
	var cam0: Vector3 = view._cells_rest
	for i in 30:
		view._process_step(1.0 / 60.0)
	t.check(cam0 == follow.position and view._cells_rest == cam0, "standing still, no column's cells are looked at again")
	# Walk 30 m, run 30 m, checking every few steps while the view is mid-work.
	var why := ""
	var worst_sent := 0.0
	var worst_whole := 0.0
	var steps := 0
	for leg: Array in [[5.0, 360], [9.0, 200]]:
		for i in int(leg[1]):
			follow.position.x += float(leg[0]) / 60.0
			follow.position.z += float(leg[0]) / 180.0
			view._process_step(1.0 / 60.0)
			steps += 1
			if i % 7 == 0:
				var st := _held(view, follow.position)
				if why == "" and String(st["why"]) != "":
					why = "%s after %d steps at %.0f m/s" % [st["why"], i, leg[0]]
				worst_sent = maxf(worst_sent, float(st["sent"]))
				worst_whole = maxf(worst_whole, float(st["whole"]))
	t.check(why == "" and worst_sent < worst_whole * 0.85, "walking and running, no tuft a level can draw is missing from its nodes (%d steps; most sent %.2f M triangles%s)" % [steps, worst_sent / 1.0e6, why])
	# A jump far off (a respawn): the cells follow at once.
	follow.position += Vector3(-11.0, 0.0, 9.0)
	view._process_step(1.0 / 60.0)
	var jumped := _held(view, follow.position)
	t.check(String(jumped["why"]) == "", "after a jump of 14 m every near column's cells are found again in the same step%s" % jumped["why"])
	# A stand pulled: its tufts go from the nodes too.
	_settle(view)
	var cc := Vector2i(floori(follow.position.x / VoxelDefs.CHUNK), floori(follow.position.z / VoxelDefs.CHUNK))
	var col: Dictionary = view._cols.get(cc, {})
	if not col.has("tufts") or (col["tufts"] as Dictionary).is_empty():
		t.check(false, "found a stand under the camera to pull")
	else:
		var at: Vector2i = (col["tufts"] as Dictionary).keys()[0]
		var had = a.grass["cut"].get(at)
		a.grass["cut"][at] = a.clock.hours
		view._draw(cc)
		var pulled := _held(view, follow.position)
		var gone := view.stand_height(cc, at) == 0.0
		if had == null:
			a.grass["cut"].erase(at)
		else:
			a.grass["cut"][at] = had
		view._draw(cc)
		var back := _held(view, follow.position)
		t.check(gone and String(pulled["why"]) == "" and String(back["why"]) == "" and view.stand_height(cc, at) > 0.0,
			"a pulled stand's tufts are gone from the nodes at once, and back when it has grown%s%s" % [pulled["why"], back["why"]])
	view.queue_free()
	follow.queue_free()


static func _settle(view: TallGrassView) -> void:
	for i in 20000:
		view._process_step(1.0 / 60.0)
		if i > 5 and view._job.is_empty() and view._queue.is_empty() and view._redraw.is_empty() and view._tiles_dirty.is_empty():
			break


## What the laid-out tufts' nodes of `view` hold, against what they must to
## draw the grass from `cam`: "why" names the first thing wrong ("" when
## nothing is), "tufts" the tufts some level can draw, "near" the columns
## with laid-out tufts, "sent" and "sent_verts" the triangles and vertices
## of the shown nodes, "whole" and "whole_verts" what they would be with
## every tuft of a column on each of its levels shown.
static func _held(view: TallGrassView, cam: Vector3) -> Dictionary:
	var why := ""
	var tufts := 0
	var near := 0
	var sent := 0.0
	var whole := 0.0
	var sent_verts := 0.0
	var whole_verts := 0.0
	var last := TallGrassView.LOD_CUBES.size() - 1
	var sizes := {}   # mesh -> [triangles, vertices]
	for cc: Vector2i in view._cols:
		var col: Dictionary = view._cols[cc]
		if not col.has("bufs"):
			continue
		near += 1
		var have: PackedInt32Array = col["cells"]
		var lods: Array = col["lods"]
		var reach := TallGrassView.column_reach(cc, float(col["y0"]), float(col["y1"]), cam)
		var mask := TallGrassView.levels_between(reach.x, reach.y)
		for i in lods.size():
			for lv in (lods[i] as Array).size():
				var node: MultiMeshInstance3D = lods[i][lv]
				if node == null:
					continue
				var far := lv == last and lv > 0
				var src: PackedFloat32Array = col["fars"][i] if far else col["bufs"][i]
				var at: PackedInt32Array = col["far_at"][i] if far else col["base_at"][i]
				var mesh := node.multimesh.mesh
				if not sizes.has(mesh):
					var arr := mesh.surface_get_arrays(0)
					sizes[mesh] = [(arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()]
				if (mask & (1 << lv)) != 0:
					whole += float(src.size() / 16) * float(sizes[mesh][0])
					whole_verts += float(src.size() / 16) * float(sizes[mesh][1])
				# The node holds its cells' tufts as they are drawn now.
				var want := TallGrassView.cells_slice(src, at, have[lv])
				if node.visible != (not want.is_empty()) or (node.visible and (node.multimesh.instance_count != want.size() / 16 or node.multimesh.buffer != want)):
					why = why if why != "" else " (column %s level %d shape %d doesn't hold its cells' tufts)" % [str(cc), lv, i]
				if node.visible:
					sent += float(node.multimesh.instance_count) * float(sizes[mesh][0])
					sent_verts += float(node.multimesh.instance_count) * float(sizes[mesh][1])
				# Every tuft this level can draw from here lies in a cell it holds.
				for o in range(0, src.size(), 16):
					var d := Vector3(src[o + 3], src[o + 7], src[o + 11]).distance_to(cam)
					var can := false
					if lv == 0:
						can = d - TallGrassView.LOD_JITTER_M < TallGrassView.LOD_NEAR_M.y
					elif lv == 1:
						can = d + TallGrassView.LOD_JITTER_M > TallGrassView.LOD_NEAR_M.x and d - TallGrassView.LOD_JITTER_M < TallGrassView.LOD_FAR_M.y
					else:
						can = d + TallGrassView.LOD_JITTER_M > TallGrassView.LOD_FAR_M.x and d - TallGrassView.LOD_JITTER_M < TallGrassView.LOD_DISTANT_M.y
					if not can:
						continue
					tufts += 1
					var cell := TallGrassView.cell_of(floori(src[o + 3]), floori(src[o + 11]))
					if (have[lv] & (1 << cell)) == 0:
						why = why if why != "" else " (a tuft %.1f m off is missing from level %d of column %s)" % [d, lv, str(cc)]
	return {"why": why, "tufts": tufts, "near": near, "sent": sent, "whole": whole, "sent_verts": sent_verts, "whole_verts": whole_verts}
