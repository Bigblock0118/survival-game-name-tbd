extends RefCounted

const ITEM := "copper_bead_necklace"


static func run(t: SceneTree) -> void:
	var a: GameAuthority = t.authority
	var saved: Dictionary = a.inventory(1).duplicate(true)
	var pos: Vector3 = a.players[1]["pos"]
	var frozen := a.survival_frozen
	a.survival_frozen = true
	var site: Vector3i = t._find_flat_site()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	t._clear_inv()
	a.give(1, "cordage", 1)
	a.give(1, "copper_bead", 3)
	var work: int = t._lay_and_choose("cordage", ITEM, site)
	var made: Dictionary = t._work_with(work, {"": ToolDefs.HAND})
	t.check(made.get("completed", false) and a.count_item(1, ITEM) == 1, "thread three copper beads")
	var inv := a.inventory(1)
	var addr: String = t._addr_of(ITEM)
	var slot := Inventory.worn_addr(ITEM)
	var before := Inventory.worn_stacks(inv)
	t.check(addr != "", "the necklace is in the inventory")
	if addr != "":
		t.check(a.request_move(1, addr, slot).get("ok", false) and Inventory.worn_ids(inv).get("neck") == ITEM, "wear the necklace")
		var after := Inventory.worn_stacks(inv)
		t.check(Clothing.comfort_shift(before, 0) == Clothing.comfort_shift(after, 0) and Clothing.comfort_shift(before, 100) == Clothing.comfort_shift(after, 100) and Clothing.mobility(before) == Clothing.mobility(after), "no warmth or mobility change")
		t.check(not Clothing.is_clothing(ITEM) and not GameData.item(ITEM).has("sting_guard"), "no protection")
		var model := PlayerModel.build(Inventory.worn_ids(inv))
		t.check(model.find_child("CopperBead", true, false) != null, "beads drawn on the torso")
		model.free()
		t.check(a.request_move(1, slot, addr).get("ok", false) and Inventory.get_slot(inv, slot) == null, "take necklace off")
		t.check(not a.request_move(1, slot, addr).get("ok", false) and a.count_item(1, ITEM) == 1 and a.count_item(1, "cordage") == 0 and a.count_item(1, "copper_bead") == 0, "no extra necklace or loose ingredients")
	a.players[1]["inv"] = saved
	a.players[1]["pos"] = pos
	a.survival_frozen = frozen
