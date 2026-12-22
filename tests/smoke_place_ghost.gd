extends RefCounted
## Smoke checks for the place preview (the building review; Block chose
## option C on question 2100, 2026-12-22): a building piece or roof covering
## in hand shows where a right-click would put it, green or red with the
## reason, and the plan the preview shows is the one placing follows
## (Shapes.plan, Roofs.plan_lay, PlaceGhost). Own file; run from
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
	t.check(str(g.get("text", "")).begins_with("Place the wattle panel, flush, running east to west"),
		"the right-click line says where it goes and how it stands (%s)" % str(g.get("text", "")))
	var ctx := HintCtx.new()
	ctx.bind(a, t.entities, w, t.clock, 1)
	ctx.look(on, a.players[1]["pos"], false, g)
	var rmb := RmbHints.action(ctx, on)
	t.check(rmb.size() == 3 and rmb[1] == g["text"] and rmb[2] == true, "the crosshair box shows the preview's line (%s)" % str(rmb))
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


static func _not_building(t, a: GameAuthority, site: Vector3i) -> void:
	a.give(1, "stick", 1)
	t._select("stick")
	t.check(_ghost(a, t._top_target(site)).is_empty(), "a stick in hand shows no place preview")
	t._clear_inv()
