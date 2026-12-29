extends RefCounted

const Join = preload("res://tests/hand_join_helper.gd")


static func run(t: SceneTree) -> void:
	var a: GameAuthority = t.authority
	var frozen := a.survival_frozen
	a.survival_frozen = true
	for rid: String in ["arrow", "dart"]:
		t._clear_inv()
		var inv := a.inventory(1)
		inv["sel"] = 0
		var shaft := Quality.make_stack("withies", 3)
		var head := Quality.make_stack("arrowhead", 3)
		var wp := Crafting.make_workpiece(shaft.duplicate(true), Vector3.ZERO, "ground")
		t.check(Crafting.choose(wp, rid).contains("in your hands"), rid + " refused on ground")
		inv["hotbar"][0] = head if rid == "arrow" else shaft
		inv["offhand"][0] = shaft if rid == "arrow" else head
		inv["hotbar"][3] = Quality.make_stack("chert_flake")
		var res := Join._hold(t, a, 1)
		t.check(res.has("piece") and res.get("recipe") == rid, "first join: " + str(res.get("reason", rid)))
		t.check(int(inv["offhand"][0]["count"]) == 2 and a.count_item(1, "arrowhead" if rid == "arrow" else "withies") == 2, "one pair consumed (%s)" % rid)
		Join._clear_off(inv)
		inv["offhand"][0] = Quality.make_stack("feathers")
		t.check(not HandAssembly.is_piece(Inventory.held(inv)) and CraftWhy.hands(a, 1).contains("goes on the %s (unfinished) you carry" % rid),
			"the stack stays in the hand and the words say to take the piece (%s)" % CraftWhy.hands(a, 1))
		inv["offhand"][0] = null
		Join._to_main(inv, Join._find(inv, func(st: Dictionary) -> bool: return HandAssembly.is_piece(st)))
		for part: String in ["spruce_pitch", "feathers", "sinew"]:
			if part == "spruce_pitch" and rid == "arrow":
				continue
			inv["offhand"][0] = Quality.make_stack(part)
			res = Join._hold(t, a, 1)
			t.check(res.get("ok", false), rid + " joins " + part + str(res.get("reason", "")))
		t.check(res.get("completed", false) and a.count_item(1, rid) == 1, "made one " + rid)
	t._clear_inv()
	a.survival_frozen = frozen
