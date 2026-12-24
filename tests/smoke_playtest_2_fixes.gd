extends RefCounted
## Fixes from the second Stone Age playtest (2026-12-24): the fire's
## right-click line says what a pot, cut grass, copper, tin, bellows and a
## mould will do instead of "won't help the fire", and says why a pot can't go
## in a laid pit; a wild plant's aim box is about the plant's size, and a pot
## or fire inside it wins the aim; a held action stops when the aim moves on
## to another thing.


static func run(t) -> void:
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_fire_lines(t, a)
	_pot_pit_lines(t, a)
	_plant_box(t, a)
	_held_new_target(t)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _spot(a: GameAuthority, dx: float, dz: float) -> Vector3:
	var p: Vector3 = a.players[1]["pos"]
	var x := floori(p.x + dx)
	var z := floori(p.z + dz)
	return Vector3(x + 0.5, a.world.ground_height_at(x + 0.5, z + 0.5, p.y + 2.0), z + 0.5)


static func _rmb(t, a: GameAuthority, fid: int) -> Array:
	var c := HintCtx.new()
	c.bind(a, t.entities, t.world, t.clock, 1)
	c.look({"kind": "entity", "id": fid}, a.players[1]["pos"], false)
	return RmbHints.action(c, {"kind": "entity", "id": fid})


## Right-click `item` at fire `fid`: the line, then what the click does.
static func _try(t, a: GameAuthority, item: String, fid: int) -> Array:
	t._select(item)
	var line := _rmb(t, a, fid)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000   # no "rate" refusal when run alone
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": fid})
	if r.get("action", "") == "set_crucible":
		Smelting.crucible_of(a.entities.get_entity(fid))["tried"] = true   # no crack roll here
	return [line, r]


static func _fire_lines(t, a: GameAuthority) -> void:
	t._clear_inv()
	var fid: int = t.entities.add({"type": "fire", "pos": _spot(a, 1.0, 0.0), "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 40.0, "heat_v": 100.0, "ash": 0.0, "drill": 0, "coal": 1.0})
	a.give(1, "crucible", 1)
	a.give(1, "native_copper", 2)
	a.give(1, "tin_piece", 1)
	a.give(1, "leather_bellows", 1)
	a.give(1, "chisel_mould", 1)
	# The mould before there is molten copper: the line says to wait, and the click is refused.
	var m := _try(t, a, "chisel_mould", fid)
	t.check(not bool(m[0][2]) and str(m[0][1]).contains("crucible") and not m[1].get("ok", false),
		"a mould at a fire with no crucible says there's none, and isn't poured (%s)" % str(m[0]))
	for item in ["crucible", "native_copper", "tin_piece", "leather_bellows"]:
		var tr := _try(t, a, item, fid)
		var line: Array = tr[0]
		var r: Dictionary = tr[1]
		t.check(not line.is_empty() and not str(line[1]).contains("won't help") and bool(line[2]),
			"the right-click line for %s at a fire says what it does (%s)" % [item, str(line)])
		t.check(r.get("ok", false), "and right-clicking %s there does it (%s)" % [item, r.get("reason", "")])
	m = _try(t, a, "chisel_mould", fid)
	t.check(not bool(m[0][2]) and str(m[0][1]).contains("molten"), "a mould before the copper melts: pour once it's molten (%s)" % str(m[0]))
	t.entities.remove(fid)
	t._clear_inv()


static func _pot_pit_lines(t, a: GameAuthority) -> void:
	t._clear_inv()
	var bare: int = t.entities.add(Fires.make_fire(_spot(a, -1.0, 0.0)), true)
	a.give(1, "unfired_pot", 1)
	a.give(1, "cut_grass", 2)
	var tr := _try(t, a, "unfired_pot", bare)
	t.check(bool(tr[0][2]) and str(tr[0][1]).contains("in the pit"), "an unfired pot at a bare pit: set it in to fire (%s)" % str(tr[0]))
	t.check(tr[1].get("ok", false), "and it goes in (%s)" % tr[1].get("reason", ""))
	tr = _try(t, a, "cut_grass", bare)
	t.check(bool(tr[0][2]) and str(tr[0][1]).contains("Pack"), "cut grass at a pit with a pot in it: pack it round (%s)" % str(tr[0]))
	t.check(tr[1].get("ok", false), "and it packs (%s)" % tr[1].get("reason", ""))
	t.entities.remove(bare)
	# A pit with tinder laid: why the pot can't go in, the same in the line and the refusal.
	var laid := Fires.make_fire(_spot(a, -1.0, 1.0))
	laid["tinder"] = {"item": "tinder_bundle", "material": "grass", "condition": "dry"}
	laid["stage"] = "laid"
	var lid: int = t.entities.add(laid, true)
	t._clear_inv()
	a.give(1, "unfired_pot", 1)
	tr = _try(t, a, "unfired_pot", lid)
	t.check(not bool(tr[0][2]) and str(tr[0][1]).contains("bare pit") and not str(tr[0][1]).contains("won't help"),
		"an unfired pot at a laid pit says pots go in a bare pit (%s)" % str(tr[0]))
	t.check(not tr[1].get("ok", false) and str(tr[1].get("reason", "")).contains("Take the tinder and wood back first"),
		"and the refusal says to take the tinder back first (%s)" % tr[1].get("reason", ""))
	t.entities.remove(lid)
	t._clear_inv()


static func _plant_box(t, a: GameAuthority) -> void:
	var at := _spot(a, 2.0, 2.0)
	var pid: int = t.entities.add({"type": "plant", "species": "yarrow", "pos": at, "picked_h": -1000.0}, true)
	var box := EntityManager.aabb_of(a.entities.get_entity(pid))
	t.check(box.size.x <= 0.7 and box.size.x >= 0.3 and box.size.y <= 0.7,
		"a yarrow's aim box is about its size, not 0.8 m across (%s)" % str(box.size))
	var tall := EntityManager.plant_aabb({"type": "plant", "species": "mullein", "pos": at})
	t.check(is_equal_approx(tall.size.x, 0.8) and is_equal_approx(tall.size.y, 0.7), "a tall plant keeps the old 0.8 by 0.7 m box at most (%s)" % str(tall.size))
	# A pot set down inside the yarrow's box wins the aim from it.
	var pot: int = t.entities.add({"type": "item", "item": "clay_pot", "count": 1, "pos": at + Vector3(0.1, 0.0, 0.0)}, true)
	var eye := at + Vector3(-1.5, 1.2, 0.0)
	var dir := ((at + Vector3(0.1, 0.1, 0.0)) - eye).normalized()
	var hit: Dictionary = t.entities.raycast(eye, dir, 4.0)
	t.check(int(hit.get("id", -1)) == pot, "looking through the yarrow at a pot set down in it aims at the pot (%s)" % str(hit))
	t.entities.remove(pot)
	hit = t.entities.raycast(eye, dir, 4.0)
	t.check(int(hit.get("id", -1)) == pid, "with the pot gone, the same look aims at the yarrow (%s)" % str(hit))
	t.entities.remove(pid)


## Holding left click or E stops when the aim moves on to another thing, and
## needs a fresh press for it (HeldStop.moved).
static func _held_new_target(t) -> void:
	var hs := HeldStop.new()
	var hand := "0:fire_drill"
	var fire := {"kind": "entity", "id": 41}
	var pit := {"kind": "entity", "id": 42}
	var ground := {"kind": "voxel", "micro": Vector3i(10, 20, 10)}
	var ground2 := {"kind": "voxel", "micro": Vector3i(11, 20, 10)}
	hs.step(HeldStop.LMB, true, hand)
	t.check(not hs.moved(HeldStop.LMB, fire, hand) and not hs.moved(HeldStop.LMB, fire, hand), "a hold on the fire keeps working the fire")
	t.check(hs.moved(HeldStop.LMB, ground, hand) and hs.blocks(HeldStop.LMB), "the aim sliding off the fire onto the ground stops the hold")
	hs.step(HeldStop.LMB, true, hand)
	t.check(hs.blocks(HeldStop.LMB), "and it stays stopped while still held, even back on the fire")
	hs.step(HeldStop.LMB, false, hand)
	hs.step(HeldStop.LMB, true, hand)
	t.check(not hs.blocks(HeldStop.LMB) and not hs.moved(HeldStop.LMB, ground, hand), "a fresh press works on the ground")
	t.check(not hs.moved(HeldStop.LMB, ground2, hand), "digging along from block to block keeps going")
	t.check(not hs.moved(HeldStop.LMB, {}, hand), "looking at the sky for a moment changes nothing")
	t.check(hs.moved(HeldStop.LMB, pit, hand), "from the ground onto a fire pit stops it")
	hs.step(HeldStop.LMB, false, hand)
	hs.step(HeldStop.LMB, true, "0:")
	t.check(not hs.moved(HeldStop.LMB, {"kind": "entity", "id": 43}, "0:") and hs.moved(HeldStop.LMB, pit, "0:"),
		"pulling a yarrow up, then the aim on the fire pit behind it: stopped, no drilling the pit")
	hs.step(HeldStop.LMB, true, "1:flint_knife")
	t.check(not hs.blocks(HeldStop.LMB), "taking another item in hand lets it work again")
	var wp := {"kind": "entity", "id": 44, "cell": 3}
	hs.step(HeldStop.LMB, false, "1:flint_knife")
	hs.step(HeldStop.LMB, true, "1:flint_knife")
	hs.moved(HeldStop.LMB, wp, "1:flint_knife")
	t.check(not hs.moved(HeldStop.LMB, {"kind": "entity", "id": 44, "cell": 4}, "1:flint_knife"), "striking from cell to cell of one workpiece keeps going")
	hs.step(HeldStop.E, true, hand)
	t.check(not hs.moved(HeldStop.E, ground, hand) and not hs.moved(HeldStop.E, ground2, hand),
		"holding E scoops along from loose block to loose block")
