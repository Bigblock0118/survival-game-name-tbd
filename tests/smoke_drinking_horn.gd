extends RefCounted
## The drinking horn uses the same craft, liquid and inventory paths as other carriers.


static func run(t) -> void:
	var site: Vector3i = t._find_flat_site(340, 160)
	t.check(site != Vector3i(-1, -1, -1), "found ground to craft a drinking horn")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var original_pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	a.give(1, "aurochs_horn", 1)
	var id: int = t._lay_and_choose("aurochs_horn", "drinking_horn", site)
	t._hold_last("chert_flake")
	var result: Dictionary = t._work_until_done(id)
	t.check(result.get("completed", false) and a.count_item(1, "aurochs_horn") == 0
		and a.count_item(1, "drinking_horn") == 1, "one raw horn makes one drinking horn")
	t.check(BlockTextures.icon("drinking_horn") != null and VoxelItems.has_model("drinking_horn"),
		"the drinking horn has an icon and a held and dropped model")
	if a.count_item(1, "drinking_horn") != 1:
		t._clear_inv()
		t._stand(original_pos)
		return

	t._select("drinking_horn")
	var inv := a.inventory(1)
	var horn: Dictionary = Inventory.held(inv)
	var cap := WaterContainers.capacity("drinking_horn")
	var column: Vector3i = t._find_water_column()
	var water := Vector3i(column.x * 2, column.y * 2 + 1, column.z * 2)
	var feet_y := a.world.ground_height_at(column.x + 0.5, column.z + 0.5, column.y + 3.0)
	t._stand(Vector3(column.x + 0.5, feet_y, column.z + 0.5))
	var target := {"kind": "water", "micro": water, "position": GameAuthority.micro_center(water)}
	result = a.request_place(1, "", target)
	t.check(result.get("action", "") == "fill" and cap < 1.0
		and is_equal_approx(Liquids.amount(horn), cap),
		"right-clicking water fills the horn to its capacity")
	t.check(not a.request_place(1, "", target).get("ok", true), "a full horn cannot take more water")

	var vitals := a.vitals(1)
	var old_water: float = vitals["water"]
	vitals["water"] = 40.0
	result = a.request_place(1, "", {"kind": ""})
	t.check(result.get("ok", false) and Liquids.amount(horn) < cap and float(vitals["water"]) > 40.0,
		"right-clicking away from water takes a sip")
	vitals["water"] = old_water
	var before := Liquids.amount(horn)
	t.check(Sealing.leak(horn, 1.0) and Liquids.amount(horn) < before, "an unsealed horn leaks")
	a.give(1, "spruce_pitch", 1)
	t._select("spruce_pitch")
	result = a.request_place(1, "", {"kind": ""})
	t.check(result.get("action", "") == "seal" and a.count_item(1, "spruce_pitch") == 0
		and not Sealing.leak(horn, 1.0) and not Souring.closed(horn),
		"pitch seals the tip and leaves the mouth open")

	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	t._stand(at)
	result = a.request_drop(1, t._addr_of("drinking_horn"), 1, at)
	var drop_id: int = result.get("id", -1)
	t.check(result.get("ok", false) and a.count_item(1, "drinking_horn") == 0,
		"dropping the horn removes it from the inventory")
	result = a.request_interact(1, {"kind": "entity", "id": drop_id})
	t.check(result.get("ok", false) and a.count_item(1, "drinking_horn") == 1,
		"picking up the dropped horn returns exactly one")
	t._clear_inv()
	t._stand(original_pos)
