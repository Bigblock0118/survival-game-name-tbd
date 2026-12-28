extends RefCounted
## Metal things lying on the ground keep their own metal's colour (Block,
## 2026-12-28, on a card after the bars): a bronze or iron sheet, nails,
## rivets, wire, pot or pair of hinge straps has no cell left in copper's.


static func run(t) -> void:
	print("-- Metal things on the ground: their metal's colour")
	for item in ["copper_sheet", "copper_nails", "copper_rivets", "copper_wire", "copper_pot", "copper_hinge_straps"]:
		var copper := _colours(item, "copper")
		for metal in ["bronze", "wrought_iron"]:
			var other := _colours(item, metal)
			var same := 0
			for i in mini(copper.size(), other.size()):
				if copper[i].is_equal_approx(other[i]):
					same += 1
			t.check(copper.size() > 0 and other.size() == copper.size() and same == 0,
				"%s in %s has no cell left in copper's colour (%d of %d)" % [item, metal, same, copper.size()])


## The vertex colours of the item's ground model in that metal.
static func _colours(item: String, metal: String) -> PackedColorArray:
	var st := Quality.make_stack(item, 1, [{"material": metal, "condition": "work_hardened", "q": 60.0}])
	var m := VoxelItems.mesh(GroundLook.variant(ItemDefs.look_id(st), 1))
	return m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
