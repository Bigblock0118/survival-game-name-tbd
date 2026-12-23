extends RefCounted
## Smoke checks for the M6 playtest fix "storage containers are not placeable
## with general item storage" (Block's playtest notes): the player's
## right-click reaches the authority for every container and for any item
## aimed at placed storage (RightClick), and placed storage keeps its spot
## (nothing laid on it or built into it; dug out from under, it drops). Kept
## in their own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- placing storage and storing any item (M6 playtest fix)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the storage placing tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	a.inventory(1)["back"][0] = null
	var top: Dictionary = t._top_target(site)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.2))

	# Every placeable container (and the other set-down pieces) reaches the
	# authority when right-clicked at the ground; none is a recipe input, so
	# the old player check swallowed them all.
	var missed := []
	for id in GameData.items().keys():
		var item := str(id)
		if Storage.is_placeable(item) or Mortars.is_mortar_item(item) or Bees.is_hive_item(item) or DryingRacks.is_rack_item(item) or HotStones.is_pit_liner(item):
			if not RightClick.sends(a, 1, item, top):
				missed.append(item)
	t.check(missed.is_empty(), "right-clicking any container, mortar, hive, rack or pit liner at the ground is sent to the authority (missed: %s)" % [missed])

	# A different local player can place a full worn basket without a hotbar
	# transfer. On any refusal, the back slot and its contents stay intact.
	_back_slot(t, a, top)
	_recovery(t, a, site)

	# Set a bark basket down from the hotbar.
	a.inventory(1)["hotbar"][0] = Quality.make_stack("bark_basket")
	a.request_select(1, 0)
	var r := a.request_place(1, "", top)
	var sid: int = r.get("id", -1)
	var se := ents.get_entity(sid)
	t.check(r.get("action", "") == "set_down_storage" and se.get("type", "") == "storage", "a bark basket in hand is set down as storage (%s)" % r.get("reason", ""))
	if se.is_empty():
		a.players[1]["pos"] = saved_pos
		a.survival_frozen = false
		return
	var at := {"kind": "entity", "id": sid}

	# Any item right-clicked onto it goes in: a tool with no recipes, food
	# (not eaten), a spear (not thrown).
	t.check(RightClick.sends(a, 1, "fire_drill", at), "a tool aimed at storage is sent to be stored")
	t.check(RightClick.target_takes(a, at) and not RightClick.eats(a, 1, "fish_raw", at), "food aimed at storage goes in, not into your mouth")
	t.check(RightClick.eats(a, 1, "fish_raw", {}), "food aimed at nothing is still eaten")
	a.give_stack(1, Quality.make_stack("fire_drill"))
	t._select("fire_drill")
	r = a.request_place(1, "", at)
	t.check(r.get("action", "") == "store" and a.count_item(1, "fire_drill") == 0, "right-click puts a fire drill into the basket")
	a.give(1, "fish_raw", 2)
	var kcal := float(a.vitals(1).get("kcal", 0.0))
	t._select("fish_raw")
	r = a.request_place(1, "", at)
	t.check(r.get("action", "") == "store" and a.count_item(1, "fish_raw") == 0 and float(a.vitals(1).get("kcal", 0.0)) == kcal,
		"right-click puts raw fish into the basket without eating it")
	t.check(Storage.used(se) == 2, "the basket holds both (%d slots used)" % Storage.used(se))

	# Its spot is kept: no fire laid on it, no block built into it.
	a.give(1, "tinder_bundle", 1)
	t._select("tinder_bundle")
	r = a.request_place(1, "", top)
	t.check(not r.get("ok", true) and a.entities.near(se["pos"], 0.5, "fire").is_empty(), "tinder can't be laid on top of storage (%s)" % r.get("reason", ""))
	var mc: Vector3i = top["micro"] + Vector3i(0, 1, 0)
	var why := Digging.blocked_by_bodies(a, AABB(Vector3(mc) * 0.5, Vector3.ONE * 0.5))
	t.check(why != "", "a cell can't be built into the storage's spot (%s)" % why)

	# Dug out from under, it drops to the ground below.
	var y0 := float((se["pos"] as Vector3).y)
	var cm: Vector3i = top["micro"]
	a.world.set_micro(cm.x, cm.y, cm.z, VoxelDefs.AIR)
	a.world.set_micro(cm.x, cm.y - 1, cm.z, VoxelDefs.AIR)
	Settling.items(a, GameAuthority.micro_center(cm))
	t.check(float((ents.get_entity(sid)["pos"] as Vector3).y) < y0 - 0.9, "storage dug out from under drops to the ground below")

	# Picked back up with what is in it.
	a.request_interact(1, at)
	r = a.request_store_take_up(1)
	var bb = Inventory.get_slot(a.inventory(1), t._addr_of("bark_basket"))
	t.check(r.get("ok", false) and ents.get_entity(sid).is_empty() and bb != null and Inventory.used_slots(bb) == 2,
		"picked up, the basket keeps the drill and the fish")
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false

## The explicit back-slot address uses the same request that co-op forwards.
static func _back_slot(t, a: GameAuthority, top: Dictionary) -> void:
	var pid := 7201
	var pos: Vector3 = a.players[1]["pos"]
	a.add_player(pid, pos)
	var inv := a.inventory(pid)
	var basket := Quality.make_stack("grass_basket")
	basket["contents"] = [Quality.make_stack("stick", 3), null, null, null, null, null]
	inv["back"][0] = basket
	var original: Dictionary = basket.duplicate(true)
	var bad := top.duplicate()
	bad["normal"] = Vector3i(1, 0, 0)
	var refused := a.request_place(pid, "back:0", bad)
	t.check(not refused.get("ok", true) and inv["back"][0] == original, "back-slot placement refuses a side face without losing any items")
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, pid)
	var hint: Array = StorageHints.rmb_set_down(c, bad, basket, "grass_basket", "basket")
	t.check(not hint[2] and hint[1] == refused.get("reason"), "storage hint and authority agree on refusal")
	var placed := a.request_place(pid, "back:0", top)
	var sid := int(placed.get("id", -1))
	var se := a.entities.get_entity(sid)
	t.check(placed.get("ok", false) and inv["back"][0] == null and se.get("by") == pid and se.get("item") == original,
		"guest can place a full worn basket without changing or losing its contents")
	if not se.is_empty():
		var occupied := Storage.placement_refusal(a, pid, "grass_basket", top)
		t.check(occupied.contains("already"), "placed storage occupies its spot")
		var at := {"kind": "entity", "id": sid}
		var open := a.request_interact(pid, at)
		t.check(open.get("ok", false) and Storage.open_id(a, pid) == sid, "guest can open a newly placed basket")
		a.request_store_close(pid)
		var take := a.request_take_up(pid, at)
		t.check(take.get("ok", false) and a.entities.get_entity(sid).is_empty() and inv["back"][0] == original,
			"guest can pick the full basket back up with all contents")
		if not a.entities.get_entity(sid).is_empty():
			a.entities.remove(sid)
	# Q is still a loose drop, not a placed store; it preserves contents.
	inv["hotbar"][0] = original.duplicate(true)
	var heard: Array[String] = []
	var listen := func(who: int, line: String) -> void:
		if who == pid:
			heard.append(line)
	a.feedback.connect(listen)
	var drop := a.request_drop(pid, "hotbar:0", 1, GameAuthority.micro_center(top["micro"]) + Vector3(0, 0.25, 0))
	a.feedback.disconnect(listen)
	var did := int(drop.get("id", -1))
	var de := a.entities.get_entity(did)
	t.check(drop.get("ok", false) and de.get("type") == "item" and de.get("contents") == original["contents"],
		"Q drops the basket as an ordinary item without losing its contents")
	t.check(not heard.is_empty() and heard[-1].contains("openable storage"), "a dropped container explains the difference between Q and placing")
	if did >= 0:
		a.entities.remove(did)
	a.players.erase(pid)


## Recover storage through the same requests co-op players send to the host.
## Isolated players and placed entities keep the main placement test's site
## and inventory unchanged.
static func _recovery(t, a: GameAuthority, site: Vector3i) -> void:
	var pid := 7202
	var other := 7203
	var pos := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	a.add_player(pid, pos + Vector3(0, 0, -1.0))
	a.add_player(other, pos + Vector3(0, 0, -1.0))
	var inv := a.inventory(pid)
	var bar: Array = inv["hotbar"]
	var limit := Inventory.stack_limit("stick")
	# The first two pieces must leave in order, even when they go into
	# separate almost-full stacks. Test both forms of large storage.
	for pit in [false, true]:
		_fill_bar(bar)
		for i in 2:
			bar[i] = Quality.make_stack("stick", limit - 1, [{"material": "hazel", "condition": "seasoned"}])
		var bundle := Quality.make_stack("stick", 1, [{"material": "birch", "condition": "seasoned"}])
		Bundles.apply(bundle, {"birch/seasoned": 1, "oak/seasoned": 3})
		var id := _recovery_store(a, pos, "storage_basket", pit, [bundle])
		var e := a.entities.get_entity(id)
		var at := {"kind": "entity", "id": id}
		var r := a.request_take_up(pid, at)
		t.check(r.get("ok", false) and r.get("partial", false) and not a.entities.get_entity(id).is_empty(),
			"hold E leaves a partly emptied %s standing" % Storage.name_of(e))
		t.check(Bundles.kinds(bar[0]) == {"hazel/seasoned": limit - 1, "birch/seasoned": 1}
			and Bundles.kinds(bar[1]) == {"hazel/seasoned": limit - 1, "oak/seasoned": 1},
			"two available slots receive the first two different sticks")
		var left = Storage.contents(e)[0]
		t.check(left != null and Bundles.kinds(left) == {"oak/seasoned": 2},
			"partial pickup leaves exactly the two remaining oak sticks in the store")
		var unchanged := e.duplicate(true)
		var no_room := a.request_take_up(pid, at)
		t.check(not no_room.get("ok", true) and e == unchanged and not a.players[pid].has("open_store"),
			"retrying with no room does not mutate the store or secretly open it")
		bar.fill(null)
		r = a.request_take_up(pid, at)
		t.check(r.get("ok", false) and a.entities.get_entity(id).is_empty() and a.count_item(pid, "stick") == 2
			and a.count_item(pid, "birch_bark" if pit else "storage_basket") == 1,
			"after making room the remaining sticks and container or lining are recovered")
		a.entities.remove(id)

	# A lined pit can't disappear unless the player actually gets its lining.
	_fill_bar(bar)
	var pit_id := _recovery_store(a, pos, "", true, [])
	var pit_at := {"kind": "entity", "id": pit_id}
	var pit_before := a.entities.get_entity(pit_id).duplicate(true)
	var refused := a.request_take_up(pid, pit_at)
	t.check(not refused.get("ok", true) and a.entities.get_entity(pit_id) == pit_before
		and not a.players[pid].has("open_store"), "full-inventory hold E leaves the empty lined pit intact and closed")
	a.request_interact(pid, pit_at)
	refused = a.request_store_take_up(pid)
	t.check(not refused.get("ok", true) and a.entities.get_entity(pit_id) == pit_before
		and Storage.open_id(a, pid) == pit_id, "full-inventory panel pickup leaves the empty lined pit intact and open")
	bar[0] = null
	var r2 := a.request_store_take_up(pid)
	t.check(r2.get("ok", false) and a.entities.get_entity(pit_id).is_empty()
		and a.count_item(pid, "birch_bark") == 1 and Storage.open_id(a, pid) == -1,
		"panel pickup returns the pit lining once room is made and closes the panel")
	a.entities.remove(pit_id)

	# Empty storage which doesn't fit must not change the panel context;
	# even a successful world pickup must not close a different store.
	_fill_bar(bar)
	var open_id := _recovery_store(a, pos + Vector3(1, 0, 0), "storage_basket", false, [])
	var take_id := _recovery_store(a, pos, "storage_basket", false, [])
	var take_at := {"kind": "entity", "id": take_id}
	refused = a.request_take_up(pid, take_at)
	t.check(not refused.get("ok", true) and not a.entities.get_entity(take_id).is_empty()
		and not a.players[pid].has("open_store"), "failed container pickup cannot open a hidden storage inventory")
	a.request_interact(pid, {"kind": "entity", "id": open_id})
	refused = a.request_take_up(pid, take_at)
	t.check(not refused.get("ok", true) and Storage.open_id(a, pid) == open_id,
		"failed world pickup preserves a different open storage inventory")
	bar[0] = null
	r2 = a.request_take_up(pid, take_at)
	t.check(r2.get("ok", false) and a.entities.get_entity(take_id).is_empty() and Storage.open_id(a, pid) == open_id,
		"successful world pickup preserves a different open storage inventory")
	a.request_store_close(pid)
	a.entities.remove(take_id)
	a.entities.remove(open_id)

	# Both hauler types carry a log and its rope outside of the slot grid.
	# Another player's panel must not be able to pick up a hitched hauler.
	for item in ["travois", "plank_sledge"]:
		bar.fill(null)
		var hid := _recovery_store(a, pos, item, false, [])
		var at := {"kind": "entity", "id": hid}
		var h := a.entities.get_entity(hid)
		a.request_interact(pid, at)
		var hitch := a.request_hitch(pid)
		t.check(hitch.get("action") == "hitch", "recovery fixture hitches the %s" % item)
		a.request_interact(other, at)
		var block := a.request_store_take_up(other)
		t.check(not block.get("ok", true) and block.get("reason", "").contains("Unhitch")
			and not a.entities.get_entity(hid).is_empty() and Haulers.hitched_to(a, pid) == h
			and a.count_item(other, item) == 0, "another player cannot pick up a hitched %s through its panel" % item)
		if a.entities.get_entity(hid).is_empty():
			Haulers.unhitch(a, pid)
			a.inventory(other)["hotbar"].fill(null)
			continue
		block = a.request_take_up(pid, at)
		t.check(not TakeUp.holds(h) and not block.get("ok", true) and block.get("reason", "").contains("Unhitch"),
			"hold E refuses a hitched %s with actionable feedback" % item)
		a.request_hitch(pid)
		# The saved form of a rope-lashed log, as written by Haulers.lash.
		var rope := Quality.make_stack("rope")
		h["log"] = {"species": "oak", "condition": "green", "length": 2.0, "radius": 0.2,
			"rope": rope.duplicate(true)}
		var log_before: Dictionary = h["log"].duplicate(true)
		block = a.request_take_up(pid, at)
		t.check(not TakeUp.holds(h) and not block.get("ok", true) and block.get("reason", "").contains("Cut")
			and not a.entities.get_entity(hid).is_empty() and h.get("log") == log_before,
			"hold E refuses a lashed %s without losing its log or rope" % item)
		a.request_interact(pid, at)
		block = a.request_store_take_up(pid)
		t.check(not block.get("ok", true) and block.get("reason", "").contains("Cut")
			and not a.entities.get_entity(hid).is_empty() and h.get("log") == log_before,
			"panel pickup also preserves the lashed log and rope")
		if not a.entities.get_entity(hid).is_empty():
			var cut := a.request_cut_loose(pid)
			var lid := int(cut.get("id", -1))
			var log_back := a.entities.get_entity(lid)
			t.check(cut.get("action") == "unlash" and not h.has("log") and log_back.get("species") == "oak"
				and log_back.get("length") == 2.0 and a.count_item(pid, "rope") == 1,
				"Cut loose recovers the original log and rope")
			r2 = a.request_take_up(pid, at)
			t.check(r2.get("ok", false) and a.entities.get_entity(hid).is_empty() and a.count_item(pid, item) == 1,
				"the unhitched, unlashed %s can be recovered normally" % item)
			a.entities.remove(lid)
		a.entities.remove(hid)
		a.request_store_close(pid)
		a.request_store_close(other)
	a.players.erase(pid)
	a.players.erase(other)


static func _fill_bar(bar: Array) -> void:
	for i in bar.size():
		bar[i] = Quality.make_stack("stick", Inventory.stack_limit("stick"), [{"material": "hazel", "condition": "seasoned"}])


static func _recovery_store(a: GameAuthority, pos: Vector3, item: String, pit: bool, filled: Array) -> int:
	var ent := {"type": "storage", "pos": pos}
	if pit:
		ent["pit"] = "birch_bark"
		var slots := filled.duplicate()
		slots.resize(12)
		ent["contents"] = slots
	else:
		var st := Quality.make_stack(item)
		var slots := filled.duplicate()
		slots.resize(Storage.grid(item).x * Storage.grid(item).y)
		st["contents"] = slots
		ent["item"] = st
	return a.entities.add(ent, true)
