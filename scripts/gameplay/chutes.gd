class_name Chutes
extends RefCounted
## Moving things between stores and machines, step 1 of automation (asked
## for by Block, 2026-12-28: "we need more machines and mechanical
## components to add automation"; questions 100801 to 100804,
## docs/roadmap/automation.md, docs/design/chutes.md):
## - a hopper (`plank_hopper`): a plank box on legs holding a few stacks,
##   which lets them down its spout into whatever stands on the block in
##   front: a machine's or mill's hopper, a chute, a basket or box, another
##   hopper. With its back against a machine or mill it also takes in what
##   that machine makes;
## - a chute (`plank_chute`): a sloping trough a block long; what goes in at
##   its high end (from a hopper, a machine behind it, another chute, or a
##   player's right-click) slides out of its low end onto the next thing;
## - a sorting gate (`sorting_gate`; Block, question 100804 (a)): a chute
##   with a flap, set to one item by right-clicking that item onto it: that
##   item runs straight on, everything else is turned out of its side
##   trough (to its right as you look down the gate).
## Chutes and hoppers are made from planks with stone tools (Block,
## question 100803 (a)).
##
## Things move a batch at a time (Block, question 100802 (a)): when a
## hopper or a chute behind a machine steps, it follows the chutes from its
## spout to the first thing that takes what it holds, and moves as much as
## that thing has room for in one go; nothing lies in a chute between steps,
## so nothing is lost or doubled. Each chute it passed counts the slide
## ("slid", "slid_item"), and the view draws a few of the things sliding down
## it. A chute's low end may meet the next thing on its own block or one
## block lower; nothing goes into a chute's low end.
##
## Stepped in the curing pass near players like the machines (registry
## "step"), so a line nobody watches catches up when a player returns.
##
## An entity {"type": "chute", "kind": "chute", "hopper" or "gate", "pos" (its
## foot, a block's centre), "yaw" (the way things leave it), "stack" (its
## item), "by", and for a hopper "contents" (an Array of slots, null or a
## stack), for a gate "sort" (an item id, or "" to let everything through)}.

const TYPE := "chute"
const ITEMS := {"plank_chute": "chute", "plank_hopper": "hopper", "sorting_gate": "gate"}
## Heights (metres) of the models, tools/items/chute_art.py.
const HEIGHT := {"chute": 0.9, "hopper": 1.6, "gate": 1.05}
## The furthest a batch is followed through chutes, so a loop ends.
const MAX_PATH := 48
const SLOTS := 6


static func is_kit(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func is_piece(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func kind_of(e: Dictionary) -> String:
	return str(e.get("kind", "chute"))


static func item_of(e: Dictionary) -> String:
	return str((e.get("stack", {}) as Dictionary).get("item", "plank_chute"))


static func slots() -> int:
	return int(GameData.item("plank_hopper").get("hopper_slots", SLOTS))


## The block a piece (or a machine, mill or store) stands on.
static func cell_of(e: Dictionary) -> Vector3i:
	var p: Vector3 = e["pos"]
	return Vector3i(floori(p.x), roundi(p.y), floori(p.z))


## The way things leave a piece, as a block step.
static func dir_of(e: Dictionary) -> Vector2i:
	return Machines.walk_dir(e)


## A sorting gate's side trough: to the right of `d` as you look down it.
static func side_of(d: Vector2i) -> Vector2i:
	return Vector2i(d.y, -d.x)


static func _v3(d: Vector2i) -> Vector3i:
	return Vector3i(d.x, 0, d.y)


## The way a gate sends `item`: straight on when it is set to it (or set to
## nothing), out of its side trough otherwise.
static func out_dir(e: Dictionary, item: String) -> Vector2i:
	var d := dir_of(e)
	if kind_of(e) != "gate":
		return d
	var sort := str(e.get("sort", ""))
	if sort == "" or sort == item:
		return d
	return side_of(d)


# --- finding things --------------------------------------------------------

## Our piece standing on block `c`, or {}.
static func at(a: GameAuthority, c: Vector3i) -> Dictionary:
	for e in a.entities.near(Vector3(c.x + 0.5, c.y, c.z + 0.5), 0.75, TYPE):
		if cell_of(e) == c:
			return e
	return {}


## What stands on block `c` that things can go into or come through: our
## piece, a machine or mill, or set-down storage; {} when nothing.
static func thing_at(a: GameAuthority, c: Vector3i) -> Dictionary:
	var e := at(a, c)
	if not e.is_empty():
		return e
	var d := DriveTrain.at_cell(a, c)
	if not d.is_empty() and str(d.get("type", "")) in [Machines.TYPE, Mills.TYPE]:
		return d
	for s in a.entities.near(Vector3(c.x + 0.5, c.y + 0.3, c.z + 0.5), 1.0, "storage"):
		var p: Vector3 = s["pos"]
		if floori(p.x) == c.x and floori(p.z) == c.z and absf(p.y - c.y) < 0.75:
			return s
	return {}


## Where a batch of `item` sent out of block `from` toward `d` ends up:
## {"e": what takes it, "path": [ids of the chutes it slides through]}, or {}
## when the way ends at nothing, at a chute's low end, or loops.
static func route(a: GameAuthority, from: Vector3i, d: Vector2i, item: String) -> Dictionary:
	var path := []
	var c := from + _v3(d)
	for _i in MAX_PATH:
		var e := thing_at(a, c)
		if e.is_empty():
			e = thing_at(a, c + Vector3i(0, -1, 0))   # a step down onto the next thing
		if e.is_empty():
			return {}
		if is_piece(e) and kind_of(e) in ["chute", "gate"]:
			if dir_of(e) == -d or path.has(int(e["id"])):
				return {}   # nothing goes into a chute's low end; a loop stops
			path.append(int(e["id"]))
			d = out_dir(e, item)
			c = cell_of(e) + _v3(d)
			continue
		return {"e": e, "path": path}
	return {}


# --- room and putting in ---------------------------------------------------

## How many of `st` the thing `r` can take now.
static func room_for(a: GameAuthority, r: Dictionary, st: Dictionary) -> int:
	if st.has("contents"):
		return 0   # a container goes in by hand, emptied first
	var item := str(st["item"])
	match str(r.get("type", "")):
		Machines.TYPE:
			var kind := str(r.get("kind", ""))
			if kind == Lathes.KIND:
				return Lathes.room_for(r, st) if Lathes.accepts(r, st) else 0   # blanks for its pattern, and what the craft adds
			if not Machines.accepts(kind, item):
				return 0
			if kind == EdgeRunners.KIND and EdgeRunners.is_grog(item):
				return EdgeRunners.grog_room(r)   # into its own side (question 101910)
			if kind == FullingMills.KIND and FullingMills.refuse(st) != "":
				return 0   # only cloth woven from wool felts
			if kind == "trip_hammer" and Bloomery.is_iron(st) and Forge.blown_near(a, r["pos"], float(Forge.cfg()["trip_m"])).is_empty():
				return 0   # iron only hot from a blown forge beside it (question 99807)
			var load: Dictionary = r.get("load", {})
			if not load.is_empty() and (str(load["item"]) != item or not Inventory.same_kind(load, st)):
				return 0
			return maxi(0, int(Machines.cfg(kind).get("hopper", 64)) - Machines.loaded(r))
		Mills.TYPE:
			if not Mills.grinds(item) or Mills.blocked_stock(r) != "":
				return 0
			var mload: Dictionary = r.get("load", {})
			if not mload.is_empty() and (str(mload["item"]) != item or not Inventory.same_kind(mload, st)):
				return 0
			return maxi(0, int(Mills.cfg().get("hopper", 128)) - Mills.loaded(r))
		"storage":
			if not Storage.is_pit(r) and Storage.refuse_item(Storage.accepts_cfg(r["item"]["item"]), item) != "":
				return 0
			return slot_room(Storage.contents(r), st)
		TYPE:
			if kind_of(r) == "hopper":
				return slot_room(r.get("contents", []), st)
	return 0


## Put `piece` (no more than room_for allows) into `r`.
static func put_into(a: GameAuthority, rid: int, r: Dictionary, piece: Dictionary) -> void:
	match str(r.get("type", "")):
		Machines.TYPE, Mills.TYPE:
			var load: Dictionary = r.get("load", {})
			if EdgeRunners.is_runner(r) and EdgeRunners.is_grog(str(piece["item"])):
				EdgeRunners.put_grog(r, piece)
			elif Lathes.is_lathe(r):
				Lathes.put(r, piece)
			elif load.is_empty():
				r["load"] = piece
				r["work"] = 0.0
			else:
				Inventory.merge_stack(load, piece, int(piece["count"]))
			if Machines.is_machine(r):
				r["w"] = DriveTrain.share_now(a, rid)
			else:
				Mills.refresh_power(a, r, true)
		"storage":
			slot_add(Storage.contents(r), piece)
		TYPE:
			slot_add(r["contents"], piece)
	a.entities.changed(rid)


## Room for `st` in an Array of slots: free slots, and what same stacks can still take.
static func slot_room(arr: Array, st: Dictionary) -> int:
	var lim := Inventory.stack_limit(str(st["item"]))
	var n := 0
	for s in arr:
		if s == null:
			n += lim
		elif Inventory.same_kind(s, st) and Spoilage.close(s, st):
			n += maxi(0, lim - int(s["count"]))
	return n


## Add `st` to an Array of slots, onto same stacks first, then into free
## slots; returns how many went in.
static func slot_add(arr: Array, st: Dictionary) -> int:
	var left := int(st["count"])
	var lim := Inventory.stack_limit(str(st["item"]))
	var rest := st.duplicate(true)
	var added := 0
	for s in arr:
		if left <= 0:
			break
		if s == null or not Inventory.same_kind(s, st) or not Spoilage.close(s, st):
			continue
		var n := mini(lim - int(s["count"]), left)
		if n > 0:
			Inventory.merge_stack(s, Inventory.piece_of(rest, n), n)
			Inventory.drop_front(rest, n)
			left -= n
			added += n
	for i in arr.size():
		if left <= 0:
			break
		if arr[i] != null:
			continue
		var piece := Inventory.piece_of(rest, mini(left, lim))
		arr[i] = piece
		Inventory.drop_front(rest, int(piece["count"]))
		left -= int(piece["count"])
		added += int(piece["count"])
	return added


## Send up to `most` of `src` out of block `from` toward `d`: follow the
## chutes, put as much as the end takes, count the slide on each chute.
## Takes what went off the front of `src`; returns how many.
static func send(a: GameAuthority, from: Vector3i, d: Vector2i, src: Dictionary, most: int) -> int:
	if src.is_empty() or int(src.get("count", 0)) <= 0:
		return 0
	var r := route(a, from, d, str(src["item"]))
	if r.is_empty():
		return 0
	var to: Dictionary = r["e"]
	var n := mini(mini(most, int(src["count"])), room_for(a, to, src))
	if n <= 0:
		return 0
	var piece := Inventory.piece_of(src, n)
	Inventory.drop_front(src, n)
	put_into(a, int(to["id"]), to, piece)
	for cid in r["path"]:
		var ce := a.entities.get_entity(int(cid))
		if ce.is_empty():
			continue
		ce["slid"] = int(ce.get("slid", 0)) + 1
		ce["slid_item"] = str(piece["item"])
		a.entities.changed(int(cid))
	return n


## What a machine or mill on block `c` has made, sent toward `d` (a chute
## behind it) or into `into` (a hopper with its back to it). True if any moved.
static func _pull(a: GameAuthority, c: Vector3i, d: Vector2i, into: Dictionary) -> bool:
	var m := DriveTrain.at_cell(a, c)
	if m.is_empty() or not str(m.get("type", "")) in [Machines.TYPE, Mills.TYPE]:
		return false
	var done: Array = m.get("done", [])
	if done.is_empty():
		return false
	var moved := false
	for i in range(done.size() - 1, -1, -1):
		var st: Dictionary = done[i]
		var n := 0
		if into.is_empty():
			n = send(a, c, d, st, int(st["count"]))
		else:
			var piece := Inventory.piece_of(st, mini(int(st["count"]), slot_room(into["contents"], st)))
			if int(piece["count"]) > 0:
				n = slot_add(into["contents"], piece)
				Inventory.drop_front(st, n)
		if n > 0:
			moved = true
		if int(st["count"]) <= 0:
			done.remove_at(i)
	if moved:
		a.entities.changed(int(m["id"]))
	return moved


# --- working ---------------------------------------------------------------

## The curing pass: a hopper takes in what the machine behind it made and
## lets its stacks down its spout; a chute or gate takes what the machine
## behind its high end made. True when anything moved.
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	if hours <= 0.0:
		return false
	var c := cell_of(e)
	var d := dir_of(e)
	var moved := false
	if kind_of(e) == "hopper":
		var arr: Array = e["contents"]
		if _pull(a, c - _v3(d), d, e):
			moved = true
		for i in arr.size():
			var st = arr[i]
			if st == null:
				continue
			if send(a, c, d, st, int(st["count"])) > 0:
				moved = true
			if int(st["count"]) <= 0:
				arr[i] = null
	elif _pull(a, c - _v3(d), d, {}):
		moved = true
	if moved:
		a.entities.changed(id)
	return moved


# --- carrying under power --------------------------------------------------

## Where a belt conveyor or bucket elevator lets things off: the block it
## stands on for a conveyor (things leave its far end), two blocks up for an
## elevator's spout, then one up (the next thing may stand a block lower than
## where they leave, so an elevator tips into a hopper standing beside it).
static func outlets(e: Dictionary) -> Array:
	var c := cell_of(e)
	if str(e.get("kind", "")) == "elevator":
		return [c + Vector3i(0, 2, 0), c + Vector3i(0, 1, 0)]
	return [c]


## The curing pass for a belt conveyor or bucket elevator (a Machines kind,
## so it joins a mill's drive like any machine; Block, question 100803 (a)):
## the power reaching it does kj_per_kg of work for each kg carried, and what
## that pays for leaves its outlet down the chutes to the next thing, as much
## as that has room for (Block, question 100802 (a): a batch at a time).
static func carry(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	var load: Dictionary = e.get("load", {})
	var old := float(e.get("w", 0.0))
	if load.is_empty():
		e["work"] = 0.0
		if old != 0.0:
			e["w"] = 0.0
			return true
		return false
	var joules := DriveTrain.energy_j(a, id, hours)
	var w := DriveTrain.share_now(a, id)
	e["w"] = w
	var shown := (w > 0.0) != (old > 0.0) or absf(w - old) > float(Mills.cfg().get("redraw_share", 0.2)) * maxf(old, 1.0)
	if joules <= 0.0:
		return shown
	var c := Machines.cfg(str(e.get("kind", "")))
	var each := maxf(1.0, float(GameData.item(str(load["item"])).get("weight", 0.05)) * float(c.get("kj_per_kg", 1.0)) * 1000.0)
	e["work"] = float(e.get("work", 0.0)) + joules
	var can := mini(int(load["count"]), floori(float(e["work"]) / each))
	if can <= 0:
		return shown
	var d := dir_of(e)
	var moved := 0
	for from in outlets(e):
		if not route(a, from, d, str(load["item"])).is_empty():
			moved = send(a, from, d, load, can)
			break
	if moved > 0:
		e["work"] = float(e["work"]) - float(moved) * each
	if int(load.get("count", 0)) <= 0:
		e["load"] = {}
		e["work"] = 0.0
		e["w"] = 0.0
		e["carried"] = int(e.get("carried", 0)) + 1
		return true
	if moved > 0:
		e["carried"] = int(e.get("carried", 0)) + 1
	else:
		e["work"] = minf(float(e["work"]), each * float(int(load["count"])))   # blocked: no more work banked than the load needs
	return shown or moved > 0


# --- placing ---------------------------------------------------------------

## Where a piece set down on this target stands: its block's centre on the
## top of the ground, or a NAN vector.
static func place_at(target: Dictionary) -> Vector3:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Vector3(NAN, NAN, NAN)
	var mc: Vector3i = target["micro"]
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	return Vector3((mc.x >> 1) + 0.5, top, (mc.z >> 1) + 0.5)


## Where a hopper, chute or gate set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var kind: String = ITEMS[item]
	var pos := place_at(target)
	if is_nan(pos.x):
		return Systems.no("Set it down on top of the ground.")
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	var c := Vector3i(floori(pos.x), roundi(pos.y), floori(pos.z))
	if not at(a, c).is_empty() or not DriveTrain.at_cell(a, c).is_empty():
		return Systems.no("There's a piece there already.")
	var mc: Vector3i = target["micro"]
	var tall := ceili(float(HEIGHT[kind]) / VoxelDefs.MICRO_SIZE)
	for my in range(mc.y + 1, mc.y + 1 + tall):
		for dx in 2:
			for dz in 2:
				if a.world.get_micro(c.x * 2 + dx, my, c.z * 2 + dz) != VoxelDefs.AIR:
					return Systems.no("No room for it here.")
	if not PlacedThings.is_free(a, pos, 0.45):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	var yaw := roundf(atan2(look.x, look.z) / (PI * 0.5)) * PI * 0.5
	var e := {"type": TYPE, "kind": kind, "pos": pos, "yaw": yaw}
	if kind == "hopper":
		var arr := []
		arr.resize(slots())
		e["contents"] = arr
	if kind == "gate":
		e["sort"] = ""
	return {"why": "", "e": e, "turn": yaw}


## Right-click a hopper, chute or gate onto the top of the ground: things
## leave it the way you face.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_kit(str(st["item"])):
		return a._fail(pid, "")
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var kind := str(e["kind"])
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	e["by"] = pid
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	var line := {
		"chute": "You set the chute down, falling away from you: what goes in its high end slides out of its low end onto the next thing.",
		"hopper": "You set the hopper down with its spout away from you: what you put in it goes down the spout into whatever stands in front.",
		"gate": "You set the sorting gate down. Right-click a thing onto it to choose what runs straight on; everything else goes out of its side trough.",
	}
	a.feedback.emit(pid, str(line[kind]))
	return {"ok": true, "action": "set_chute", "id": id, "kind": kind}


# --- using -----------------------------------------------------------------

## Right-click with something held: into a hopper; a gate is set to it; into
## a chute's high end it slides on at once.
static func use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb(e))):
		return a._fail(pid, "Too far away.")
	var inv := a.inventory(pid)
	var item := str(st["item"])
	match kind_of(e):
		"gate":
			e["sort"] = item
			a.entities.changed(id)
			a.feedback.emit(pid, "You hang a %s on the gate's peg: it runs straight on, everything else goes out of the side." % ItemDefs.item_name(item).to_lower())
			return {"ok": true, "action": "set_sort", "id": id, "item": item}
		"hopper":
			var room := mini(room_for(a, e, st), int(st["count"]))
			if st.has("contents"):
				return a._fail(pid, "Containers don't go down a hopper.")
			if room <= 0:
				return a._fail(pid, "The hopper is full.")
			var piece := Inventory.remove(inv, addr, room)
			a.inventory_changed.emit(pid)
			slot_add(e["contents"], piece)
			a.entities.changed(id)
			a.feedback.emit(pid, "You tip %d %s into the hopper." % [int(piece["count"]), ItemDefs.item_name(item).to_lower()])
			return {"ok": true, "action": "fill_hopper", "id": id, "count": int(piece["count"])}
	var d := dir_of(e)
	var piece2 := Inventory.piece_of(st, int(st["count"]))
	var n := send(a, cell_of(e) - _v3(d), d, piece2, int(st["count"]))
	if n <= 0:
		return a._fail(pid, "There's nothing at the foot of the chute that takes it.")
	Inventory.remove(inv, addr, n)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You drop %d %s in and they slide away." % [n, ItemDefs.item_name(item).to_lower()])
	return {"ok": true, "action": "into_chute", "id": id, "count": n}


## E: a hopper gives its last stack back, then itself; a gate set to a thing
## is cleared first; then the piece is picked up. Hold E repeats it.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb(e))):
		return a._fail(pid, "Too far away.")
	if kind_of(e) == "hopper":
		var arr: Array = e["contents"]
		for i in range(arr.size() - 1, -1, -1):
			var st = arr[i]
			if st == null:
				continue
			var n := a.give_stack(pid, st)
			if n <= 0:
				return a._fail(pid, a._room_for(pid, str(st["item"])))
			st["count"] = int(st["count"]) - n
			if int(st["count"]) <= 0:
				arr[i] = null
			a.entities.changed(id)
			return {"ok": true, "action": "take_back", "item": st["item"], "count": n}
	if kind_of(e) == "gate" and str(e.get("sort", "")) != "":
		e["sort"] = ""
		a.entities.changed(id)
		a.feedback.emit(pid, "You take the peg off the gate: everything runs straight on now.")
		return {"ok": true, "action": "clear_sort", "id": id}
	var ms: Dictionary = e.get("stack", Quality.make_stack(item_of(e), 1))
	if a.give_stack(pid, ms.duplicate(true)) <= 0:
		return a._fail(pid, a._room_for(pid, str(ms["item"])))
	a.entities.remove(id)
	Ownership.tell_owner(a, e, pid, "took your %s." % ItemDefs.item_name(item_of(e)).to_lower())
	return {"ok": true, "action": "take_chute", "item": ms["item"]}


static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	return AABB(p - Vector3(0.48, 0.0, 0.48), Vector3(0.96, float(HEIGHT.get(kind_of(e), 1.0)), 0.96))


## Player-facing lines: the name, then what it holds or is set to.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray([ItemDefs.item_name(item_of(e))])
	match kind_of(e):
		"hopper":
			var held := []
			for st in e.get("contents", []):
				if st != null:
					held.append(Inventory.label(st).to_lower())
			out.append("empty: right-click things into it" if held.is_empty() else "holds %s" % ", ".join(held))
		"gate":
			var sort := str(e.get("sort", ""))
			out.append("lets everything run straight on" if sort == "" else "%s runs straight on, the rest goes out of the side" % ItemDefs.item_name(sort).to_lower())
		_:
			out.append("what goes in its high end slides out of its low end")
	return out


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"use_on": use_on,
			"step": step,
			"hint": ChuteHints.fill,
			"mesh": ChuteViews.mesh_for,
			"restyle": ChuteViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_kit, set_down],
		"plan_item": plan_at,
		"rmb_hint": ChuteHints.rmb_use,
		"rmb_set_down": ChuteHints.rmb_set_down,
		"views": [ChuteViews],
	}
