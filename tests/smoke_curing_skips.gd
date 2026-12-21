extends RefCounted
## Smoke checks for the curing pass skipping what can't change (the
## efficiency audit, Block, question 1600): standing trees and items with
## nothing to cure, spoil, dry, leak or burn out are not stepped, and every
## item it skips would have come through the old step unchanged. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with `t` =
## the smoke test.


static func run(t) -> void:
	print("-- Curing pass skips what can't change")
	var a: GameAuthority = t.authority
	var p: Vector3 = a.players[1]["pos"]
	var dead := _item(Quality.make_stack("stick", 1, [{"material": "birch", "condition": "deadwood"}]), p)
	var green := _item(Quality.make_stack("stick", 1, [{"material": "birch", "condition": "green"}]), p)
	var stone := _item(Quality.make_stack("chert_nodule"), p)
	t.check(not Gathering.item_may_change(a, dead), "a deadwood stick lying out is skipped")
	t.check(Gathering.item_may_change(a, green), "a green stick lying out is still stepped (it seasons)")
	t.check(not Gathering.item_may_change(a, stone), "a chert stone is skipped")
	var food := ""
	for id in ["raspberry", "hazelnut", "acorn", "raw_meat", "fish_raw"]:
		if Spoilage.perishable(id) or Survival.is_food(id):
			food = id
			break
	t.check(food != "" and Gathering.item_may_change(a, _item(Quality.make_stack(food), p)), "food lying out is still stepped (%s)" % food)
	t.check(Gathering.item_may_change(a, _item(Quality.make_stack("clay_pot"), p)), "a container that leaks is still stepped")
	var basket := _item(Quality.make_stack("chert_nodule"), p)
	basket["contents"] = [Quality.make_stack(food if food != "" else "stick")]
	t.check(Gathering.item_may_change(a, basket), "anything holding contents is still stepped")
	# Every item near the player that is skipped comes through the old step's
	# checks unchanged.
	var skipped := 0
	var same := true
	for cell in ActiveArea.cells(a):
		for id in a.entities.ids_in_square(Vector2(cell) * ActiveArea.CELL, ActiveArea.CELL):
			var e: Dictionary = a.entities.get_entity(id)
			if e.is_empty() or e["type"] != "item" or Gathering.item_may_change(a, e):
				continue
			skipped += 1
			var c: Dictionary = e.duplicate(true)
			var it := str(c.get("item", ""))
			var moved := Curing.advance(c, 24.0, Curing.GROUND) or Pottery.dry_item(a, c, 24.0) \
				or Spoilage.step_item(a, c, 24.0, a.clock.hours) or Sealing.leak(c, 24.0) \
				or Embers.is_ember(it) or Pottery.is_greenware(it) or Survival.is_food(it) or Husbandry.is_live_item(it)
			if moved or c != e:
				same = false
				print("   would have changed: ", it)
	t.check(skipped > 0 and same, "every skipped item near the player (%d) comes through a day of the old step unchanged" % skipped)


static func _item(st: Dictionary, p: Vector3) -> Dictionary:
	var e := st.duplicate(true)
	e["type"] = "item"
	e["pos"] = p
	return e
