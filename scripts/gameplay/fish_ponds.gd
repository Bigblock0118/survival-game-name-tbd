class_name FishPonds
extends RefCounted
## Fish ponds (asked for by Kyle, 2026-12-24: "maybe fish farms as well";
## docs/design/fish-ponds.md). Numbers in data/animals.json "fish_ponds".
##
## A fish taken out of a basket trap or net while you carry a water container
## holding at least `carry_water_l` of water comes out alive, as a live item
## (Husbandry's live items: `live_<species>`). Out of water it lives only
## `dies_h` game hours (`Husbandry.step_live_stack`): then it is a carcass, as
## if you had taken it dead. Right-clicked onto water it is let go there:
## into a closed pond it is kept (`kept`, like a penned animal); into open
## water it swims off wild.
##
## A pond is closed when the water it is in is cut off from any current and
## from the sea and is no bigger than `max_cells` blocks across its surface
## (`pond_of`: a fill over the top water blocks, 4 ways). A kept fish in a
## closed pond feeds itself; in open water (a channel cut through to the
## river) it swims off after `Husbandry`'s escape_h.
##
## Kept fish of the species in `breeds` spawn in their `spawn_months`
## (Calendar months) every `breed_days` while there is room (`space_per`
## blocks of surface a fish): the fry are drawn small (`young` size) and
## grow up over `grow_days`. Trout and eels live in a pond but don't spawn
## there (trout need running gravel, eels go to the sea).
##
## A basket trap or net set in a closed pond also catches its kept fish:
## each game hour `catch_h[kind]` for each kept fish within `catch_m`.

const POND_META := "survival_fish_pond_memo"


static func cfg() -> Dictionary:
	return GameData.animals_cfg("fish_ponds")


## Can this species be kept in a pond (does it have a live item)?
static func keepable(species: String) -> bool:
	return Husbandry.live_item(species, false) != "" and str(Animals.spec(species).get("habitat", "")) == "water"


static func is_fish(e: Dictionary) -> bool:
	return str(Animals.spec(str(e.get("species", ""))).get("habitat", "")) == "water"


## The top water block of the water at p (y), or -1 if p isn't in water.
static func _top(a: GameAuthority, p: Vector3) -> int:
	var x := floori(p.x)
	var z := floori(p.z)
	var y := floori(p.y)
	var guard := 0
	while a.world.get_block(x, y, z) != VoxelDefs.WATER and guard < 2:
		y -= 1
		guard += 1
	if a.world.get_block(x, y, z) != VoxelDefs.WATER:
		return -1
	while y < a.world.size_blocks.y - 1 and a.world.get_block(x, y + 1, z) == VoxelDefs.WATER:
		y += 1
	return y


## The pond the water at p belongs to: {"closed", "cells" (Array of
## Vector2i), "inside" (set of them), "water", "cover", "space_per", "y"},
## the shape Husbandry reads for a pen. Memoised by start block until the
## world is edited.
static func pond_of(a: GameAuthority, p: Vector3) -> Dictionary:
	var c := cfg()
	var cap := int(c.get("max_cells", 900))
	var y := _top(a, p)
	var start := Vector2i(floori(p.x), floori(p.z))
	var memo: Dictionary = Engine.get_meta(POND_META) if Engine.has_meta(POND_META) else {}
	if int(memo.get("edits", -1)) != a.world.edit_count or int(memo.get("world", 0)) != a.world.get_instance_id():
		memo = {"edits": a.world.edit_count, "world": a.world.get_instance_id(), "by": {}}
		Engine.set_meta(POND_META, memo)
	var key := Vector3i(start.x, y, start.y)
	var by: Dictionary = memo["by"]
	if by.has(key):
		return by[key]
	var out := {"closed": false, "cells": [], "inside": {}, "water": true, "cover": false, "y": y,
		"space_per": int(c.get("space_per", 6))}
	if y < 0:
		return out
	var still := float(Animals.cfg("currents").get("still_mps", 0.05))
	var inside := {start: true}
	var queue: Array[Vector2i] = [start]
	var cells: Array[Vector2i] = []
	var closed := true
	while not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		cells.append(k)
		if cells.size() > cap or Sea.at(a.world, k.x, k.y) or a.world.flow_at(k.x, k.y).length() > still:
			closed = false
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := k + d
			if inside.has(n) or a.world.get_block(n.x, y, n.y) != VoxelDefs.WATER:
				continue
			inside[n] = true
			queue.append(n)
	out["closed"] = closed
	out["cells"] = cells
	out["inside"] = inside
	if closed:
		for k: Vector2i in cells:
			by[Vector3i(k.x, y, k.y)] = out
	else:
		by[key] = out
	return out


## Is a water container with enough plain water carried (to take a fish alive)?
static func carries_water(a: GameAuthority, pid: int) -> bool:
	var need := float(cfg().get("carry_water_l", 1.0))
	var inv := a.inventory(pid)
	var addrs: Array = Inventory.addresses(inv)
	addrs.append("offhand:0")
	for addr in addrs:
		var st = Inventory.get_slot(inv, addr)
		if st == null or not WaterContainers.holds_water(str(st["item"])):
			continue
		if Liquids.kind(st) == Liquids.WATER and WaterContainers.water_l(st) >= need:
			return true
	return false


## E on a basket trap or net holding a fish that can be kept, carrying water:
## take it out alive. {} when it doesn't apply (take it as a carcass).
static func take_alive(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var sp := str(e.get("catch", ""))
	if sp == "" or not (cfg().get("live_traps", []) as Array).has(str(e.get("kind", ""))):
		return {}
	if not keepable(sp) or not carries_water(a, pid):
		return {}
	var got := Husbandry.take_live(a, pid, sp, false)
	if not bool(got.get("ok", false)):
		return {}
	e["catch"] = ""
	e["rolled_h"] = a.clock.hours
	a.entities.changed(id)
	if not bool(e.get("pond", false)):
		WildStocks.take(a, sp, e["pos"], 1, false, pid)
	e.erase("pond")
	var nm := Traps.trap_name(str(e["kind"]))
	Ownership.tell_owner(a, e, pid, "took a live %s out of your %s." % [Animals.name_of({"species": sp}).to_lower(), nm])
	a.feedback.emit(pid, "You lift a %s out alive into the water you carry. Let it go into a pond soon (right-click the water): out of water it lives only a few hours.  The %s is set again." % [
		Animals.name_of({"species": sp}).to_lower(), nm])
	return {"ok": true, "action": "take_live", "species": sp, "item": got["item"]}


## Right-click a live fish onto water: let it go, kept in a closed pond.
static func release(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var lv := Husbandry.live_of(str(st["item"]))
	var mc: Vector3i = target.get("micro", Vector3i.ZERO)
	if target.get("kind", "") != "water" or a.world.get_micro(mc.x, mc.y, mc.z) != VoxelDefs.WATER:
		return a._fail(pid, "Let it go into water: right-click a pond.")
	var pos := GameAuthority.micro_center(mc)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var e := Animals.make(str(lv["species"]), pos)
	var pond := pond_of(a, pos)
	var nm := Animals.name_of(e).to_lower()
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	if not bool(pond["closed"]):
		var wid := a.entities.add(e)
		a.feedback.emit(pid, "The %s swims off into open water. A fish is only kept in a pond with no stream running in or out." % nm)
		return {"ok": true, "action": "let_go", "id": wid, "kept": false}
	e["kept"] = true
	e["owner"] = pid
	e["fed"] = 1.0
	e["health"] = float(st.get("health", 80.0))
	e["born_h"] = float(st.get("born_h", a.clock.hours - 24.0 * 30.0))
	e["need_h"] = a.clock.hours
	e["bred_h"] = a.clock.hours
	var id := a.entities.add(e)
	var n := kept_in(a, pond).size()
	a.feedback.emit(pid, "You let the %s go into the pond. %d fish %s kept here now.%s" % [nm, n, "is" if n == 1 else "are",
		"" if breeds(str(lv["species"])) else "  It lives here, but won't spawn in a pond."])
	return {"ok": true, "action": "let_out", "id": id, "kept": true}


static func breeds(species: String) -> bool:
	return (cfg().get("breeds", []) as Array).has(species)


## The kept fish in a pond.
static func kept_in(a: GameAuthority, pond: Dictionary) -> Array:
	var inside: Dictionary = pond["inside"]
	var out := []
	var cells: Array = pond["cells"]
	if cells.is_empty():
		return out
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for k: Vector2i in cells:
		lo = Vector2(minf(lo.x, k.x), minf(lo.y, k.y))
		hi = Vector2(maxf(hi.x, k.x + 1), maxf(hi.y, k.y + 1))
	var mid := (lo + hi) * 0.5
	for o in a.entities.within_xz(Vector3(mid.x, 0.0, mid.y), (hi - lo).length() * 0.5 + 1.0, ["animal"]):
		if not Husbandry.is_kept(o) or not is_fish(o):
			continue
		var p: Vector3 = o["pos"]
		if inside.has(Vector2i(floori(p.x), floori(p.z))):
			out.append(o)
	return out


## Is it the fish's spawning time (its spawn_months)?
static func spawning(a: GameAuthority, species: String) -> bool:
	var span: Array = (cfg().get("spawn_months", {}) as Dictionary).get(species, [])
	return span.size() == 2 and FishWaters.in_months(span, Calendar.month(a.clock.hours))


## A trap or net in a closed pond: maybe one of its kept fish this hour.
## Returns the species caught ("" = none) and removes that fish.
static func trap_roll(a: GameAuthority, id: int, e: Dictionary, hour: int) -> String:
	var chance := float((cfg().get("catch_h", {}) as Dictionary).get(str(e.get("kind", "")), 0.0))
	if chance <= 0.0:
		return ""
	var pos: Vector3 = e["pos"]
	var r := float(cfg().get("catch_m", 6.0))
	var k := 0
	for o in a.entities.within_xz(pos, r, ["animal"]):
		if not Husbandry.is_kept(o) or not is_fish(o) or Husbandry.is_young(o):
			continue
		k += 1
		if WorldGenerator.hash3(id, hour, 300 + k, 7717) < chance:
			var sp := str(o["species"])
			a.entities.remove(int(o["id"]))
			return sp
	return ""


## The pond line for a kept fish's target box.
static func describe(a: GameAuthority, e: Dictionary) -> String:
	var pond := pond_of(a, e["pos"])
	if not bool(pond["closed"]):
		return "kept, but the water here runs off: it will swim away"
	var n := kept_in(a, pond).size()
	return "kept in your pond (%d fish)" % n


# --- right click (RmbTable) ----------------------------------------------


static func rmb_release() -> RmbRow:
	# A live fish into a pond.
	return RmbRow.make("fish.release",
		func(c: RmbClick) -> bool: return Husbandry.is_live_item(c.item) and FishPonds.is_fish({"species": str(Husbandry.live_of(c.item).get("species", ""))}),
		func(c: RmbClick) -> Dictionary: return FishPonds.release(c.a, c.pid, c.addr, c.target))
