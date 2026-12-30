class_name Charcoal
extends RefCounted
## The charcoal clamp (M8 copper bridge, asked for by Block, 2026-12-18):
## wood alone doesn't burn hot enough to smelt copper or fire clay hard, so
## wood is charred under earth. A woodpile is the stack: cover it with earth
## (loose dirt or sand, or dirt or sod blocks), light it through the cover
## with a carried ember or a lit torch, leave it to char for a day or two of
## game time, let it cool, then E opens it. A pile standing in a pit needs
## half the earth and chars a little more evenly. How much charcoal comes out
## and how good it is follows the wood: species and condition (green wood
## chars slower and gives less). Numbers in data/fire.json "charcoal_clamp".
##
## State lives on the woodpile entity: "cover" (the cover items, in order
## laid), "lit_h" (game hour lit), "char_h" (hours it needs to char, fixed
## when lit). No wood goes on or comes off once earth is on it, and a lit
## clamp can't be opened until it has charred and cooled. It fails only when
## made wrong (Block, 2026-12-18): lit with too little earth on it, it burns
## away to ash ("thin").
##
## Block's answers of 2026-12-18: a wider pit holds several woodpiles as one
## clamp (Q286: piles within join_m in a pit that closes them in, counting
## each other as walls; earth is shared out over them and counted together,
## and they light, char and open as one, "clamp_ids" naming them), and a
## clamp lights from a fire laid against the mound as well (Q285: a fire
## burning within fire_light_m of a covered pile for fire_light_h, "fire_h").


static func cfg() -> Dictionary:
	return GameData.fire_cfg().get("charcoal_clamp", {})


static func cover_value(item_id: String) -> int:
	return int(cfg().get("cover_items", {}).get(item_id, 0))


static func is_cover_item(item_id: String) -> bool:
	return cover_value(item_id) > 0


static func cover_loads(e: Dictionary) -> int:
	var n := 0
	for it in e.get("cover", []):
		n += cover_value(str(it))
	return n


static func has_cover(e: Dictionary) -> bool:
	return not (e.get("cover", []) as Array).is_empty()


static func lit(e: Dictionary) -> bool:
	return float(e.get("lit_h", -1.0)) >= 0.0


## The pile stands in a pit: the ground a metre out is at least 0.5 m above
## its base on at least three of the four sides (another pile of the same
## wide pit counts as a wall on its side).
static func in_pit(a: GameAuthority, e: Dictionary) -> bool:
	return group(a, e).size() > 1 or _walls(a, e, []) >= 3


static func _walls(a: GameAuthority, e: Dictionary, mates: Array) -> int:
	var p: Vector3 = e["pos"]
	var my := floori(p.y / VoxelDefs.MICRO_SIZE)
	var mx := floori(p.x / VoxelDefs.MICRO_SIZE)
	var mz := floori(p.z / VoxelDefs.MICRO_SIZE)
	var walls := 0
	for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if VoxelDefs.solid(a.world.get_micro(mx + d.x, my, mz + d.y)):
			walls += 1
			continue
		var dir := Vector3(d.x, 0, d.y).normalized()
		for m in mates:
			var off: Vector3 = (m["pos"] as Vector3) - p
			off.y = 0.0
			if m != e and off.length() > 0.05 and off.normalized().dot(dir) > 0.7:
				walls += 1
				break
	return walls


## The woodpiles that make one clamp with e (Q286): piles within join_m of
## each other (and join_dy in height) that a pit closes in on three sides,
## counting each other as walls. Just [e] when e stands alone.
static func group(a: GameAuthority, e: Dictionary) -> Array:
	var c := cfg()
	var jm := float(c.get("join_m", 1.6))
	var dy := float(c.get("join_dy", 0.6))
	var found: Array = [e]
	var ids := {int(e.get("id", -1)): true}
	var i := 0
	while i < found.size() and found.size() < 16:
		var cur: Dictionary = found[i]
		for w in a.entities.near(cur["pos"], jm, "woodpile"):
			if ids.has(int(w["id"])) or absf(float(w["pos"].y) - float(cur["pos"].y)) > dy:
				continue
			ids[int(w["id"])] = true
			found.append(w)
		i += 1
	if found.size() == 1:
		return found
	for m in found:
		if _walls(a, m, found) < 3:
			return [e]
	return found


## Loads of earth on the whole clamp e belongs to.
static func loads(a: GameAuthority, e: Dictionary) -> int:
	var n := 0
	for m in group(a, e):
		n += cover_loads(m)
	return n


static func group_weight(a: GameAuthority, e: Dictionary) -> float:
	var kg := 0.0
	for m in group(a, e):
		kg += Woodpiles.weight(m)
	return kg


## Loads of earth this pile needs before it can be lit.
static func cover_need(a: GameAuthority, e: Dictionary) -> int:
	var c := cfg()
	var n := ceili(group_weight(a, e) / maxf(0.1, float(c.get("kg_per_load", 3.0))))
	if in_pit(a, e):
		n = ceili(n * float(c.get("pit_mult", 0.5)))
	return maxi(int(c.get("min_loads", 2)), n)


## [species, condition] of a wood stack in the pile.
static func _wood_of(st: Dictionary) -> Array:
	var parts: Array = st.get("state", {}).get("parts", [])
	if parts.is_empty():
		return ["", ""]
	return [str(parts[0].get("material", "")), str(parts[0].get("condition", ""))]


## Hours the pile takes to char: base + per kg, times the slowest wood's time.
static func char_hours(e: Dictionary) -> float:
	var c := cfg()
	return (float(c.get("base_h", 12.0)) + float(c.get("h_per_kg", 0.6)) * Woodpiles.weight(e)) * maxf(_slow(e), 0.1)


## The slowest wood's charring time factor in the pile.
static func _slow(e: Dictionary) -> float:
	var slow := 0.0
	for st in e.get("stacks", []):
		var wc := _wood_of(st)
		slow = maxf(slow, float(cfg().get("conditions", {}).get(wc[1], {}).get("time", 1.0)))
	return slow


## [pieces of charcoal, quality 0-100] the pile gives when opened. `wide`:
## it was part of a wide pit's clamp (so in a pit, whatever stands round it now).
static func yield_of(a: GameAuthority, e: Dictionary, wide := false) -> Array:
	var c := cfg()
	var kg := 0.0
	var qsum := 0.0
	var wsum := 0.0
	for st in e.get("stacks", []):
		var wc := _wood_of(st)
		var sp: Dictionary = c.get("species", {}).get(wc[0], {"yield": 1.0, "q": 70})
		var cd: Dictionary = c.get("conditions", {}).get(wc[1], {"yield": 1.0, "q": 1.0})
		var w := Inventory.stack_weight(st)
		kg += w * float(c.get("yield_per_kg", 0.22)) * float(sp.get("yield", 1.0)) * float(cd.get("yield", 1.0))
		qsum += w * float(sp.get("q", 70)) * float(cd.get("q", 1.0))
		wsum += w
	if wide or in_pit(a, e):
		kg *= float(c.get("pit_yield", 1.1))
	var piece := maxf(0.001, float(GameData.item("charcoal").get("weight", 0.05)))
	return [int(floorf(kg / piece)), clampf(qsum / maxf(wsum, 0.001), 0.0, 100.0)]


## Hours until it has charred (0 once done), or -1 when not lit.
static func hours_to_char(a: GameAuthority, e: Dictionary) -> float:
	if not lit(e):
		return -1.0
	return maxf(0.0, float(e["lit_h"]) + float(e.get("char_h", 0.0)) - a.clock.hours)


## Charred and cooled: ready to open.
static func can_open(a: GameAuthority, e: Dictionary) -> bool:
	return lit(e) and a.clock.hours >= float(e["lit_h"]) + float(e.get("char_h", 0.0)) + float(cfg().get("cool_h", 6.0))


## Mark a lit clamp charred once its hours are up (the smoke stops). True
## when that changed it.
static func step(a: GameAuthority, e: Dictionary) -> bool:
	if not lit(e) or bool(e.get("charred", false)) or hours_to_char(a, e) > 0.0:
		return false
	e["charred"] = true
	return true


## True when the woodpile is (being made into) a clamp, so wood stops
## going on and the usual E (take the driest piece) doesn't apply.
static func is_clamp(e: Dictionary) -> bool:
	return has_cover(e) or lit(e)


## Right-click onto a woodpile: earth covers it, an ember or a lit torch
## lights a covered one. Anything else is Woodpiles' business.
static func wants(item: String, e: Dictionary) -> bool:
	return is_cover_item(item) or Embers.is_ember(item) or Lights.is_light(item) or is_clamp(e)


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if is_cover_item(item):
		return cover(a, pid, id, e, addr)
	if Embers.is_ember(item) or Lights.is_light(item):
		return light(a, pid, id, e, addr)
	return a._fail(pid, "Earth is going on this pile for charcoal: no more wood goes on. Take the earth off with E first.")


## One item of earth onto the pile (onto the least-covered pile of a wide
## pit's clamp, so the mound closes over all of them).
static func cover(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if (e.get("stacks", []) as Array).is_empty():
		return a._fail(pid, "There's no wood under it.")
	if lit(e):
		return a._fail(pid, "It's already charring under its earth.")
	var need := cover_need(a, e)
	if loads(a, e) >= need:
		return a._fail(pid, "It's covered. Light it through the earth with an ember or a lit torch.")
	var piles := group(a, e)
	var onto := e
	for m in piles:
		if cover_loads(m) < cover_loads(onto):
			onto = m
	var inv := a.inventory(pid)
	var one := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	if not onto.has("cover"):
		onto["cover"] = []
	(onto["cover"] as Array).append(str(one["item"]))
	a.entities.changed(int(onto["id"]))
	var have := loads(a, e)
	var msg := "You heap %s over the woodpile%s (%d of %d loads%s)." % [ItemDefs.item_name(one["item"]).to_lower(),
		"s" if piles.size() > 1 else "", mini(have, need), need,
		", %d piles in one wide pit" % piles.size() if piles.size() > 1 else (", in a pit" if in_pit(a, e) else "")]
	if have >= need:
		msg += " It's covered: light it through the earth with an ember or a lit torch, or lay a fire against the mound."
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "cover_clamp", "id": id, "loads": have, "need": need}


## Light a covered pile with a carried ember (used up) or a lit torch.
static func light(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if lit(e):
		return a._fail(pid, "It's already charring.")
	if (e.get("stacks", []) as Array).is_empty():
		return a._fail(pid, "There's no wood under it.")
	if Embers.is_ember(st["item"]):
		if Embers.hours_left(a, st) <= 0.0:
			Inventory.remove(inv, addr, 1)
			a.inventory_changed.emit(pid)
			return a._fail(pid, "The fungus tinder has burned out.")
		Inventory.remove(inv, addr, 1)
		a.inventory_changed.emit(pid)
	elif not Lights.is_lit(a, st):
		return a._fail(pid, "Light it with a carried ember or a lit torch.")
	var have := loads(a, e)
	var need := cover_need(a, e)
	ignite(a, e)
	Journal.note(a, pid, "charcoal")
	if bool(e.get("thin", false)):
		a.feedback.emit(pid, "You push the fire in, but the earth is too thin (%d of %d loads): flames break through and the pile burns hard instead of smouldering." % [have, need])
	else:
		a.feedback.emit(pid, "You push the fire in through a gap in the earth and close it up. The pile starts to smoulder: it will char for about %d game hours, then needs to cool." % roundi(float(e["char_h"])))
	return {"ok": true, "action": "light_clamp", "id": id, "hours": float(e["char_h"])}


## Light the whole clamp e belongs to: every pile chars for the slowest
## pile's hours of the whole weight. Made wrong (Block: a clamp fails only
## if it's made wrong): too little earth lets the air in, and the piles burn
## away to ash, quicker.
static func ignite(a: GameAuthority, e: Dictionary) -> void:
	var piles := group(a, e)
	var thin := loads(a, e) < cover_need(a, e)
	var slow := 0.0
	for m in piles:
		slow = maxf(slow, _slow(m))
	var hours := (float(cfg().get("base_h", 12.0)) + float(cfg().get("h_per_kg", 0.6)) * group_weight(a, e)) * maxf(slow, 0.1)
	if thin:
		hours *= float(cfg().get("thin_time", 0.4))
	var ids: Array = []
	for m in piles:
		ids.append(int(m["id"]))
	for m in piles:
		m["lit_h"] = a.clock.hours
		m["char_h"] = hours
		m.erase("fire_h")
		if thin:
			m["thin"] = true
		if piles.size() > 1:
			m["clamp_ids"] = ids
		a.entities.changed(int(m["id"]))


## A fire laid against the mound (Q285): a fire burning (kindling or fuel)
## within fire_light_m of a covered, unlit pile lights the clamp after
## fire_light_h. Called for each fire from Fires.step_all; returns messages.
static func fire_beside(a: GameAuthority, f: Dictionary, dt: float) -> Array:
	var out := []
	if not str(f.get("stage", "")) in ["kindling", "fuel"]:
		return out
	var c := cfg()
	for w in a.entities.near(f["pos"], float(c.get("fire_light_m", 1.5)), "woodpile"):
		if lit(w) or not has_cover(w):
			continue
		w["fire_h"] = float(w.get("fire_h", 0.0)) + dt
		if float(w["fire_h"]) < float(c.get("fire_light_h", 0.5)):
			continue
		ignite(a, w)
		out.append("The fire against the mound has caught the wood inside: the charcoal mound is %s." % (
			"burning through its thin earth" if bool(w.get("thin", false)) else "smouldering under its earth"))
	return out


## E on a clamp: take the top load of earth back before it's lit; open it
## once charred and cool. Returns {} when it isn't a clamp.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not is_clamp(e):
		return {}
	if not lit(e):
		var cv: Array = e["cover"]
		var it := str(cv[cv.size() - 1])
		if a.give(pid, it, 1) == 0:
			return a._fail(pid, a._room_for(pid, it))
		cv.remove_at(cv.size() - 1)
		if cv.is_empty():
			e.erase("cover")
		a.entities.changed(id)
		return {"ok": true, "action": "take", "item": it}
	var left := hours_to_char(a, e)
	if left > 0.0:
		return a._fail(pid, "It's charring under the earth: about %d game hours to go. Opening it now would let the air in and burn it away." % ceili(left))
	if not can_open(a, e):
		return a._fail(pid, "It has charred but is still hot inside. Let it cool, or the charcoal catches fire as the air gets in.")
	var pos: Vector3 = e["pos"]
	var piles: Array = []
	for cid in e.get("clamp_ids", [id]):
		var m := a.entities.get_entity(int(cid))
		if not m.is_empty() and lit(m) and is_equal_approx(float(m["lit_h"]), float(e["lit_h"])):
			piles.append(m)
	if piles.is_empty():
		piles = [e]
	var wide := piles.size() > 1
	if bool(e.get("thin", false)):
		var kg := 0.0
		for m in piles:
			kg += Woodpiles.weight(m)
		var ash := ceili(kg * float(Fires.cfg().get("ash_per_kg", 0.05)) / maxf(0.01, float(GameData.item("wood_ash").get("weight", 0.25))))
		Panning.give_or_drop(a, pid, "wood_ash", ash, pos + Vector3(0, 0.3, 0))
		for m in piles:
			for it in m.get("cover", []):
				Panning.give_or_drop(a, pid, str(it), 1, pos + Vector3(0, 0.3, 0))
			a.entities.remove(int(m["id"]))
		a.feedback.emit(pid, "Under the earth there's only ash: with too little cover the air got in and the wood burned away. Heap on enough earth before lighting.")
		return {"ok": true, "action": "open_clamp", "count": 0, "failed": true}
	var count := 0
	var qsum := 0.0
	for m in piles:
		var y := yield_of(a, m, wide)
		count += int(y[0])
		qsum += float(y[1]) * maxf(1.0, float(y[0]))
	var q := qsum / maxf(1.0, float(count)) if count > 0 else 0.0
	Panning.give_or_drop(a, pid, "charcoal", count, pos + Vector3(0, 0.3, 0), q)
	for m in piles:
		for it in m.get("cover", []):
			Panning.give_or_drop(a, pid, str(it), 1, pos + Vector3(0, 0.3, 0))
		a.entities.remove(int(m["id"]))
	a.feedback.emit(pid, "You rake the earth off%s and pull out %d pieces of charcoal (quality %d)." % [
		" all %d piles" % piles.size() if wide else "", count, roundi(q)])
	return {"ok": true, "action": "open_clamp", "count": count, "q": q, "piles": piles.size()}


## Player-facing lines about a clamp (after the woodpile's).
static func describe(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not lit(e):
		var n := group(a, e).size()
		out.append("Earth: %d of %d loads%s" % [mini(loads(a, e), cover_need(a, e)), cover_need(a, e),
			" (%d piles in one wide pit)" % n if n > 1 else (" (in a pit)" if in_pit(a, e) else "")])
		if loads(a, e) >= cover_need(a, e):
			out.append("light it with an ember or a lit torch, or a fire laid against the mound")
		return out
	var left := hours_to_char(a, e)
	if bool(e.get("thin", false)) and left > 0.0:
		out.append("burning through its thin earth: about %d game hours left" % ceili(left))
	elif left > 0.0:
		out.append("charring: about %d game hours left" % ceili(left))
	elif not can_open(a, e):
		out.append("charred, cooling")
	else:
		out.append("charred and cool: E opens it")
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_cover() -> RmbRow:
	return RmbRow.make("charcoal.cover",
		func(c: RmbClick) -> bool: return Charcoal.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Charcoal.use(c.a, c.pid, c.id, c.e, c.addr)).at("woodpile")
