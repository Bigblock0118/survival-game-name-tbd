class_name Bloomery
extends RefCounted
## The bloomery, the first step of the Iron Age (asked for by Block,
## 2026-12-27; docs/roadmap/bloomery.md, questions 98701 to 98705).
##
## Built on a cold fire pit (question 98701 (a)): straw-tempered clay is laid
## in courses round the pit up to chest height, then a fired clay tuyere is
## set through its foot, and the walls must dry before the first smelt. The
## pit stays the hearth: charcoal is fed and lit in it as in any fire.
##
## The air (question 98702 (c), both): the tuyere's opening, set by right
## click with an empty hand (closed, half open, wide open), times how hard the
## bellows are worked, a running average of the blast (pot bellows held at a
## steady pump count most, a hand bellows less). More air means more heat but
## faster charcoal; too little never reaches the heat iron gathers at, too
## much burns some of the iron back into slag (`later-ages.md`, Stage 5).
##
## Ore (raw, or roasted for a bigger bloom: question 98703 (a), OreRoasting)
## goes in at the top. At bloom heat on a charcoal bed each piece comes down
## into the bloom. E breaks the front open and pulls the bloom out (with
## tongs while it is hot) as iron blooms, beaten into bars later or at once
## (question 98704 (a), recipe consolidate_bloom); the front is daubed shut
## with a lump of the clay before the next smelt.
##
## State on the fire entity: e["bloomery"] = {"courses", "tuyere" (bool),
##   "wet_until" (game hours it is dry from), "air" (index into air_names),
##   "open" (front broken), "charge": [{"item", "fe", "q", "h"}], "bloom"
##   (kg of iron gathered), "bloom_q", "t" (degrees C), "blow" (0-1),
##   "fired" (reached bloom heat this smelt), "smelts" (blooms pulled)}.
## Numbers in data/metal.json "bloomery".

const STAGE_NAMES := ["the first course", "the second course", "the third course", "the last course"]


static func cfg() -> Dictionary:
	return GameData.metal_cfg("bloomery")


static func of(e: Dictionary) -> Dictionary:
	return e.get("bloomery", {})


static func built(e: Dictionary) -> bool:
	return e.has("bloomery")


static func courses(e: Dictionary) -> int:
	return int(of(e).get("courses", 0))


static func walls_done(e: Dictionary) -> bool:
	return built(e) and courses(e) >= int(cfg()["courses"])


## Walls up and the tuyere in: ready to dry and smelt.
static func complete(e: Dictionary) -> bool:
	return walls_done(e) and bool(of(e).get("tuyere", false))


static func dry(a: GameAuthority, e: Dictionary) -> bool:
	return a != null and a.clock != null and a.clock.hours >= float(of(e).get("wet_until", 0.0))


static func is_open(e: Dictionary) -> bool:
	return bool(of(e).get("open", false))


static func charge(e: Dictionary) -> Array:
	return of(e).get("charge", [])


static func charge_kg(item_id: String) -> float:
	return float((cfg()["charge"] as Dictionary).get(item_id, 0.0))


static func is_ore(item_id: String) -> bool:
	return (cfg()["charge"] as Dictionary).has(item_id)


## True when a stack's metal is wrought iron (an iron bar, sheet, head or
## bloom): no fire in the game melts it, so crucibles and shafts refuse it.
static func is_iron(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for p in ColdWork.metal_parts(st):
		if str(p.get("material", "")) == "wrought_iron":
			return true
	return false


static func _hot(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in Fires.BURNING or str(e.get("stage", "out")) == "embers"


static func _burning(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in ["kindling", "fuel"]


## What a pit with a bloomery on it turns away (another furnace, a kiln or
## oven, pots or stones to bury), so those right-clicks reach `use` and say why.
static func _blocked(item_id: String) -> bool:
	if Smelting.is_crucible(item_id) or Pottery.fires(item_id) or HeatTreating.buries(item_id):
		return true
	var fu: Dictionary = GameData.item(item_id).get("furnace", {})
	if fu.has("lining") or fu.has("shaft"):
		return true
	return item_id == str(Kiln.cfg()["brick_item"]) or Oven.wants(item_id, {"type": "fire"})


## Whether a right-click of this item on this fire is bloomery work.
static func wants(item_id: String, e: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	var c := cfg()
	if item_id == str(c["clay_item"]):
		return not walls_done(e) or is_open(e)
	if not built(e):
		return false
	if item_id == str(c["tuyere_item"]):
		return true
	if is_ore(item_id):
		return true
	return _blocked(item_id)


## Why the first course can't go down here, or "": like the kiln, the pit
## must be bare and cold with open ground round it and headroom above.
static func refusal(a: GameAuthority, id: int, e: Dictionary) -> String:
	if _hot(e):
		return "Let the fire die and the pit cool before you build round it."
	if built(e):
		return ""
	var there := FireStations.build_refusal(e)
	if there != "":
		return there
	var c := cfg()
	var p: Vector3 = e["pos"]
	var r := float(c["clear_m"])
	var y0 := floori((p.y + 0.01) / 0.5)
	var y1 := floori((p.y + float(c["clear_h"]) - 0.01) / 0.5)
	for mx in range(floori((p.x - r) / 0.5), floori((p.x + r - 0.001) / 0.5) + 1):
		for mz in range(floori((p.z - r) / 0.5), floori((p.z + r - 0.001) / 0.5) + 1):
			for my in range(y0, y1 + 1):
				if VoxelDefs.solid(a.world.get_micro(mx, my, mz)):
					return "A bloomery needs open ground round the pit and %s of headroom." % Units.length(float(c["clear_h"]))
	if not PlacedThings.is_free(a, p, r + 0.3, id):
		return "Something stands too close to the pit for a bloomery to go round it."
	return ""


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var c := cfg()
	if item == str(c["clay_item"]):
		if is_open(e):
			return _mend(a, pid, id, e, addr)
		return _lay_course(a, pid, id, e, addr)
	if item == str(c["tuyere_item"]):
		return _set_tuyere(a, pid, id, e, addr)
	if is_ore(item):
		return _charge(a, pid, id, e, addr)
	return a._fail(pid, "A bloomery stands on this pit: it smelts iron ore, nothing else. Take it down (hold E, when cold) to use the pit for anything else.")


## The state of a ruined bloomery's stump (an old work site, OldSites): the
## first `courses` courses, baked long ago, with nothing of the player's in
## them (`laid` 0, so knocking it down gives no clay back). It can be built on.
static func ruin(courses_up: int) -> Dictionary:
	return {"courses": clampi(courses_up, 1, int(cfg()["courses"]) - 1), "tuyere": false, "air": 1, "open": false, "charge": [],
		"bloom": 0.0, "bloom_q": 50.0, "t": float(Smelting.cfg()["ambient_c"]), "blow": 0.0, "smelts": 0, "laid": 0, "ruin": true}


static func _lay_course(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var why := refusal(a, id, e)
	if why != "":
		return a._fail(pid, why)
	var c := cfg()
	var need := int(c["course_clay"])
	var inv := a.inventory(pid)
	if Inventory.count_item(inv, str(c["clay_item"])) < need:
		return a._fail(pid, "A course takes %d lumps of straw-tempered clay." % need)
	Inventory.take_item(inv, str(c["clay_item"]), need)
	if not built(e):
		e["bloomery"] = {"courses": 0, "tuyere": false, "air": 1, "open": false, "charge": [], "bloom": 0.0, "bloom_q": 50.0,
			"t": float(Smelting.cfg()["ambient_c"]), "blow": 0.0, "smelts": 0, "laid": 0}
	var b := of(e)
	b.erase("ruin")   # built on, it looks like any shaft going up
	b["courses"] = int(b["courses"]) + 1
	b["laid"] = int(b.get("laid", 0)) + need
	b["wet_until"] = a.clock.hours + float(c["dry_h"])
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var n := int(b["courses"])
	var total := int(c["courses"])
	var text := ""
	if n == 1:
		text = "You lay the first course of straw-tempered clay round the fire pit: a bloomery goes up round it, the pit its hearth. It takes %d courses of %d lumps, then a tuyere set through its foot." % [total, need]
	elif n < total:
		text = "You lay %s of the bloomery (%d of %d)." % [STAGE_NAMES[mini(n - 1, STAGE_NAMES.size() - 1)], n, total]
	else:
		text = "You lay the last course: the shaft stands chest high. Now set a fired tuyere through its foot for the bellows."
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "lay_bloomery_course", "id": id, "courses": n}


static func _set_tuyere(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var why := use_refusal(a, id, e, str(cfg()["tuyere_item"]))
	if why != "":
		return a._fail(pid, why)
	Inventory.remove(a.inventory(pid), addr, 1)
	var b := of(e)
	b["tuyere"] = true
	b["wet_until"] = maxf(float(b.get("wet_until", 0.0)), a.clock.hours + float(cfg()["mend_dry_h"]))
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	Journal.note(a, pid, "bloomery")
	a.feedback.emit(pid, "You set the tuyere through the bloomery's foot and daub it in. Let the clay dry (%s), then light charcoal in it, charge ore at the top and work the bellows at the tuyere. Right-click the bloomery with an empty hand to open or close the tuyere's mouth." % Fires.game_time(maxf(0.0, float(b["wet_until"]) - a.clock.hours)))
	return {"ok": true, "action": "set_bloomery_tuyere", "id": id}


static func _mend(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var why := use_refusal(a, id, e, str(cfg()["clay_item"]))
	if why != "":
		return a._fail(pid, why)
	var c := cfg()
	Inventory.remove(a.inventory(pid), addr, int(c["mend_clay"]))
	var b := of(e)
	b["open"] = false
	b["wet_until"] = a.clock.hours + float(c["mend_dry_h"])
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You daub the bloomery's broken front shut with straw-tempered clay. Give it %s to dry before the next smelt." % Fires.game_time(float(c["mend_dry_h"])))
	return {"ok": true, "action": "mend_bloomery", "id": id}


## Why a right-click of this item on a bloomery would be refused, or ""
## (the target box asks too, so it says the same).
static func use_refusal(a: GameAuthority, id: int, e: Dictionary, item_id: String) -> String:
	var c := cfg()
	if item_id == str(c["clay_item"]):
		if is_open(e):
			return "Let the bloomery cool before you daub its front shut." if _hot(e) else ""
		return refusal(a, id, e)
	if item_id == str(c["tuyere_item"]):
		if not walls_done(e):
			return "Build the shaft up first (%d of %d courses): the tuyere goes through its foot." % [courses(e), int(c["courses"])]
		if bool(of(e).get("tuyere", false)):
			return "The bloomery has its tuyere already."
		return "Let the bloomery cool first." if _hot(e) else ""
	if is_ore(item_id):
		if not complete(e):
			return "The bloomery isn't finished: %s." % ("set a tuyere through its foot" if walls_done(e) else "build its shaft up first")
		if is_open(e):
			return "Its front is broken open: daub it shut with straw-tempered clay first."
		if not dry(a, e):
			return "The clay is still wet: let it dry (%s more), or it will crack in the heat." % Fires.game_time(float(of(e)["wet_until"]) - a.clock.hours)
		if charge(e).size() >= int(c["holds"]):
			return "The shaft is full: it takes %d pieces of ore at a time." % int(c["holds"])
		return ""
	return "A bloomery stands on this pit: it smelts iron ore, nothing else. Take it down (hold E, when cold) to use the pit for anything else."


static func _charge(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var c := cfg()
	var why := use_refusal(a, id, e, str(Inventory.get_slot(a.inventory(pid), addr)["item"]))
	if why != "":
		return a._fail(pid, why)
	var list := charge(e)
	var inv := a.inventory(pid)
	var st: Dictionary = Inventory.get_slot(inv, addr)
	var item := str(st["item"])
	Inventory.remove(inv, addr, 1)
	var roasted := (c.get("roasted", []) as Array).has(item)
	list.append({"item": item, "fe": charge_kg(item), "q": float(c["q_roasted"]) if roasted else 0.0, "h": 0.0})
	of(e)["charge"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var text := "Into the top of the bloomery with the charcoal: %s (%d of %d)." % [ItemDefs.item_name(item).to_lower(), list.size(), int(c["holds"])]
	if list.size() == 1:
		text += "  Keep it fed with charcoal and work the bellows at the tuyere: steady, not flat out."
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "charge_bloomery", "id": id}


## Right click with an empty hand: the tuyere's mouth, closed, half open,
## wide open and round again (question 98702 (c)).
static func wants_air(e: Dictionary) -> bool:
	return e.get("type", "") == "fire" and complete(e)


static func set_air(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not wants_air(e):
		return a._fail(pid, "Select a block, crafting material or food on the hotbar (1-8) to use it.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var names: Array = cfg()["air_names"]
	var b := of(e)
	b["air"] = (int(b.get("air", 1)) + 1) % names.size()
	a.entities.changed(id)
	a.feedback.emit(pid, "You set the clay plug at the tuyere: its mouth is %s. %s" % [str(names[int(b["air"])]), air_words(e)])
	return {"ok": true, "action": "bloomery_air", "id": id, "air": int(b["air"])}


## The air reaching the charcoal, 0-1: the tuyere's opening times the draft
## plus the bellows' blow.
static func air(e: Dictionary) -> float:
	var c := cfg()
	var shares: Array = c["air_share"]
	var share := float(shares[clampi(int(of(e).get("air", 1)), 0, shares.size() - 1)])
	var d := float(c["draft"])
	return share * (d + (1.0 - d) * clampf(float(of(e).get("blow", 0.0)), 0.0, 1.0))


## "weak", "good" or "strong".
static func air_band(e: Dictionary) -> String:
	var a := air(e)
	if a < float(cfg()["air_weak"]):
		return "weak"
	if a > float(cfg()["air_strong"]):
		return "strong"
	return "good"


static func air_words(e: Dictionary) -> String:
	match air_band(e):
		"weak":
			return "Too little air reaches the charcoal: it will never get hot enough for iron. Open the tuyere or work the bellows harder."
		"strong":
			return "Too much air: the charcoal is roaring away and some of the iron burns back into slag. Close the tuyere a little or ease off the bellows."
	return "The air is about right: the charcoal burns hot and steady."


## How much of the iron the air burns back into slag, 0 to strong_loss.
static func loss(e: Dictionary) -> float:
	var c := cfg()
	var strong := float(c["air_strong"])
	var a := air(e)
	if a <= strong:
		return 0.0
	return float(c["strong_loss"]) * clampf((a - strong) / maxf(1.0 - strong, 0.01), 0.0, 1.0)


## The quality the air gives a piece as it comes down: q_air at air_best,
## falling to 0 at the edges of the good band.
static func air_q(e: Dictionary) -> float:
	var c := cfg()
	var best := float(c["air_best"])
	var a := air(e)
	var half := (best - float(c["air_weak"])) if a < best else (float(c["air_strong"]) - best)
	return float(c["q_air"]) * clampf(1.0 - absf(a - best) / maxf(half, 0.01), 0.0, 1.0)


## How fast the air burns the fuel.
static func burn_mult(e: Dictionary) -> float:
	if not complete(e) or is_open(e):
		return 1.0
	return 1.0 + float(cfg()["air_burn"]) * air(e)


## The heat inside the shaft moves toward.
static func target_c(e: Dictionary) -> float:
	var c := cfg()
	var sc := Smelting.cfg()
	var t := float(sc["ambient_c"])
	if _burning(e):
		t = CoalFuel.fuel_c(e, sc)   # (coke burns hotter: question 100603)
		if not is_open(e):
			t += float(c["draft_c"]) + float(c["air_c"]) * air(e)
	elif str(e.get("stage", "out")) == "embers":
		t = float(sc["embers_c"])
	return t


static func step(a: GameAuthority, e: Dictionary, dt: float) -> Array:
	var out := []
	if not complete(e) or dt <= 0.0:
		return out
	var c := cfg()
	var b := of(e)
	var blowing := 0.0
	if PotBellows.hot(a, e):
		blowing = 1.0
	elif Smelting.blasting(a, e):
		blowing = float(c["hand_blow"])
	var bt := float(c["blow_tau_h"])
	b["blow"] = blowing + (float(b.get("blow", 0.0)) - blowing) * exp(-dt / maxf(bt, 0.001))
	var tt := target_c(e)
	var tau := float(c["blast_tau_h"]) if float(b["blow"]) > 0.5 else float(c["tau_h"])
	b["t"] = tt + (float(b.get("t", tt)) - tt) * exp(-dt / maxf(tau, 0.01))
	if float(b["t"]) > 600.0:
		b["baked"] = true   # its clay has been fired: it won't come back as lumps
	if float(b["t"]) < float(c["lift_c"]):
		b.erase("fired")
	if float(b["t"]) < float(c["bloom_c"]) or is_open(e) or not dry(a, e):
		return out
	if not bool(b.get("fired", false)):
		b["fired"] = true
		out.append("The bloomery roars white-hot at the tuyere: hot enough for iron. Keep the charcoal coming and the air steady.")
	var reducing := float(e.get("coal", 0.0)) >= float(Smelting.cfg()["reduce_coal"]) and _burning(e)
	if not reducing:
		return out
	var list := charge(e)
	if list.is_empty():
		return out
	var smelt_h := float(c["smelt_h"])
	var lost := loss(e)
	var aq := air_q(e)
	var done := 0
	for i in range(list.size() - 1, -1, -1):
		var ch: Dictionary = list[i]
		ch["h"] = float(ch["h"]) + dt
		if float(ch["h"]) < smelt_h:
			continue
		var got := float(ch["fe"]) * (1.0 - lost)
		var had := float(b.get("bloom", 0.0))
		var q := clampf((float(c["q_base"]) + aq + float(ch.get("q", 0.0))) * CoalFuel.sulphur_mult(e), 1.0, 100.0)   # (raw coal's sulphur)
		b["bloom_q"] = (float(b.get("bloom_q", 50.0)) * had + q * got) / maxf(had + got, 0.0001)
		b["bloom"] = had + got
		b["ore"] = str(ch["item"])   # what a bloom too small to pull is broken back up into
		list.remove_at(i)
		done += 1
	if done > 0 and list.is_empty() and blooms(e) == 0:
		out.append("The charge has all come down, but it is only about %s of iron: a bloom takes %s. Charge more ore." % [Units.mass(float(b["bloom"])), Units.mass(float(c["bloom_kg"]))])
	elif done > 0 and list.is_empty():
		out.append("The charge has all come down into the bloom, about %s of iron. Break the front open (E) and pull it out with tongs, or charge more ore." % Units.mass(float(b["bloom"])))
	return out


## How many blooms the gathered iron makes.
static func blooms(e: Dictionary) -> int:
	return floori((float(of(e).get("bloom", 0.0)) + 0.0001) / float(cfg()["bloom_kg"]))


## E on a bloomery: break the front open and pull the bloom out, else say how
## it stands. {} when there's no bloomery.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not built(e):
		return {}
	var b := of(e)
	var c := cfg()
	var n := blooms(e)
	var smelting := _burning(e) and not charge(e).is_empty()
	if n <= 0:
		return _rake_ore(a, pid, id, e)   # nothing to pull: the ore back, or E works the hearth as on any fire (fuel back, inspect)
	if smelting or is_open(e):
		a.feedback.emit(pid, describe(e))
		return {"ok": true, "action": "inspect"}
	var hot := float(b.get("t", 0.0)) >= float(c["lift_c"])
	if hot and Smelting.pour_tongs(a.inventory(pid)) == "":
		return a._fail(pid, "The bloom is glowing hot: carry tongs to pull it out, or let the bloomery cool first.")
	var q := float(b.get("bloom_q", 50.0))
	var made := Quality.make_stack(str(c["bloom_item"]), n, [{"material": "wrought_iron", "condition": "cast", "q": clampf(q, 1.0, 100.0)}])
	Smelting._give(a, pid, made, e["pos"])
	b["bloom"] = maxf(0.0, float(b["bloom"]) - float(n) * float(c["bloom_kg"]))
	b["open"] = true
	b["smelts"] = int(b.get("smelts", 0)) + 1
	for ch in charge(e):
		Smelting._give(a, pid, Quality.make_stack(str(ch["item"]), 1), e["pos"])   # unsmelted ore falls out with it
	b["charge"] = []
	Journal.note(a, pid, "iron_bloom")
	StoneVillages.iron_made(a)   # stone villages come with iron and machines
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var how := "with the tongs, glowing and spitting slag" if hot else "cold and black"
	a.feedback.emit(pid, "You break the bloomery's front open and pull out %d iron bloom%s, %s. Beat each on an anvil stone beside a fire, three heats with a metal hammer, into an iron bar. Daub the front shut with straw-tempered clay before the next smelt." % [n, "" if n == 1 else "s", how])
	return {"ok": true, "action": "pull_bloom", "id": id, "count": n}


## Whether E on this bloomery rakes its ore back out: the shaft is cold, with
## no bloom to pull and no fuel left in the hearth.
static func rakes_ore(e: Dictionary) -> bool:
	return built(e) and not charge(e).is_empty() and blooms(e) <= 0 and not _hot(e) and float(of(e).get("t", 0.0)) < float(cfg()["lift_c"]) \
		and (e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()


## E on a cold bloomery whose fire died before a bloom came: the ore comes back
## out as it went in. {} when there is none to rake out.
static func _rake_ore(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not rakes_ore(e):
		return {}
	var n := charge(e).size()
	for ch in charge(e):
		Smelting._give(a, pid, Quality.make_stack(str(ch["item"]), 1), e["pos"])
	of(e)["charge"] = []
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You rake %d piece%s of ore back out of the cold shaft." % [n, "" if n == 1 else "s"])
	return {"ok": true, "action": "rake_ore", "id": id, "count": n}


## The iron gathered here that is too little for a bloom, as lumps of roasted
## ore to charge again: [item, count], rounded down so it never gives more iron
## than there was.
static func scraps(e: Dictionary) -> Array:
	var ore := str(of(e).get("ore", "roasted_hematite"))
	var roasted := OreRoasting.into(ore)
	var item := roasted if roasted != "" else ore
	return [item, floori((float(of(e).get("bloom", 0.0)) + 0.0001) / maxf(charge_kg(item), 0.01))]


## Hold E on a cold bloomery: knock it down. Unfired clay comes back as it
## went in; once smelted in, the baked walls only crumble (no free items).
static func take_down(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not built(e):
		return {}
	if _hot(e) or float(of(e).get("t", 0.0)) >= float(cfg()["lift_c"]):
		return a._fail(pid, "Not while the bloomery is hot.")
	if blooms(e) > 0:
		return a._fail(pid, "Empty it first: break the front open and take the bloom out (E).")
	if not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()):
		return a._fail(pid, "Take the fuel out of the hearth first (E).")
	if not charge(e).is_empty():
		return a._fail(pid, "Rake the ore out of the shaft first (E).")
	var b := of(e)
	var c := cfg()
	var fired := int(b.get("smelts", 0)) > 0 or b.has("baked")
	var back := ""
	if not fired and int(b.get("laid", 0)) > 0:
		Smelting._give(a, pid, Quality.make_stack(str(c["clay_item"]), int(b["laid"])), (e["pos"] as Vector3) + Vector3(0.0, 0.05, 0.75))
		back = " The clay hasn't been fired, so it comes away in lumps."
	if bool(b.get("tuyere", false)):
		Smelting._give(a, pid, Quality.make_stack(str(c["tuyere_item"]), 1), (e["pos"] as Vector3) + Vector3(0.0, 0.05, 0.75))
		back += " You save the tuyere."
	var left := scraps(e)
	if int(left[1]) > 0:
		Smelting._give(a, pid, Quality.make_stack(str(left[0]), int(left[1])), (e["pos"] as Vector3) + Vector3(0.0, 0.05, 0.75))
		back += " You break the iron too small for a bloom out of the slag: %d lump%s to charge again." % [int(left[1]), "" if int(left[1]) == 1 else "s"]
	e.erase("bloomery")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You knock the bloomery down.%s" % back)
	return {"ok": true, "action": "take_down_bloomery", "id": id}


## What the fire's look depends on here: its bloomery's look and the ore
## roasting in it, so the view redraws when either changes (Fires.step_all).
static func look_key(e: Dictionary) -> String:
	return "%d/%d|%s" % [OreRoasting.pieces(e).size(), OreRoasting.done_count(e), BloomeryModels.key(e)]


## The box the crosshair, reach and the mover use: the shaft as far as it has risen.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var r := BloomeryModels.R
	var h := maxf(0.3, BloomeryModels.COURSE_H * float(courses(e)))
	return AABB(p - Vector3(r, 0, r), Vector3(2.0 * r, h, 2.0 * r))


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	if not built(e):
		return ""
	var c := cfg()
	if of(e).has("ruin"):
		return "The broken foot of an old bloomery: %d of %d courses of baked clay still stand." % [courses(e), int(c["courses"])]
	if not walls_done(e):
		return "A bloomery going up round the pit: %d of %d courses of straw-tempered clay." % [courses(e), int(c["courses"])]
	if not complete(e):
		return "A bloomery shaft, chest high: set a fired tuyere through its foot."
	var b := of(e)
	var parts := PackedStringArray()
	parts.append("A clay bloomery, %s." % FireHeat.words(float(b.get("t", 20.0))))
	if is_open(e):
		parts.append("Its front is broken open: daub it shut with straw-tempered clay.")
	var names: Array = c["air_names"]
	parts.append("The tuyere's mouth is %s." % str(names[clampi(int(b.get("air", 1)), 0, names.size() - 1)]))
	if _burning(e):
		parts.append(air_words(e))
		if float(e.get("coal", 0.0)) < float(Smelting.cfg()["reduce_coal"]):
			parts.append("It needs a bed of charcoal: wood alone won't bring iron out of the ore.")
	var n := charge(e).size()
	if n > 0:
		parts.append("%d piece%s of ore in the shaft." % [n, "" if n == 1 else "s"])
	if float(b.get("bloom", 0.0)) > 0.0001 and blooms(e) == 0:
		parts.append("About %s of iron has gathered in it, too little to pull: a bloom takes %s." % [Units.mass(float(b["bloom"])), Units.mass(float(c["bloom_kg"]))])
	elif float(b.get("bloom", 0.0)) > 0.0001:
		parts.append("About %s of iron has gathered in the bloom (%d bloom%s to pull)." % [Units.mass(float(b["bloom"])), blooms(e), "" if blooms(e) == 1 else "s"])
	return "  ".join(parts)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_build() -> RmbRow:
	# Clay courses, tuyere, ore (Block, 2026-12-27).
	return RmbRow.make("bloomery.build",
		func(c: RmbClick) -> bool: return Bloomery.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Bloomery.use(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
