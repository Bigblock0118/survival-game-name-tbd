extends RefCounted
## Refusal checks for snuffing and removing map signs.


static func run(t) -> void:
	print("-- Authority refusal edges")
	var a: GameAuthority = t.authority
	t._clear_inv()

	a.give_stack(1, Quality.make_stack("bark_torch"))
	t._select("bark_torch")
	var st = Inventory.held(a.inventory(1))
	var before: Dictionary = st.duplicate(true)
	var r := a.request_snuff(1)
	t.check(not r.get("ok", true) and Inventory.held(a.inventory(1)) == before,
		"snuffing with an unlit torch is refused without changing the torch")

	var placed_torch := Quality.make_stack("bark_torch")
	placed_torch["lit"] = true
	placed_torch["burn_h"] = 2.0
	var pid := a.entities.add({"type": "light", "pos": Vector3(1000, 100, 1000), "stack": placed_torch}, true)
	var placed_before: Dictionary = (a.entities.get_entity(pid)["stack"] as Dictionary).duplicate(true)
	t._clear_inv()
	r = a.request_snuff(1)
	t.check(not r.get("ok", true) and (a.entities.get_entity(pid)["stack"] as Dictionary) == placed_before,
		"snuffing a lit light out of reach is refused and leaves it lit")
	a.entities.remove(pid)

	t._clear_inv()
	a.give_stack(1, Quality.make_stack("map_bark"))
	a.give_stack(1, Quality.make_stack("chert_flake"))
	t._select("map_bark")
	var inv := a.inventory(1)
	var addr := Inventory.selected_addr(inv)
	var pt: Dictionary = t._mark_map()
	t.check(pt.get("action", "") == "map_update", "the refusal step has a marked map")
	r = a.request_map_sign(1, addr, -1, 0.0, 0.0, "camp", "One")
	var signs_before: Array = (Maps.current_page(Inventory.get_slot(inv, addr)).get("signs", []) as Array).duplicate(true)
	r = a.request_map_unsign(1, addr, 999)
	t.check(not r.get("ok", true) and (Maps.current_page(Inventory.get_slot(inv, addr)).get("signs", []) as Array) == signs_before,
		"removing a missing map sign is refused and keeps the existing signs")

	t._clear_inv()
	r = a.request_map_unsign(1, Inventory.MAP_SLOT, 0)
	t.check(not r.get("ok", true),
		"removing a map sign without a map held is refused")
