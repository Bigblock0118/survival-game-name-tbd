extends RefCounted
## Smoke checks for the map slot (asked for by Block, 2026-12-22): "minimap
## capable maps should go in a designated map slot instead of the off hand and
## will stay with you when you die". A birch bark or wooden slab map in
## "map:0" is the minimap with both hands free, picked-up maps go there first,
## it stays with you through death (a slab still loses its death_q_loss,
## Block's question 2140 answer), and the map in it marks where you fell and
## the camp you make. Old saves get the slot on load. Kept in its own file;
## run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- map slot: minimap maps in their own slot, kept on death")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the map slot tests")
	var saved_p: Dictionary = a.players[1].duplicate(true)
	a.survival_frozen = true
	t._clear_inv()
	var inv := a.inventory(1)
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(me)

	# --- the slot itself
	t.check(Inventory.create().has("map") and Inventory.valid_address(inv, Inventory.MAP_SLOT) and not Inventory.addresses(inv).has(Inventory.MAP_SLOT),
		"every inventory has a map slot, kept out of crafting's areas")
	t.check(Inventory.refuse(inv, Inventory.MAP_SLOT, Quality.make_stack("map_stone")).contains("minimap")
		and Inventory.refuse(inv, Inventory.MAP_SLOT, Quality.make_stack("chert_flake")) != ""
		and Inventory.refuse(inv, Inventory.MAP_SLOT, Quality.make_stack("map_slab")) == "",
		"only a map that works as a minimap goes in the map slot (bark or slab, not stone or a flake)")
	t.check(Inventory.refuse(inv, Hands.OFFHAND, Quality.make_stack("map_bark")).contains("map slot"),
		"a minimap map no longer goes in the off-hand: it is pointed to the map slot")

	# --- picking one up puts it in the slot; it is the minimap with both hands free
	var w0 := Inventory.weight(inv)
	a.give_stack(1, Quality.make_stack("map_bark"))
	t.check(inv["map"][0] != null and str(inv["map"][0]["item"]) == "map_bark", "a bark map you pick up or make goes in the empty map slot first")
	t.check(Inventory.weight(inv) > w0, "the map slot still weighs")
	a.give_stack(1, Quality.make_stack("map_slab"))
	t.check(str(inv["map"][0]["item"]) == "map_bark" and t._addr_of("map_slab").begins_with("hotbar"), "with the slot taken, a second map goes on the hotbar")
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	var v := Maps.minimap_view(a, 1)
	t.check(not v.is_empty() and bool(v["live"]) and int(v.get("known", 0)) > 10 and str(v["addr"]) == Inventory.MAP_SLOT,
		"in the map slot it marks itself as you walk and shows as the minimap (%d squares)" % int(v.get("known", 0)))
	for i in Inventory.hotbar_size(inv):
		if inv["hotbar"][i] == null:
			a.request_select(1, i)
			break
	t.check(Inventory.held(inv) == null and Maps.viewed_addr(inv) == Inventory.MAP_SLOT, "M reads the map in the map slot when no map is in hand")
	a.give_stack(1, Quality.make_stack("digging_stick_basic"))
	t.check(Hands.busy_reason(a, 1, "digging_stick_basic", "digging") == "", "a map in the map slot leaves both hands free for two-handed work")
	# F with a minimap map in hand swaps it into the slot.
	t._select("map_slab")
	var r: Dictionary = a.request_offhand_swap(1)
	t.check(r.get("action", "") == "map_slot" and str(inv["map"][0]["item"]) == "map_slab" and str(Inventory.held(inv)["item"]) == "map_bark" and inv["offhand"][0] == null,
		"F with the slab in hand swaps it into the map slot and the bark map back into the hand")
	r = a.request_move(1, Inventory.selected_addr(inv), Hands.OFFHAND)
	t.check(not r.get("ok", true) and inv["offhand"][0] == null, "dragging a minimap map to the off-hand is refused (%s)" % r.get("reason", ""))
	r = a.request_quick_move(1, Inventory.MAP_SLOT)
	t.check(r.get("ok", false) and inv["map"][0] == null and t._addr_of("map_slab").begins_with("hotbar"), "shift-click takes the map out of the slot")
	r = a.request_quick_move(1, t._addr_of("map_bark"))
	t.check(r.get("ok", false) and inv["map"][0] != null and str(inv["map"][0]["item"]) == "map_bark", "shift-click on a minimap map puts it in the empty map slot")
	t.check(ReplicaAuthority.args_ok("request_move", [Inventory.MAP_SLOT, "hotbar:0", -1, Storage.move_selection(a, 1, Inventory.MAP_SLOT, "hotbar:0")]) and ReplicaAuthority.args_ok("request_quick_move", [Inventory.MAP_SLOT, Storage.move_selection(a, 1, Inventory.MAP_SLOT)]),
		"co-op clients move maps in and out of the slot through the forwarded moves")

	# --- signs and touch-ups work on the map in the slot
	var bark: Dictionary = inv["map"][0]
	a.give_stack(1, Quality.make_stack("chert_flake"))
	r = a.request_map_sign(1, Inventory.MAP_SLOT, -1, me.x + 4.0, me.z, "water", "Spring")
	t.check(r.get("ok", false) and (Maps.current_page(bark)["signs"] as Array).size() == 1, "a sign can be marked on the map in the slot")
	bark["q_made"] = 60.0
	bark["q"] = 40.0
	bark["worn_h"] = a.clock.hours
	a.players[1].erase("map_work")
	r = {}
	for i in 10:
		t.tick(1000)
		r = a.request_map_touch(1)
		if not r.get("ok", false) or r.get("action", "") == "map_touch":
			break
	t.check(r.get("action", "") == "map_touch" and float(bark["q"]) > 59.0, "Shift+R touches up the worn map in the slot with no map in hand (%s)" % r.get("reason", ""))

	# --- auto signs: where you fell, your camp
	t.check(Maps.mark_auto(a, 1, "camp", me + Vector3(2, 0, 2)) and Maps.mark_auto(a, 1, "camp", me + Vector3(3, 0, 3)), "making camp marks the camp on the map in the slot")
	var camps := 0
	for sg in Maps.current_page(bark)["signs"]:
		if str(sg.get("auto", "")) == "camp":
			camps += 1
	t.check(camps == 1, "a new camp mark replaces the old one")
	t.check(Maps._live_signs(a, bark, Maps.current_page(bark)["signs"]) == 1, "marks the map makes itself don't count against the page's sign cap")
	t.check(MapSigns.has("fell") and MapSigns.auto_only("fell") and not MapSigns.auto_only("camp"), "the fell sign is one only the map marks itself")

	# --- death: the map slot stays with you; a slab still loses quality (question 2140)
	t._clear_inv()
	inv = a.inventory(1)
	var slab := Quality.make_stack("map_slab")
	slab["q"] = 60.0
	a.give_stack(1, slab)
	a.give_stack(1, Quality.make_stack("chert_flake"))
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	var fell_at := me + Vector3(6, 0, 0)
	t._stand(fell_at)
	PlayerSurvival.die(a, 1, "thirst")
	inv = a.inventory(1)
	var kept = inv["map"][0]
	var loss := float(Maps.tier_cfg("map_slab")["death_q_loss"])
	t.check(kept != null and str(kept["item"]) == "map_slab" and t._addr_of("chert_flake") == "",
		"after death the map in the map slot is still yours, while what you carried dropped")
	t.check(kept != null and is_equal_approx(Maps.made_q(kept), 60.0 - loss) and bool(Maps.settings().get("slot_death_loss", false)),
		"the kept slab still loses %d quality for dying (Block, question 2140)" % int(loss))
	var fell := {}
	if kept != null:
		for sg in Maps.current_page(kept)["signs"]:
			if str(sg.get("auto", "")) == "fell":
				fell = sg
	t.check(not fell.is_empty() and absf(float(fell["x"]) - fell_at.x) < 0.01 and str(fell["icon"]) == "fell",
		"the kept map marks where you fell, so you can find your things")
	t.check(not Maps.minimap_view(a, 1).is_empty(), "and it is still your minimap when you wake")

	# --- an old save: no map slot, a minimap map in the off-hand
	var old := Inventory.create()
	old.erase("map")
	old["offhand"][0] = Quality.make_stack("map_bark")
	t.check(Inventory.ensure_areas(old) and old["map"][0] != null and old["offhand"][0] == null and not Inventory.ensure_areas(old),
		"a save from before the map slot gets the slot on load, with its off-hand bark map moved into it")
	var d := a.to_save()
	var dinv: Dictionary = d["players"][1]["inv"]
	dinv["offhand"][0] = dinv["map"][0]   # as an old save held it
	dinv.erase("map")
	a.from_save(d)
	t.check(a.inventory(1).has("map") and a.inventory(1)["map"][0] != null and str(a.inventory(1)["map"][0]["item"]) == "map_slab" and a.inventory(1)["offhand"][0] == null,
		"loading an old save fills the map slot in, with the slab from the off-hand")

	# --- an old bark map at the first camp, marked when first carried
	a.players[1] = saved_p.duplicate(true)
	t._clear_inv()
	inv = a.inventory(1)
	var sites := Camps.sites_of(t.world)
	var first: Dictionary = sites[0] if not sites.is_empty() else {}
	var found_e := {}
	if not first.is_empty():
		for e in a.entities.within_xz(first["pos"], 6.0, ["item"]):
			if str(e.get("item", "")) == "map_bark" and e.has("found"):
				found_e = e
	t.check(not found_e.is_empty() and float(found_e["q"]) < float(Quality.make_stack("map_bark")["q"]),
		"the first abandoned camp has an old, worn bark map lying by the fire")
	var old_map := Quality.make_stack("map_bark")
	var camp_at := me + Vector3(10, 0, 5)
	old_map["found"] = {"x": camp_at.x, "z": camp_at.z, "name": "Old camp"}
	a.give_stack(1, old_map)
	var got = inv["map"][0]
	var named := false
	if got != null:
		for sg in Maps.current_page(got).get("signs", []):
			if str(sg["name"]) == "Old camp" and str(sg["icon"]) == "camp":
				named = true
	t.check(got != null and not got.has("found") and bool(Maps.current_page(got)["anchored"]) and named
		and not (Maps.current_page(got)["seen"] as Dictionary).has("1"),
		"picked up, the old map is already marked round the camp with a camp sign, and goes in the map slot")

	# --- the first-map hint
	var done := {"fire": true}
	var have := {"birch_bark": 1, "chert_flake": 1}
	t.check(str(ProgressHints.map_hint({"have": have}, done)[0]) == "map_first" and ProgressHints.map_hint({"have": have}, {}).is_empty()
		and ProgressHints.map_hint({"have": {"birch_bark": 1, "chert_flake": 1, "map_bark": 1}}, done).is_empty(),
		"after the first fire, carrying birch bark and a flake but no map, a hint says a bark map can be made")

	# --- the map at the hip (Block, question 2145)
	var hip_inv := Inventory.create()
	t.check(PlayerModel.hip_map_id(hip_inv) == "" and PlayerModel.hip_map_id({}) == "", "with the map slot empty (or no slot), nothing hangs at the hip")
	hip_inv["map"][0] = Quality.make_stack("map_slab")
	t.check(PlayerModel.hip_map_id(hip_inv) == "map_slab", "the map slot's map is what hangs at the hip")
	var bare := PlayerModel.build(Inventory.worn_ids(hip_inv))
	var hung := PlayerModel.build({"map": "map_bark"})
	var hm: Node3D = hung.get_node_or_null("hips/hip_map")
	t.check(bare.get_node_or_null("hips/hip_map") == null and hm != null and hm.get_node_or_null("map") != null and hm.get_node_or_null("cord") != null
		and hm.position.x < -0.2, "a map in the map slot hangs on a cord at the right hip of the body")
	bare.free()
	hung.free()
	var ev := EquipmentView.new()
	ev.build(func(addr: String, hint: String) -> ItemSlot:
		return ItemSlot.new().setup(addr, true, hint))
	ev.refresh(hip_inv, "male")
	t.check(ev.model() != null and ev.model().get_node_or_null("hips/hip_map/map") != null, "the Tab view's body shows the map at the hip")
	ev.free()

	a.players[1] = saved_p
	t._clear_inv()
	t._stand(me)
