class_name Woodpiles
extends RefCounted
## Woodpiles (Milestone 4, decided by Block): wood dries only stacked in a
## woodpile. Carried wood and logs lying out don't season. Called through
## GameAuthority, so every change still goes through it.
##
## A woodpile is an entity {"type": "woodpile", "pos", "stacks": [stack]},
## each stack an ordinary inventory stack (item, count, q, state, cure).
## Right-click firewood onto the ground to start one; right-click any wood
## (data/fire.json woodpile_items) onto it to stack it; E takes a piece
## back, or opens a list of the kinds in it to pick from; hold E takes the
## whole pile (TakeUp). Rain doesn't exist yet: when weather comes, a pile has to be
## out of the rain to dry (a roof helps but isn't required).


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func make_pile(pos: Vector3) -> Dictionary:
	return {"type": "woodpile", "pos": pos, "stacks": []}


static func stackable(item_id: String) -> bool:
	return (cfg().get("woodpile_items", []) as Array).has(item_id)


## Firewood starts a pile when right-clicked onto the ground (raw timber and
## sticks are craft stock, so right-click lays them as a workpiece instead).
## A peat turf starts one too: a peat stack is a woodpile of turves (Block,
## question 2517: cut peat dries stacked on the ground like a woodpile).
static func starts_pile(item_id: String) -> bool:
	return item_id == "firewood" or bool(GameData.item(item_id).get("starts_pile", false))


## The category of a stack's first part ("wood", "peat"), "" with no parts.
static func _category(st: Dictionary) -> String:
	var parts: Array = st.get("state", {}).get("parts", [])
	return str(GameData.material(str(parts[0]["material"])).get("category", "")) if not parts.is_empty() else ""


## Dry enough to burn well: dry wood, or peat that has dried.
static func stack_dry(st: Dictionary) -> bool:
	if not _category(st) in ["wood", ""]:   # peat, and the moor's brushwood (heather, gorse)
		return Fires.piece_dry(st["state"]["parts"][0])
	return Fires.stack_dry(st)


## True when the pile holds only peat turves: it is called and drawn as a peat stack.
static func is_peat_stack(e: Dictionary) -> bool:
	var stacks: Array = e.get("stacks", [])
	if stacks.is_empty():
		return false
	for st in stacks:
		if _category(st) != "peat":
			return false
	return true


static func max_kg() -> float:
	return float(cfg()["woodpile_max_kg"])


static func weight(e: Dictionary) -> float:
	var w := 0.0
	for st in e["stacks"]:
		w += Inventory.stack_weight(st)
	return w


## Visual and pick height: grows with the wood stacked, up to about 0.8 m.
static func height(e: Dictionary) -> float:
	return clampf(0.12 + 0.68 * weight(e) / maxf(max_kg(), 0.001), 0.12, 0.8)


static func piece_count(e: Dictionary) -> int:
	var n := 0
	for st in e["stacks"]:
		n += int(st["count"])
	return n


## Right-click firewood on top of the ground: start a pile there.
static func lay_new(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Stack firewood on top of the ground.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	if a.world.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER:
		return a._fail(pid, "Not in the water.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for p in a.entities.near(pos, 0.9, "woodpile"):
		return add(a, pid, int(p["id"]), p, addr)
	if not PlacedThings.is_free(a, pos, 0.8):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var id := a.entities.add(make_pile(pos), true)
	var res := add(a, pid, id, a.entities.get_entity(id), addr)
	if not res.get("ok", false):
		a.entities.remove(id)
	return res


## Right-click wood onto a pile: one piece goes on. `whole` (Shift held): as
## much of the stack in hand as fits under the pile's weight (Block, question
## 2316, matching question 2303's fires); what doesn't fit stays in the hand.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, whole := false) -> Dictionary:
	# Ground placement near an existing pile also enters here, bypassing
	# Charcoal.use. Refuse covered or burning clamps before touching the wood.
	if Charcoal.is_clamp(e):
		return a._fail(pid, "Earth is going on this pile for charcoal: no more wood goes on. Take the earth off with E first.")
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if not stackable(item):
		return a._fail(pid, "Only wood goes on a woodpile (raw timber, firewood, kindling, scraps or sticks).")
	var unit := Inventory.unit_weight(item)
	if weight(e) + unit > max_kg() + 0.0001:
		return a._fail(pid, "The woodpile is full (%s). Start another one." % Units.mass(max_kg()))
	var n := 0
	var last := {}
	while true:
		Bundles.worst_to_front(st)   # the worst stick for carving is stacked first (Kyle, question 822)
		last = Inventory.remove(inv, addr, 1)
		_put(e, last)
		n += 1
		if not whole:
			break
		st = Inventory.get_slot(inv, addr)
		if st == null or str(st["item"]) != item or weight(e) + unit > max_kg() + 0.0001:
			break
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var line := Curing.describe_line(last)
	var nm := ItemDefs.item_name(item).to_lower()
	if n > 1:
		nm = "%s (x%d)" % [nm, n]
	var left = Inventory.get_slot(inv, addr)
	var full := whole and left != null and str(left["item"]) == item
	a.feedback.emit(pid, "Stacked the %s on the woodpile (%d pieces).%s%s" % [nm, piece_count(e),
		"  The pile is full (%s): the rest stays in your hand." % Units.mass(max_kg()) if full else "",
		"  It dries here: %s." % line if line != "" else ""])
	return {"ok": true, "action": "stack", "id": id, "position": e["pos"], "count": n}


## Merge a piece into the pile's stacks (same item, wood and condition merge,
## and sticks of any tree when equally dry; seasoning progress averages, as
## in the inventory).
static func _put(e: Dictionary, piece: Dictionary) -> void:
	for st in e["stacks"]:
		if Inventory.same_kind(st, piece):
			Inventory._merge(st, piece, int(piece["count"]))   # bundles keep their tally (Bundles)
			return
	(e["stacks"] as Array).append(piece.duplicate(true))


## Index of the driest stack: seasoned or dead wood first, then the green
## stack furthest along.
static func driest(e: Dictionary) -> int:
	var best := -1
	var best_v := -1.0
	var stacks: Array = e["stacks"]
	for i in stacks.size():
		var v := _dryness(stacks[i])
		if v > best_v:
			best_v = v
			best = i
	return best


static func _dryness(st: Dictionary) -> float:
	return 1000.0 if stack_dry(st) else float(st.get("cure", 0.0))


## The pile's stacks, driest first (the order the woodpile list shows).
static func by_dryness(e: Dictionary) -> Array:
	var out: Array = (e["stacks"] as Array).duplicate()
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _dryness(x) > _dryness(y))
	return out


## E on a pile. One kind of wood in it: take back a piece of it. Several
## kinds: open the woodpile list, where the player picks which to take
## (asked for by Block after the 2026-12-19 playtest). An empty pile goes.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var stacks: Array = e["stacks"]
	if stacks.is_empty():
		a.entities.remove(id)
		return {"ok": true, "action": "inspect"}
	if stacks.size() > 1:
		return {"ok": true, "action": "open_woodpile", "id": id}
	var item := str(stacks[0]["item"])
	if take(a, pid, id, e, 0, 1) == 0:
		return a._fail(pid, a._room_for(pid, item))
	return {"ok": true, "action": "take", "item": item}


## The woodpile list sends a snapshot key for the row the player saw.
## Normal progress towards seasoning is not a change of kind; all other
## stack data (including count, front kind and bundle tally) must still match.
static func selection_key(st: Dictionary) -> String:
	var row := st.duplicate()
	row.erase("cure")
	return JSON.stringify(row, "", true, true).sha256_text()


## Take `count` pieces (-1: as many as fit) from the exact row that was shown.
## Refuse an outdated selection rather than substituting another stack.
static func take_chosen(a: GameAuthority, pid: int, id: int, index: int, selection: String, count: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if e.get("type", "") != "woodpile" or Charcoal.is_clamp(e):
		return a._fail(pid, "The woodpile is gone.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var stacks: Array = e["stacks"]
	if index < 0 or index >= stacks.size() or selection_key(stacks[index]) != selection:
		return a._fail(pid, "The woodpile has changed. Choose the wood again.")
	var item := str(stacks[index]["item"])
	var n := take(a, pid, id, e, index, count)
	if n == 0:
		return a._fail(pid, a._room_for(pid, item))
	a.feedback.emit(pid, "You take %d %s off the woodpile." % [n, ItemDefs.item_name(item).to_lower()])
	return {"ok": true, "action": "take", "item": item, "count": n}


## Move up to `count` pieces (-1: all that fit) of stack `i` into the
## player's inventory. Returns how many moved; an emptied pile goes.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary, i: int, count: int) -> int:
	var st: Dictionary = e["stacks"][i]
	var want := int(st["count"]) if count < 0 else mini(count, int(st["count"]))
	if want <= 0:
		return 0
	var some := Inventory.piece_of(st, want)
	var n := a.give_stack(pid, some)
	if n <= 0:
		return 0
	Inventory.drop_front(st, n)
	if int(st["count"]) <= 0:
		(e["stacks"] as Array).remove_at(i)
	if (e["stacks"] as Array).is_empty():
		a.entities.remove(id)
	else:
		a.entities.changed(id)
	return n


## Season everything in the pile by `hours`. True if anything changed condition.
static func cure(e: Dictionary, hours: float) -> bool:
	var changed := false
	for st in e["stacks"]:
		if Curing.advance(st, hours, Curing.WOODPILE):
			changed = true
	if changed:
		# Freshly seasoned stacks may now match a stack already there.
		var old: Array = e["stacks"]
		e["stacks"] = []
		for st in old:
			_put(e, st)
	return changed


## Player-facing lines: what's in the pile and how dry it is.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("%s: %d pieces, %s of %s." % ["Peat stack" if is_peat_stack(e) else "Woodpile", piece_count(e), Units.mass(weight(e)), Units.mass(max_kg())])
	for st in e["stacks"]:
		var line := Curing.describe_line(st)
		var cond: String = st["state"]["parts"][0]["condition"] if not (st.get("state", {}).get("parts", []) as Array).is_empty() else ""
		out.append("%d %s %s%s" % [int(st["count"]), GameData.condition(_category(st) if _category(st) != "" else "wood", cond).get("name", cond).to_lower(),
			ItemDefs.item_name(st["item"]).to_lower(), (": " + line) if line != "" else " (dry)"])
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_add() -> RmbRow:
	# Shift: as much as fits (question 2316).
	return RmbRow.make("woodpile.add",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return Woodpiles.add(c.a, c.pid, c.id, c.e, c.addr, c.lay())).at("woodpile")


static func rmb_start() -> RmbRow:
	return RmbRow.make("woodpile.start",
		func(c: RmbClick) -> bool: return Woodpiles.starts_pile(c.item),
		func(c: RmbClick) -> Dictionary: return Woodpiles.lay_new(c.a, c.pid, c.addr, c.target)).sent()
