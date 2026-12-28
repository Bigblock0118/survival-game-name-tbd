extends RefCounted
## Smoke checks for the place preview (the building review; Block chose
## option C on question 2100, 2026-12-22): a building piece or roof covering
## in hand shows where a right-click would put it, green or red with the
## reason, and the plan the preview shows is the one placing follows
## (Shapes.plan, Roofs.plan_lay, PlaceGhost), and a hewn beam lays level in
## one click (Beams.plan_level; Block, question 2107), and a roof covering
## goes straight onto a wall top at the pitch C picks (Block, question 2106). Own file; run from
## smoke_test.gd with `t` = the smoke test and `site` a flat grass site.


static func run(t, site: Vector3i) -> void:
	print("-- place preview (green or red, with the reason, before the click)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the place preview tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_walls(t, a, w, site)
	_wall_lines(t, a, w, site)
	_roofs(t, a, w, site)
	_level_beams(t, a, w, site)
	_direct_roofs(t, a, w, site)
	_not_building(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _ghost(a: GameAuthority, target: Dictionary) -> Dictionary:
	return PlaceGhost.plan(a, 1, Inventory.held(a.inventory(1)), target)


static func _walls(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var b := site + Vector3i(1, 1, 0)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	a.give(1, "wattle_panel", 2)
	t._select("wattle_panel")
	var on: Dictionary = t._top_target(b - Vector3i(0, 1, 0))
	on["inset"] = "flush"
	var g := _ghost(a, on)
	t.check(not g.is_empty() and g["kind"] == "shape" and g["ok"] and not (g["boxes"] as Array).is_empty(),
		"a wattle panel in hand over clear ground shows a green preview (%s)" % str(g.get("why", "")))
	var solids: Array = g.get("solids", [])
	t.check(not solids.is_empty() and (g["boxes"] as Array)[0].encloses(solids[0]),
		"the preview also carries the piece's own boxes for the see-through copy, inside its outline (%d)" % solids.size())
	var fill_mesh := ImmediateMesh.new()
	fill_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	PlaceGhost.fill(fill_mesh, solids, Color(0.4, 1.0, 0.45, 0.3))
	fill_mesh.surface_end()
	t.check(fill_mesh.get_surface_count() == 1 and fill_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 36 * solids.size(),
		"the see-through copy is 12 triangles a box")
	t.check(str(g.get("text", "")).begins_with("Place the wattle panel, flush, running east to west"),
		"the right-click line says where it goes and how it stands (%s)" % str(g.get("text", "")))
	var ctx := HintCtx.new()
	ctx.bind(a, t.entities, w, t.clock, 1)
	ctx.look(on, a.players[1]["pos"], false, g)
	var rmb := RmbHints.action(ctx, on)
	t.check(rmb.size() == 3 and rmb[1] == g["text"] and rmb[2] == true, "the crosshair box shows the preview's line (%s)" % str(rmb))
	ctx.look(on, a.players[1]["pos"], false, g, {"inset": "flush"})
	rmb = RmbHints.action(ctx, on)
	t.check(rmb.size() == 3 and str(rmb[1]) == str(g["text"]) + "  (C: flush)",
		"the right-click line ends with what C is set to for the held panel (question 2104; %s)" % str(rmb))
	ctx.look(on, a.players[1]["pos"], false, g)
	var pl := Shapes.plan(a, 1, "wattle_panel", on)
	var r := a.request_place(1, t._addr_of("wattle_panel"), on)
	t.check(r.get("ok", false) and w.get_block(b.x, b.y, b.z) == int(pl["state"]),
		"the panel goes where the preview showed it, as it showed it (%s)" % str(r.get("reason", "")))
	# The same spot again: red, with the reason, before the click.
	g = _ghost(a, on)
	t.check(not g.is_empty() and not g["ok"] and str(g["why"]).contains("clear"),
		"over a placed panel the preview is red and says the space isn't clear (%s)" % str(g.get("why", "")))
	ctx.look(on, a.players[1]["pos"], false, g)
	rmb = RmbHints.action(ctx, on)
	t.check(rmb.size() == 3 and rmb[2] == false and str(rmb[1]) == str(g["why"]), "the crosshair box gives the reason, greyed (%s)" % str(rmb))
	# Too far: the preview gives the same reason placing would.
	var far := site + Vector3i(3, 1, 0)
	for y in range(far.y, far.y + 3):
		w.set_block(far.x, y, far.z, VoxelDefs.AIR)
	t._stand(Vector3(far.x + 0.5, far.y, far.z + 12.5))
	var at_far: Dictionary = t._top_target(far - Vector3i(0, 1, 0))
	g = _ghost(a, at_far)
	r = a.request_place(1, t._addr_of("wattle_panel"), at_far)
	t.check(not g.is_empty() and not g["ok"] and not r.get("ok", false) and str(r.get("reason", "")) == str(g["why"]),
		"out of reach, the preview and the refusal give the same reason (%s / %s)" % [str(g.get("why", "")), str(r.get("reason", ""))])
	# Shift (lay down to craft with) shows no preview.
	var lay := on.duplicate()
	lay["lay"] = true
	t.check(_ghost(a, lay).is_empty(), "Shift+right-click lays stock down: no place preview")
	Shapes.take_down(a, 1, b * 2)
	t.tick(1000)
	t._clear_inv()


## Wall pieces continue the wall beside them (Block, question 2101): the
## facing and middle or flush of the piece they continue, from either side.
static func _wall_lines(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var b := site + Vector3i(0, 1, 2)
	for dx in range(-1, 6):
		for y in range(b.y, b.y + 3):
			w.set_block(b.x + dx, y, b.z, VoxelDefs.AIR)
	a.give(1, "wattle_panel", 4)
	t._select("wattle_panel")
	# A lone first panel: from where you stand (south of it, looking north) and C's flush.
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	var on: Dictionary = t._top_target(b - Vector3i(0, 1, 0))
	on["inset"] = "flush"
	var r := a.request_place(1, t._addr_of("wattle_panel"), on)
	var first := w.get_block(b.x, b.y, b.z)
	t.check(r.get("ok", false) and BlockRegistry.property(first, "facing") == "north" and BlockRegistry.property(first, "inset") == "flush",
		"a lone first panel faces away from you, flush as C set it (%s)" % BlockRegistry.state_name(first))
	# From the end of the line, looking along it: it still continues the wall.
	var b1 := b + Vector3i(1, 0, 0)
	t._stand(Vector3(b1.x + 3.5, b1.y, b1.z + 0.5))
	var on1: Dictionary = t._top_target(b1 - Vector3i(0, 1, 0))
	on1["inset"] = "middle"
	var g := PlaceGhost.plan(a, 1, Inventory.held(a.inventory(1)), on1)
	t.check(not g.is_empty() and g["ok"] and str(g["text"]).contains("in line with the wall"), "the preview says it lines up with the wall (%s)" % str(g.get("text", "")))
	r = a.request_place(1, t._addr_of("wattle_panel"), on1)
	t.check(r.get("ok", false) and w.get_block(b1.x, b1.y, b1.z) == first,
		"placed from the end of a wall, a panel continues it: same facing, same flush (%s)" % BlockRegistry.state_name(w.get_block(b1.x, b1.y, b1.z)))
	# From the other side of the wall: still the same, so the wall stays even.
	var b2 := b + Vector3i(2, 0, 0)
	t._stand(Vector3(b2.x + 0.5, b2.y, b2.z - 2.5))
	var on2: Dictionary = t._top_target(b2 - Vector3i(0, 1, 0))
	on2["inset"] = "middle"
	r = a.request_place(1, t._addr_of("wattle_panel"), on2)
	t.check(r.get("ok", false) and w.get_block(b2.x, b2.y, b2.z) == first,
		"placed from the other side, it keeps the wall's facing and flush side (%s)" % BlockRegistry.state_name(w.get_block(b2.x, b2.y, b2.z)))
	# A course up: it copies the panel under it, wherever you stand.
	t._stand(Vector3(b.x + 3.5, b.y, b.z + 0.5))
	var up: Dictionary = t._top_target(b)
	up["inset"] = "middle"
	r = a.request_place(1, t._addr_of("wattle_panel"), up)
	t.check(r.get("ok", false) and w.get_block(b.x, b.y + 1, b.z) == first,
		"a panel set on a panel copies it (%s)" % BlockRegistry.state_name(w.get_block(b.x, b.y + 1, b.z)))
	# A post gives a line its direction; the side is still yours.
	var p := b + Vector3i(4, 0, 0)
	w.set_block(p.x, p.y, p.z, BlockRegistry.state_of("post", {}))
	var b4 := b + Vector3i(5, 0, 0)
	a.give(1, "wattle_panel", 1)
	t._stand(Vector3(b4.x + 3.5, b4.y, b4.z - 0.4))
	var on4: Dictionary = t._top_target(b4 - Vector3i(0, 1, 0))
	on4["inset"] = "middle"
	var pl := Shapes.plan(a, 1, "wattle_panel", on4)
	t.check(pl["ok"] and Shapes.line_axis(int(pl["state"])) == "x" and BlockRegistry.property(int(pl["state"]), "inset") == "middle",
		"beside a post a panel runs on from it, across the middle as C set it (%s)" % BlockRegistry.state_name(int(pl.get("state", 0))))
	for dx in range(-1, 6):
		for y in range(b.y, b.y + 3):
			w.set_block(b.x + dx, y, b.z, VoxelDefs.AIR)
	t._clear_inv()


static func _roofs(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var b := site + Vector3i(0, 1, 1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
		w.set_block(b.x + 1, y, b.z, VoxelDefs.AIR)
	var raf := BlockRegistry.state_of("rafter", {"facing": "north", "pitch": "1_1", "part": "low"})
	w.set_block(b.x, b.y, b.z, raf)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	a.give(1, "thatch_bundle", 1)
	t._select("thatch_bundle")
	var on := {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 1, 0)}
	var g := _ghost(a, on)
	t.check(not g.is_empty() and g["kind"] == "roof" and not g["ok"] and str(g["why"]).contains("takes 2"),
		"one thatch bundle on a rafter: red, a block takes two (%s)" % str(g.get("why", "")))
	a.give(1, "thatch_bundle", 3)
	g = _ghost(a, on)
	var pl := Roofs.plan_lay(a, 1, "thatch_bundle", on)
	t.check(not g.is_empty() and g["ok"] and str(g["text"]).begins_with("Lay thatch bundle here") and not (g["boxes"] as Array).is_empty(),
		"enough thatch on a rafter: green, laid here (%s)" % str(g.get("text", "")))
	t.check(not (g.get("solids", []) as Array).is_empty(), "a roof piece's preview carries its steps for the see-through copy")
	var r := a.request_place(1, t._addr_of("thatch_bundle"), on)
	t.check(r.get("ok", false) and w.get_block(b.x, b.y, b.z) == int(pl["state"]), "the covering goes on as the preview showed (%s)" % str(r.get("reason", "")))
	# Aimed up the slope of the covered piece: red, aim across the slope.
	var up := {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 0, -1)}
	g = _ghost(a, up)
	t.check(not g.is_empty() and not g["ok"] and str(g["why"]).contains("across the slope"),
		"aimed along the slope, the preview says to aim across it (%s)" % str(g.get("why", "")))
	# Across the slope: the next block, held by the rafter beside it.
	var side := {"kind": "voxel", "micro": b * 2 + Vector3i(1, 0, 0), "normal": Vector3i(1, 0, 0)}
	g = _ghost(a, side)
	pl = Roofs.plan_lay(a, 1, "thatch_bundle", side)
	t.check(not g.is_empty() and g["ok"] and pl["block"] == b + Vector3i(1, 0, 0), "across the slope, the preview shows the next block (%s)" % str(g.get("why", "")))
	r = a.request_place(1, t._addr_of("thatch_bundle"), side)
	t.check(r.get("ok", false) and w.get_block(b.x + 1, b.y, b.z) == int(pl["state"]), "and it is laid there (%s)" % str(r.get("reason", "")))
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	w.set_block(b.x + 1, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()


## One click with a hewn beam and the pitch on automatic lays a level beam to
## the next thing it can rest on (Block, question 2107): from a pier's side
## across to the far pier, or from one pier's top to the other's.
static func _level_beams(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var f0 := site.y + 1
	for x in range(-2, 9):
		for z in range(-2, 4):
			for y in range(f0, f0 + 6):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var pa := Vector3i(site.x, f0 + 1, site.z)
	var pb := Vector3i(site.x + 4, f0 + 1, site.z)
	for y in [f0, f0 + 1]:
		w.set_block(pa.x, y, pa.z, VoxelDefs.CUT_DIRT)
		w.set_block(pb.x, y, pb.z, VoxelDefs.CUT_DIRT)
	a.settle_all()
	t._clear_inv()
	t._stand(Vector3(site.x + 2.5, f0, site.z + 2.5))
	a.give_stack(1, t._beam_stack("hewn_beam", 8, "oak", "seasoned"))
	t._select("hewn_beam")
	var side: Dictionary = t._side_target(pa, Vector3i(1, 0, 0), 0.85)
	side["beam_pitch"] = ""
	var g := _ghost(a, side)
	t.check(not g.is_empty() and g["kind"] == "beam" and g["ok"] and (g["boxes"] as Array).size() == 1
		and absf(maxf((g["boxes"][0] as AABB).size.x, (g["boxes"][0] as AABB).size.z) - 3.0) < 0.01,
		"a hewn beam aimed at a pier's side previews a 3-block level beam to the far pier, outlined once (%s)" % str(g.get("why", "")))
	t.check(str(g.get("text", "")).begins_with("Lay a level beam") and str(g["text"]).contains("3 ×"),
		"the right-click line says how long it is and what it takes (%s)" % str(g.get("text", "")))
	var rafter := side.duplicate()
	rafter["beam_pitch"] = "1_1"
	t.check(_ghost(a, rafter).is_empty(), "with a pitch fixed by C there is no one-click preview: it is a two-click rafter")
	# A level end makes a beam whatever pitch C fixed (Block, question 2104).
	var far_side: Dictionary = t._side_target(pb, Vector3i(-1, 0, 0), 0.5)
	var fp := Beams.plan_to(a, 1, "hewn_beam", pa + Vector3i(1, 0, 0), "high", "1_1", far_side)
	t.check(fp["kind"] == "beam" and fp["ok"] and (fp["blocks"] as Array).size() == 3,
		"with the pitch fixed at 1:1 a run ended level is still a level beam (%s)" % str(fp["why"]))
	var cs := {"beam_pitch": "1_1"}
	t.check(CKeyHints.text("hewn_beam", cs) == "rafter, even (1:1)" and CKeyHints.text("hewn_beam", {"beam_pitch": ""}) == "level beam"
		and CKeyHints.text("rafter", {"beam_pitch": ""}) == "pitch automatic" and CKeyHints.text("stick", cs) == "",
		"C's setting reads as a rafter pitch or a level beam, and nothing for items C doesn't set")
	var ctx := HintCtx.new()
	ctx.bind(a, t.entities, w, t.clock, 1)
	ctx.look(side, a.players[1]["pos"], false, _ghost(a, side), {"beam_pitch": ""})
	var rmb := RmbHints.action(ctx, side)
	t.check(rmb.size() == 3 and str(rmb[1]).begins_with("Lay a level beam") and str(rmb[1]).ends_with("(C: level beam)"),
		"the one-click beam's right-click line ends with C's setting (%s)" % str(rmb))
	var r := a.request_place(1, t._addr_of("hewn_beam"), side)
	var hb := BlockRegistry.state_of("beam", {"axis": "x", "level": "high"})
	var laid := true
	for i in range(1, 4):
		laid = laid and w.get_block(pa.x + i, pa.y, pa.z) == hb
	t.check(r.get("ok", false) and laid and int(r.get("used", 0)) == 3 and t._have("hewn_beam") == 5,
		"one click lays it high between the piers from 3 timbers (%s)" % str(r.get("reason", "")))
	# From the top of one pier to the top of the other, along the way faced.
	var top: Dictionary = t._top_target(pa)
	top["beam_pitch"] = ""
	t._stand(Vector3(site.x - 1.5, f0, site.z + 0.5))
	var p := Beams.plan_level(a, 1, "hewn_beam", top)
	var blocks: Array = p["blocks"]
	t.check(p["ok"] and blocks.size() == 5 and blocks[0] == pa + Vector3i.UP and blocks[4] == pb + Vector3i.UP,
		"clicked on a pier's top it runs the way you face to the far pier's top (%s, %d blocks)" % [str(p["why"]), blocks.size()])
	# Nothing to rest on ahead: red, with the reason.
	t._stand(Vector3(pb.x + 2.5, f0, pb.z + 1.5))
	var lone: Dictionary = t._side_target(pb, Vector3i(1, 0, 0), 0.5)
	lone["beam_pitch"] = ""
	g = _ghost(a, lone)
	t.check(not g.is_empty() and not g["ok"] and str(g["why"]).contains("far end"),
		"with nothing ahead to rest on the preview is red and says why (%s)" % str(g.get("why", "")))
	var tb := Beams.id_at(w, pa + Vector3i(1, 0, 0))
	if tb >= 0:
		Beams.take_down(a, 1, (pa + Vector3i(1, 0, 0)) * 2)


## A covering right-clicked onto a wall top starts a roof there, rising away
## from you at the pitch C picks (Block, questions 2100 and 2106); the top
## of the highest piece takes the next piece up the slope while it is held,
## within reach of the wall or of a ridge beam (Roofs.plan_lay, Roofs.held).
static func _direct_roofs(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var f0 := site.y + 1
	for x in range(-2, 5):
		for z in range(-4, 6):
			for y in range(f0, f0 + 7):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var wall := BlockRegistry.state_of("wattle_wall", {"facing": "north", "inset": "middle"})
	for x in range(0, 3):
		for y in [f0, f0 + 1]:
			w.set_block(site.x + x, y, site.z, wall)
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, f0, site.z - 1.5))
	a.give(1, "thatch_bundle", 1)
	t._select("thatch_bundle")
	var top: Dictionary = t._top_target(Vector3i(site.x + 1, f0 + 1, site.z))
	top["roof_pitch"] = "1_1"
	t.check(Roofs.wants(a, 1, "thatch_bundle", top), "a thatch bundle aimed at a wall top is laid as roofing")
	var side: Dictionary = t._side_target(Vector3i(site.x + 1, f0 + 1, site.z), Vector3i(0, 0, -1))
	var low_side: Dictionary = t._side_target(Vector3i(site.x + 1, f0, site.z), Vector3i(0, 0, -1))
	t.check(Roofs.wants(a, 1, "thatch_bundle", side) and not Roofs.wants(a, 1, "thatch_bundle", low_side),
		"the side of a wall's top panel takes roofing too (its top is a thin edge), a lower panel's side doesn't")
	var g := _ghost(a, top)
	t.check(not g.is_empty() and not g["ok"] and str(g["why"]).contains("takes 2"),
		"with one bundle the roof preview on the wall is red and says it takes 2 (%s)" % str(g.get("why", "")))
	a.give(1, "thatch_bundle", 15)
	g = _ghost(a, top)
	t.check(not g.is_empty() and g["ok"] and str(g["text"]) == "Lay thatch bundle on the wall, 1:1, rising south",
		"with enough the preview is green and says it rises away from you (%s)" % str(g.get("text", g.get("why", ""))))
	var r := a.request_place(1, t._addr_of("thatch_bundle"), top)
	var eave := Vector3i(site.x + 1, f0 + 2, site.z)
	var es := w.get_block(eave.x, eave.y, eave.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(es) == "thatch_roof" and BlockRegistry.property(es, "facing") == "south"
		and BlockRegistry.property(es, "pitch") == "1_1" and BlockRegistry.property(es, "frame") == "none",
		"one click lays a 1:1 thatch piece on the wall top, no rafter under it (%s)" % str(r.get("reason", "")))
	# The next piece up the slope, from the top of that one.
	var up: Dictionary = t._top_target(eave)
	g = _ghost(a, up)
	t.check(not g.is_empty() and g["ok"] and str(g["text"]).contains("next piece up the slope"),
		"the top of the eave piece previews the next piece up the slope (%s)" % str(g.get("text", g.get("why", ""))))
	r = a.request_place(1, t._addr_of("thatch_bundle"), up)
	var second := eave + Vector3i(0, 1, 1)
	t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(second.x, second.y, second.z)) == "thatch_roof",
		"it goes one block in and one up, held by the wall a block away (%s)" % str(r.get("reason", "")))
	# A third is past reach of the wall: its top takes a layer instead.
	g = _ghost(a, t._top_target(second))
	t.check(not g.is_empty() and str(g["text"]).begins_with("Lay another layer"),
		"past a thatch roof's reach the top piece takes a layer instead (%s)" % str(g.get("text", g.get("why", ""))))
	# A ridge beam beside the top piece holds a third piece above it.
	var ridge := second + Vector3i(0, 0, 1)
	w.set_block(ridge.x, ridge.y, ridge.z, BlockRegistry.state_of("beam", {"axis": "x", "level": "high"}))
	t._stand(Vector3(site.x + 1.5, f0, site.z + 1.5))
	g = _ghost(a, t._top_target(second))
	t.check(not g.is_empty() and g["ok"] and str(g["text"]).contains("next piece up the slope"),
		"with a ridge beam beside it the next piece goes on over the beam (%s)" % str(g.get("text", g.get("why", ""))))
	# The pitch C picks.
	t._stand(Vector3(site.x + 1.5, f0, site.z - 1.5))
	var steep: Dictionary = t._top_target(Vector3i(site.x + 2, f0 + 1, site.z))
	steep["roof_pitch"] = "2_1"
	var p := Roofs.plan_lay(a, 1, "thatch_bundle", steep)
	t.check(p["ok"] and BlockRegistry.property(int(p["state"]), "pitch") == "2_1",
		"with 2:1 picked by C the piece goes on at 2:1 (%s)" % str(p["why"]))
	w.set_block(ridge.x, ridge.y, ridge.z, VoxelDefs.AIR)
	for b in [eave, second]:
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()


static func _not_building(t, a: GameAuthority, site: Vector3i) -> void:
	a.give(1, "stick", 1)
	t._select("stick")
	t.check(_ghost(a, t._top_target(site)).is_empty(), "a stick in hand shows no place preview")
	t._clear_inv()
