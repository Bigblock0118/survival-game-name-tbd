class_name SapTaps
extends RefCounted
## Birch sap tapping and birch syrup (asked for by Block, 2026-12-17; first
## draft). Called through the authority.
##
## A carved sap spout right-clicked onto a standing birch, with a boring tool
## carried (an awl, or any carving or bark-peeling edge), bores the trunk and
## drives the spout in: the tree keeps e["tap"] = {"h": game hour tapped,
## "spout": the spout's stack}. A liquid container right-clicked onto the
## tapped birch hangs under the spout (tap "vessel": the stack, "last_h": game
## hour its sap was last settled). Sap runs into it at flow_l_per_hour until
## the bore heals over, run_hours after tapping; it is settled lazily (when
## the vessel is looked at or taken), like Resin's regrowth. E on the tree
## takes the vessel down, then pulls the spout out for reuse. Felling a tapped
## birch drops both.
##
## The vessel's stack holds "liquid": "birch_sap" in "water_l" (the water
## carriers' liquid kinds), plus "sugar_l": litres of sap's worth of syrup
## that went in (sap boiled down stays as sweet as the sap it came from).
## Boiling sap in a pot on a fire, or in a tub with hot stones, boils the water
## off; once only the syrup is left it becomes birch_syrup portions, one per
## birch_syrup's from_sap.sap_l litres of sap (`boil_down`), taken out like
## boiled food. Numbers in data/items.json: sap_spout "tap" and birch_syrup
## "from_sap".

const SAP := "birch_sap"
const SYRUP := "birch_syrup"


static func cfg() -> Dictionary:
	return GameData.item("sap_spout").get("tap", {})


static func is_spout(item_id: String) -> bool:
	return item_id == "sap_spout"


static func taps(e: Dictionary) -> bool:
	return e.get("type", "") == "tree" and e.get("species", "") == str(cfg().get("species", "birch"))


static func tapped(e: Dictionary) -> bool:
	return taps(e) and not (e.get("tap", {}) as Dictionary).is_empty()


static func vessel(e: Dictionary) -> Variant:
	if not tapped(e):
		return null
	return e["tap"].get("vessel", null)


## True when right-clicking `item` at `target` is about tapping a birch: a
## spout onto an untapped birch, or a liquid container onto a tapped one.
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	if not taps(e):
		return false
	return is_spout(item) or (tapped(e) and WaterContainers.holds_water(item))


static func use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or e.is_empty():
		return a._fail(pid, "")
	if not a._in_reach(pid, _spout_pos(e)):
		return a._fail(pid, "Too far away.")
	if is_spout(st["item"]):
		return _tap(a, pid, id, e, addr)
	return _hang(a, pid, id, e, addr)


## The game hour a bore heals over and stops running.
static func heals_h(e: Dictionary) -> float:
	return float(e["tap"]["h"]) + float(cfg()["run_hours"])


static func running(a: GameAuthority, e: Dictionary) -> bool:
	return tapped(e) and a.clock.hours < heals_h(e)


## Litres an hour a running tap gives, by the spout's quality.
static func flow_l_per_hour(e: Dictionary) -> float:
	var c := cfg()
	var q := float((e["tap"].get("spout", {}) as Dictionary).get("q", 50.0))
	if q < 0.0:
		q = 50.0
	return float(c["flow_l_per_hour"]) * lerpf(float(c["poor_spout_mult"]), 1.0, clampf(q / 100.0, 0.0, 1.0))


## Seasons hook: sap rises in early spring. Until seasons come (world
## generation phase 2) the season is always early spring (Surroundings).
static func season_mult() -> float:
	return 1.0


## Litres of sap the hanging vessel has gained since it was last settled, at
## game hour `now` (read-only: the views draw the level from it).
static func gain_l(e: Dictionary, now: float) -> float:
	var v = vessel(e)
	if v == null:
		return 0.0
	var from := float(e["tap"].get("last_h", now))
	var to := minf(now, heals_h(e))
	if to <= from:
		return 0.0
	var room := WaterContainers.capacity(v["item"]) - WaterContainers.water_l(v)
	return clampf(flow_l_per_hour(e) * season_mult() * (to - from), 0.0, maxf(0.0, room))


## Bring the hanging vessel's sap up to now. Returns litres added.
static func settle(a: GameAuthority, e: Dictionary) -> float:
	var v = vessel(e)
	if v == null:
		return 0.0
	var got := gain_l(e, a.clock.hours)
	e["tap"]["last_h"] = a.clock.hours
	if got > 0.0:
		add_sap(v, got)
	return got


## Pour `litres` of fresh sap into a stack that is empty or already holds sap.
static func add_sap(st: Dictionary, litres: float) -> void:
	st["liquid"] = SAP
	st["water_l"] = WaterContainers.water_l(st) + litres
	st["sugar_l"] = float(st.get("sugar_l", 0.0)) + litres
	st.erase("unsafe")


static func holds_sap(st: Dictionary) -> bool:
	return str(st.get("liquid", "")) == SAP and WaterContainers.water_l(st) > 0.0001


static func _tap(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if tapped(e):
		return a._fail(pid, "This birch already has a spout in it. Hang a container under it.")
	var tool := Maps._carried_tool(a, pid, cfg().get("bore_with", []))
	if tool == "":
		return a._fail(pid, "You need something to bore the bark with: an awl, a sharp flake or a knife.")
	if not a._rate_ok(pid, float(cfg()["bore_seconds"])):
		return {"ok": false, "reason": "rate"}
	var inv := a.inventory(pid)
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	e["tap"] = {"h": a.clock.hours, "spout": piece}
	a.entities.changed(id)
	a.feedback.emit(pid, "You bore into the birch with the %s and drive the spout in. Sap beads at its lip: hang a container under it." % ItemDefs.item_name(tool).to_lower())
	return {"ok": true, "action": "tap", "id": id, "position": _spout_pos(e)}


static func _hang(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if vessel(e) != null:
		return a._fail(pid, "Something already hangs under the spout. Press E to take it down.")
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if WaterContainers.water_l(st) > 0.0001 and str(st.get("liquid", "")) != SAP:
		return a._fail(pid, "Empty it first: sap would mix with what's in it.")
	if WaterContainers.water_l(st) >= WaterContainers.capacity(st["item"]) - 0.0001:
		return a._fail(pid, "It's already full.")
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	e["tap"]["vessel"] = piece
	e["tap"]["last_h"] = a.clock.hours
	a.entities.changed(id)
	var when := "Sap drips into it." if running(a, e) else "The bore has healed over, though: no sap runs any more."
	a.feedback.emit(pid, "You hang the %s under the spout. %s" % [ItemDefs.item_name(piece["item"]).to_lower(), when])
	return {"ok": true, "action": "hang", "id": id, "position": _spout_pos(e)}


## E on a tapped birch: take the vessel down, else pull the spout out.
## Returns {} when the tree has no tap.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not tapped(e):
		return {}
	settle(a, e)
	var v = vessel(e)
	if v != null:
		if a.give_stack(pid, (v as Dictionary).duplicate(true)) == 0:
			return a._fail(pid, a._room_for(pid, v["item"]))
		e["tap"].erase("vessel")
		e["tap"].erase("last_h")
		a.entities.changed(id)
		var sap := WaterContainers.water_l(v)
		a.feedback.emit(pid, ("You take down the %s with %s of birch sap." % [ItemDefs.item_name(v["item"]).to_lower(), Units.volume(sap)])
			if sap > 0.0001 else "You take down the %s. It's still empty." % ItemDefs.item_name(v["item"]).to_lower())
		return {"ok": true, "action": "take_vessel", "sap_l": sap}
	var spout: Dictionary = (e["tap"]["spout"] as Dictionary).duplicate(true)
	if a.give_stack(pid, spout) == 0:
		return a._fail(pid, a._room_for(pid, "sap_spout"))
	e.erase("tap")
	a.entities.changed(id)
	a.feedback.emit(pid, "You work the spout out of the bore. The birch will heal over the hole.")
	return {"ok": true, "action": "take_spout"}


## A line for looking at a tapped birch (TreeLogic.describe adds it).
static func describe(a: GameAuthority, e: Dictionary) -> String:
	if not tapped(e):
		return ""
	settle(a, e)
	var v = vessel(e)
	var run := "Sap is running from the spout." if running(a, e) else "The bore has healed over: no more sap runs."
	if v == null:
		return "%s Nothing hangs under it." % run
	return "%s The %s under it holds %s of %s." % [run, ItemDefs.item_name(v["item"]).to_lower(),
		Units.volume(WaterContainers.water_l(v)), "birch sap"]


## The tree is felled: whatever hangs on it and the spout fall at its foot.
static func on_felled(a: GameAuthority, e: Dictionary) -> void:
	if not tapped(e):
		return
	settle(a, e)
	var at := _spout_pos(e)
	at.y = a.world.ground_height_at(at.x, at.z, at.y + 1.0)
	var v = vessel(e)
	if v != null:
		var spilled: Dictionary = (v as Dictionary).duplicate(true)
		_empty(spilled)   # it falls and spills
		a._spawn_item(spilled, at)
	a._spawn_item((e["tap"]["spout"] as Dictionary).duplicate(true), at)
	e.erase("tap")


static func _empty(st: Dictionary) -> void:
	for k in ["water_l", "liquid", "sugar_l", "unsafe"]:
		st.erase(k)


## Where the spout sits: on the trunk, at chest height, on its south side.
static func _spout_pos(e: Dictionary) -> Vector3:
	var r := float(e.get("radius", 0.3))
	return (e["pos"] as Vector3) + Vector3(0.0, float(cfg().get("height_m", 1.0)), r)


# --- boiling sap down into syrup --------------------------------------------

## Syrup portions `sugar_l` litres of sap give (birch_syrup from_sap.sap_l).
static func sap_per_portion() -> float:
	return float(GameData.item(SYRUP)["from_sap"]["sap_l"])


## Litres a boiling stack of sap keeps once only syrup is left: one portion's
## share of the pot (portion_l) for each portion in it.
static func syrup_l(st: Dictionary) -> float:
	return float(st.get("sugar_l", 0.0)) / sap_per_portion() * float(GameData.item(SYRUP)["from_sap"]["portion_l"])


## Boiling has taken `st`'s water down by `off` litres. Sap stops at the syrup
## left in it: then it turns into birch syrup portions in `food` (boiled food
## the player takes out with E) and the vessel is empty. Returns the litres
## really boiled off, and appends event texts to `out`.
static func boil_down(st: Dictionary, off: float, food: Array, out: Array) -> float:
	if not holds_sap(st):
		return off
	if not st.has("sugar_l"):
		st["sugar_l"] = WaterContainers.water_l(st)   # sap from elsewhere: count it as fresh
	var keep := syrup_l(st)
	var w := WaterContainers.water_l(st)
	if w - off > keep + 0.0001:
		st["water_l"] = w - off
		return off
	var whole := float(st["sugar_l"]) / sap_per_portion()
	var n := floori(whole + 0.0001)
	for i in n:
		food.append({"item": SYRUP, "done_h": 0.0, "boiled": true})
	_empty(st)
	if n > 0:
		out.append("The sap has boiled down to %d portion%s of birch syrup: press E to take %s out." % [n, "" if n == 1 else "s", "it" if n == 1 else "them"])
	else:
		out.append("The sap has boiled down to a sticky smear: too little to make a portion of syrup.")
	return maxf(0.0, w - keep)


## Right-click a container of sap onto a fire whose pot holds sap (or is
## empty, boiled down): pour in as much as fits, to keep boiling it down.
static func wants_pour(fire: Dictionary, st: Dictionary) -> bool:
	if not holds_sap(st) or not Boiling.has_pot(fire):
		return false
	var pot: Dictionary = fire["pot"]["stack"]
	return holds_sap(pot) or WaterContainers.water_l(pot) <= 0.0001


static func pour_into_pot(a: GameAuthority, pid: int, id: int, fire: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var pot: Dictionary = fire["pot"]["stack"]
	var room := WaterContainers.capacity(pot["item"]) - WaterContainers.water_l(pot)
	if room <= 0.0001:
		return a._fail(pid, "The pot is full.")
	var have := WaterContainers.water_l(st)
	var moved := minf(room, have)
	var sugar := float(st.get("sugar_l", have)) * moved / have
	if not holds_sap(pot):
		pot["sugar_l"] = 0.0
	elif not pot.has("sugar_l"):
		pot["sugar_l"] = WaterContainers.water_l(pot)
	pot["liquid"] = SAP
	pot["water_l"] = WaterContainers.water_l(pot) + moved
	pot["sugar_l"] = float(pot["sugar_l"]) + sugar
	pot.erase("unsafe")
	if have - moved <= 0.0001:
		_empty(st)
	else:
		st["water_l"] = have - moved
		st["sugar_l"] = float(st.get("sugar_l", have)) - sugar
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pour %s of birch sap into the pot to boil down." % Units.volume(moved))
	return {"ok": true, "action": "pour", "id": id, "position": fire["pos"]}


## Crosshair action rows ([key, text, possible]) for a birch, by the held
## item (`held`: its item id or ""), and a status line ("" = none).
static func actions(a: GameAuthority, pid: int, e: Dictionary, held: String) -> Array:
	var rows: Array = []
	if not taps(e):
		return [rows, ""]
	if not tapped(e):
		if is_spout(held):
			var ok := Maps._carried_tool(a, pid, cfg().get("bore_with", [])) != ""
			rows.append(["RMB", "Tap it: bore the bark and drive the spout in" if ok else "Tapping needs an awl, sharp flake or knife carried", ok])
		return [rows, ""]
	var v = vessel(e)
	var now := a.clock.hours
	var line := "A spout in it, %s." % ("sap running" if now < heals_h(e) else "the bore healed over")
	if v == null:
		if held != "" and WaterContainers.holds_water(held):
			rows.append(["RMB", "Hang the %s under the spout" % ItemDefs.item_name(held).to_lower(), true])
		rows.append(["E", "Pull the spout out", true])
	else:
		line += "  %s holds %s of sap." % [ItemDefs.item_name(v["item"]), Units.volume(WaterContainers.water_l(v) + gain_l(e, now))]
		rows.append(["E", "Take down the %s" % ItemDefs.item_name(v["item"]).to_lower(), true])
	return [rows, line]
