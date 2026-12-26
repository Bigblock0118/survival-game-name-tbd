extends RefCounted
## Smoke checks for hand lines from a canoe (HandLines; Block, question 3565
## (b); Kyle, question 4955): the hook lines are hand lines and the gorge
## isn't; on foot a hook line is still set as a trap; in a canoe it is let
## down, baited from what you carry; refusals without bait and in shallow
## water; which fish take it by depth (a bed fish only when the hook reaches
## the bed); a tug, hauling the fish in as a carcass by the seat, a fish lost
## when it isn't hauled in, the bait coming back when the line is pulled up
## empty or the canoe moves off. Digs its own pond in the flat site and puts
## the ground back after. Own file; run from smoke_test.gd with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- hand lines from a canoe (questions 3565, 4955)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(HandLines.is_hand_line("bone_hook_line") and HandLines.is_hand_line("copper_hook_line") and not HandLines.is_hand_line("gorge_line"),
		"the bone and copper hook lines are hand lines; the gorge isn't")
	t.check(not HandLines.cfg().is_empty() and float(HandLines.cfg().get("mult", 0.0)) > 1.0,
		"a hand line is fished faster than a set line")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the hand line tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var dug := _dig_pond(a, site)
	var surf := float(site.y + 1)
	var mid := Vector3(site.x + 4.5, surf, site.z + 4.5)
	# On foot, a hook line held over the pond is still set as a trap.
	t._stand(Vector3(site.x - 1.5, surf, site.z + 4.5))
	a.give_stack(1, Quality.make_stack("bone_hook_line"))
	a.give_stack(1, Quality.make_stack("fish_raw", 3))
	t._select("bone_hook_line")
	t.check(not HandLines.wants(a, 1, "bone_hook_line", {}), "on foot a hook line isn't a hand line")
	var cid := _canoe(a, ents, mid)
	t._stand(mid)
	Storage.open(a, 1, cid, ents.get_entity(cid))
	var rb := a.request_board(1, true)
	t.check(rb.get("ok", false) and not Canoes.riding(a, 1).is_empty(), "you sit in the canoe on the pond (%s)" % str(rb.get("reason", "")))
	if Canoes.riding(a, 1).is_empty():
		_undo(t, a, ents, cid, dug, saved_pos)
		return
	t._select("bone_hook_line")
	_depths(t, a)
	# No bait: refused.
	var bait_have := a.count_item(1, "fish_raw")
	_take_all(a, "fish_raw")
	var r := a.request_place(1, "", {})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Bait"), "with no bait the hook can't go down (%s)" % str(r.get("reason", "")))
	a.give_stack(1, Quality.make_stack("fish_raw", bait_have))
	# Let down: one bait used, the line kept in hand.
	r = a.request_place(1, "", {})
	var ln := HandLines.line_of(a, 1)
	t.check(r.get("ok", false) and str(r.get("action", "")) == "let_down_line" and not ln.is_empty(), "in the canoe a right-click lets the line down (%s)" % str(r.get("reason", "")))
	t.check(a.count_item(1, "fish_raw") == bait_have - 1 and a.count_item(1, "bone_hook_line") == 1,
		"one bait goes on the hook and the line stays in your hand")
	t.check(absf(float(ln.get("depth", 0.0)) - 3.0) < 0.3, "the line goes down to the bed, 3 m (%s)" % str(ln.get("depth", 0.0)))
	t.check(not (r.get("odds", {}) as Dictionary).is_empty() and float(ln.get("bite_h", -1.0)) > a.clock.hours and str(ln.get("species", "")) != "",
		"a pond fish will take it before long (%s)" % str(r.get("odds", {})))
	# Pulled up before a bite: the bait comes back.
	r = a.request_place(1, "", {})
	t.check(r.get("ok", false) and str(r.get("action", "")) == "pull_line" and a.count_item(1, "fish_raw") == bait_have and HandLines.line_of(a, 1).is_empty(),
		"pulled up empty, the bait comes back with it")
	# A bite, hauled in.
	a.request_place(1, "", {})
	ln = HandLines.line_of(a, 1)
	var sp := str(ln.get("species", ""))
	ln["bite_h"] = a.clock.hours
	HandLines.step(a, 1)
	t.check(float(ln.get("hooked_h", -1.0)) >= 0.0 and (ln.get("bait", {}) as Dictionary).is_empty(), "when its time comes a fish takes the bait")
	var before := ents.typed("carcass").size()
	r = a.request_place(1, "", {})
	var carcass := ents.get_entity(int(r.get("carcass", -1)))
	t.check(r.get("ok", false) and str(r.get("action", "")) == "haul_line" and str(carcass.get("species", "")) == sp and ents.typed("carcass").size() == before + 1,
		"right-click hauls the %s in, a carcass by the seat" % sp)
	t.check(a.count_item(1, "fish_raw") == bait_have - 1, "the bait was eaten")
	if not carcass.is_empty():
		ents.remove(int(r["carcass"]))
	# A bite not hauled in: lost with the bait.
	a.request_place(1, "", {})
	ln = HandLines.line_of(a, 1)
	ln["bite_h"] = a.clock.hours
	HandLines.step(a, 1)
	ln["hooked_h"] = a.clock.hours - float(HandLines.cfg()["hold_h"]) - 0.01
	HandLines.step(a, 1)
	t.check(HandLines.line_of(a, 1).is_empty() and a.count_item(1, "fish_raw") == bait_have - 2, "a fish not hauled in throws the hook and takes the bait")
	# The canoe moves off: the line comes in with its bait.
	a.request_place(1, "", {})
	ln = HandLines.line_of(a, 1)
	ln["at"] = (ln["at"] as Vector3) + Vector3(float(HandLines.cfg()["drift_m"]) + 1.0, 0, 0)
	HandLines.step(a, 1)
	t.check(HandLines.line_of(a, 1).is_empty() and a.count_item(1, "fish_raw") == bait_have - 2, "moving off pulls the line in with the bait still on")
	# Another thing in hand: the line comes in.
	a.request_place(1, "", {})
	a.give_stack(1, Quality.make_stack("stick"))
	t._select("stick")
	HandLines.step(a, 1)
	t.check(HandLines.line_of(a, 1).is_empty(), "taking another thing in hand pulls the line in")
	_undo(t, a, ents, cid, dug, saved_pos)


## Which fish take the hook by its depth: none in water shallower than they
## keep to, a bed fish only when the hook reaches the bed.
static func _depths(t, a: GameAuthority) -> void:
	var p: Vector3 = Canoes.riding(a, 1)["pos"]
	var wh := FishHabits.water_here(a, p.x, p.z)
	var all := HandLines.odds_at(a, "bone_hook_line", p, wh.x, wh.y, wh.x)
	var short := HandLines.odds_at(a, "bone_hook_line", p, wh.x, wh.y, 0.2)
	t.check(short.size() <= all.size(), "a hook hanging just under the surface takes no more kinds than one at the bed")
	var shallow := HandLines.odds_at(a, "bone_hook_line", p, 0.1, wh.y, 0.1)
	t.check(shallow.is_empty(), "no fish lives in a hand's depth of water")
	var bottom_ok := true
	for sp in all:
		if bool(Animals.spec(str(sp)).get("bottom", false)) and short.has(sp):
			bottom_ok = false
	t.check(bottom_ok, "a bed fish takes only a hook that reaches the bed")


static func _take_all(a: GameAuthority, item: String) -> void:
	var inv := a.inventory(1)
	for ad in Inventory.addresses(inv):
		var s = Inventory.get_slot(inv, ad)
		if s != null and s["item"] == item:
			Inventory.remove(inv, ad, int(s["count"]))
	a.inventory_changed.emit(1)


static func _canoe(a: GameAuthority, ents: EntityManager, at: Vector3) -> int:
	var st := Gathering.stack_of(Canoes.ITEM, "pine", "green")
	var slots := []
	slots.resize(int(Storage.cdef(Canoes.ITEM).get("slots", 6)))
	st["contents"] = slots
	var id := ents.add({"type": "storage", "pos": at - Vector3(0, 1, 0), "item": st, "by": 1, "yaw": 0.0}, true)
	Canoes.settle(a, ents.get_entity(id))
	return id


## A pond 9 by 9 blocks and 3 m deep, open above.
static func _dig_pond(a: GameAuthority, site: Vector3i) -> Dictionary:
	var was := {}
	for bx in range(site.x, site.x + 9):
		for bz in range(site.z, site.z + 9):
			for by in range(site.y - 2, site.y + 1):
				var k := Vector3i(bx, by, bz)
				was[k] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.WATER)
			for by in [site.y + 1, site.y + 2]:
				var k := Vector3i(bx, by, bz)
				was[k] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.AIR)
	return was


static func _undo(t, a: GameAuthority, ents: EntityManager, cid: int, dug: Dictionary, saved_pos: Vector3) -> void:
	if not Canoes.riding(a, 1).is_empty():
		a.request_board(1, false)
	a.players[1].erase("boat")
	if not ents.get_entity(cid).is_empty():
		ents.remove(cid)
	for k in dug:
		a.world.set_block(k.x, k.y, k.z, int(dug[k]))
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false
