class_name Lights
extends RefCounted
## M5 lighting (PR 6; Block, question 15 and the fat lamp note): torches and
## fat lamps. Items with a "light" block in data/items.json.
##
## - A torch (rolled bark, pitch, tallow: weak to strong) is lit by
##   right-clicking it onto a burning or glowing fire, or onto another lit
##   torch or lamp set in the ground, or set in the ground and lit with a fire
##   starter and tinder (TorchLighting). It burns its `burn_h` game hours, held
##   in the hand, the off-hand or pushed into the ground (right-click the
##   ground with it). C snuffs a held one and keeps what is left, to relight
##   later. Going under water puts every carried light out. A lit torch
##   right-clicked onto laid tinder lights the fire.
## - A fat lamp (a pecked limestone bowl with a fibre wick) is filled by
##   right-clicking fat onto it where it stands, `fuel_h` per piece up to
##   `fuel_max_h`, and lit like a torch. Empty, it goes out and stays a lamp.
##
## State lives on the stack (or the placed light entity's "stack"): "lit"
## (bool), "burn_h" (hours left when it was last lit or snuffed; a fresh
## torch has none and burns its full time) and "lit_at" (game hours when
## lit). Hours left are worked out from the clock, so nothing ticks; the
## curing pass (burn_out) takes away what has run out. Rain will put lights
## out once weather exists (world generation phase 2).

const PLACED := "light"


static func cfg(item: String) -> Dictionary:
	return GameData.item(item).get("light", {})


static func is_light(item: String) -> bool:
	return not cfg(item).is_empty()


static func is_torch(item: String) -> bool:
	return str(cfg(item).get("kind", "")) == "torch"


static func is_lamp(item: String) -> bool:
	return str(cfg(item).get("kind", "")) == "lamp"


## Fat that fills a lamp.
static func is_fuel(item: String) -> bool:
	return item in (GameData.item("fat_lamp").get("light", {}).get("fuels", []) as Array)


## Game hours of light left in a light stack (counting down while lit).
static func hours_left(a: GameAuthority, st: Dictionary) -> float:
	var c := cfg(str(st.get("item", "")))
	var h := float(st.get("burn_h", c.get("burn_h", 0.0)))
	if bool(st.get("lit", false)):
		h -= a.clock.hours - float(st.get("lit_at", a.clock.hours))
	return maxf(0.0, h)


static func is_lit(a: GameAuthority, st) -> bool:
	return st != null and is_light(str(st.get("item", ""))) and bool(st.get("lit", false)) and hours_left(a, st) > 0.0


## What a lit stack shines with: {"range_m", "energy", "kind"}, or {} when unlit.
static func glow(a: GameAuthority, st) -> Dictionary:
	if not is_lit(a, st):
		return {}
	var c := cfg(str(st["item"]))
	return {"range_m": float(c["range_m"]), "energy": float(c["energy"]), "kind": str(c["kind"])}


## The glow of a stack marked lit, without the clock (a light set down is
## drawn from its entity, which the curing pass changes when it runs out).
static func glow_of(st: Dictionary) -> Dictionary:
	if not bool(st.get("lit", false)) or not is_light(str(st.get("item", ""))):
		return {}
	var c := cfg(str(st["item"]))
	return {"range_m": float(c["range_m"]), "energy": float(c["energy"]), "kind": str(c["kind"])}


## The brighter of the lights the player holds (hand or off-hand), or {}.
static func held_glow(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var best := {}
	for st in [Inventory.held(inv), Inventory.get_slot(inv, "offhand:0")]:
		var g := glow(a, st)
		if not g.is_empty() and (best.is_empty() or float(g["range_m"]) > float(best["range_m"])):
			best = g
	return best


static func _light_on(a: GameAuthority, st: Dictionary) -> void:
	st["burn_h"] = hours_left(a, st)
	st["lit"] = true
	st["lit_at"] = a.clock.hours


static func _light_off(a: GameAuthority, st: Dictionary) -> void:
	st["burn_h"] = hours_left(a, st)
	st["lit"] = false
	st.erase("lit_at")


## "a torch" / "the lamp" text helpers.
static func _name(item: String) -> String:
	return ItemDefs.item_name(item).to_lower()


# --- the right click ------------------------------------------------------------

## Does a right click with `item` at `target` belong to Lights?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if is_light(item):
		if target.get("kind", "") == "entity":
			var e := a.entities.get_entity(int(target["id"]))
			return e.get("type", "") in ["fire", PLACED]
		return target.get("kind", "") == "voxel"
	if is_fuel(item) and target.get("kind", "") == "entity":
		var e := a.entities.get_entity(int(target["id"]))
		return e.get("type", "") == PLACED and is_lamp(str(e["stack"]["item"]))
	return false


static func use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	var item: String = st["item"]
	if target.get("kind", "") == "voxel":
		return place(a, pid, addr, target)
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if is_fuel(item):
		return fill(a, pid, id, e, addr)
	if e["type"] == "fire":
		if is_lit(a, st):
			return light_fire(a, pid, id, e, addr)
		if not str(e["stage"]) in Smokehouses.BURNING and str(e["stage"]) != "tinder":
			return a._fail(pid, "Light it at a burning or glowing fire.")
		return light(a, pid, addr, "the fire")
	# A light set in the ground: light from it, or light it from yours.
	var ps: Dictionary = e["stack"]
	if is_lit(a, st) and not is_lit(a, ps):
		if hours_left(a, ps) <= 0.0:
			return a._fail(pid, "The lamp is empty: fill it with fat first (right-click tallow, animal fat or beeswax onto it)." if is_lamp(ps["item"]) else "That torch has burned down.")
		_light_on(a, ps)
		a.entities.changed(id)
		a.feedback.emit(pid, "You light the %s from yours." % _name(ps["item"]))
		return {"ok": true, "action": "light_placed", "id": id, "position": e["pos"]}
	if not is_lit(a, ps):
		return a._fail(pid, "Neither is lit. Light one at a fire first.")
	return light(a, pid, addr, "the %s" % _name(ps["item"]))


## Light the stack at `addr` from a flame ("the fire", "the torch").
static func light(a: GameAuthority, pid: int, addr: String, from: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if is_lit(a, st):
		return a._fail(pid, "It's already lit (%s left)." % Fires.game_time(hours_left(a, st)))
	if hours_left(a, st) <= 0.0:
		return a._fail(pid, "The lamp is empty: set it down and fill it with fat first." if is_lamp(st["item"]) else "It has burned down.")
	_light_on(a, st)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "The %s catches from %s. It burns for about %s; C snuffs it to save the rest." % [_name(st["item"]), from, Fires.game_time(hours_left(a, st))])
	return {"ok": true, "action": "light", "left_h": hours_left(a, st)}


## A lit torch or lamp right-clicked onto laid tinder lights the fire.
static func light_fire(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var why := Embers.refuse_kindle(e, "")
	if why != "":
		return a._fail(pid, why.strip_edges())
	var ev := Embers.kindle(a, id, e)
	a.feedback.emit(pid, "You hold the flame to the tinder and it catches.%s" % (
		"  The kindling catches." if ev.has("kindling") else "  Put dry kindling (sticks) on it quickly, before the tinder burns out."))
	return {"ok": true, "action": "torch_light", "id": id, "position": e["pos"], "lit": true}


## C: snuff the held light (or the off-hand's) and keep what is left; or say
## how much a snuffed one has left.
static func snuff(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	for addr in [Inventory.selected_addr(inv), "offhand:0"]:
		var st = Inventory.get_slot(inv, addr)
		if is_lit(a, st):
			_light_off(a, st)
			a.inventory_changed.emit(pid)
			a.feedback.emit(pid, "You snuff the %s (%s left). Light it again at a fire, or set it in the ground and light it with a fire starter." % [_name(st["item"]), Fires.game_time(hours_left(a, st))])
			return {"ok": true, "action": "snuff", "left_h": hours_left(a, st)}
	for addr in [Inventory.selected_addr(inv), "offhand:0"]:
		var st = Inventory.get_slot(inv, addr)
		if st != null and is_light(str(st["item"])):
			return a._fail(pid, "It isn't lit (%s left). Light it at a fire, or set it in the ground and light it with a fire starter." % Fires.game_time(hours_left(a, st)))
	return a._fail(pid, "")


## Right-click a light on top of a block: push a torch into the ground, or set
## a lamp down. It keeps burning (or stays out) as it was.
static func place(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set it on top of the ground or a block.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not PlacedThings.is_free(a, pos, 0.3):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": PLACED, "pos": pos, "stack": st}, true)
	var item: String = st["item"]
	var how := "push the %s into the ground" % _name(item) if is_torch(item) else "set the %s down" % _name(item)
	if is_lamp(item) and hours_left(a, st) <= 0.0:
		a.feedback.emit(pid, "You %s. It's empty: right-click tallow, animal fat or beeswax onto it, then light it from a fire or a torch." % how)
	else:
		a.feedback.emit(pid, "You %s%s. E takes it back." % [how, "; it keeps burning" if is_lit(a, st) else ""])
	return {"ok": true, "action": "place_light", "id": id, "position": pos}


## Right-click fat onto a lamp set down: one piece adds fuel_h of light.
static func fill(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var ps: Dictionary = e["stack"]
	var c := cfg(str(ps["item"]))
	var left := hours_left(a, ps)
	if left + float(c["fuel_h"]) > float(c["fuel_max_h"]) + 0.001:
		return a._fail(pid, "The lamp is full (%s of light)." % Fires.game_time(left))
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	ps["burn_h"] = left + float(c["fuel_h"])
	if bool(ps.get("lit", false)):
		ps["lit_at"] = a.clock.hours
	a.entities.changed(id)
	a.feedback.emit(pid, "You press the %s into the lamp's bowl: %s of light.%s" % [_name(st["item"]), Fires.game_time(float(ps["burn_h"])),
		"" if bool(ps.get("lit", false)) else "  Light it from a fire or a lit torch."])
	return {"ok": true, "action": "fill_lamp", "id": id, "left_h": float(ps["burn_h"])}


## E on a light set down: take it back as it is (lit or not).
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var st: Dictionary = e["stack"]
	var why := a._room_for(pid, str(st["item"]))
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, st)
	a.entities.remove(id)
	return {"ok": true, "action": "take_light", "id": id}


## A short description for the HUD hint and inspect text.
static func describe(a: GameAuthority, st: Dictionary) -> String:
	var left := hours_left(a, st)
	if is_lit(a, st):
		return "lit, %s left" % Fires.game_time(left)
	if left <= 0.0:
		return "empty" if is_lamp(str(st["item"])) else "burned down"
	return "out, %s left" % Fires.game_time(left)


# --- going out -------------------------------------------------------------------

## Under water: every light the player carries goes out (keeping what is
## left). Called from the survival step while the player's head is under.
## `text` is what the player is told (rain puts lights out too, Weather).
static func douse(a: GameAuthority, pid: int, text := "The water puts your light out.") -> void:
	var inv := a.inventory(pid)
	var any := false
	for pair in Inventory.stacks(inv):
		if is_lit(a, pair[1]):
			_light_off(a, pair[1])
			any = true
	var off = Inventory.get_slot(inv, "offhand:0")
	if is_lit(a, off):
		_light_off(a, off)
		any = true
	if any:
		a.inventory_changed.emit(pid)
		a.feedback.emit(pid, text)


## Curing pass: lights that have run out. A torch burns away; a lamp stays,
## empty and out.
static func burn_out(a: GameAuthority) -> void:
	for pid in a.players:
		var inv := a.inventory(pid)
		var gone := []
		var addrs := []
		for pair in Inventory.stacks(inv):
			addrs.append(pair[0])
		addrs.append("offhand:0")
		for addr in addrs:
			var st = Inventory.get_slot(inv, addr)
			if st == null or not is_light(str(st["item"])) or not bool(st.get("lit", false)) or hours_left(a, st) > 0.0:
				continue
			gone.append(_name(st["item"]))
			if is_torch(st["item"]):
				Inventory.remove(inv, addr, int(st["count"]))
			else:
				_light_off(a, st)
		if not gone.is_empty():
			a.inventory_changed.emit(pid)
			a.feedback.emit(pid, "Your %s has burned out." % gone[0])
	for e in a.entities.of_type(PLACED):
		var st: Dictionary = e["stack"]
		if bool(st.get("lit", false)) and hours_left(a, st) > 0.0 and Weather.puts_out_light(a, e["pos"]):
			_light_off(a, st)   # rain or snow puts a light set out in the open out
			a.entities.changed(int(e["id"]))
			continue
		if not bool(st.get("lit", false)) or hours_left(a, st) > 0.0:
			continue
		if is_torch(st["item"]):
			a.entities.remove(int(e["id"]))
		else:
			_light_off(a, st)
			a.entities.changed(int(e["id"]))


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	return RmbRow.make("light.use",
		func(c: RmbClick) -> bool: return Lights.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Lights.use(c.a, c.pid, c.addr, c.target)).sent()
