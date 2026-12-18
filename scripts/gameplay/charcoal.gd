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
## its base on at least three of the four sides.
static func in_pit(a: GameAuthority, e: Dictionary) -> bool:
	var p: Vector3 = e["pos"]
	var my := floori(p.y / VoxelDefs.MICRO_SIZE)
	var mx := floori(p.x / VoxelDefs.MICRO_SIZE)
	var mz := floori(p.z / VoxelDefs.MICRO_SIZE)
	var walls := 0
	for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if VoxelDefs.solid(a.world.get_micro(mx + d.x, my, mz + d.y)):
			walls += 1
	return walls >= 3


## Loads of earth this pile needs before it can be lit.
static func cover_need(a: GameAuthority, e: Dictionary) -> int:
	var c := cfg()
	var n := ceili(Woodpiles.weight(e) / maxf(0.1, float(c.get("kg_per_load", 3.0))))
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
	var slow := 0.0
	for st in e.get("stacks", []):
		var wc := _wood_of(st)
		slow = maxf(slow, float(c.get("conditions", {}).get(wc[1], {}).get("time", 1.0)))
	return (float(c.get("base_h", 12.0)) + float(c.get("h_per_kg", 0.6)) * Woodpiles.weight(e)) * maxf(slow, 0.1)


## [pieces of charcoal, quality 0-100] the pile gives when opened.
static func yield_of(a: GameAuthority, e: Dictionary) -> Array:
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
	if in_pit(a, e):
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


## One item of earth onto the pile.
static func cover(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if (e.get("stacks", []) as Array).is_empty():
		return a._fail(pid, "There's no wood under it.")
	if lit(e):
		return a._fail(pid, "It's already charring under its earth.")
	var need := cover_need(a, e)
	if cover_loads(e) >= need:
		return a._fail(pid, "It's covered. Light it through the earth with an ember or a lit torch.")
	var inv := a.inventory(pid)
	var one := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	if not e.has("cover"):
		e["cover"] = []
	(e["cover"] as Array).append(str(one["item"]))
	a.entities.changed(id)
	var have := cover_loads(e)
	var msg := "You heap %s over the woodpile (%d of %d loads%s)." % [ItemDefs.item_name(one["item"]).to_lower(), mini(have, need), need,
		", in a pit" if in_pit(a, e) else ""]
	if have >= need:
		msg += " It's covered: light it through the earth with an ember or a lit torch."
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
			return a._fail(pid, "The amadou has burned out.")
		Inventory.remove(inv, addr, 1)
		a.inventory_changed.emit(pid)
	elif not Lights.is_lit(a, st):
		return a._fail(pid, "Light it with a carried ember or a lit torch.")
	e["lit_h"] = a.clock.hours
	e["char_h"] = char_hours(e)
	# Made wrong (Block: a clamp fails only if it's made wrong): too little
	# earth lets the air in, and the pile burns away to ash, quicker.
	if cover_loads(e) < cover_need(a, e):
		e["thin"] = true
		e["char_h"] = float(e["char_h"]) * float(cfg().get("thin_time", 0.4))
	a.entities.changed(id)
	Journal.note(a, pid, "charcoal")
	if bool(e.get("thin", false)):
		a.feedback.emit(pid, "You push the fire in, but the earth is too thin (%d of %d loads): flames break through and the pile burns hard instead of smouldering." % [cover_loads(e), cover_need(a, e)])
	else:
		a.feedback.emit(pid, "You push the fire in through a gap in the earth and close it up. The pile starts to smoulder: it will char for about %d game hours, then needs to cool." % roundi(float(e["char_h"])))
	return {"ok": true, "action": "light_clamp", "id": id, "hours": float(e["char_h"])}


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
	var y := yield_of(a, e)
	var pos: Vector3 = e["pos"]
	if bool(e.get("thin", false)):
		var ash := ceili(Woodpiles.weight(e) * float(Fires.cfg().get("ash_per_kg", 0.05)) / maxf(0.01, float(GameData.item("wood_ash").get("weight", 0.25))))
		Panning.give_or_drop(a, pid, "wood_ash", ash, pos + Vector3(0, 0.3, 0))
		for it in e.get("cover", []):
			Panning.give_or_drop(a, pid, str(it), 1, pos + Vector3(0, 0.3, 0))
		a.entities.remove(id)
		a.feedback.emit(pid, "Under the earth there's only ash: with too little cover the air got in and the wood burned away. Heap on enough earth before lighting.")
		return {"ok": true, "action": "open_clamp", "count": 0, "failed": true}
	Panning.give_or_drop(a, pid, "charcoal", int(y[0]), pos + Vector3(0, 0.3, 0), float(y[1]))
	for it in e.get("cover", []):
		Panning.give_or_drop(a, pid, str(it), 1, pos + Vector3(0, 0.3, 0))
	a.entities.remove(id)
	a.feedback.emit(pid, "You rake the earth off and pull out %d pieces of charcoal (quality %d)." % [int(y[0]), roundi(float(y[1]))])
	return {"ok": true, "action": "open_clamp", "count": int(y[0]), "q": float(y[1])}


## Player-facing lines about a clamp (after the woodpile's).
static func describe(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not lit(e):
		out.append("Earth: %d of %d loads%s" % [mini(cover_loads(e), cover_need(a, e)), cover_need(a, e), " (in a pit)" if in_pit(a, e) else ""])
		if cover_loads(e) >= cover_need(a, e):
			out.append("light it with an ember or a lit torch")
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
