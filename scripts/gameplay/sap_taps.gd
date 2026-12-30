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
## The vessel's stack holds "liquid": "birch_sap" in "water_l" (Liquids,
## data/survival.json hydration "liquids"), plus "sugar_l": litres of sap's worth of syrup
## that went in (sap boiled down stays as sweet as the sap it came from).
## Boiling sap in a pot on a fire, or in a tub with hot stones, boils the water
## off; once only the syrup is left it becomes birch_syrup portions, one per
## birch_syrup's from_sap.sap_l litres of sap (`boil_down`), taken out like
## boiled food. Numbers in data/items.json: sap_spout "tap" and birch_syrup
## "from_sap".
##
## Block's answers (2026-12-18): sap runs only around the thaw in early spring
## and weaker on cold nights (`season_mult`, question 263); sap left in a
## container that doesn't leak ferments into birch wine (`ferment`, question
## 261); a spout pulled out leaves a healed scar on the trunk (`tap_scars`,
## question 265).

const SAP := "birch_sap"
const SYRUP := "birch_syrup"
const WINE := "birch_wine"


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


## How strongly sap runs at game hour `hours` (0-1): only around the thaw in
## early spring (tap "season"), and weaker when the air is cold (tap "cold").
## A fixed climate (tests) always runs at full flow.
static func season_mult(hours: float, lat := 0.0, cool := 0.0) -> float:
	if Climate.is_fixed():
		return 1.0
	var sc: Dictionary = cfg().get("season", {})
	var day := Calendar.day_of_year(hours)
	if day > Calendar.year_days() * 0.5:
		day -= Calendar.year_days()   # late winter counts back from spring
	var from := Calendar.year_day(float(sc.get("from_day", 0.0)))
	var to := Calendar.year_day(float(sc.get("to_day", 28.0)))
	if day < from or day > to:
		return 0.0
	var ramp := maxf(0.01, Calendar.year_day(float(sc.get("ramp_days", 1.0))))
	var m := clampf(minf(day - from, to - day) / ramp, 0.0, 1.0)
	var cc: Dictionary = cfg().get("cold", {})
	if not cc.is_empty():
		var air := Climate.air_c(hours, lat, cool)
		var t := clampf((air - float(cc["stop_c"])) / maxf(0.01, float(cc["full_c"]) - float(cc["stop_c"])), 0.0, 1.0)
		m *= lerpf(float(cc["cold_mult"]), 1.0, t)
	return m


## True when sap is rising at all at `hours` (for the words).
static func in_season(hours: float) -> bool:
	if Climate.is_fixed():
		return true
	var sc: Dictionary = cfg().get("season", {})
	var day := Calendar.day_of_year(hours)
	if day > Calendar.year_days() * 0.5:
		day -= Calendar.year_days()
	return day >= Calendar.year_day(float(sc.get("from_day", 0.0))) and day <= Calendar.year_day(float(sc.get("to_day", 28.0)))


## Litres of sap the hanging vessel has gained since it was last settled, at
## game hour `now` (read-only: the views draw the level from it). The flow is
## summed hour by hour through the season and the night's cold.
static func gain_l(e: Dictionary, now: float) -> float:
	var v = vessel(e)
	if v == null:
		return 0.0
	var from := float(e["tap"].get("last_h", now))
	var to := minf(now, heals_h(e))
	if to <= from:
		return 0.0
	var room := maxf(0.0, WaterContainers.capacity(v["item"]) - WaterContainers.water_l(v))
	var lat := float(e["tap"].get("lat", 0.0))
	var cool := float(e["tap"].get("cool", 0.0))   # colder up high (question 3225)
	var flow := flow_l_per_hour(e)
	var total := 0.0
	var t := from
	while t < to and total < room:
		var nxt := minf(to, floorf(t) + 1.0)
		total += flow * season_mult((t + nxt) * 0.5, lat, cool) * (nxt - t)
		t = nxt
	return clampf(total, 0.0, room)


## Bring the hanging vessel's sap up to now. Returns litres added.
static func settle(a: GameAuthority, e: Dictionary) -> float:
	var v = vessel(e)
	if v == null:
		return 0.0
	var got := gain_l(e, a.clock.hours)
	e["tap"]["last_h"] = a.clock.hours
	if got > 0.0:
		add_sap(v, got, a.clock.hours)
	return got


## Pour `litres` of fresh sap into a stack that is empty or already holds sap.
## `now` (game hours, -1 = unknown) dates it: `sap_h` is the litre-weighted
## time the sap in it was drawn, which `ferment` counts from.
static func add_sap(st: Dictionary, litres: float, now := -1.0) -> void:
	if Liquids.kind(st) == "":
		Liquids.empty(st)
	var had := Liquids.amount(st) if Liquids.kind(st) == SAP else 0.0
	var got := Liquids.add(st, SAP, litres) if litres > 0.0 else 0.0
	if Liquids.kind(st) == SAP:
		st["sugar_l"] = float(st.get("sugar_l", 0.0)) + got
		if now >= 0.0 and got > 0.0:
			st["sap_h"] = (float(st.get("sap_h", now)) * had + now * got) / maxf(had + got, 0.0001)


# --- birch wine (Block, question 261) ---------------------------------------

static func ferment_hours() -> float:
	return float(cfg().get("ferment_hours", 72.0))


## Sap that has sat ferment_hours in a container that doesn't leak becomes
## birch wine. Undated sap (from before this) starts counting at `now`.
## Returns true when it turned.
static func ferment(st: Dictionary, now: float) -> bool:
	if Liquids.kind(st) != SAP:
		return false
	if not st.has("sap_h"):
		st["sap_h"] = now
		return false
	if Sealing.leaks(st) or now - float(st["sap_h"]) < ferment_hours():
		return false
	var l := Liquids.amount(st)
	Liquids.empty(st)
	Liquids.add(st, WINE, l)
	return true


## Ferment the sap carried by players, kept in placed storage and standing in
## set-down vessels (from the authority's curing pass). Sap hanging under a
## spout keeps getting fresh sap and doesn't turn.
static func ferment_all(a: GameAuthority, placed := true) -> void:
	var now := a.clock.hours
	for pid in a.players:
		var turned := false
		for st in CarriedStacks.all(a.inventory(pid)):
			if ferment(st, now):
				turned = true
		if turned:
			a.inventory_changed.emit(pid)
			a.feedback.emit(pid, "The birch sap you carry has fermented into a mild birch wine.")
	if placed:
		for v in a.entities.typed("vessel"):
			if ferment(v["stack"], now):
				a.entities.changed(int(v["id"]))
		for e in a.entities.typed("storage"):
			var any := false
			for st in Storage.contents(e):
				if st is Dictionary and ferment(st, now):
					any = true
			if any:
				a.entities.changed(int(e["id"]))


static func holds_sap(st: Dictionary) -> bool:
	return Liquids.kind(st) == SAP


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
	e["tap"] = {"h": a.clock.hours, "spout": piece, "lat": Climate.latitude_at(a.world, e["pos"]),
		"cool": Climate.cool_at(a.world, e["pos"]), "ang": next_angle(e)}
	a.entities.changed(id)
	a.feedback.emit(pid, "You bore into the birch with the %s and drive the spout in. Sap beads at its lip: hang a container under it." % ItemDefs.item_name(tool).to_lower())
	return {"ok": true, "action": "tap", "id": id, "position": _spout_pos(e)}


static func _hang(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if vessel(e) != null:
		return a._fail(pid, "Something already hangs under the spout. Press E to take it down.")
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if Liquids.kind(st) != "" and Liquids.kind(st) != SAP:
		return a._fail(pid, "It holds %s: pour it out first (Shift+right-click), or sap would mix with it." % Liquids.name_of(st))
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
	add_scar(e)
	e.erase("tap")
	a.entities.changed(id)
	a.feedback.emit(pid, "You work the spout out of the bore. The birch will heal over the hole, leaving a scar.")
	return {"ok": true, "action": "take_spout"}


## A line for looking at a tapped birch (TreeLogic.describe adds it).
static func describe(a: GameAuthority, e: Dictionary) -> String:
	if not tapped(e):
		var n := scars(e).size()
		if n == 0:
			return ""
		return "%s on the trunk: someone tapped this birch before." % ("An old tap scar" if n == 1 else "%d old tap scars" % n)
	settle(a, e)
	var v = vessel(e)
	var run := "Sap is running from the spout." if running(a, e) else "The bore has healed over: no more sap runs."
	if running(a, e) and not in_season(a.clock.hours):
		run = "The bore is open, but sap only rises around the spring thaw."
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
	Liquids.empty(st)


## Where the spout sits: on the trunk, at chest height, the first on its
## south side and each later bore further round (`next_angle`).
static func _spout_pos(e: Dictionary) -> Vector3:
	var ang := float((e.get("tap", {}) as Dictionary).get("ang", 0.0))
	return bore_pos(e, ang)


## A point on the bark at bore height, `ang` radians round from south.
static func bore_pos(e: Dictionary, ang: float) -> Vector3:
	var r := float(e.get("radius", 0.3))
	return (e["pos"] as Vector3) + Vector3(sin(ang) * r, float(cfg().get("height_m", 1.0)), cos(ang) * r)


# --- scars (Block, question 265) --------------------------------------------

## Angles (radians from south) of the healed bores on a birch's trunk.
static func scars(e: Dictionary) -> Array:
	return e.get("tap_scars", [])


## Where the next bore goes: round from the last scar, so a new tap doesn't
## sit in an old one.
static func next_angle(e: Dictionary) -> float:
	return float(scars(e).size()) * deg_to_rad(float(cfg().get("scar_step_deg", 70.0)))


## The bore heals over into a scar (the tree is unharmed).
static func add_scar(e: Dictionary) -> void:
	if not tapped(e):
		return
	var list: Array = scars(e).duplicate()
	list.append(float(e["tap"].get("ang", 0.0)))
	while list.size() > int(cfg().get("max_scars", 8)):
		list.pop_front()
	e["tap_scars"] = list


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
	if Liquids.room(pot) <= 0.0001:
		return a._fail(pid, "The pot is full.")
	if Liquids.kind(pot) == "":
		Liquids.empty(pot)
	var moved := Liquids.transfer(st, pot)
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


# --- right click (RmbTable) ----------------------------------------------


static func rmb_tap() -> RmbRow:
	return RmbRow.make("sap.tap",
		func(c: RmbClick) -> bool: return SapTaps.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return SapTaps.use(c.a, c.pid, c.addr, c.target)).sent()


static func rmb_pour() -> RmbRow:
	return RmbRow.make("sap.pour",
		func(c: RmbClick) -> bool: return SapTaps.wants_pour(c.e, c.st),
		func(c: RmbClick) -> Dictionary: return SapTaps.pour_into_pot(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
