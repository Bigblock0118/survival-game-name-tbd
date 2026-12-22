extends RefCounted
## Plants don't come up inside each other (asked for by Kyle, 2026-12-20):
## no generated stand on a tree's block or under a fallen log, a wild plant's
## block grows no tall grass (TallGrass.cleared_at, TallGrassView), and a
## stand spreading in play keeps clear of trees, stumps and logs
## (PlantSpread._clear_of_wood). Placing a fire, store or building piece on
## tall grass is refused until the grass is pulled (decided by Kyle), and the
## grass doesn't grow back under it. Own file so parallel branches don't collide
## in smoke_test.gd.


static func run(t) -> void:
	print("-- plants keep their own room")
	_generated(t)
	_grass_under_plants(t)
	_spread_clear(t)
	_placing_on_grass(t)


## Generated plants: none on a tree's block, none under a generated log.
static func _generated(t) -> void:
	var w: VoxelWorld = t.world
	var trees := {}
	var logs: Array = []
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if e["type"] == "tree":
			trees[Vector2i(floori(p.x), floori(p.z))] = true
		elif e["type"] == "log":
			logs.append(e)
	var n := 0
	var in_trunk := 0
	var under_log := 0
	var by_block := {}
	for e in w.generated_entities:
		if e["type"] != "plant":
			continue
		n += 1
		var p: Vector3 = e["pos"]
		var b := Vector2i(floori(p.x), floori(p.z))
		if trees.has(b):
			in_trunk += 1
		by_block[b] = int(by_block.get(b, 0)) + 1
	# Logs: check the plants within reach of each log only.
	for lg in logs:
		var a: Vector3 = lg["pos"]
		var reach := ceili(float(lg["length"]) + 1.0)
		for dz in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var b := Vector2i(floori(a.x) + dx, floori(a.z) + dz)
				if by_block.has(b) and GenPlacement.log_over([lg], Vector3(b.x + 0.5, a.y, b.y + 0.5)):
					under_log += 1
	var twice := 0
	for b in by_block:
		if int(by_block[b]) > 1:
			twice += 1
	t.check(n > 1000 and in_trunk == 0 and under_log == 0 and twice == 0,
		"no generated plant stands in a trunk, under a fallen log or on another plant's block (%d plants: %d in trunks, %d under logs, %d shared blocks)" % [n, in_trunk, under_log, twice])


## A wild plant's block carries no tall grass: it can't be pulled there and
## the grass view leaves it out; the plant gone, the grass is back.
static func _grass_under_plants(t) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var spot := Vector3i(-1, -1, -1)
	for z in range(110, 260, 3):
		for x in range(110, 260, 3):
			if not w.in_map_column(floori(float(x) / VoxelDefs.CHUNK), floori(float(z) / VoxelDefs.CHUNK)):
				continue
			var y := TallGrass.stand_y(w, x, z)
			if y >= 0 and TallGrass.growth(a.grass, x, z, a.clock.hours) >= 1.0 and not TallGrass.cleared_at(a, Vector3i(x, y, z)):
				spot = Vector3i(x, y, z)
				break
		if spot.x >= 0:
			break
	if spot.x < 0:
		t.check(false, "found a stand of tall grass for a plant to stand on")
		return
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(spot.x, spot.y + 1, spot.z)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	var cc := Vector2i(floori(float(spot.x) / VoxelDefs.CHUNK), floori(float(spot.z) / VoxelDefs.CHUNK))
	view._job = view._new_job(cc)
	while not view._scan_rows(Time.get_ticks_usec()):
		pass
	view._draw(cc)
	var before := _drawn(view, cc)
	var had := TallGrass.at_block(a, spot)
	var base := TallGrass.stand_base(w, spot.x, spot.y, spot.z)
	var plant := Gathering.make_plant("yarrow", Vector3(spot.x + 0.5, base, spot.z + 0.5))
	var id := a.entities.add(plant)
	t.check(had >= 0.0 and TallGrass.cleared_at(a, spot) and TallGrass.at_block(a, spot) < 0.0,
		"a block a wild plant stands on carries no tall grass to pull")
	t.check(int(view._cols[cc]["isig"]) != view._item_sig(cc), "a plant coming up in the grass is noticed by the grass view")
	view._draw(cc)
	t.check(_drawn(view, cc) == before - 1, "the grass view leaves out the stand where a plant stands (%d drawn, was %d)" % [_drawn(view, cc), before])
	a.entities.remove(id)
	view._draw(cc)
	t.check(_drawn(view, cc) == before and TallGrass.at_block(a, spot) >= 0.0, "the plant gone, the grass is back")
	view.queue_free()
	follow.queue_free()


static func _drawn(view: TallGrassView, cc: Vector2i) -> int:
	# Stands, not tufts: a stand is drawn as a few tufts, and one left out
	# keeps its place in the buffers with no size.
	return view.stands_drawn(cc)


## Seeding in play: not on a tree's or stump's block, not under a log.
static func _spread_clear(t) -> void:
	var a: GameAuthority = t.authority
	var at := Vector3(600.5, 30.0, 600.5)
	for k in 40:   # an open spot, no wood within reach
		if PlantSpread._clear_of_wood(a, at) and PlantSpread._clear_of_wood(a, at + Vector3(0, 0, 2)):
			break
		at += Vector3(17, 0, 11)
	var ids: Array = []
	var open := PlantSpread._clear_of_wood(a, at)
	ids.append(a.entities.add({"type": "stump", "species": "oak", "pos": at, "radius": 0.3, "height": 0.4}))
	var by_stump := PlantSpread._clear_of_wood(a, at)
	a.entities.remove(ids.pop_back())
	# A felled log whose start is 8 m away, lying across the spot.
	ids.append(a.entities.add({"type": "log", "species": "oak", "condition": "green", "pos": at + Vector3(-8, 0.3, 0),
		"dir": Vector3(1, 0, 0), "length": 10.0, "radius": 0.3}))
	var by_log := PlantSpread._clear_of_wood(a, at)
	var beside_log := PlantSpread._clear_of_wood(a, at + Vector3(0, 0, 2))
	for id in ids:
		a.entities.remove(id)
	t.check(open and not by_stump and not by_log and beside_log,
		"a stand spreading in play keeps clear of stumps and logs (open %s, stump %s, under a log %s, beside it %s)" % [open, by_stump, by_log, beside_log])


## Laying a fire on a full stand of tall grass is refused; pulled first, it
## goes ahead and the grass stays gone under the fire.
static func _placing_on_grass(t) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var spot := Vector3i(-1, -1, -1)
	for z in range(130, 280, 5):
		for x in range(130, 280, 5):
			if not w.in_map_column(floori(float(x) / VoxelDefs.CHUNK), floori(float(z) / VoxelDefs.CHUNK)):
				continue
			var y := TallGrass.stand_y(w, x, z)
			if y >= 0 and not w.is_half_block(x, y, z) and TallGrass.at_block(a, Vector3i(x, y, z)) >= 1.0 \
					and a.entities.within_xz(Vector3(x + 0.5, y + 1, z + 0.5), 2.0, ["fire", "workpiece", "storage"]).is_empty():
				spot = Vector3i(x, y, z)
				break
		if spot.x >= 0:
			break
	if spot.x < 0:
		t.check(false, "found a full stand of tall grass to lay a fire on")
		return
	var keep_rule = TallGrass.cfg().get("clear_to_place", true)
	TallGrass.cfg()["clear_to_place"] = true   # the setup turns it off for the other checks
	var keep_pos: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = Vector3(spot.x + 1.5, spot.y + 1, spot.z + 0.5)
	var tgt: Dictionary = t._top_target(spot)
	var shape_item := ""
	for id in ["wattle_panel", "post", "plank_wall"]:
		if GameData.item(id).size() > 0 and Shapes.is_shape_item(id):
			shape_item = id
			break
	t._hold_last("tinder_bundle")
	var refused := a.request_place(1, "", tgt)
	t.check(not refused.get("ok", false) and str(refused.get("reason", "")).contains("grass") and a.entities.near(Vector3(spot.x + 0.5, spot.y + 1, spot.z + 0.5), 0.8, "fire").is_empty(),
		"laying a fire on tall grass is refused until it is pulled (%s)" % refused.get("reason", ""))
	t.check(TallGrass.placing_blocked(a, "tinder_bundle", tgt) and (shape_item == "" or TallGrass.placing_blocked(a, shape_item, tgt))
		and not TallGrass.placing_blocked(a, "stick", tgt), "fires and building pieces wait for the grass to be pulled; other things don't")
	var original_back = a.inventory(1)["back"][0]
	var basket := Quality.make_stack("grass_basket")
	a.inventory(1)["back"][0] = basket
	var basket_refusal := a.request_place(1, "back:0", tgt)
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	var hint: Array = StorageHints.rmb_set_down(c, tgt, basket, "grass_basket", "basket")
	t.check(not basket_refusal.get("ok", false) and str(basket_refusal.get("reason", "")).contains("grass")
		and a.inventory(1)["back"][0] == basket and not hint[2] and hint[1] == basket_refusal.get("reason"),
		"tall grass refuses back placement and the held basket hint explains why")
	a.inventory(1)["back"][0] = original_back
	TallGrass.gather(a, 1, spot)
	t._hold_last("tinder_bundle")
	var laid := a.request_place(1, "", tgt)
	var fid := int(laid.get("id", -1))
	if fid < 0:
		for f in a.entities.near(Vector3(spot.x + 0.5, spot.y + 1, spot.z + 0.5), 0.8, "fire"):
			fid = int(f["id"])
	var later := a.clock.hours + 24.0 * 30.0
	t.check(laid.get("ok", false) and fid >= 0 and TallGrass.cleared_at(a, spot) and TallGrass.at_block(a, spot) < 0.0
		and TallGrass.growth(a.grass, spot.x, spot.z, later) >= 1.0,
		"pulled first, the fire is laid, and no grass grows back under it (%s)" % laid.get("reason", "ok"))
	if fid >= 0:
		a.entities.remove(fid)
	a.grass["cut"].erase(Vector2i(spot.x, spot.z))
	(a.grass.get("strain", {}) as Dictionary).erase(Vector2i(spot.x, spot.z))
	t._hold_last(ToolDefs.HAND)
	a.players[1]["pos"] = keep_pos
	TallGrass.cfg()["clear_to_place"] = keep_rule
