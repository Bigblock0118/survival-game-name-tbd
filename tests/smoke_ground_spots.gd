extends RefCounted
## Setting things down and keeping them on the ground (asked for by Block,
## 2026-12-20: "being able to place/store items on the ground"; he chose
## aimed, tidy spots where piles grow): Q sets a thing where you aim, on one
## of the 4 spots of a block top; like things pile up to GroundSpots.cap; a
## different thing takes another spot; long and wide things take 2 or 4
## spots, lying the way you face; E takes the pile; piles are drawn growing.
## Own file so parallel branches don't collide in smoke_test.gd.


static func run(t, site: Vector3i) -> void:
	print("-- Ground spots: setting things down where you aim, piles, long things")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the ground spot checks")
	var saved_pos: Vector3 = t.authority.players[1]["pos"]
	t._clear_inv()
	t._put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var made: Array[int] = []
	_piles(t, site, made)
	_long_things(t, site, made)
	_aim(t, site)
	_looks(t, made)
	_interaction_hints(t, site)
	for id in made:
		t.entities.remove(id)
	t._clear_inv()
	t._put_player(saved_pos)
	_table(t)


## Ctrl+Q on every slot of `item`; the last result.
static func _drop_all(t, item: String, at: Vector3) -> Dictionary:
	var r := {}
	while t._addr_of(item) != "":
		var was: int = t.authority.count_item(1, item)
		var one: Dictionary = t.authority.request_drop(1, t._addr_of(item), -1, at)
		if r.is_empty() or one.get("ok", false):
			r = one
		if t.authority.count_item(1, item) == was:
			break
	return r


static func _piles(t, site: Vector3i, made: Array[int]) -> void:
	var gy := float(site.y + 1)
	var b := Vector3(site.x + 2, gy, site.z)   # block corner
	var at := b + Vector3(0.3, 0.0, 0.7)       # aimed at its -x, +z quarter
	t.authority.give(1, "bone", 1)
	var r: Dictionary = t.authority.request_drop(1, t._addr_of("bone"), 1, at)
	var id := int(r.get("id", -1))
	var e: Dictionary = t.entities.get_entity(id)
	made.append(id)
	t.check(r.get("ok", false) and not e.is_empty() and (e["pos"] as Vector3).is_equal_approx(b + Vector3(0.25, 0.0, 0.75)) and bool(e.get("spot", false)),
		"Q sets a bone down in the middle of the spot aimed at (%s)" % str(e.get("pos", "")))
	t.check(is_equal_approx(fmod(absf(float(e.get("yaw", 0.1))), PI * 0.5), 0.0) or is_equal_approx(fmod(absf(float(e.get("yaw", 0.1))), PI * 0.5), PI * 0.5),
		"it lies square to the way the setter faced (yaw %.2f)" % float(e.get("yaw", -1.0)))
	t.check(not GameAuthority.entity_stack(e).has("spot") and not GameAuthority.entity_stack(e).has("yaw"), "where it lies isn't part of the item's stack")
	t.authority.give(1, "bone", 2)
	r = t.authority.request_drop(1, t._addr_of("bone"), -1, at + Vector3(0.1, 0.0, -0.1))
	t.check(int(r.get("id", -1)) == id and int(t.entities.get_entity(id)["count"]) == 3, "more bones set on the same spot join the pile (%d)" % int(t.entities.get_entity(id).get("count", 0)))
	t.authority.give(1, "chert", 5)
	r = _drop_all(t, "chert", at)
	var cid := int(r.get("id", -1))
	made.append(cid)
	var ce: Dictionary = t.entities.get_entity(cid)
	t.check(r.get("ok", false) and cid != id and GroundSpots.cell_of(ce["pos"]) != GroundSpots.cell_of(e["pos"])
		and floori((ce["pos"] as Vector3).x) == int(b.x) and floori((ce["pos"] as Vector3).z) == int(b.z),
		"chert set on the bones' spot takes another spot of the same block")
	# A pile holds GroundSpots.cap of a thing; the rest starts a pile beside it.
	var cap := GroundSpots.cap("bone")
	t.authority.give(1, "bone", cap)
	r = _drop_all(t, "bone", at)
	var others := []
	for oid in t.entities.item_ids_in_square(Vector2(b.x, b.z), 1.0):
		if oid != id and t.entities.get_entity(oid)["item"] == "bone":
			others.append(oid)
	made.append_array(others)
	t.check(int(t.entities.get_entity(id)["count"]) == cap and others.size() == 1 and int(t.entities.get_entity(others[0])["count"]) == 3,
		"a pile holds %d bones (%d stacks); the rest starts a pile on a free spot" % [cap, GroundSpots.pile_stacks()])
	# The block is full: the last spot is the chert's or bones'.
	t.authority.give(1, "stick", 1)
	t.authority.give(1, "chert_flake", 1)
	r = _drop_all(t, "stick", at)
	made.append(int(r.get("id", -1)))
	r = _drop_all(t, "chert_flake", at)
	t.check(not r.get("ok", true) and t.authority.count_item(1, "chert_flake") == 1 and str(r.get("reason", "")).contains("No room"),
		"with all 4 spots taken by other things, nothing more is set down there (%s)" % r.get("reason", ""))
	t._clear_inv()
	# A tap of E takes one; hold E the whole pile (Block, 2026-12-20).
	t.check(TakeUp.holds(t.entities.get_entity(id)) and not TakeUp.holds({"type": "item", "item": "bone", "count": 1}),
		"hold E works on a pile of more than one, not on one thing alone")
	r = t.authority.request_interact(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "pickup" and int(r.get("count", 0)) == 1 and t.authority.count_item(1, "bone") == 1
		and int(t.entities.get_entity(id).get("count", 0)) == cap - 1, "a tap of E takes one bone off the pile (%d left)" % int(r.get("left", -1)))
	r = t.authority.request_take_up(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "pickup" and t.authority.count_item(1, "bone") == cap and t.entities.get_entity(id).is_empty(),
		"hold E takes the whole pile of %d bones" % cap)
	t._clear_inv()
	_pulls(t, site, made)
	_bundle_pile(t, site, made)


## Ctrl+Q pulls every stack like the held one out of the inventory, and at
## a pile everything like the pile, whatever is held (Block, 2026-12-20).
static func _pulls(t, site: Vector3i, made: Array[int]) -> void:
	var gy := float(site.y + 1)
	var b := Vector3(site.x + 1, gy, site.z)   # a free block beside the bones' block
	var at := b + Vector3(0.3, 0.0, 0.3)
	var lim := Inventory.stack_limit("chert")
	t.authority.give(1, "chert", lim * 2 + 3)
	var slots := GroundSpots.like_slots(t.authority.inventory(1), Inventory.get_slot(t.authority.inventory(1), t._addr_of("chert")))
	t.check(slots.size() == 3, "%d chert lie in 3 slots" % (lim * 2 + 3))
	var r: Dictionary = t.authority.request_drop(1, t._addr_of("chert"), GroundSpots.ALL_CARRIED, at)
	var id := int(r.get("id", -1))
	made.append(id)
	t.check(r.get("ok", false) and int(r.get("count", 0)) == lim * 2 + 3 and t.authority.count_item(1, "chert") == 0
		and int(t.entities.get_entity(id).get("count", 0)) == lim * 2 + 3, "Ctrl+Q sets down all the chert you carry, from every slot, in one pile")
	t.authority.give(1, "chert", 5)
	t.authority.give(1, "bone", 1)
	var inv: Dictionary = t.authority.inventory(1)
	t.authority.request_select(1, Inventory.index_of(t._addr_of("bone")))
	r = t.authority.request_drop(1, Inventory.selected_addr(inv), GroundSpots.ALL_CARRIED, at)
	t.check(r.get("ok", false) and int(r.get("id", -1)) == id and t.authority.count_item(1, "chert") == 0 and t.authority.count_item(1, "bone") == 1
		and int(t.entities.get_entity(id).get("count", 0)) == lim * 2 + 8, "Ctrl+Q at the pile adds all the chert you carry, though you hold a bone")
	r = t.authority.request_drop(1, Inventory.selected_addr(inv), GroundSpots.ALL_CARRIED, b + Vector3(0.8, 0.0, 0.8))
	made.append(int(r.get("id", -1)))
	t.check(r.get("ok", false) and int(r.get("id", -1)) != id and t.authority.count_item(1, "bone") == 0, "Ctrl+Q aimed off the pile sets down what you hold")
	t._clear_inv()


## One stick off a pile of mixed sticks keeps the pile's tally right (Bundles).
static func _bundle_pile(t, site: Vector3i, made: Array[int]) -> void:
	var gy := float(site.y + 1)
	var at := Vector3(site.x, gy, site.z) + Vector3(0.3, 0.0, 0.3)
	for sp in ["oak", "birch", "hazel"]:
		var st := Quality.make_stack("stick", 2)
		(st["state"]["parts"] as Array)[0]["material"] = sp
		(st["state"]["parts"] as Array)[0]["condition"] = "deadwood"
		t.authority.give_stack(1, st)
	var r: Dictionary = t.authority.request_drop(1, t._addr_of("stick"), GroundSpots.ALL_CARRIED, at)
	var id := int(r.get("id", -1))
	made.append(id)
	var e: Dictionary = t.entities.get_entity(id)
	t.check(r.get("ok", false) and int(e.get("count", 0)) == 6 and Bundles.is_bundle(e), "6 dry sticks of 3 trees make one pile")
	r = t.authority.request_interact(1, {"kind": "entity", "id": id})
	var n := 0
	var mix: Dictionary = e.get("mix", {})
	for k in mix:
		n += int(mix[k])
	t.check(r.get("ok", false) and t.authority.count_item(1, "stick") == 1 and int(e.get("count", 0)) == 5 and n == 5,
		"a tap of E takes one stick, and the pile still tallies 5 (%d)" % n)
	r = t.authority.request_take_up(1, {"kind": "entity", "id": id})
	t.check(r.get("ok", false) and t.authority.count_item(1, "stick") == 6 and t.entities.get_entity(id).is_empty(), "hold E takes the other 5")
	t._clear_inv()


static func _long_things(t, site: Vector3i, made: Array[int]) -> void:
	t._put_player(Vector3(site.x + 2.5, site.y + 1, site.z + 1.5))
	var gy := float(site.y + 1)
	var b := Vector3(site.x + 4, gy, site.z)
	var at := b + Vector3(0.6, 0.0, 0.3)
	for i in 3:
		var sp := Quality.make_stack("wooden_spear")
		Durability.init(sp)
		t.authority.give_stack(1, sp)
	t.check(GroundSpots.footprint("wooden_spear") == Vector2i(1, 2), "a spear takes 2 spots in a line")
	var r: Dictionary = t.authority.request_drop(1, t._addr_of("wooden_spear"), 1, at)
	var id := int(r.get("id", -1))
	made.append(id)
	var e: Dictionary = t.entities.get_entity(id)
	var cells := GroundSpots.cells_of(e)
	t.check(r.get("ok", false) and cells.size() == 2 and cells[0].y == cells[1].y and is_equal_approx((e["pos"] as Vector3).x, b.x + 0.5)
		and is_equal_approx((e["pos"] as Vector3).z, b.z + 0.25),
		"set down facing +x, a spear lies along x across its block's near half (%s)" % str(cells))
	r = t.authority.request_drop(1, t._addr_of("wooden_spear"), 1, at)
	var id2 := int(r.get("id", -1))
	made.append(id2)
	t.check(r.get("ok", false) and id2 != id and is_equal_approx((t.entities.get_entity(id2)["pos"] as Vector3).z, b.z + 0.75),
		"a second spear can't share its spots, so it lies beside it on the other half")
	r = t.authority.request_drop(1, t._addr_of("wooden_spear"), 1, at)
	t.check(not r.get("ok", true) and t.authority.count_item(1, "wooden_spear") == 1, "a third finds no room on that block and stays in hand")
	t._clear_inv()
	# A deer hide covers the whole block top; hides of a kind pile up.
	var hb := Vector3(site.x + 3, gy, site.z + 1)
	t.authority.give(1, "red_deer_hide", 2)
	r = _drop_all(t, "red_deer_hide", hb + Vector3(0.2, 0.0, 0.2))
	var hid := int(r.get("id", -1))
	made.append(hid)
	var he: Dictionary = t.entities.get_entity(hid)
	t.check(r.get("ok", false) and GroundSpots.cells_of(he).size() == 4 and (he["pos"] as Vector3).is_equal_approx(hb + Vector3(0.5, 0.0, 0.5))
		and int(he["count"]) == 2, "a deer hide covers its block top, and 2 lie in one pile")
	var box := EntityManager.aabb_of(he)
	t.check(box.size.x > 0.8 and box.size.z > 0.8, "and the whole hide can be aimed at to pick it up (%.2f x %.2f)" % [box.size.x, box.size.z])
	t.authority.give(1, "bone", 1)
	r = _drop_all(t, "bone", hb + Vector3(0.8, 0.0, 0.8))
	t.check(not r.get("ok", true), "nothing else fits on a block a hide covers")
	t._clear_inv()


static func _aim(t, site: Vector3i) -> void:
	var feet := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	t._put_player(feet)
	var top := {"kind": "voxel", "normal": Vector3i(0, 1, 0), "position": Vector3(site.x + 2.3, site.y + 2, site.z + 1.2)}
	t.check(Player.set_down_at(top, feet, Vector3(1, 0, 0)).is_equal_approx(top["position"]), "Q aimed at a block top sets it down right there, even up on a block")
	var side := {"kind": "voxel", "normal": Vector3i(-1, 0, 0), "position": Vector3(site.x + 2.0, site.y + 1.4, site.z + 1.2)}
	var sp := Player.set_down_at(side, feet, Vector3(1, 0, 0))
	t.check(sp.x < site.x + 2.0 and sp.x > site.x + 1.5, "aimed at a block's side, it goes on the ground in front of it, not into it")
	var none := Player.set_down_at({}, feet, Vector3(0, -0.5, 1))
	t.check(is_equal_approx(none.z, feet.z + 1.0) and none.y > feet.y, "aimed at nothing, it goes 1 m ahead as before")
	# Set down up on a block: it rests on top.
	var b := Vector3i(site.x + 1, site.y + 1, site.z + 2)
	t.world.set_block(b.x, b.y, b.z, VoxelDefs.GRASS)
	t.authority.give(1, "chert", 3)
	var r: Dictionary = _drop_all(t, "chert", Vector3(b.x + 0.7, b.y + 1, b.z + 0.7))
	var e: Dictionary = t.entities.get_entity(int(r.get("id", -1)))
	t.check(r.get("ok", false) and is_equal_approx((e["pos"] as Vector3).y, b.y + 1.0), "set down on top of a raised block, it rests on it")
	t.entities.remove(int(r.get("id", -1)))
	t.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()


## Live Q/RMB/E hints match authority actions; the old per-system golden
## fixture remains independent of this presentation layer.
static func _interaction_hints(t, site: Vector3i) -> void:
	t._clear_inv()
	var mc := site * 2 + Vector3i(1, 1, 1)
	var at := Vector3(mc.x * 0.5 + 0.25, (mc.y + 1) * 0.5, mc.z * 0.5 + 0.25)
	t._put_player(at + Vector3(0, 0, 1.2))
	var target := {"kind": "voxel", "micro": mc, "material": t.world.get_micro(mc.x, mc.y, mc.z), "normal": Vector3i.UP, "position": at}
	var c := HintCtx.new()
	c.bind(t.authority, t.entities, t.world, t.clock, 1)
	c.look(target, t.authority.players[1]["pos"], false)
	t._hold("storage_basket")
	var box := InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)
	t.check(box[2].has(["Q", "Set down one basket loose", true]) and str(box[2]).contains("as storage"), "basket hints distinguish loose Q from place-as-storage RMB")
	var r: Dictionary = t.authority.request_drop(1, Inventory.selected_addr(t.authority.inventory(1)), 1, at)
	var id := int(r.get("id", -1))
	t.check(r.get("ok", false) and t.entities.get_entity(id).get("type", "") == "item", "Q creates a loose basket, not storage")
	var aimed := {"kind": "entity", "id": id, "ground_item": true, "position": at}
	c.look(aimed, t.authority.players[1]["pos"], false)
	box = InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)
	t.check(str(box[2]).contains("Pick up") and not str(box[2]).contains("Open it"), "E picks up the loose basket instead of opening it")
	t.authority.request_interact(1, aimed)
	t.entities.remove(id)
	t._clear_inv()
	t._hold("birch_bark")
	c.look(target, t.authority.players[1]["pos"], false)
	box = InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)
	t.check(box[2].has(["Q", "Set down one piece of birch bark loose", true]), "the bark hint names what Q sets down loose")
	var st: Dictionary = c.held()
	var spot := Workpieces.surface_at(t.authority, target)
	var wp_id: int = t.entities.add(Crafting.make_workpiece(st, spot["pos"], spot["surface"]), true)
	box = InteractionHints.with_context(c, ["Ground", "", [["RMB", "Lay the bark here to craft with it", true]]], Vector3.FORWARD)
	t.check(box[2][0][2] == false and str(box[2][0][1]).contains("already a workpiece"), "live RMB reports the same crowded workpiece refusal as authority")
	t.entities.remove(wp_id)
	t._clear_inv()


static func _looks(t, made: Array[int]) -> void:
	var views := EntityViews.new(t.entities)
	t.get_root().add_child(views)
	var e := {"type": "item", "item": "bone", "count": 1, "q": 50.0, "pos": Vector3(0.25, 0, 0.25), "id": 77, "spot": true, "yaw": 0.0}
	var pair := views._model_pair(e)
	t.check(views._pile_xfs(e, pair).size() == 1, "one bone is drawn as one bone")
	e["count"] = 10
	var xs := views._pile_xfs(e, pair)
	var inside := true
	var rise := 0.0
	for xf in xs:
		inside = inside and absf(xf.origin.x - 0.25) <= 0.3 and absf(xf.origin.z - 0.25) <= 0.3
		rise = maxf(rise, xf.origin.y)
	t.check(xs.size() == 10 and inside, "a pile of 10 bones is drawn as 10, on its spot")
	e["count"] = 200
	var bigs := views._pile_xfs(e, pair)
	for xf in bigs:
		rise = maxf(rise, xf.origin.y)
	t.check(bigs.size() > 10 and bigs.size() <= GroundSpots.max_shown() and rise > 0.0,
		"a bigger pile shows more, heaped up (%d, %.2f m high), at most %d" % [bigs.size(), rise, GroundSpots.max_shown()])
	var rock := {"type": "item", "item": "chert", "count": 5, "q": 50.0, "pos": Vector3(0.25, 0, 0.25), "id": 79, "spot": true, "yaw": 0.0}
	var rxs := views._pile_xfs(rock, views._model_pair(rock))
	var top := 0.0
	for xf in rxs:
		top = maxf(top, xf.origin.y)
	t.check(rxs.size() == 5 and top > 0.0 and top < 0.5, "5 lumps of chert make a heap, not a tower (%.2f m)" % top)
	var s := {"type": "item", "item": "wooden_spear", "count": 1, "pos": Vector3(0.5, 0, 0.25), "id": 78, "spot": true, "yaw": PI * 0.5}
	var spair := views._model_pair(s)
	var sb: AABB = views._scatter_model_xf(s, spair) * views._model_mesh(spair[0]).get_aabb()
	s["yaw"] = 0.0
	var sb0: AABB = views._scatter_model_xf(s, spair) * views._model_mesh(spair[0]).get_aabb()
	t.check(sb.size.x > sb.size.z * 4.0 and sb0.size.z > sb0.size.x * 4.0, "a spear is drawn lying along the spots it takes, whichever way it was set")
	views.queue_free()


## data/ground_spots.json matches the ground models (else run
## tools/ground/write_ground_spots.gd).
static func _table(t) -> void:
	var want: Dictionary = load("res://tools/ground/write_ground_spots.gd").measure(t.get_root())
	var off: Array[String] = []
	for id in GameData.items():
		var fp := GroundSpots.footprint(str(id))
		var w = want.get(id, [1, 1])
		if fp != Vector2i(int(w[0]), int(w[1])):
			off.append("%s %s, model %s" % [id, str(fp), str(w)])
	t.check(off.is_empty(), "every long or wide item's spots match its ground model (run tools/ground/write_ground_spots.gd: %s)" % ", ".join(off))
	# The boxes items are aimed at by (ItemPick) match the models too.
	var boxes: Dictionary = load("res://tools/ground/write_ground_spots.gd").measure_boxes(t.get_root())
	var have: Dictionary = GroundSpots.config().get("boxes", {})
	var boff: Array[String] = []
	for id in GameData.items():
		var w = boxes.get(id, [])
		var h = have.get(id, [])
		var same := (w as Array).size() == (h as Array).size()
		for i in mini((w as Array).size(), (h as Array).size()):
			if absf(float(w[i]) - float(h[i])) > 0.011:
				same = false
		if not same:
			boff.append("%s %s, model %s" % [id, str(h), str(w)])
	t.check(boff.is_empty(), "every item's aiming box matches its ground model (run tools/ground/write_ground_spots.gd: %s)" % ", ".join(boff.slice(0, 8)))
