class_name FoodPoisoning
extends RefCounted
## Food poisoning (Block, 2026-12-22, questions 2021-2024): one illness system
## for everything you eat or drink that can make you ill: spoiled food, raw
## shellfish, snails and elderberries, still pond water and the poisonous
## mushrooms. Each starts a course of its kind ("gut", "spoiled",
## "pond_water", "amatoxin", ...) with a dose; nothing shows for the kind's
## onset hours, then its phases run in turn (data/survival.json "poisoning").
## Courses live in the player's vitals as "ill": [{k, d, t, p}] (kind, dose,
## game hours since it began, the last phase announced), so they save with
## the player. Stepped from Survival.step; pure functions of the vitals.


static func cfg() -> Dictionary:
	return Survival.cfg("poisoning")


static func kind_cfg(kind: String) -> Dictionary:
	return (cfg()["kinds"] as Dictionary).get(kind, {})


static func courses(v: Dictionary) -> Array:
	return v.get("ill", [])


## Whether a poisoning of `kind` passes a player by: `vitals["class_poison"]`
## is the share of poisonings that take hold (a forager's 0.85; none for
## the other classes). Each poisoning rolls once, in order (`ill_rolls`), so
## a save and a replay give the same result.
static func shrugs_off(v: Dictionary, kind: String) -> bool:
	var takes := float(v.get("class_poison", 1.0))
	if takes >= 1.0:
		return false
	var n := int(v.get("ill_rolls", 0))
	v["ill_rolls"] = n + 1
	return WorldGenerator.hash3(n, kind.hash() & 0xFFFF, 3211, 7) >= takes


## Start a course of `kind` at `dose` (from: an item id or "" for the
## message at onset). Returns false when the kind runs only once at a time
## and is already running, or when a forager shakes it off.
static func start(v: Dictionary, kind: String, dose: float, from := "") -> bool:
	var kc := kind_cfg(kind)
	if kc.is_empty() or dose <= 0.0:
		return false
	if shrugs_off(v, kind):
		return false   # a forager's stomach knows wild food (Classes; Block chose rarer, question 3211)
	var list: Array = v.get("ill", [])
	if bool(kc.get("once", false)):
		for c in list:
			if str(c["k"]) == kind:
				return false
	if list.size() >= int(cfg()["max_courses"]):
		# The oldest course of the same kind takes the new dose on.
		for c in list:
			if str(c["k"]) == kind:
				c["d"] = float(c["d"]) + dose
				return true
		return false
	var c := {"k": kind, "d": dose, "t": 0.0, "p": -1}
	if from != "":
		c["from"] = from
	list.append(c)
	v["ill"] = list
	return true


## A raw_risk item (shellfish, snails, raw elderberries): its health becomes
## the dose of an upset stomach that costs that much health in all.
static func start_raw_risk(v: Dictionary, item_id: String) -> void:
	var risk: Dictionary = GameData.item(item_id).get("raw_risk", {})
	if risk.is_empty():
		return
	var per := health_per_dose("gut")
	start(v, "gut", float(risk["health"]) / per if per > 0.0 else 1.0, item_id)


## Health a whole course of `kind` costs at dose 1.
static func health_per_dose(kind: String) -> float:
	var total := 0.0
	for ph in kind_cfg(kind).get("phases", []):
		total += float(ph.get("health", 0.0)) * float(ph["h"])
	return total


## Which phase a course is in: -1 before onset, phases.size() when over.
static func phase_of(c: Dictionary) -> int:
	var kc := kind_cfg(str(c["k"]))
	var t := float(c["t"]) - float(kc.get("onset_h", 0.0))
	if t < 0.0:
		return -1
	var phases: Array = kc.get("phases", [])
	for i in phases.size():
		t -= float(phases[i]["h"])
		if t < 0.0:
			return i
	return phases.size()


static func _phase(c: Dictionary) -> Dictionary:
	var i := phase_of(c)
	var phases: Array = kind_cfg(str(c["k"])).get("phases", [])
	return phases[i] if i >= 0 and i < phases.size() else {}


## True while any course has symptoms (not before onset, not in a quiet
## phase): health doesn't recover then.
static func is_ill(v: Dictionary) -> bool:
	for c in courses(v):
		var ph := _phase(c)
		if not ph.is_empty() and not bool(ph.get("quiet", false)):
			return true
	return false


## How strongly the view sways and blurs now, 0 to 1 (Block, question 2027:
## fly agaric makes the view sway and blur a little while it lasts): the
## strongest course in a phase with `sway`, times its dose (up to 1), coming
## on over sway_in_h at the phase's start and wearing off over sway_out_h at
## its end. Read by DizzyView on each player's own screen; nothing else.
static func sway(v: Dictionary) -> float:
	var best := 0.0
	for c in courses(v):
		var i := phase_of(c)
		var kc := kind_cfg(str(c["k"]))
		var phases: Array = kc.get("phases", [])
		if i < 0 or i >= phases.size():
			continue
		var ph: Dictionary = phases[i]
		if not ph.has("sway"):
			continue
		var start := float(kc.get("onset_h", 0.0))
		for j in i:
			start += float(phases[j]["h"])
		var into := float(c["t"]) - start
		var left := float(ph["h"]) - into
		var f := clampf(into / maxf(0.01, float(ph.get("sway_in_h", 0.5))), 0.0, 1.0) * clampf(left / maxf(0.01, float(ph.get("sway_out_h", 1.5))), 0.0, 1.0)
		best = maxf(best, float(ph["sway"]) * minf(1.0, float(c["d"])) * f)
	return clampf(best, 0.0, 1.0)


## True while a course of this kind is running (any phase, onset included).
static func has(v: Dictionary, kind: String) -> bool:
	for c in courses(v):
		if str(c["k"]) == kind:
			return true
	return false


## The HUD badges for the symptoms now: [[text, tooltip]], one per badge name.
static func badges(v: Dictionary) -> Array:
	var out := []
	var seen := {}
	for c in courses(v):
		var ph := _phase(c)
		var b := str(ph.get("badge", ""))
		if b == "" or seen.has(b):
			continue
		seen[b] = true
		out.append([b, "%s. You lose health while it lasts and don't heal; drink plenty. Charcoal powder settles an upset stomach." % str(kind_cfg(str(c["k"])).get("name", b))])
	return out


## Charcoal powder swallowed (a remedy with "binds"): every course whose
## sickness hasn't started yet and whose kind has "charcoal" takes that
## share of its dose. Returns how many courses it caught.
static func charcoal(v: Dictionary) -> int:
	var n := 0
	for c in courses(v):
		var kc := kind_cfg(str(c["k"]))
		if kc.has("charcoal") and phase_of(c) < 0 and not bool(c.get("bound", false)):
			c["d"] = float(c["d"]) * float(kc["charcoal"])
			c["bound"] = true
			n += 1
	return n


## A settling remedy: every running upset stomach (kinds with "settles")
## ends within `hours`. Returns true when one was running.
static func settle(v: Dictionary, hours: float) -> bool:
	var any := false
	for c in courses(v):
		var kc := kind_cfg(str(c["k"]))
		if not bool(kc.get("settles", false)) or phase_of(c) < 0:
			continue
		var end := float(kc.get("onset_h", 0.0))
		for ph in kc["phases"]:
			end += float(ph["h"])
		c["t"] = maxf(float(c["t"]), end - hours)
		any = true
	return any


## Called from Survival.step: courses run on, cost what their phase costs
## and say when a phase starts. Returns events like the other survival steps.
static func step(v: Dictionary, dt: float) -> Array:
	if v.has("gut_h"):
		# A save from before question 2024: its upset stomach from pond water
		# goes on as a pond water course that has already begun.
		var left_h := float(v["gut_h"])
		v.erase("gut_h")
		if start(v, "pond_water", 1.0):
			var pc: Dictionary = (v["ill"] as Array).back()
			pc["t"] = float(kind_cfg("pond_water")["onset_h"]) + maxf(0.0, float(kind_cfg("pond_water")["phases"][0]["h"]) - left_h)
			pc["p"] = 0
	var list: Array = v.get("ill", [])
	if list.is_empty():
		return []
	var events := []
	var keep := []
	for c in list:
		var kc := kind_cfg(str(c["k"]))
		var phases: Array = kc.get("phases", [])
		var dose := float(c["d"])
		# Walk the step through the phases it crosses, so a long step (a time
		# skip) charges each phase for its own hours.
		var t := float(c["t"])
		var left := dt
		while left > 0.0:
			var i := phase_of(c)
			if i >= phases.size():
				break
			var edge := float(kc.get("onset_h", 0.0))
			for k in range(0, maxi(0, i + 1)):
				edge += float(phases[k]["h"])
			var span := minf(left, maxf(0.0001, edge - t))
			if i >= 0:
				var ph: Dictionary = phases[i]
				if int(c["p"]) < i:
					c["p"] = i
					var text := str(ph.get("text", ""))
					if text != "":
						events.append({"kind": "ill", "text": _onset_text(c, text)})
					if bool(ph.get("vomit", false)):
						v["stomach"] = 0.0
					if i == 0 and Mushrooms.kind_of(str(c.get("from", ""))) != "":
						# Now you know what that mushroom was (question 2022).
						events.append({"kind": "learn", "fungus": Mushrooms.kind_of(str(c["from"])), "text": ""})
				var cause := "bad_water" if c["k"] == "pond_water" else "food_poisoning"
				Survival.hurt(v, float(ph.get("health", 0.0)) * dose * span, cause)
				v["water"] = maxf(0.0, float(v["water"]) - float(ph.get("water", 0.0)) * dose * span)
				v["kcal"] = maxf(0.0, float(v["kcal"]) - float(ph.get("kcal", 0.0)) * dose * span)
			t += span
			left -= span
			c["t"] = t
		if phase_of(c) >= phases.size():
			if int(c["p"]) >= 0:
				events.append({"kind": "ill_over", "text": "You feel the sickness leave you."})
			continue
		keep.append(c)
	if keep.is_empty():
		v.erase("ill")
	else:
		v["ill"] = keep
	return events


## A phase's message, naming what caused it when the course knows (raw
## shellfish's own warning, or the mushroom now known).
static func _onset_text(c: Dictionary, text: String) -> String:
	var from := str(c.get("from", ""))
	if from == "" or int(c["p"]) > 0:
		return text
	var risk: Dictionary = GameData.item(from).get("raw_risk", {})
	if not risk.is_empty():
		return "%s %s" % [text, str(risk["text"])]
	return text
