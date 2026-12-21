extends RefCounted
## Smoke checks for tall grass drawn further off (Block, 2026-12-20: "Can we
## render distant grass more without hurting fps"): the row scan gives the
## same stands as the block-by-block rules, a far column is drawn as one
## distant tuft a stand in a tile shared with its neighbours, a column that
## comes near gets the same laid-out tufts a near scan gives, and the reach
## follows the view distance. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- tall grass far off")
	_rules(t)
	var site: Vector3i = t._find_flat_site(700, 240)
	if site.x < 0:
		t.check(false, "found a grass site for the far grass checks")
		return
	_rows(t, site)
	_columns(t, site)
	_walk(t, site)


## The numbers the far grass hangs on.
static func _rules(t) -> void:
	t.check(TallGrassView.reach_for(300.0) == TallGrassView.DRAW_M and TallGrassView.reach_for(100.0) == 100.0 - TallGrassView.VIEW_MARGIN_M
		and TallGrassView.reach_for(40.0) == TallGrassView.MIN_REACH_M and TallGrassView.DRAW_M >= 2.0 * TallGrassView.MIN_REACH_M,
		"grass reaches %d m, less on a short view distance, never under %d m" % [int(TallGrassView.DRAW_M), int(TallGrassView.MIN_REACH_M)])
	t.check(TallGrassView.NEAR_M > TallGrassView.LOD_DISTANT_M.y + TallGrassView.LOD_JITTER_M and TallGrassView.NEAR_KEEP_M > TallGrassView.NEAR_M
		and TallGrassView.LOD_DISTANT_M.x > TallGrassView.LOD_FAR_M.y + TallGrassView.LOD_JITTER_M,
		"a column's tufts are laid out before any stand on it is near enough to need them, and kept a little longer")
	var mesh := TallGrassView.make_distant_mesh()
	var arr := mesh.surface_get_arrays(0)
	var tris: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var mat := mesh.surface_get_material(0) as ShaderMaterial
	var box := mesh.get_aabb()
	t.check(tris <= 24 and is_equal_approx(box.end.y, 1.0) and is_equal_approx(box.position.y, 0.0) and box.size.x <= 1.2 and box.size.z <= 1.2,
		"a distant tuft is %d triangles, 1 m tall before its stand sizes it" % tris)
	var sway := FileAccess.get_file_as_string("res://scripts/world/grass_sway.gdshaderinc")
	t.check(mat != null and mat.get_shader_parameter("fade_in") == TallGrassView.LOD_DISTANT_M and mat.get_shader_parameter("fade_out") == null
		and sway.contains("COLOR.a < 0.5"),
		"the distant tufts take over from the laid-out ones between %d and %d m by the shared dither, and stand in for them until they are laid out" % [int(TallGrassView.LOD_DISTANT_M.x), int(TallGrassView.LOD_DISTANT_M.y)])
	var tints := TallGrassView.shape_tints()
	var widths := TallGrassView.tuft_widths()
	var names := TallGrassView.shape_names()
	var sane := tints.size() == names.size() and widths.size() == names.size()
	for i in tints.size():
		sane = sane and tints[i].g > 0.05 and widths[i] > 0.05 and widths[i] < 1.0
	var seeded := tints[tints.size() - 1]
	t.check(sane and seeded.r > tints[0].r * 0.99 and seeded.r >= seeded.g * 0.9, "each clump shape has its distant colour and width, the seeded stand's a straw one")
	var tn := TallGrassView.DISTANT_TILE   # 3 since grass reaches 128 m (Kyle, 2026-12-21), 2 before
	t.check(TallGrassView.tile_of(Vector2i(0, 0)) == TallGrassView.tile_of(Vector2i(tn - 1, tn - 1)) and TallGrassView.tile_of(Vector2i(-1, 0)) == Vector2i(-1, 0)
		and TallGrassView.tile_of(Vector2i(tn, 2 * tn - 1)) == Vector2i(1, 1) and TallGrassView.tile_of(Vector2i(-tn, -1)) == Vector2i(-1, -1),
		"chunk columns share a distant tile %d by %d" % [TallGrassView.DISTANT_TILE, TallGrassView.DISTANT_TILE])


## TallGrass.row_stands against the block-by-block rules it stands in for.
static func _rows(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var ws := w.world_seed
	var c0 := Vector2i(floori(float(site.x) / VoxelDefs.CHUNK), floori(float(site.z) / VoxelDefs.CHUNK))
	var same := true
	var stands := 0
	var halves := 0
	var first := Vector3i(-1, -1, -1)
	for oz in range(-2, 3):
		for ox in range(-2, 3):
			var cc := c0 + Vector2i(ox, oz)
			if not w.in_map_column(cc.x, cc.y):
				continue
			for lz in VoxelDefs.CHUNK:
				var row := TallGrass.row_stands(w, cc, lz)
				var z := cc.y * VoxelDefs.CHUNK + lz
				for lx in VoxelDefs.CHUNK:
					var x := cc.x * VoxelDefs.CHUNK + lx
					var y := TallGrass.stand_y(w, x, z)
					same = same and int(row[lx * 4]) == y
					if y < 0:
						continue
					stands += 1
					var half := w.is_half_block(x, y, z)
					if half:
						halves += 1
					elif first.x < 0 and ox == 0 and oz == 0:
						first = Vector3i(x, y, z)
					same = same and absf(row[lx * 4 + 1] - TallGrass.local_density(ws, x, z)) < 0.00001 \
						and absf(row[lx * 4 + 2] - TallGrass.site_density(w, x, z)) < 0.00001 and (row[lx * 4 + 3] > 0.5) == half
	t.check(same and stands > 500, "a row scan finds the stands the grass rules give block by block, with their densities (%d stands, %d on half blocks)" % [stands, halves])
	if first.x < 0:
		t.check(false, "found a stand to roof over")
		return
	# A block set over a stand: no stand there, by both.
	var was := w.get_block(first.x, first.y + 1, first.z)
	w.set_block(first.x, first.y + 1, first.z, VoxelDefs.GRANITE)
	var lx0 := posmod(first.x, VoxelDefs.CHUNK)
	var roofed := TallGrass.row_stands(w, c0, posmod(first.z, VoxelDefs.CHUNK))
	var gone := int(roofed[lx0 * 4]) == -1 and TallGrass.stand_y(w, first.x, first.z) == -1
	w.set_block(first.x, first.y + 1, first.z, was)
	var back := TallGrass.row_stands(w, c0, posmod(first.z, VoxelDefs.CHUNK))
	t.check(gone and int(back[lx0 * 4]) == first.y, "a block set on a stand ends it in the row scan too, and taking it away brings it back")


## One column drawn far, then near, then far again, beside a far neighbour
## in the same tile.
static func _columns(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(site.x, site.y + 1, site.z)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	var c0 := Vector2i(floori(float(site.x) / VoxelDefs.CHUNK), floori(float(site.z) / VoxelDefs.CHUNK))
	var tc := TallGrassView.tile_of(c0)
	# The other column of its tile along x.
	var c1 := Vector2i(tc.x * TallGrassView.DISTANT_TILE + (1 if c0.x == tc.x * TallGrassView.DISTANT_TILE else 0), c0.y)
	for cc: Vector2i in [c0, c1]:
		view._job = view._new_job(cc, false)
		while not view._scan_rows(Time.get_ticks_usec()):
			pass
		view._draw(cc)
	view._flush_tiles()
	var col: Dictionary = view._cols[c0]
	var col1: Dictionary = view._cols[c1]
	var dbuf: PackedFloat32Array = col["dbuf"]
	var bases: Dictionary = col["bases"]
	var dref: Dictionary = col["dref"]
	var n0 := (col["stands"] as Array).size()
	var n1 := (col1["stands"] as Array).size()
	var placed := dref.size() == n0 and int(col["dcount"]) == n0
	var tints := TallGrassView.shape_tints()
	var seeded_tint := tints[tints.size() - 1]
	var seeded := 0
	var coloured := true
	for at: Vector2i in dref:
		var o := (int(dref[at]) & TallGrassView.DREF_INDEX) * 16
		placed = placed and dbuf[o + 3] >= float(at.x) and dbuf[o + 3] <= float(at.x) + 1.0 and dbuf[o + 11] >= float(at.y) and dbuf[o + 11] <= float(at.y) + 1.0 \
			and is_equal_approx(dbuf[o + 7], float(bases[at])) and dbuf[o + 5] > 0.15 and dbuf[o + 5] < 3.0 and dbuf[o + 15] == 0.0
		if (int(dref[at]) & TallGrassView.DREF_SEED) != 0:
			seeded += 1
			coloured = coloured and dbuf[o + 12] > seeded_tint.r * 0.85 and dbuf[o + 12] < seeded_tint.r * 1.15
	t.check(n0 > 30 and placed and not col.has("lods") and (col["nodes"] as Array).is_empty() and view.stands_drawn(c0) == n0,
		"a far column is drawn as one distant tuft a stand, on its block and its ground, with no nodes of its own (%d stands, %d seeded)" % [n0, seeded])
	t.check(coloured, "a seeding stand's distant tuft is straw coloured")
	var tile: Dictionary = view._tiles.get(tc, {})
	var tmm: MultiMesh = (tile["node"] as MultiMeshInstance3D).multimesh if not tile.is_empty() else null
	t.check(view._tiles.size() == 1 and tmm != null and tmm.instance_count == n0 + n1 and int(tile["count"]) == n0 + n1,
		"two columns of a tile share one node for their distant tufts (%d and %d stands)" % [n0, n1])

	# A pulled stand far off.
	var first: Vector2i = dref.keys()[0]
	var full_h := view.stand_height(c0, first)
	var had = a.grass["cut"].get(first)
	a.grass["cut"][first] = a.clock.hours
	view._draw(c0)
	var gone_h := view.stand_height(c0, first)
	a.grass["cut"][first] = a.clock.hours - TallGrass.regrow_hours(a.grass, first.x, first.y) * 0.5
	view._draw(c0)
	var half_h := view.stand_height(c0, first)
	var growing: bool = view._cols[c0]["growing"]
	if had == null:
		a.grass["cut"].erase(first)
	else:
		a.grass["cut"][first] = had
	view._draw(c0)
	t.check(full_h > 0.0 and gone_h == 0.0 and half_h > full_h * 0.2 and half_h < full_h * 0.8 and growing and is_equal_approx(view.stand_height(c0, first), full_h)
		and (view._cols[c0]["dbuf"] as PackedFloat32Array) == (view._cols[c0]["dist"] as PackedFloat32Array),
		"a stand pulled far off is gone from the distant tufts and grows back (%.2f, then %.2f of %.2f m)" % [gone_h, half_h, full_h])

	# The column comes near: its tufts are laid out from the stands the scan
	# kept, the same as a near scan lays them out.
	view._job = view._layout_job(c0)
	while not view._scan_rows(Time.get_ticks_usec()):
		pass
	view._draw(c0)
	view._flush_tiles()
	var fresh := TallGrassView.new()
	t.get_root().add_child(fresh)
	fresh.setup(w, a, follow)
	fresh._job = fresh._new_job(c0)
	while not fresh._scan_rows(Time.get_ticks_usec()):
		pass
	fresh._draw(c0)
	col = view._cols[c0]
	var same := col.has("lods") and (col["base"] as Array).size() == (fresh._cols[c0]["base"] as Array).size()
	if same:
		for i in (col["base"] as Array).size():
			same = same and (col["base"][i] as PackedFloat32Array) == (fresh._cols[c0]["base"][i] as PackedFloat32Array) \
				and (col["far"][i] as PackedFloat32Array) == (fresh._cols[c0]["far"][i] as PackedFloat32Array)
	same = same and (col["dbuf"] as PackedFloat32Array) == (fresh._cols[c0]["dbuf"] as PackedFloat32Array) and view.stands_drawn(c0) == n0
	t.check(same and not (col["nodes"] as Array).is_empty(), "a far column that comes near gets the tufts a near scan lays out, stand for stand")
	var handed := 0
	var whole := 0
	var tb := tmm.buffer
	for o in range(15, tb.size(), 16):
		if tb[o] > 0.5:
			handed += 1
		else:
			whole += 1
	t.check(tmm.instance_count == n0 + n1 and handed == n0 and whole == n1,
		"its distant tufts then hand over to the laid-out ones, and its neighbour's still stand at every distance")
	# And goes far again.
	view._drop_near(c0)
	view._flush_tiles()
	handed = 0
	tb = tmm.buffer
	for o in range(15, tb.size(), 16):
		if tb[o] > 0.5:
			handed += 1
	t.check(not view._cols[c0].has("lods") and (view._cols[c0]["nodes"] as Array).is_empty() and handed == 0 and view.stands_drawn(c0) == n0,
		"a column far off again lets go of its laid-out tufts and is drawn by its distant ones alone")
	view._drop(c0)
	view._drop(c1)
	view._flush_tiles()
	t.check(view._tiles.is_empty() and view._cols.is_empty(), "a tile goes with its last column")
	fresh.queue_free()
	view.queue_free()
	follow.queue_free()


## The view run as the game runs it: standing, then walking on.
static func _walk(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(site.x + 0.5, site.y + 2.6, site.z + 0.5)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	var worst := _settle(view)
	var state := _state(view, follow.position)
	t.check(bool(state["ok"]) and int(state["cols"]) > 41 and int(state["near"]) >= 9 and int(state["far"]) > int(state["near"]),
		"standing in a meadow, grass is drawn out to %d m: %d columns, %d with laid-out tufts, the rest distant tufts alone (%s)" % [int(view._reach), state["cols"], state["near"], state["why"]])
	t.check(int(state["tiles"]) * 2 <= int(state["cols"]) and int(state["nodes"]) <= int(state["near"]) * TallGrassView.shape_names().size() * TallGrassView.LOD_CUBES.size() + int(state["tiles"]),
		"the distant tufts of %d columns are drawn by %d nodes (%d nodes in all)" % [state["cols"], state["tiles"], state["nodes"]])
	t.check(worst < 60000, "no frame's grass step ran long while it was found (worst %.1f ms)" % (float(worst) / 1000.0))
	# Standing still, nothing is scanned or put together again.
	var drawn := view._cols.size()
	for i in 90:
		view._process_step(1.0 / 60.0)
	t.check(view._job.is_empty() and view._queue.is_empty() and view._tiles_dirty.is_empty() and view._cols.size() == drawn, "standing still, no column is scanned again")
	# Walk on 40 m.
	for i in 480:
		follow.position.x += 5.0 / 60.0
		view._process_step(1.0 / 60.0)
	_settle(view)
	state = _state(view, follow.position)
	t.check(bool(state["ok"]) and int(state["cols"]) > 41, "walking on, the grass keeps up: near columns laid out, far ones let go, none left behind (%d columns, %d near; %s)" % [state["cols"], state["near"], state["why"]])
	view.queue_free()
	follow.queue_free()


## Step `view` until it has nothing left to find; the longest step, in
## microseconds.
static func _settle(view: TallGrassView) -> int:
	var worst := 0
	for i in 20000:
		var t0 := Time.get_ticks_usec()
		view._process_step(1.0 / 60.0)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		if i > 5 and view._job.is_empty() and view._queue.is_empty() and view._redraw.is_empty() and view._tiles_dirty.is_empty():
			break
	return worst


## What `view` draws around p, and whether it hangs together ("ok", with the
## first thing wrong in "why").
static func _state(view: TallGrassView, p: Vector3) -> Dictionary:
	var why := "all as it should be"
	var near := 0
	var far := 0
	var nodes := 0
	var in_tiles := 0
	var by_tile := {}
	for cc: Vector2i in view._cols:
		var col: Dictionary = view._cols[cc]
		var dist := TallGrassView.column_distance(cc, p)
		if not col.has("dbuf"):
			why = "column %s isn't drawn" % str(cc)
		if dist > view._reach + TallGrassView.KEEP_MARGIN_M:
			why = "column %s is kept past the reach" % str(cc)
		if col.has("lods"):
			near += 1
			if dist > TallGrassView.NEAR_KEEP_M:
				why = "column %s keeps its laid-out tufts %d m off" % [str(cc), int(dist)]
		else:
			far += 1
			if dist <= TallGrassView.NEAR_M:
				why = "column %s, %d m off, has no laid-out tufts" % [str(cc), int(dist)]
		nodes += (col["nodes"] as Array).size()
		var tc := TallGrassView.tile_of(cc)
		by_tile[tc] = int(by_tile.get(tc, 0)) + int(col.get("dcount", 0))
	for cc in TallGrassView.columns_within(p, view._reach):
		if view.world.in_map_column(cc.x, cc.y) and view.world.filled.has(cc) and not view._cols.has(cc):
			why = "column %s in reach isn't drawn" % str(cc)
	for tc: Vector2i in view._tiles:
		var tile: Dictionary = view._tiles[tc]
		nodes += 1
		in_tiles += int(tile["count"])
		if int(tile["count"]) != int(by_tile.get(tc, -1)) or (tile["node"] as MultiMeshInstance3D).multimesh.instance_count != int(tile["count"]):
			why = "tile %s doesn't hold its columns' distant tufts" % str(tc)
	for tc: Vector2i in by_tile:
		if int(by_tile[tc]) > 0 and not view._tiles.has(tc):
			why = "tile %s is missing" % str(tc)
	return {"ok": why == "all as it should be", "why": why, "cols": view._cols.size(), "near": near, "far": far, "nodes": nodes, "tiles": view._tiles.size(), "tufts": in_tiles}
