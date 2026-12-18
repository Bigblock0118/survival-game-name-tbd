extends RefCounted
## Smoke checks for the clothes rack and the tool rack (asked for by Block,
## 2026-12-18; free-standing pole frames, Block's choice): both are made from
## stakes, poles and cordage, set down as placed storage facing the player,
## take only their own kinds of item (by right-click, slot move or
## shift-click), show what is on them (RackModels), and wet fur hung on the
## clothes rack dries. Kept in their own file; run from smoke_test.gd with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- clothes rack and tool rack")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the rack tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	a.inventory(1)["back"][0] = null
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.5))

	# Data: both racks are placed storage with an accepts block.
	for id in ["clothes_rack", "tool_rack"]:
		t.check(Storage.is_placeable(id) and not Storage.carry_full(id) and not Storage.accepts_cfg(id).is_empty(),
			"the %s is placed storage that takes only its own kinds of item" % id)
	t.check(Storage.refuse_item(Storage.accepts_cfg("clothes_rack"), "fur_cloak") == "" and Storage.refuse_item(Storage.accepts_cfg("clothes_rack"), "leather_belt") == ""
		and Storage.refuse_item(Storage.accepts_cfg("clothes_rack"), "stone_knife") != "", "clothing hangs on the clothes rack; a knife doesn't")
	t.check(Storage.refuse_item(Storage.accepts_cfg("tool_rack"), "wooden_spear") == "" and Storage.refuse_item(Storage.accepts_cfg("tool_rack"), "arrow") == ""
		and Storage.refuse_item(Storage.accepts_cfg("tool_rack"), "fish_raw") != "" and Storage.refuse_item(Storage.accepts_cfg("tool_rack"), "fur_mitts") != "",
		"tools, weapons and arrows go on the tool rack; food and clothes don't")

	# Crafting both from stakes, poles, sticks and cordage.
	a.give_stack(1, Quality.make_stack("stake", 2))
	a.give_stack(1, Quality.make_stack("pole", 1))
	a.give_stack(1, Quality.make_stack("cordage", 2))
	var r: Dictionary = t._work_with(t._lay_and_choose("stake", "clothes_rack", site), {})
	t.check(r.get("completed", false) and a.count_item(1, "clothes_rack") == 1 and a.count_item(1, "stake") == 0 and a.count_item(1, "pole") == 0
		and a.count_item(1, "cordage") == 0, "two stakes, a pole and two cordage lash into a clothes rack (%s)" % r.get("reason", ""))
	a.give_stack(1, Quality.make_stack("stake", 2))
	a.give_stack(1, Quality.make_stack("pole", 2))
	a.give_stack(1, Quality.make_stack("stick", 6))
	a.give_stack(1, Quality.make_stack("cordage", 3))
	r = t._work_with(t._lay_and_choose("stake", "tool_rack", site), {})
	t.check(r.get("completed", false) and a.count_item(1, "tool_rack") == 1 and a.count_item(1, "stick") == 0 and a.count_item(1, "pole") == 0,
		"two stakes, two poles, six sticks and three cordage make a pegged tool rack (%s)" % r.get("reason", ""))

	# Set the clothes rack down: it faces whoever set it up.
	var top: Dictionary = t._top_target(site)
	t.check(RightClick.sends(a, 1, "clothes_rack", top), "right-clicking a rack at the ground reaches the authority")
	t._select("clothes_rack")
	r = a.request_place(1, "", top)
	var cid: int = r.get("id", -1)
	var ce := ents.get_entity(cid)
	t.check(r.get("action", "") == "set_down_storage" and Storage.rack_of(ce) == "clothes", "the clothes rack is set up as storage (%s)" % r.get("reason", ""))
	if ce.is_empty():
		a.players[1]["pos"] = saved_pos
		a.survival_frozen = false
		return
	var to_player: Vector3 = (a.players[1]["pos"] as Vector3) - (ce["pos"] as Vector3)
	var front := Vector3(sin(float(ce.get("yaw", 0.0))), 0, cos(float(ce.get("yaw", 0.0))))
	t.check(front.dot(Vector3(to_player.x, 0, to_player.z).normalized()) > 0.95, "the rack's open side faces the player who set it up")
	var box := EntityManager.aabb_of(ce)
	t.check(box.size.y > 1.2 and maxf(box.size.x, box.size.z) > 1.4, "the rack is aimed at across its whole frame, not a small box")

	# Right-click: clothing goes on, a tool is refused with the reason.
	var at := {"kind": "entity", "id": cid}
	var cloak := Quality.make_stack("fur_cloak")
	cloak["wet"] = 80.0
	a.give_stack(1, cloak)
	t._select("fur_cloak")
	r = a.request_place(1, "", at)
	t.check(r.get("action", "") == "store" and a.count_item(1, "fur_cloak") == 0, "right-click hangs a fur cloak on the clothes rack (%s)" % r.get("reason", ""))
	a.give_stack(1, Quality.make_stack("stone_knife"))
	t._select("stone_knife")
	r = a.request_place(1, "", at)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("clothing") and a.count_item(1, "stone_knife") == 1,
		"a knife right-clicked onto the clothes rack is refused, saying only clothing hangs there (%s)" % r.get("reason", ""))

	# Slot moves and shift-click with the rack open follow the same rule.
	a.request_interact(1, at)
	t.check(Storage.open_id(a, 1) == cid, "E opens the clothes rack")
	var knife_addr := ""
	for addr in Inventory.addresses(a.inventory(1)):
		var st = Inventory.get_slot(a.inventory(1), addr)
		if st != null and st["item"] == "stone_knife":
			knife_addr = addr
	var why := Inventory.move(Storage.view(a, 1), knife_addr, "store:3")
	t.check(why.contains("clothing"), "a knife can't be dragged into the clothes rack's slots (%s)" % why)
	why = Inventory.quick_move(Storage.view(a, 1), knife_addr)
	t.check(why != "" and a.count_item(1, "stone_knife") == 1, "shift-clicking a knife doesn't put it on the clothes rack")
	a.give_stack(1, Quality.make_stack("leather_leggings"))
	var leg_addr := ""
	for addr in Inventory.addresses(a.inventory(1)):
		var st = Inventory.get_slot(a.inventory(1), addr)
		if st != null and st["item"] == "leather_leggings":
			leg_addr = addr
	why = Inventory.quick_move(Storage.view(a, 1), leg_addr)
	t.check(why == "" and Storage.used(ents.get_entity(cid)) == 2, "shift-clicking leggings hangs them on the open clothes rack (%s)" % why)
	Storage.close(a, 1)

	# It shows what hangs on it.
	var model := RackModels.build(ents.get_entity(cid))
	var hung := 0
	for c in model.get_children():
		if str(c.name).begins_with("hung_"):
			hung += 1
	t.check(hung == 2, "the clothes rack draws both garments hanging on it (%d)" % hung)
	model.free()

	# Wet fur hung there dries.
	var e2 := ents.get_entity(cid)
	Storage.step(a, e2, 3.0, a.clock.hours)
	var wet := 0.0
	for st in Storage.contents(e2):
		if st != null and st["item"] == "fur_cloak":
			wet = float(st.get("wet", 0.0))
	t.check(wet < 80.0, "a wet fur cloak dries hanging on the clothes rack (wet %.0f)" % wet)

	# Belt pouches and empty worn baskets hang there too; a full basket and the pack frame don't (Block, question 490).
	# Worked from a bare inventory (baskets can't sit in a worn basket), put back afterwards.
	var inv0 := a.inventory(1)
	var saved := inv0.duplicate(true)
	inv0["back"][0] = null
	t._clear_inv()
	for item in ["leather_pouch", "grass_basket"]:
		t._clear_inv()
		a.give_stack(1, Quality.make_stack(item))
		if a.inventory(1)["back"][0] != null:   # a basket goes onto your back first: take it in hand
			Inventory.move(a.inventory(1), "back:0", "hotbar:0")
		t._select(item)
		r = a.request_place(1, "", at)
		t.check(r.get("action", "") == "store" and a.count_item(1, item) == 0, "right-click hangs a %s on the clothes rack (%s)" % [item, r.get("reason", "")])
	var full_basket := Quality.make_stack("bark_basket")
	var stuff: Array = []
	stuff.resize(6)
	stuff[0] = Quality.make_stack("stick", 2)
	full_basket["contents"] = stuff
	t._clear_inv()
	a.give_stack(1, full_basket)
	if a.inventory(1)["back"][0] != null:
		Inventory.move(a.inventory(1), "back:0", "hotbar:0")
	t._select("bark_basket")
	r = a.request_place(1, "", at)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).begins_with("Empty") and a.count_item(1, "bark_basket") == 1, "a basket with something in it isn't hung on the clothes rack (%s)" % r.get("reason", ""))
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("pack_frame"))
	if a.inventory(1)["back"][0] != null:
		Inventory.move(a.inventory(1), "back:0", "hotbar:0")
	t._select("pack_frame")
	r = a.request_place(1, "", at)
	t.check(not r.get("ok", false) and a.count_item(1, "pack_frame") == 1, "the pack frame doesn't go on the clothes rack (%s)" % r.get("reason", ""))
	model = RackModels.build(ents.get_entity(cid))
	hung = 0
	for c in model.get_children():
		if str(c.name).begins_with("hung_"):
			hung += 1
	t.check(hung == 4 and RackModels.hang_slot("leather_pouch") == "pouch" and RackModels.hang_slot("grass_basket") == "back",
		"the clothes rack draws the pouch and basket beside the garments (%d)" % hung)
	model.free()
	for k in saved:
		inv0[k] = saved[k]

	# The tool rack: tools and arrows go on and show; clothes don't.
	var spot := site + Vector3i(2, 0, 0)
	var top2: Dictionary = t._top_target(spot)
	t._select("tool_rack")
	r = a.request_place(1, "", top2)
	var tid: int = r.get("id", -1)
	var te := ents.get_entity(tid)
	t.check(Storage.rack_of(te) == "tools", "the tool rack is set up as storage (%s)" % r.get("reason", ""))
	if not te.is_empty():
		var at2 := {"kind": "entity", "id": tid}
		for item in ["wooden_spear", "stone_knife", "chert_flake"]:
			if a.count_item(1, item) == 0:
				a.give_stack(1, Quality.make_stack(item))
			t._select(item)
			r = a.request_place(1, "", at2)
			t.check(r.get("action", "") == "store", "right-click puts a %s on the tool rack (%s)" % [item, r.get("reason", "")])
		a.give(1, "arrow", 5)
		t._select("arrow")
		r = a.request_place(1, "", at2)
		t.check(r.get("action", "") == "store" and a.count_item(1, "arrow") == 0, "a bundle of arrows stands in the tool rack")
		a.give_stack(1, Quality.make_stack("fur_mitts"))
		t._select("fur_mitts")
		r = a.request_place(1, "", at2)
		t.check(not r.get("ok", false) and a.count_item(1, "fur_mitts") == 1, "mitts don't go on the tool rack")
		var tm := RackModels.build(ents.get_entity(tid))
		var shown := 0
		for c in tm.get_children():
			if str(c.name).begins_with("hung_"):
				shown += 1
		t.check(shown == 4, "the tool rack draws the spear, knife, flake and arrows on it (%d)" % shown)
		var b := RackModels.bounds(tm)
		t.check(b.position.y > -0.2 and b.end.y < 3.0, "tools on the rack stand on the ground, not through it (%.2f to %.2f)" % [b.position.y, b.end.y])
		tm.free()
		# Picking up a full rack is refused; emptied, it comes back.
		a.request_interact(1, at2)
		r = a.request_store_take_up(1)
		t.check(not r.get("ok", false), "a full tool rack has to be emptied before it is picked up")
		Storage.close(a, 1)
		ents.remove(tid)
	ents.remove(cid)
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
