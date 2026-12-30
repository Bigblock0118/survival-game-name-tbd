class_name BeeNests
extends RefCounted
## The wild nest, the combs in it and honey apart from the wax: Kyle's
## honeycomb plans (asked for by Kyle, 2026-12-20), built to Block's answers
## of 2026-12-21 (every recommended option of questions 1040 to 1045).
##
## - The nest (1040): a narrow entrance set into the trunk height_m up, low
##   enough to reach from the ground; BeeNestViews draws it, with bees.
## - Getting at the combs (1041): right-click an axe or adze onto the bee
##   tree to cut the entrance wider. The hollow opens (the tree keeps
##   "nest_open"), its combs show, one slab per comb left, and only then
##   does E take comb. Unsmoked bees sting while you cut.
## - Brood comb (1042): once the honey combs are gone, E takes the brood
##   comb. It always drives the colony out; an abandoned nest keeps its
##   brood for brood_keep_h.
## - Combs in a kept hive (1044): E lifts a kept hive's cap and shows the
##   combs built so far; E again takes one while the cap is up (cap_open_h).
## - A felled bee tree (1045): the hollow breaks open on the log ("nest" on
##   the log entity): its combs less felled_lose broken ones can be taken,
##   the bees are angry for angry_h and sting unless smoked, and the colony
##   is lost.
## - Honey apart from the wax (1043): honeycomb right-clicked onto a set-down
##   watertight vessel that is empty (or already holds honey) is crushed into
##   it: the wax comes back at once, and after drain_h the crushed comb has
##   drained into honey_l of liquid honey a comb (Liquids kind "honey").
##
## Numbers in data/items.json, honeycomb "bee_nest". Called through the
## authority (PlaceUses, Interactions, Felling, the curing pass).

const HONEY := "honey"
const COMB_HONEY := "comb_honey"


static func cfg() -> Dictionary:
	return GameData.item("honeycomb").get("bee_nest", {})


# --- the wild nest ---------------------------------------------------------

## Where a wild nest's entrance is on the trunk: its own height up (at most
## a third of the tree), on the side its id turns it to.
static func nest_angle(e: Dictionary) -> float:
	return float(int(e.get("id", 0)) % 628) / 100.0


## Each hollow has its own height (BeeForecast.hollow_height, 0.8 to 2 m
## up: Kyle's question 3011), at most a third of the tree.
static func nest_height(e: Dictionary) -> float:
	return minf(BeeForecast.hollow_height(e), float(e.get("height", 10.0)) * 0.3)


static func nest_pos(e: Dictionary) -> Vector3:
	var ang := nest_angle(e)
	var r := float(e.get("radius", 0.3))
	return (e["pos"] as Vector3) + Vector3(sin(ang) * r, nest_height(e), cos(ang) * r)


static func is_open(e: Dictionary) -> bool:
	return bool(e.get("nest_open", false))


static func is_cutter(item: String) -> bool:
	return ToolDefs.can_chop(item) or Hollowing.is_adze(item)


## Right-click an axe or adze onto a wild bee tree whose hollow isn't open.
static func wants_open(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity" or not is_cutter(item):
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return Bees.has_hive(e) and not is_open(e)


## Cut the entrance wider: the hollow opens, its combs show.
static func open_nest(a: GameAuthority, pid: int, id: int, e: Dictionary, item: String) -> Dictionary:
	if not a._in_reach(pid, nest_pos(e)):
		return a._fail(pid, "Too far away: stand by the trunk.")
	if not a._rate_ok(pid, float(cfg().get("open_s", 2.5))):
		return {"ok": false, "reason": "rate"}
	e["nest_open"] = true
	e["nest_open_h"] = a.clock.hours
	a.entities.changed(id)
	var msg := "You cut the narrow entrance wider and the hollow opens: %s inside." % _comb_count_text(Bees.combs(a, e))
	var stung := 0.0
	if Bees.bees_in(a, e) and not Stings.calm(a, e, nest_pos(e)):
		stung = Stings.sting(a, pid, float(Stings.cfg().get("open_health", 8.0)))
		msg += "  " + Stings.line(a, pid, stung)
	elif Bees.bees_in(a, e):
		msg += "  The smoked bees crawl over the comb but don't come at you."
	msg += "  E takes a comb."
	a.feedback.emit(pid, msg)
	var res := {"ok": true, "action": "open_nest", "id": id, "stung": stung > 0.0}
	a._wear_held(pid, item, -1, res)
	return res


static func _comb_count_text(n: int) -> String:
	if n <= 0:
		return "no comb left"
	return "%d comb%s" % [n, "" if n == 1 else "s"]


# --- brood comb -----------------------------------------------------------

## When the colony living there now arrived (brood taken before that was
## another colony's).
static func colony_since(a: GameAuthority, e: Dictionary) -> float:
	if e.get("type", "") == "beehive":
		return float(e.get("arrived_h", -1.0e9))
	# A wild colony came back after it left, or swarmed in this bee year.
	var y := BeeForecast.hours_of(BeeForecast.bee_year(a.clock.hours), float(BeeForecast.cfg().get("swarm_day", 22.0)))
	return maxf(float(e.get("gone_until", -1.0e9)), y)


## Is there brood comb to take? While a colony lives there, or for
## brood_keep_h after it left, unless it was taken.
static func brood_left(a: GameAuthority, e: Dictionary) -> bool:
	var taken := float(e.get("brood_h", -1.0e9))
	if Bees.bees_in(a, e):
		return taken < colony_since(a, e)
	if not e.has("left_h"):
		return false
	var left := float(e["left_h"])
	return taken < left and a.clock.hours - left <= float(cfg().get("brood_keep_h", 24.0))


## Take the brood comb (the honey combs are gone): the colony leaves.
static func take_brood(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var why := a._room_for(pid, "brood_comb")
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, Quality.make_stack("brood_comb"))
	e["brood_h"] = a.clock.hours
	Bees.mark_year(a, e)
	var msg := "You cut out the comb with bee grubs, pale grubs in their cells: rich food, but it spoils within a day or two."
	var stung := 0.0
	if Bees.bees_in(a, e):
		if not Stings.calm(a, e, _bees_at(e)):
			stung = Stings.sting(a, pid, float(Stings.cfg().get("health", 15.0)))
			msg += "  " + Stings.line(a, pid, stung)
		Bees._abscond(a, e)
		msg += "  With its brood gone the colony leaves."
	a.entities.changed(id)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "gather_brood", "stung": stung > 0.0, "absconded": true}


static func _bees_at(e: Dictionary) -> Vector3:
	return nest_pos(e) if e.get("type", "") == "tree" else (e["pos"] as Vector3)


# --- kept hive caps ------------------------------------------------------

static func cap_open(a: GameAuthority, e: Dictionary) -> bool:
	return e.has("cap_h") and a.clock.hours - float(e["cap_h"]) <= float(cfg().get("cap_open_h", 0.5))


## E on a kept hive with its cap down: lift it and look at the combs.
static func lift_cap(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	e["cap_h"] = a.clock.hours
	a.entities.changed(id)
	var n := Bees.combs(a, e)
	var line := "You lift the bark cap: %s of %d built%s." % [_comb_count_text(n), Bees.max_combs(e),
		", the bees quiet in the smoke" if Stings.calm(a, e, e["pos"]) else ", the bees buzzing up at you"]
	if n > 0:
		line += "  E again takes one; leave at least one to keep the colony."
	elif brood_left(a, e):
		line += "  Only comb with bee grubs is left: taking it drives the colony out."
	a.feedback.emit(pid, line)
	return {"ok": true, "action": "lift_cap", "combs": n}


# --- felled bee trees -------------------------------------------------------

## The tree is felled (Felling): its broken hollow goes with the log.
static func on_felled(a: GameAuthority, tree: Dictionary, log_e: Dictionary) -> void:
	if not Bees.has_hive(tree):
		return
	var lose := int(cfg().get("felled_lose", 1))
	var combs := maxi(0, Bees.combs(a, tree) - lose)
	var alive := Bees.bees_in(a, tree)
	if combs <= 0 and not (alive or brood_left(a, tree)):
		return
	log_e["nest"] = {"combs": combs, "brood": alive or brood_left(a, tree), "felled_h": a.clock.hours,
		"angry": alive, "at": maxf(0.2, nest_height(tree) - 0.4), "ang": nest_angle(tree)}


static func log_nest(e: Dictionary) -> Dictionary:
	return e.get("nest", {}) if e.get("type", "") == "log" else {}


## Angry bees still about a felled nest?
static func angry(a: GameAuthority, e: Dictionary) -> bool:
	var n := log_nest(e)
	return not n.is_empty() and bool(n.get("angry", false)) and a.clock.hours - float(n["felled_h"]) <= float(cfg().get("angry_h", 3.0))


## Where the broken hollow lies along a felled log.
static func log_nest_pos(e: Dictionary) -> Vector3:
	var n := log_nest(e)
	var dir: Vector3 = e.get("dir", Vector3.FORWARD)
	return (e["pos"] as Vector3) + dir.normalized() * float(n.get("at", 1.0))


## E on a felled log with a broken hollow: a comb, then the brood.
static func gather_log(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var n: Dictionary = e["nest"]
	var item := ""
	if int(n["combs"]) > 0:
		item = "honeycomb"
	elif bool(n.get("brood", false)):
		item = "brood_comb"
	else:
		e.erase("nest")
		a.entities.changed(id)
		return a._fail(pid, "Nothing is left in the broken hollow.")
	var why := a._room_for(pid, item)
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, Quality.make_stack(item))
	var msg := ""
	if item == "honeycomb":
		n["combs"] = int(n["combs"]) - 1
		var ps := Quality.make_stack("propolis", int(Bees.cfg().get("propolis_per_comb", 0)))
		if int(ps["count"]) > 0 and a.give_stack(pid, ps) <= 0:
			a._spawn_item(ps, a.players[pid]["pos"])
		msg = "You pull a comb out of the broken hollow (%s)." % (_comb_count_text(int(n["combs"])) + " left")
	else:
		n["brood"] = false
		msg = "You cut the comb with bee grubs out of the broken hollow."
	var stung := 0.0
	if angry(a, e) and not Stings.calm(a, e, log_nest_pos(e)):
		stung = Stings.sting(a, pid, float(Stings.cfg().get("health", 15.0)) * float(Stings.cfg().get("angry_mult", 1.5)))
		msg += "  The angry bees from the felled tree pour over you. " + Stings.line(a, pid, stung)
	if int(n["combs"]) <= 0 and not bool(n.get("brood", false)):
		e.erase("nest")
	a.entities.changed(id)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "gather_honey" if item == "honeycomb" else "gather_brood", "stung": stung > 0.0}


# --- honey drained from crushed comb --------------------------------------

## Right-click honeycomb onto a set-down vessel that is empty or already
## holds honey (draining or drained); it must not leak (crush says so).
static func wants_crush(item: String, v: Dictionary) -> bool:
	if item != "honeycomb" or v.get("type", "") != "vessel":
		return false
	var st: Dictionary = v.get("stack", {})
	if not WaterContainers.holds_water(str(st.get("item", ""))):
		return false
	return Liquids.kind(st) in ["", HONEY, COMB_HONEY]


static func crush(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	var st: Dictionary = v["stack"]
	if Sealing.leaks(st):
		return a._fail(pid, "The honey would seep out of the %s: seal it with pitch first, or use a lidded jar." % ItemDefs.item_name(str(st["item"])).to_lower())
	var l := float(cfg().get("honey_l", 0.15))
	if Liquids.room(st) < l - 0.0001:
		return a._fail(pid, "It's full: no room for more honey.")
	var was := Liquids.kind(st)
	if was == HONEY:
		# Fresh comb on drained honey: the whole lot drains again.
		st["liquid"] = COMB_HONEY
	Liquids.add(st, COMB_HONEY, l)
	st["drain_h"] = a.clock.hours
	Inventory.remove(a.inventory(pid), addr, 1)
	var wax := Quality.make_stack("beeswax")
	if a.give_stack(pid, wax) <= 0:
		a._spawn_item(wax, a.players[pid]["pos"])
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You crush the comb into the %s and lift out the wax. Leave it about %s and the honey drains out of the broken cells." % [
		ItemDefs.item_name(str(st["item"])).to_lower(), Fires.game_time(drain_hours())])
	return {"ok": true, "action": "crush_comb", "litres": Liquids.amount(st)}


static func drain_hours() -> float:
	return float(cfg().get("drain_h", 6.0))


## Crushed comb that has stood drain_h becomes honey. True when it turned.
static func drain(st: Dictionary, now: float) -> bool:
	if Liquids.kind(st) != COMB_HONEY:
		return false
	if not st.has("drain_h"):
		st["drain_h"] = now
		return false
	if now - float(st["drain_h"]) < drain_hours():
		return false
	st["liquid"] = HONEY
	st.erase("drain_h")
	return true


## Drain the crushed comb in set-down vessels, placed storage and what
## players carry (from the authority's curing pass).
static func drain_all(a: GameAuthority, placed := true) -> void:
	var now := a.clock.hours
	if placed:
		for v in a.entities.typed("vessel"):
			if drain(v["stack"], now):
				a.entities.changed(int(v["id"]))
	for pid in a.players:
		var turned := false
		for st in CarriedStacks.all(a.inventory(pid)):
			if drain(st, now):
				turned = true
		if turned:
			a.inventory_changed.emit(pid)
	if placed:
		for e in a.entities.typed("storage"):
			for st in Storage.contents(e):
				if st is Dictionary and drain(st, now):
					a.entities.changed(int(e["id"]))


# --- crosshair lines (main.gd's look-at panel) -------------------------------

## [info line, actions] for a bee tree, a kept hive or a log with a broken
## hollow, looked at holding `held` (an item id or "").
static func actions(a: GameAuthority, e: Dictionary, held: String) -> Array:
	var acts: Array = []
	var info := ""
	var calm := Stings.calm(a, e, _bees_at(e) if e.get("type", "") != "log" else log_nest_pos(e))
	var smoke_act := ["RMB", "Smoke the bees calm with a smouldering ember (or keep a green-grass smudge fire by them)", Embers.is_ember(held)]
	match str(e.get("type", "")):
		"tree":
			var bc := Bees.combs(a, e)
			var alive := Bees.bees_in(a, e)
			info = "Wild bees in a hollow (%s)." % ("smoked calm" if calm else "not smoked") if alive else "An empty bees' hollow."
			if not is_open(e):
				if alive:
					info += "  Their way in is a narrow crack in the bark."
				acts.append(["RMB", "Cut the entrance wider (axe or adze)", is_cutter(held)])
			elif bc > 0:
				acts.append(["E", "Take a honeycomb (%d)" % bc, true])
			elif brood_left(a, e):
				acts.append(["E", "Cut out the comb with bee grubs (drives the colony out)", true])
			else:
				acts.append(["E", "No comb to spare yet", false])
			if alive and not calm:
				acts.append(smoke_act)
		"beehive":
			if bool(e.get("tipped", false)):
				acts.append(["E", "Set the hive upright", true])
			elif bool(e["bees"]) or brood_left(a, e):
				var hc := Bees.combs(a, e)
				if not cap_open(a, e):
					acts.append(["E", "Lift the cap and look at the combs", true])
				elif hc > 0:
					acts.append(["E", "Take a honeycomb (%d)" % hc, true])
				elif brood_left(a, e):
					acts.append(["E", "Cut out the comb with bee grubs (drives the colony out)", true])
				else:
					acts.append(["E", "No comb to spare yet", false])
				if bool(e["bees"]) and not calm:
					acts.append(smoke_act)
			else:
				acts.append(["E", "Pick up the hive", true])
				acts.append(["RMB", "Rub beeswax inside to draw a swarm", held == "beeswax" and not bool(e["baited"])])
		"log":
			var n := log_nest(e)
			info = "The broken hollow of a felled bee tree: %s%s." % [_comb_count_text(int(n.get("combs", 0))), ", comb with bee grubs" if bool(n.get("brood", false)) else ""]
			if angry(a, e):
				info += "  Angry bees swarm about it."
				if not calm:
					acts.append(smoke_act)
			acts.append(["E", "Take a honeycomb" if int(n.get("combs", 0)) > 0 else "Cut out the comb with bee grubs", true])
	return [info, acts]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_open() -> RmbRow:
	# A bee tree's hollow cut open (Q1041).
	return RmbRow.make("bee_nest.open",
		func(c: RmbClick) -> bool: return BeeNests.wants_open(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return BeeNests.open_nest(c.a, c.pid, int(c.target["id"]), c.a.entities.get_entity(int(c.target["id"])), c.item)).sent()


static func rmb_crush() -> RmbRow:
	# Honey drained from the comb (Q1043).
	return RmbRow.make("comb.crush",
		func(c: RmbClick) -> bool: return BeeNests.wants_crush(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return BeeNests.crush(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
