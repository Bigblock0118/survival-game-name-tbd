extends RefCounted
## Smoke checks for the river and lake fish (asked for by Kyle, 2026-12-24):
## the Atlantic salmon, grayling, roach, bream, tench and burbot, each in
## the water and the months that suit it (FishWaters), caught in the right
## traps, gutted, counted in the fish stock, with models, coats, sounds and
## a field guide page. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const NEW_FISH := ["salmon", "grayling", "roach", "bream", "tench", "burbot"]


static func run(t) -> void:
	print("-- river and lake fish: salmon run, grayling, roach, bream, tench, burbot")
	_data(t)
	_rules(t)
	_in_world(t)


static func _data(t) -> void:
	var sp: Dictionary = Animals.cfg("species")
	var fish: Array = Animals.cfg("stocks")["groups"]["fish"]["species"]
	var snd = JSON.parse_string(FileAccess.get_file_as_string("res://data/sound.json"))
	var sounds: Dictionary = ((snd as Dictionary).get("animals", {}) as Dictionary).get("species", {}) if snd is Dictionary else {}
	for s in NEW_FISH:
		var d: Dictionary = sp.get(s, {})
		t.check(str(d.get("habitat", "")) == "water" and str(d.get("waters", "fresh")) != "sea", "%s is a fresh-water fish" % s)
		t.check(fish.has(s), "%s is thinned and grows back with the fish stock" % s)
		t.check(AnimalModels.has_model(s) and s in AnimalModels.SWIMMERS and BlockTextures.entity_layer("surface.coat_" + s) >= 0,
			"%s has a model drawn at its swimming depth and its own coat" % s)
		var m := AnimalModels.build(Animals.make(s, Vector3.ZERO))
		t.check(m != null and (m as AnimalRig).gait == "fish" and (m as AnimalRig).tail != null, "%s's model swims with a beating tail" % s)
		if m != null:
			m.free()
		var c := AnimalModels.build({"type": "carcass", "species": s, "id": 7})
		t.check(c != null, "%s leaves a carcass model" % s)
		if c != null:
			c.free()
		var steps: Array = Butchery.carcass_cfg(s).get("steps", [{"gives": []}])
		var gives_fish := false
		for g in steps[0]["gives"]:
			gives_fish = gives_fish or str(g[0]) == "fish_raw"
		t.check(gives_fish, "gutting a %s gives raw fish" % s)
		var caught := false
		for k in Animals.cfg("traps"):
			if not str(k).begins_with("_"):
				caught = caught or (Animals.cfg("traps")[k].get("catch", {}) as Dictionary).has(s)
		t.check(caught, "some trap catches %s" % s)
		if not sounds.is_empty():
			t.check(sounds.has(s), "%s splashes when it bolts" % s)
	t.check(str(sp["salmon"]["waters"]) == "both" and str(sp["salmon"]["current"]) == "fast",
		"the salmon lives at sea and runs up into fast fresh water")
	t.check(int(AnimalGroups.group_range("roach")[0]) >= 5 and AnimalGroups.herd_num("roach", "herd_m", 7.0) < 7.0,
		"roach swim in tight schools")
	t.check(bool(sp["tench"].get("bottom", false)) and bool(sp["burbot"].get("bottom", false)), "tench and burbot keep to the bottom")
	t.check(Animals.active("burbot", 23.0) and not Animals.active("burbot", 12.0) and Animals.active("grayling", 12.0),
		"the burbot comes out at night, the grayling feeds by day")
	var guide := FileAccess.get_file_as_string("res://data/guide.json")
	t.check(guide.contains("\"id\": \"river_fish\"") and guide.contains("[b]The salmon run.[/b]"), "the field guide has a river and lake fish page with the salmon run")


static func _rules(t) -> void:
	t.check(FishWaters.in_months([5, 8], 5) and FishWaters.in_months([5, 8], 8) and not FishWaters.in_months([5, 8], 9)
		and not FishWaters.in_months([5, 8], 0), "months run from the first to the last, inclusive")
	t.check(FishWaters.in_months([8, 0], 10) and FishWaters.in_months([8, 0], 0) and not FishWaters.in_months([8, 0], 4),
		"a span past late winter wraps round the year")
	t.check(FishWaters.current_fits("fast", 0.6) and not FishWaters.current_fits("fast", 0.0)
		and FishWaters.current_fits("slow", 0.2) and not FishWaters.current_fits("slow", 0.9)
		and FishWaters.current_fits("still", 0.0) and not FishWaters.current_fits("still", 0.3),
		"fast fish need running water, slow fish shun the strong current, still fish want none")


## Real water of the test world: a running stream and a still pond or lake.
static func _in_world(t) -> void:
	var a: GameAuthority = t.authority
	var w := a.world
	var fast := Vector2.INF
	var still := Vector2.INF
	var c0: Vector3 = a.players[1]["pos"] if a.players.has(1) else Vector3(512, 0, 512)
	var r := 0
	while r < 400 and (fast == Vector2.INF or still == Vector2.INF):
		for k in 32:
			var ang := k * TAU / 32.0
			var x := floori(c0.x + cos(ang) * r)
			var z := floori(c0.z + sin(ang) * r)
			if not w.has_column_data() or w.water_surface(x, z) < 0 or Sea.at(w, x, z):
				continue
			var v := w.flow_at(x, z).length()
			if fast == Vector2.INF and v >= 0.45:
				fast = Vector2(x + 0.5, z + 0.5)
			elif still == Vector2.INF and v < 0.01:
				still = Vector2(x + 0.5, z + 0.5)
		r += 4
	t.check(fast != Vector2.INF and still != Vector2.INF, "found running and still fresh water near the start")
	if fast == Vector2.INF or still == Vector2.INF:
		return
	var keep: float = a.clock.hours
	a.clock.hours = _hours_in_month(keep, 6)   # early autumn: the salmon run
	t.check(Animals.in_waters(a, "salmon", fast.x, fast.y) and not Animals.in_waters(a, "salmon", still.x, still.y),
		"in its run the salmon is in running water, not still")
	t.check(Animals.in_waters(a, "grayling", fast.x, fast.y) and not Animals.in_waters(a, "grayling", still.x, still.y),
		"the grayling keeps to running water")
	t.check(Animals.in_waters(a, "tench", still.x, still.y) and not Animals.in_waters(a, "tench", fast.x, fast.y)
		and Animals.in_waters(a, "roach", still.x, still.y), "tench and roach live in the still water")
	t.check(Traps.lives_here(a, "grayling", Vector3(fast.x, 20.0, fast.y)) and not Traps.lives_here(a, "grayling", Vector3(still.x, 20.0, still.y)),
		"a trap catches grayling in running water only")
	a.clock.hours = _hours_in_month(keep, 1)   # late spring: no run
	t.check(not Animals.in_waters(a, "salmon", fast.x, fast.y), "out of its season the salmon is at sea, not in the rivers")
	a.clock.hours = _hours_in_month(keep, 10)   # mid winter
	t.check(not Animals.in_waters(a, "tench", still.x, still.y) and Animals.in_waters(a, "burbot", still.x, still.y),
		"in winter the tench lies up in the mud while the burbot is about")
	a.clock.hours = keep


## The first game hour at or after `from` that falls in Calendar month m.
static func _hours_in_month(from: float, m: int) -> float:
	var h := from
	for i in 800:
		if Calendar.month(h) == m:
			return h + 12.0
		h += 12.0
	return h
