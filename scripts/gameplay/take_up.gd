class_name TakeUp
## Hold E on a placed thing: pick it up whole, with what is in or on it
## (asked for by Block after the 2026-12-19 playtest, "pick up placed items
## easier"; Block chose hold E on a card). A tap of E still does what it did
## (open, take one piece, take the catch).
## GameAuthority.request_take_up forwards here. What is inside goes into
## the inventory first, as far as it fits; the thing itself comes last, so
## nothing is ever dropped or lost. When something stays behind, the player
## is told why and can hold E again after making room.

## Seconds E is held before the take-up happens (Player).
const HOLD_S := 0.4
## Most pieces one hold takes (guards the loops below).
const MAX_STEPS := 400

## Entity types hold E works on. On an "item" (a pile or loose things on the
## ground) a tap takes one and the hold the whole pile, as far as it fits
## (Block, 2026-12-20). On an animal the hold takes its yoke or halter off
## (Leading); carcasses, trees and logs have their own E.
## Registered systems say so themselves ("take_up" in Systems: hold E
## repeats their E until the thing is gone).
const TYPES := ["item", "workpiece", "fire", "woodpile", "storage", "rack", "vessel", "mortar",
	"trap", "beehive", "light", "animal"]


## True when hold E would take `e` up (the player waits for the hold on
## these, so a tap acts on release). Read on the client too.
static func holds(e: Dictionary) -> bool:
	var t := str(e.get("type", ""))
	if not t in TYPES and not Systems.take_up_ok(e):
		return false
	match t:
		"item":
			return int(e.get("count", 1)) > 1   # one thing alone comes up on the tap
		"fire":
			if not str(e.get("stage", "")) in ["laid", "out"]:
				return false   # never a burning fire
			# A bare pit has nothing to take back (the second Stone Age playtest,
			# 2026-12-24: it still offered "Take back all the wood and tinder").
			return Kiln.built(e) or Oven.built(e) or Bloomery.built(e) or Forge.built(e) or not (e.get("lay", []) as Array).is_empty() \
				or not (e.get("tinder", {}) as Dictionary).is_empty() or not (e.get("cook", []) as Array).is_empty()
		"animal":
			return Leading.has_halter(e)
		"woodpile":
			return not Charcoal.is_clamp(e)
		"beehive":
			return not bool(e.get("bees", false))
		"storage":
			return Canoes.is_canoe(e) or Carts.can_take_wheel(e) or Haulers.take_up_refusal(e).is_empty()
	return true


## What the target box shows for hold E on `e`.
static func label(e: Dictionary) -> String:
	match str(e.get("type", "")):
		"item":
			return "Pick up the whole pile (%d, as much as you can carry)" % int(e.get("count", 1))
		"fire":
			if Kiln.built(e):
				return "Take the kiln down (the bricks come back)"
			if Bloomery.built(e):
				return "Knock the bloomery down"
			if Forge.built(e):
				return "Take the forge down (the blocks come back)"
			if Oven.built(e):
				return "Knock the clay oven down"
			return "Take back all the wood and tinder"
		"woodpile":
			return "Take the whole pile (as much as you can carry)"
		"workpiece":
			return "Pick it up"
		"animal":
			return Leading.take_label(e)
		"storage":
			if Carts.can_take_wheel(e):
				return "Take a wheel off it"
	return "Pick it all up (with what's in it)"


static func route(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "entity":
		return a._fail(pid, "")
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	if e.is_empty():
		return a._fail(pid, "")
	var keep := Smithies.hands_off(a, pid, e)
	if not keep.is_empty():
		return keep
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	if not holds(e):
		var why := Haulers.take_up_refusal(e)
		return a._fail(pid, why if not why.is_empty() else "You can't pick that up whole.")
	match str(e["type"]):
		"item":
			return a._pickup(pid, id, e)
		"workpiece":
			return _workpiece(a, pid, id, e)
		"fire":
			if Kiln.built(e):
				return Kiln.take_down(a, pid, id, e)
			if Bloomery.built(e):
				return Bloomery.take_down(a, pid, id, e)
			if Forge.built(e):
				return Forge.take_down(a, pid, id, e)
			if Oven.built(e):
				return Oven.take_down(a, pid, id, e)
			return _repeat(a, pid, id, func() -> Dictionary: return Fires.interact(a, pid, id, e), ["take_back"])
		"animal":
			return Leading.take_off(a, pid, id, e)
		"woodpile":
			return take_all(a, pid, id, e)
		"storage":
			return _storage(a, pid, id, e)
		"rack":
			return _repeat(a, pid, id, func() -> Dictionary: return DryingRacks.interact(a, pid, id, e), [])
		"vessel":
			return _repeat(a, pid, id, func() -> Dictionary: return _vessel_step(a, pid, id, e), [])
		"mortar":
			return _repeat(a, pid, id, func() -> Dictionary: return Mortars.interact(a, pid, id, e), [])
		"trap":
			return _repeat(a, pid, id, func() -> Dictionary: return Traps.interact(a, pid, id, e), [])
		"beehive":
			return _repeat(a, pid, id, func() -> Dictionary: return Bees.interact(a, pid, id, e), [])
		"light":
			return Lights.take(a, pid, id, e)
		_:
			if Systems.flag(str(e["type"]), "take_up"):
				return _repeat(a, pid, id, func() -> Dictionary: return Systems.take_step(a, pid, id, e), [])   # a sluice, a threshing floor, a compost bin, mills, shafts, machines...
	return a._fail(pid, "")


## Call the type's own E again and again until the thing is gone, a call
## fails (no room, stones still in a tub...) or it only describes itself.
## `only`: when not empty, stop at the first action not in it.
static func _repeat(a: GameAuthority, pid: int, id: int, step: Callable, only: Array) -> Dictionary:
	var took := 0
	var last := {}
	for _i in MAX_STEPS:
		if a.entities.get_entity(id).is_empty():
			break
		last = step.call()
		var act := str(last.get("action", ""))
		if not bool(last.get("ok", false)) or act == "inspect":
			break
		took += 1
		if not only.is_empty() and not act in only:
			break
	if a.entities.get_entity(id).is_empty():
		return {"ok": true, "action": "take_up", "steps": took}
	if took == 0:
		return last if not bool(last.get("ok", false)) else a._fail(pid, "Nothing to take.")
	return {"ok": true, "action": "take_up", "steps": took, "partial": true}


## An untouched workpiece, or one built from parts (they all come back).
## A knapped or carved piece that has lost cells is never thrown away by a
## hold: that stays a choice in its panel.
static func _workpiece(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if Smithing.lifts(e):
		return Smithing.lift(a, pid, id, e)   # hot metal, in tongs (Block, 2026-12-28)
	if Crafting.started(e):
		var r := Crafting.recipe_of(e)
		if r.is_empty() or str(r.get("kind", "")) == "pattern":
			return a._fail(pid, "It's half worked: open it (E) if you want to abandon it.")
	var res := Workpieces.take_back(a, pid, id)
	if bool(res.get("ok", false)):
		res["action"] = "take_up"
	return res


## Placed storage: what is in it into the inventory, then the container.
## A pit gives up its lining once empty. A big container comes up once it
## is empty; a small one keeps what didn't fit inside it.
static func _storage(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if Canoes.is_canoe(e):
		Storage.open(a, pid, id, e)
		return a.request_board(pid, true)
	if Carts.can_take_wheel(e):
		return Carts.take_wheel(a, pid, e)
	var big := Storage.is_pit(e) or not Storage.carry_full(str(e["item"]["item"]))
	var moved := 0
	if big:
		var slots: Array = Storage.contents(e)
		for i in slots.size():
			if slots[i] == null:
				continue
			var st: Dictionary = slots[i]
			var n := a.give_stack(pid, st.duplicate(true))
			if n <= 0:
				continue
			moved += n
			Inventory.drop_front(st, n)
			if int(st["count"]) <= 0:
				slots[i] = null
		if moved > 0:
			a.entities.changed(id)
			Ownership.tell_owner(a, e, pid, "emptied your %s." % Storage.name_of(e).to_lower())
		if Storage.used(e) > 0:
			a.feedback.emit(pid, "No room for the rest: it stays in the %s." % Storage.name_of(e).to_lower())
			return {"ok": true, "action": "take_up", "partial": true} if moved > 0 else a._fail(pid, "No room in your hotbar or basket.")
	var res := Storage.take_entity(a, pid, e)
	if bool(res.get("ok", false)):
		res["action"] = "take_up"
	elif moved > 0:
		return {"ok": true, "action": "take_up", "partial": true}
	return res


## The whole woodpile, as much as fits, driest first. An empty pile goes.
static func take_all(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if (e["stacks"] as Array).is_empty():
		a.entities.remove(id)
		return {"ok": true, "action": "take_up", "count": 0}
	var first := str(e["stacks"][Woodpiles.driest(e)]["item"])
	var got := 0
	for st in Woodpiles.by_dryness(e):
		var i := (e["stacks"] as Array).find(st)
		if i >= 0:
			got += Woodpiles.take(a, pid, id, e, i, -1)
		if a.entities.get_entity(id).is_empty():
			break
	if got == 0:
		return a._fail(pid, a._room_for(pid, first))
	var gone := a.entities.get_entity(id).is_empty()
	a.feedback.emit(pid, "You take %d piece%s of wood%s." % [got, "" if got == 1 else "s",
		"" if gone else ": no room for the rest"])
	return {"ok": true, "action": "take_up", "count": got, "partial": not gone}


## One hold-E step on a set-down tub: hides soaking in limewater come out
## first (Liming), so the tub is never lifted with them inside.
static func _vessel_step(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var jar := SoakingJars.lift_lid(a, pid, id, e)
	if jar.is_empty():
		jar = SoakingJars.take_out(a, pid, id, e)
	if not jar.is_empty():
		return jar   # a soaking jar: its lid first, then its hides (question 3534 (b))
	var hide := Liming.take_out(a, pid, id, e)
	if not hide.is_empty():
		return hide
	return HotStones.interact(a, pid, id, e)
