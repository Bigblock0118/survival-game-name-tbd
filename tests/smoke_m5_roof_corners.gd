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

	# Corners come by themselves where two rows meet (Block and Kyle, question 2102).
	var c0 := Vector3i(site.x + 2, f0, site.z + 2)
	w.set_block(c0.x - 1, c0.y, c0.z, roof_n)
	w.set_block(c0.x, c0.y, c0.z - 1, roof_w)
	t._stand(Vector3(c0.x + 0.5, f0, c0.z + 3.5))
	a.give(1, "thatch_bundle", 6)
	var r0 := a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(c0 + Vector3i(-1, 0, 0), Vector3i(1, 0, 0)))
	var s0 := w.get_block(c0.x, c0.y, c0.z)
	t.check(r0.get("ok", false) and BlockRegistry.property(s0, "corner") == "outer",
		"without C a covering laid where two rows meet becomes a hip by itself (question 2102)")
	w.set_block(c0.x, c0.y, c0.z, VoxelDefs.AIR)
	# One row beside the spot (a gable's overhang): it stays straight.
	w.set_block(c0.x, c0.y, c0.z - 1, VoxelDefs.AIR)
	r0 = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(c0 + Vector3i(-1, 0, 0), Vector3i(1, 0, 0)))
	s0 = w.get_block(c0.x, c0.y, c0.z)
	t.check(r0.get("ok", false) and BlockRegistry.type_name(s0) == "thatch_roof" and not Roofs.is_corner(s0),
		"with only one row beside it a covering stays straight (%s, %s)" % [str(r0.get("reason", "")), BlockRegistry.state_name(s0) if s0 > 0 else "air"])
	w.set_block(c0.x, c0.y, c0.z, VoxelDefs.AIR)
	w.set_block(c0.x - 1, c0.y, c0.z, VoxelDefs.AIR)

	# Outer corner (a hip): the north-rising row to the west, the west-rising row to the north.
	var c := Vector3i(site.x + 2, f0, site.z + 2)
	var p := c + Vector3i(-1, 0, 0)
	var q := c + Vector3i(0, 0, -1)
	w.set_block(p.x, p.y, p.z, roof_n)
	w.set_block(q.x, q.y, q.z, roof_w)
	t._stand(Vector3(c.x + 0.5, f0, c.z + 3.5))
	a.give(1, "thatch_bundle", 14)
	var r := a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(p, Vector3i(1, 0, 0)))
	var s := w.get_block(c.x, c.y, c.z)
	t.check(r.get("ok", false) and s == hip_n, "thatch laid where two roof rows meet round a corner makes a hip piece (%s, %s)"
		% [str(r.get("reason", "")), BlockRegistry.state_name(s) if s > 0 else "air"])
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

	# The end of a hip's ridge: two corners meet; the first is picked from the
	# opposite row running on beside it, when the hip's end slope runs down
	# from it (Block, question 3540); the second from the first.
	var roof_s := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "rafter"})
	var roof_e := BlockRegistry.state_of("thatch_roof", {"facing": "east", "pitch": "1_1", "part": "low", "frame": "rafter"})
	var e0 := Vector3i(site.x + 5, f0 + 1, site.z + 6)
	var e1 := e0 + Vector3i(0, 0, -1)
	w.set_block(e0.x + 1, e0.y, e0.z, roof_n)
	w.set_block(e1.x + 1, e1.y, e1.z, roof_s)
	t._stand(Vector3(e0.x + 0.5, f0, e0.z + 2.5))
	# No end slope below it, as at a gable's overhang: the piece stays straight.
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(e0 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
	var es_plain := w.get_block(e0.x, e0.y, e0.z)
	t.check(r.get("ok", false) and not Roofs.is_corner(es_plain),
		"with no end slope running down from it a piece at a ridge end stays straight")
	w.set_block(e0.x, e0.y, e0.z, VoxelDefs.AIR)
	# With the end slope's row one level down, the first corner comes by itself.
	w.set_block(e0.x - 1, e0.y - 1, e0.z, roof_e)
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(e0 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
	var es := w.get_block(e0.x, e0.y, e0.z)
	t.check(r.get("ok", false) and BlockRegistry.property(es, "corner") == "outer" and BlockRegistry.property(es, "facing") == "east",
		"at a hip's ridge end the first corner rises toward the ridge and along it (%s)" % str(r.get("reason", "")))
	w.set_block(e1.x - 1, e1.y - 1, e1.z, roof_e)
	r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(e1 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
	var es1 := w.get_block(e1.x, e1.y, e1.z)
	t.check(r.get("ok", false) and BlockRegistry.property(es1, "corner") == "outer" and BlockRegistry.property(es1, "facing") == "south",
		"the second corner meets it, closing the hip end (%s)" % str(r.get("reason", "")))

	# The end slope's row sits one slope step down, so a low pitch (1:2) and a
	# steep one (2:1) close a hip's ridge end the same way.
	for pitch in ["1_2", "2_1"]:
		var h0 := Vector3i(site.x + 5, f0 + 3, site.z + 6)
		var rn := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": pitch, "part": "low", "frame": "rafter"})
		var rs := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": pitch, "part": "low", "frame": "rafter"})
		w.set_block(h0.x + 1, h0.y, h0.z, rn)
		w.set_block(h0.x + 1, h0.y, h0.z - 1, rs)
		var step := Roofs.slope_step(h0, Vector3i(1, 0, 0), pitch, "low", -1)
		var below: Vector3i = step[0]
		w.set_block(below.x, below.y, below.z, BlockRegistry.state_of("thatch_roof", {"facing": "east", "pitch": pitch, "part": str(step[1]), "frame": "rafter"}))
		a.give(1, "thatch_bundle", 2)
		r = a.request_place(1, t._addr_of("thatch_bundle"), t._side_target(h0 + Vector3i(1, 0, 0), Vector3i(-1, 0, 0)))
		var hs := w.get_block(h0.x, h0.y, h0.z)
		t.check(r.get("ok", false) and BlockRegistry.property(hs, "corner") == "outer",
			"at a %s hip's ridge end the first corner follows the pitch's step (%s)" % [pitch, str(r.get("reason", ""))])
		for dz in [0, -1]:
			w.set_block(h0.x, h0.y, h0.z + dz, VoxelDefs.AIR)
			w.set_block(h0.x + 1, h0.y, h0.z + dz, VoxelDefs.AIR)
		w.set_block(below.x, below.y, below.z, VoxelDefs.AIR)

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
