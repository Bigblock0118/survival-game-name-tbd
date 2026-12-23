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
