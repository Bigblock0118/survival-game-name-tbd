extends RefCounted
## Smoke checks for the M5 leftovers, roof corners and hips: a covering laid
## beside a roof piece where a row of the other direction meets it becomes an
## outer corner (a hip) or an inner corner (a valley), facing so it rises
## toward both rows; corner shapes are drawn as quads; a corner is held by
## either row it joins and falls when both are gone. Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M5 roof corners and hips")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the roof corner tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()

	# Tables: corner states have quads, turned with their facing.
	var tb := BlockRegistry.tables()
	var hip_n := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none", "corner": "outer"})
	var hip_e := BlockRegistry.state_of("thatch_roof", {"facing": "east", "pitch": "1_1", "part": "low", "frame": "none", "corner": "outer"})
	var qc: PackedInt32Array = tb["quad_count"]
	t.check(hip_n > 0 and qc[hip_n] > 0 and qc[hip_e] > 0 and (tb["quad_count"] as PackedInt32Array)[BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1"})] == 0,
		"corner roof pieces are drawn as quads, straight ones aren't")
	t.check(_high_corner(tb, hip_n) == Vector2(0, 0) and _high_corner(tb, hip_e) == Vector2(1, 0),
		"a north-facing hip rises to its north-west corner, an east-facing one to its north-east")
	for roof in ["thatch", "bark", "sod"]:
		for pitch in ["1_2", "1_1", "2_1"]:
			for kind in ["outer", "inner"]:
				var cs := BlockRegistry.state_of(roof + "_roof", {"facing": "south", "pitch": pitch, "part": "high", "corner": kind})
				t.check(cs > 0 and qc[cs] > 0 and VoxelDefs.seals(cs) and VoxelDefs.covers(cs) and VoxelDefs.shape_boxes(cs).size() > 0,
					"%s %s corner at %s has quads, collision boxes, seals and covers" % [roof, kind, pitch])

	# A clear patch of ground.
	var f0 := site.y + 1
	for x in range(-2, 8):
		for z in range(-2, 8):
			for y in range(f0, f0 + 4):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var raf_w := BlockRegistry.state_of("rafter", {"facing": "west", "pitch": "1_1", "part": "low"})
	var raf_e := BlockRegistry.state_of("rafter", {"facing": "east", "pitch": "1_1", "part": "low"})
	# Covered rafter pieces (a covering is laid beside a roof piece, not a bare rafter).
	var roof_n := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	var roof_w := BlockRegistry.state_of("thatch_roof", {"facing": "west", "pitch": "1_1", "part": "low", "frame": "rafter"})

	# Outer corner (a hip): the north-rising row to the west, the west-rising row to the north.
	var c := Vector3i(site.x + 2, f0, site.z + 2)
	var p := c + Vector3i(-1, 0, 0)
	var q := c + Vector3i(0, 0, -1)
	w.set_block(p.x, p.y, p.z, roof_n)
	w.set_block(q.x, q.y, q.z, roof_w)
	t._stand(Vector3(c.x + 0.5, f0, c.z + 3.5))
	a.give(1, "thatch_bundle", 22)
	var aim: Dictionary = t._side_target(p, Vector3i(1, 0, 0))
	var addr: String = t._addr_of("thatch_bundle")
	var before_lay: int = t._have("thatch_bundle")
	var plan := Roofs.plan_lay(a, 1, "thatch_bundle", aim, addr)
	t.check(plan.get("ok", false) and int(plan.get("state", -1)) == hip_n and t._have("thatch_bundle") == before_lay,
		"the automatic corner preview plans a hip without spending materials")
	var r := a.request_place(1, addr, aim)
	var s := w.get_block(c.x, c.y, c.z)
	t.check(r.get("ok", false) and s == hip_n, "thatch laid where two roof rows meet round a corner makes a hip piece (%s, %s)"
		% [str(r.get("reason", "")), BlockRegistry.state_name(s) if s > 0 else "air"])
	t.check(t._have("thatch_bundle") == before_lay - 2, "a hip spends exactly one covering piece")
	t.check(Roofs.held(w, c, s, Vector3i(-1, -1, -1)), "the hip piece is held by the rows it joins")
	# Laid from the other row's side instead, the same piece comes out.
	w.set_block(c.x, c.y, c.z, VoxelDefs.AIR)
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(q, Vector3i(0, 0, 1)))
	t.check(r.get("ok", false) and w.get_block(c.x, c.y, c.z) == hip_n, "laid from the other row it is the same hip piece")
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(c, Vector3i(1, 0, 0)))
	t.check(not r.get("ok", false), "nothing is laid on from a corner piece's side")

	# Inner corner (a valley): the north-rising row to the east, the west-rising row to the south.
	var v := Vector3i(site.x + 5, f0, site.z + 2)
	var pe := v + Vector3i(1, 0, 0)
	var qs := v + Vector3i(0, 0, 1)
	w.set_block(pe.x, pe.y, pe.z, roof_n)
	w.set_block(qs.x, qs.y, qs.z, raf_w)
	t._stand(Vector3(v.x + 0.5, f0, v.z + 3.5))
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(pe, Vector3i(-1, 0, 0)))
	var vs := w.get_block(v.x, v.y, v.z)
	t.check(r.get("ok", false) and BlockRegistry.property(vs, "corner") == "inner" and BlockRegistry.property(vs, "facing") == "north",
		"thatch laid in the inside corner of two rows makes a valley piece (%s)" % str(r.get("reason", "")))

	# No corner where the other row rises the wrong way: a plain gap piece.
	var g := Vector3i(site.x + 2, f0, site.z + 6)
	var gp := g + Vector3i(-1, 0, 0)
	var gq := g + Vector3i(0, 0, -1)
	w.set_block(gp.x, gp.y, gp.z, roof_n)
	w.set_block(gq.x, gq.y, gq.z, raf_e)
	t._stand(Vector3(g.x + 0.5, f0, g.z + 3.5))
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(gp, Vector3i(1, 0, 0)))
	var gs := w.get_block(g.x, g.y, g.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(gs) == "thatch_roof" and not Roofs.is_corner(gs),
		"beside a row rising the other way it stays a straight piece")

	# A gable end: opposite-facing parallel rows cannot prove a hip.
	# Both overhang pieces should stay straight.
	var roof_s := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "rafter"})
	var e0 := Vector3i(site.x + 5, f0, site.z + 6)
	var e1 := e0 + Vector3i(0, 0, -1)
	w.set_block(e0.x + 1, f0, e0.z, roof_n)
	w.set_block(e1.x + 1, f0, e1.z, roof_s)
	t._stand(Vector3(e0.x + 0.5, f0, e0.z + 2.5))
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(e0 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
	var es := w.get_block(e0.x, e0.y, e0.z)
	t.check(r.get("ok", false) and not Roofs.is_corner(es) and BlockRegistry.property(es, "facing") == "north",
		"a gable overhang beside an opposite-facing row stays straight (%s)" % str(r.get("reason", "")))
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(e1 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
	var es1 := w.get_block(e1.x, e1.y, e1.z)
	t.check(r.get("ok", false) and not Roofs.is_corner(es1) and BlockRegistry.property(es1, "facing") == "south",
		"the opposite gable overhang also stays straight (%s)" % str(r.get("reason", "")))

	# An actual neighbouring hip confirms the missing perpendicular slope.
	w.set_block(e0.x, e0.y, e0.z, VoxelDefs.AIR)
	var hip_s := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "none", "corner": "outer"})
	w.set_block(e1.x, e1.y, e1.z, hip_s)
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(e0 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
	t.check(r.get("ok", false) and w.get_block(e0.x, e0.y, e0.z) == hip_e,
		"an actual adjoining corner lets a second hip close the end (%s)" % str(r.get("reason", "")))

	# Gravity: with one row gone the hip piece stays; with both gone it falls as thatch.
	a.settle_all()
	_clear(a, p)
	a.settle_all()
	t.check(w.get_block(c.x, c.y, c.z) == hip_n, "a hip piece stays while one of its rows still holds it")
	var at := Vector3(c) + Vector3(0.5, 0.0, 0.5)
	var before: int = t._items_near(at, "thatch_bundle", 3.0)
	_clear(a, q)
	a.settle_all()
	t.check(w.get_block(c.x, c.y, c.z) == VoxelDefs.AIR and t._items_near(at, "thatch_bundle", 3.0) - before == 2,
		"with both rows gone it falls as its thatch")

	for x in range(-2, 8):
		for z in range(-2, 8):
			for y in range(f0, f0 + 4):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
	a.settle_all()
	t._clear_inv()
	t._stand(saved_pos)
	a.survival_frozen = false


## Empty block b and wake the blocks around it.
static func _clear(a: GameAuthority, b: Vector3i) -> void:
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))


## The (x, z) corner of a state's first quad with the highest surface.
static func _high_corner(tb: Dictionary, s: int) -> Vector2:
	var qd: PackedFloat32Array = tb["quads"]
	var i: int = (tb["quad_first"] as PackedInt32Array)[s] * BlockRegistry.QUAD_STRIDE
	var best := -1
	for c in 4:
		if best < 0 or qd[i + c * 3 + 2] > qd[i + best * 3 + 2]:
			best = c
	return Vector2(roundf(qd[i + best * 3]), roundf(qd[i + best * 3 + 1]))
