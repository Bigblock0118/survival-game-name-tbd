extends RefCounted
## Smoke checks for the ground's chunks joined a group at a time in the
## middle distance (GroundGroups, Q1550, decided by Block, 2026-12-21). A
## joined group draws exactly its chunks' opaque surfaces, their own nodes
## keep only water with the whole chunk's bounds, near groups stay single,
## an edit joins the group again, and leaving the range gives every chunk its
## whole mesh back. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- ground groups: middle-distance chunks joined")
	# Joining offsets each chunk's vertices and indices.
	var quad := _quad()
	var j := GroundGroups.join([[Vector3(16, 0, 0), quad], [Vector3(32, 16, 0), quad]], Vector3(0, 0, 0))
	var jv: PackedVector3Array = j[Mesh.ARRAY_VERTEX]
	var ji: PackedInt32Array = j[Mesh.ARRAY_INDEX]
	t.check(jv.size() == 8 and jv[4].is_equal_approx(Vector3(32, 16, 0)) and jv[0].is_equal_approx(Vector3(16, 0, 0))
		and ji.size() == 12 and ji[6] == 4 and ji[11] == 7,
		"joining chunks moves each one's vertices by its place and its indices past the ones before")

	var r: ChunkRenderer = t.renderer
	var world: VoxelWorld = r.world
	var view0 := r.view_distance
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	# The middle of the meshed chunks, with a view that takes in all of them.
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for cc in r._instances:
		var p := Vector3(cc * VoxelDefs.CHUNK)
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	focus.position = (lo + hi) * 0.5 + Vector3(0, 30, 0)
	r.view_distance = 4000.0
	_settle(r, focus)
	var joined := r.merged_chunk_count()
	t.check(r.group_count() > 0 and joined > 0, "chunks in the middle distance are drawn a group at a time (%d groups, %d chunks)" % [r.group_count(), joined])
	var near_ok := true
	var sums_ok := true
	var own_ok := true
	for g in r.groups.drawn:
		var idx := 0
		for cc in r.groups.drawn[g]:
			if GroundGroups.group_of(cc) != g:
				sums_ok = false
			idx += ((r._arrays[cc][0] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			var mi: MeshInstance3D = r._instances[cc]
			var wa: Array = r._arrays[cc][1]
			if wa.is_empty():
				own_ok = own_ok and not mi.visible and mi.mesh == null
			else:
				own_ok = own_ok and mi.visible and mi.mesh.get_surface_count() == 1 \
					and mi.mesh.surface_get_material(0) == r.water_material and mi.custom_aabb == r._bounds[cc]
		var gm: ArrayMesh = (r.groups._nodes[g] as MeshInstance3D).mesh
		var hn: MeshInstance3D = r.groups._hidden_nodes.get(g)
		var have: int = (gm.surface_get_array_index_len(0) if gm != null else 0) + (hn.mesh.surface_get_array_index_len(0) if hn != null else 0)
		sums_ok = sums_ok and have == idx
		var x0 := float(g.x * GroundGroups.GROUP * VoxelDefs.CHUNK)
		var z0 := float(g.y * GroundGroups.GROUP * VoxelDefs.CHUNK)
		var w := float(GroundGroups.GROUP * VoxelDefs.CHUNK)
		var dx := maxf(0.0, maxf(x0 - focus.position.x, focus.position.x - (x0 + w)))
		var dz := maxf(0.0, maxf(z0 - focus.position.z, focus.position.z - (z0 + w)))
		near_ok = near_ok and sqrt(dx * dx + dz * dz) >= GroundGroups.NEAR_M
	t.check(sums_ok, "a group's mesh holds exactly its chunks' ground")
	t.check(own_ok, "a joined chunk's own node keeps only its water, with the whole chunk's bounds")
	t.check(near_ok, "groups near the player stay single chunks, so edits there show at once")

	_hidden_part(t, r, focus)

	# An edit in a joined chunk: the chunk is meshed again and its group joined again.
	var found := false
	var edit_cc := Vector3i.ZERO
	var bx := 0
	var bz := 0
	var by := 0
	for g in r.groups.drawn:
		for cc in r.groups.drawn[g]:
			bx = cc.x * VoxelDefs.CHUNK + 8
			bz = cc.z * VoxelDefs.CHUNK + 8
			by = world.surface_block_y(bx, bz)
			if by >= cc.y * VoxelDefs.CHUNK and by + 1 < (cc.y + 1) * VoxelDefs.CHUNK:
				edit_cc = cc
				found = true
				break
		if found:
			break
	t.check(found, "a joined chunk has ground in its middle to edit")
	if found:
		var before := world.get_block(bx, by + 1, bz)
		world.set_block(bx, by + 1, bz, world.get_block(bx, by, bz))
		r.flush()
		_settle(r, focus)
		var g := GroundGroups.group_of(edit_cc)
		var idx := 0
		for cc in r.groups.drawn.get(g, {}):
			idx += ((r._arrays[cc][0] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var gn: MeshInstance3D = r.groups._nodes.get(g)
		t.check(gn != null and (r.groups.drawn[g] as Dictionary).has(edit_cc) and gn.mesh.surface_get_array_index_len(0) == idx
			and r._dirty_time.is_empty(),
			"an edit in a joined chunk joins its group again with the new ground")
		world.set_block(bx, by + 1, bz, before)
		r.flush()
		_settle(r, focus)

	# A group about to reach the view's edge makes its chunks' own meshes
	# again a few at a time, and swaps them in only when all are made.
	var sg := Vector2i.ZERO
	var sfound := false
	for g in r.groups.drawn:
		if (r.groups.drawn[g] as Dictionary).size() >= 2:
			sg = g
			sfound = true
			break
	if sfound:
		var members: Dictionary = (r.groups.drawn[sg] as Dictionary).duplicate()
		r.groups._want.erase(sg)
		r._unjoin[sg] = {}
		var made := r._split(sg, false, 1)
		var held := made == 1 and r.groups.drawn.has(sg) and r.groups._nodes.has(sg)
		for cc in members:
			held = held and (r._instances[cc].mesh == null or r._instances[cc].mesh.get_surface_count() == 1 and r._instances[cc].mesh.surface_get_material(0) == r.water_material)
		r._split(sg, false, 1000)
		var back := not r.groups.drawn.has(sg) and not r.groups._nodes.has(sg) and not r._unjoin.has(sg)
		for cc in members:
			var mi: MeshInstance3D = r._instances[cc]
			back = back and mi.visible and mi.custom_aabb == AABB() and mi.mesh.surface_get_material(0) == r.opaque_material
		t.check(held and back, "a group splitting makes its chunks' meshes a few a frame and swaps them in all at once")

	# A view too short for any group: every group splits and its chunks are whole again.
	r.view_distance = 20.0
	_settle(r, focus)
	r.view_distance = view0
	var whole_ok := r.group_count() == 0 and r._unjoin.is_empty()
	for cc in r._instances:
		var mi: MeshInstance3D = r._instances[cc]
		var op: Array = (r._arrays.get(cc, [[], []]) as Array)[0]
		whole_ok = whole_ok and mi.visible and mi.custom_aabb == AABB() \
			and (op.is_empty() or mi.mesh.surface_get_material(0) == r.opaque_material)
	t.check(whole_ok, "chunks of groups that split are drawn whole again (%d groups left)" % r.group_count())
	# Out of every group's reach the chunks let go of their arrays; a group
	# that wants to join again has its chunks meshed again for them.
	r._drop_cam = Vector3(INF, INF, INF)
	r.view_distance = 20.0
	r._step_groups(focus.global_position)
	var dropped := r._arrays.is_empty()
	r.view_distance = 4000.0
	for i in 20:
		_settle(r, focus)
		r.flush()
		if r.groups._dirty.is_empty() and r._refetch.is_empty():
			break
	_settle(r, focus)
	# Every group that wants to join is drawn with all its chunks (the world may
	# have meshed more chunks since the first join when other steps ran first).
	var all_back := not r.groups._want.is_empty()
	for g in r.groups._want:
		all_back = all_back and r.groups.drawn.has(g) \
			and (r.groups.drawn[g] as Dictionary).size() == (r.groups._chunks[g] as Dictionary).size()
	t.check(dropped and all_back and r.merged_chunk_count() >= joined and r._refetch.is_empty(),
		"chunks far from any group let go of their arrays and are meshed again when their group joins (%d, %d at first)" % [r.merged_chunk_count(), joined])
	r.view_distance = 20.0
	_settle(r, focus)
	r.view_distance = view0
	focus.queue_free()


## Question 1552: a joined chunk the camera can't see moves to its group's
## shadow-only mesh, and one coming back into sight is drawn at once.
static func _hidden_part(t, r: ChunkRenderer, focus: Node3D) -> void:
	var g := Vector2i.ZERO
	var cc := Vector3i.ZERO
	var found := false
	for gg in r.groups.drawn:
		if (r.groups.drawn[gg] as Dictionary).size() >= 2 and not r.groups.hidden_in.has(gg):
			g = gg
			cc = (r.groups.drawn[gg] as Dictionary).keys()[0]
			found = true
			break
	if not found:
		t.check(false, "a joined group with two chunks to hide one of")
		return
	var cam_cc := r._cam_cc
	r._cam_cc = ChunkCulling.cam_chunk(focus.global_position)
	var total := 0
	for c in r.groups.drawn[g]:
		total += ((r._arrays[c][0] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var own := ((r._arrays[cc][0] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	r.groups.hidden_settle_ms = 0
	r.culling._hidden[cc] = true
	r._group_chunk_seen(cc)
	var marked := r.groups._seen_dirty.has(g)
	_settle(r, focus)
	var hn: MeshInstance3D = r.groups._hidden_nodes.get(g)
	var gm: ArrayMesh = (r.groups._nodes[g] as MeshInstance3D).mesh
	t.check(marked and hn != null and hn.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (r.groups.hidden_in[g] as Dictionary).has(cc)
		and (r.groups.hidden_in[g] as Dictionary).size() == 1 and hn.mesh.surface_get_array_index_len(0) == own and gm.surface_get_array_index_len(0) == total - own
		and r.groups.hidden_joined_count() >= 1,
		"a joined chunk the camera can't see is drawn by its group's shadow-only mesh, the rest by the group's own (%d + %d of %d)" % [own, total - own, total])
	r.culling._hidden.erase(cc)
	r._group_chunk_seen(cc)
	var shown_now := hn.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_settle(r, focus)
	var gm2: ArrayMesh = (r.groups._nodes[g] as MeshInstance3D).mesh
	t.check(shown_now and not r.groups.hidden_in.has(g) and not r.groups._hidden_nodes.has(g) and gm2.surface_get_array_index_len(0) == total,
		"when it comes into sight it is drawn at once, and the group is joined again with it seen")
	# A change in which chunks are hidden waits until such changes stop for
	# HIDDEN_SETTLE_MS (a walk changes them at every chunk crossed).
	r.groups.hidden_settle_ms = GroundGroups.HIDDEN_SETTLE_MS
	r.culling._hidden[cc] = true
	r._group_chunk_seen(cc)
	var waits: bool = not r.groups.to_build().has(g) and r.groups._seen_dirty.has(g)
	r.groups._seen_dirty[g] = Time.get_ticks_msec() - GroundGroups.HIDDEN_SETTLE_MS
	var then: bool = r.groups.to_build().has(g)
	r.groups.hidden_settle_ms = 0
	_settle(r, focus)
	r.culling._hidden.erase(cc)
	r._group_chunk_seen(cc)
	_settle(r, focus)
	r.groups.hidden_settle_ms = GroundGroups.HIDDEN_SETTLE_MS
	t.check(waits and then and GroundGroups.HIDDEN_SETTLE_MS > GroundGroups.SETTLE_MS,
		"a group waits for the hidden chunks to settle before it joins again")
	r._cam_cc = cam_cc
	_check_emptied_group(t, r, focus)


## A wanted group whose last chunk goes (let go while far, or meshed again
## with no ground, as when the player jumps back to a place seen before) is
## left out of the joins instead of read for chunks it no longer has (a
## script error in `_step_groups`, found 2026-12-22).
static func _check_emptied_group(t, r: ChunkRenderer, focus: Node3D) -> void:
	var g := Vector2i(100000, 100000)
	var cc := Vector3i(g.x * GroundGroups.GROUP, 0, g.y * GroundGroups.GROUP)
	r.groups.set_chunk(cc, Vector3(cc * VoxelDefs.CHUNK))
	r.groups._want[g] = true
	r.groups.set_chunk(cc, null)
	r.groups.changed(g)
	var listed: bool = r.groups.to_build().has(g)
	t.script_errors.take()
	r._step_groups(focus.global_position)
	var errs: Array = t.script_errors.take()
	r.groups._want.erase(g)
	t.check(not listed and errs.is_empty() and not r.groups._dirty.has(g) and not r.groups._seen_dirty.has(g),
		"a wanted group that loses its last chunk isn't joined (no script error; %d errors)" % errs.size())


## Step the groups until no join is left running or waiting.
static func _settle(r: ChunkRenderer, focus: Node3D) -> void:
	for i in 400:
		r._step_groups(focus.global_position)
		if r.groups._building.is_empty() and r.groups._dirty.is_empty() and r.groups._seen_dirty.is_empty() and r.groups._results.is_empty():
			return
		OS.delay_msec(5)


static func _quad() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	return a
