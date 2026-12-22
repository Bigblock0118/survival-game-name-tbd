extends RefCounted
## Smoke checks for far things casting no sun shadow (Block, question 1910,
## 2026-12-22; ShadowReach): ground and models further than the shadow
## distance plus a margin go on a layer the sun's shadows leave out, still
## drawn; tiles of trees split into a casting and a non-casting batch. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


static func run(t) -> void:
	print("-- far things cast no sun shadow")
	t.check(is_equal_approx(ShadowReach.reach_for(60.0, true), 60.0 + ShadowReach.MARGIN_M) and ShadowReach.reach_for(60.0, false) == 0.0,
		"the reach is the shadow distance plus a margin, and nothing is cut with shadows off")
	t.check(ShadowReach.sun_mask() & ShadowReach.FAR_LAYER == 0 and ShadowReach.sun_mask() & 1 != 0,
		"the sun's shadows leave out the far layer and keep the usual one")
	t.check(is_equal_approx(ShadowReach.xz_dist(Vector3(0, 50, 0), Vector2(30, 40), Vector2(40, 50)), 50.0)
		and ShadowReach.xz_dist(Vector3(35, 0, 45), Vector2(30, 40), Vector2(40, 50)) == 0.0,
		"distance across the ground to a box, height left out")
	var old_light = Engine.get_meta(ShadowReach.META) if Engine.has_meta(ShadowReach.META) else null
	Engine.set_meta(ShadowReach.META, [Vector3.UP, ShadowReach.light_version() + 1])   # sun overhead: no long shadows
	var box := AABB(Vector3(90, 0, 0), Vector3(16, 40, 16))
	t.check(ShadowReach.casts(Vector3.ZERO, box, 92.0) and not ShadowReach.casts(Vector3.ZERO, box, 80.0)
		and ShadowReach.casts(Vector3.ZERO, box, 0.0), "a thing casts while its nearest edge is within the reach (0: always)")
	# A low sun: a tall thing toward it, past the reach, throws its shadow back
	# within the reach and keeps casting; the same thing away from the sun, or
	# a low one, doesn't.
	var v0 := ShadowReach.light_version()
	ShadowReach.set_light(Vector3(cos(deg_to_rad(7.0)), sin(deg_to_rad(7.0)), 0.0))   # 7 degrees up, toward +x
	t.check(ShadowReach.light_version() == v0 + 1, "a new light direction bumps the version passes recheck on")
	ShadowReach.set_light(Vector3(cos(deg_to_rad(7.2)), sin(deg_to_rad(7.2)), 0.0))
	t.check(ShadowReach.light_version() == v0 + 1, "a turn smaller than TURN_DEG doesn't")
	var tall_sunward := AABB(Vector3(200, 0, -8), Vector3(16, 30, 16))
	var tall_away := AABB(Vector3(-216, 0, -8), Vector3(16, 30, 16))
	var tall_side := AABB(Vector3(-8, 0, 200), Vector3(16, 30, 16))
	var low_sunward := AABB(Vector3(400, -40, -8), Vector3(16, 10, 16))
	t.check(ShadowReach.casts(Vector3.ZERO, tall_sunward, 92.0), "a tall thing toward a low sun keeps casting past the reach (its shadow is %d m)" % int(ShadowReach.shadow_length(30.0 + ShadowReach.DROP_M)))
	t.check(not ShadowReach.casts(Vector3.ZERO, tall_away, 92.0) and not ShadowReach.casts(Vector3.ZERO, tall_side, 92.0),
		"one away from the sun or to the side doesn't")
	t.check(not ShadowReach.casts(Vector3.ZERO, low_sunward, 92.0), "nor does a low thing whose shadow ends before the reach")
	t.check(ShadowReach.shadow_length(1000.0) == ShadowReach.SWEEP_MAX_M, "a shadow is never counted longer than SWEEP_MAX_M")
	var tb := TileBatches.new(null)
	tb.shadow_reach = 92.0
	tb._cam = Vector3.ZERO
	t.check(tb._casts(Vector2i(3, -1), 30.0) and not tb._casts(Vector2i(-4, -1), 30.0) and not tb._casts(Vector2i(3, -1), -40.0),
		"tree tiles go by the same rule, with their tops")
	Engine.set_meta(ShadowReach.META, [Vector3.UP, ShadowReach.light_version() + 1])
	# Nodes: near ones keep casting, far ones move to the far layer, still drawn.
	var root := Node3D.new()
	t.get_root().add_child(root)
	var near := _mi(root, Vector3(10, 0, 10))
	var far := _mi(root, Vector3(200, 0, 0))
	far.layers |= 1 << 3   # another layer bit is kept
	var pass_ := ShadowReach.new()
	pass_.step(Vector3.ZERO, 92.0, func() -> Array: return [near, far], 0.016, -1)
	t.check(not ShadowReach.is_far(near) and near.layers & 1 != 0 and ShadowReach.is_far(far) and far.layers & 1 == 0
		and far.layers & (1 << 3) != 0 and far.visible, "a far node casts no sun shadow and is still drawn; a near one casts")
	# The camera comes close: after it moved far enough, the next pass puts it back.
	pass_.step(Vector3(180, 0, 0), 92.0, func() -> Array: return [near, far], 0.016, -1)
	t.check(not ShadowReach.is_far(far) and ShadowReach.is_far(near), "walking up to a thing makes it cast again, and the one left behind stops")
	pass_.step(Vector3(181, 0, 0), 92.0, func() -> Array: return [near, far], 0.016, -1)
	t.check(pass_.pending() == 0, "a small step doesn't start a new pass")
	pass_.step(Vector3(181, 0, 0), 0.0, func() -> Array: return [near, far], 0.016, -1)
	t.check(not ShadowReach.is_far(near) and not ShadowReach.is_far(far), "shadows off or a reach of 0: everything casts again")
	# A budget leaves the rest of the pass for later frames.
	var many: Array = []
	for i in 400:
		many.append(_mi(root, Vector3(300 + i, 0, 0)))
	var p2 := ShadowReach.new()
	p2.step(Vector3.ZERO, 92.0, func() -> Array: return many, 0.016, 0)
	t.check(p2.pending() > 0, "a pass with a small budget goes on next frame (%d left)" % p2.pending())
	var guard := 0
	while p2.pending() > 0 and guard < 1000:
		p2.step(Vector3.ZERO, 92.0, func() -> Array: return many, 0.016, 50)
		guard += 1
	var all_far := true
	for m in many:
		all_far = all_far and ShadowReach.is_far(m)
	t.check(all_far, "and finishes over a few frames")
	# Tree tiles: the block's tiles within the reach in one batch, the rest in
	# a second batch on the far layer; scatter (no shadows) isn't split.
	var b := TileBatches.new(root)
	var quad := QuadMesh.new()
	b.looks["imp.test"] = {"mesh": quad, "material": StandardMaterial3D.new(), "stride": 12, "shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_ON}
	b.looks["scatter.test"] = {"mesh": quad, "material": StandardMaterial3D.new(), "stride": 12, "shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}
	for tx in TileBatches.BLOCK:
		b.set_part(Vector2i(tx, 0), "imp.test", _xfs([Vector3(tx * 64 + 10, 0, 10)]))
		b.set_part(Vector2i(tx, 0), "scatter.test", _xfs([Vector3(tx * 64 + 20, 0, 20)]))
	b.set_shadow_reach(92.0)
	b.update(Vector3(5, 2, 5))
	var cast_mi: MultiMeshInstance3D = b._nodes.get("imp.test|0,0")
	var far_mi: MultiMeshInstance3D = b._nodes.get("imp.test|0,0|far")
	t.check(cast_mi != null and far_mi != null and cast_mi.multimesh.instance_count == 2 and far_mi.multimesh.instance_count == 2
		and ShadowReach.is_far(far_mi) and not ShadowReach.is_far(cast_mi),
		"a block's tiles past the reach are drawn by a second batch that casts no sun shadow")
	t.check(not b._nodes.has("scatter.test|0,0|far") and (b._nodes["scatter.test|0,0"] as MultiMeshInstance3D).multimesh.instance_count == 4,
		"things that cast no shadow anyway stay one batch")
	b.set_shadow_reach(0.0)
	b.update(Vector3(5, 2, 5))
	t.check(not b._nodes.has("imp.test|0,0|far") and (b._nodes["imp.test|0,0"] as MultiMeshInstance3D).multimesh.instance_count == 4,
		"with no reach the block is one casting batch again, as before")
	root.queue_free()
	if old_light != null:
		Engine.set_meta(ShadowReach.META, old_light)
	else:
		Engine.remove_meta(ShadowReach.META)


static func _mi(root: Node3D, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	root.add_child(mi)
	mi.position = at
	return mi


static func _xfs(at: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p: Vector3 in at:
		out.append_array(PackedFloat32Array([1, 0, 0, p.x, 0, 1, 0, p.y, 0, 0, 1, p.z]))
	return out
