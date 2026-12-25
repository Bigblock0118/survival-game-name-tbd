extends RefCounted
## Smoke checks for the river and lake fish (asked for by Kyle, 2026-12-24):
## the Atlantic salmon, grayling, roach, bream, tench and burbot, and in a
## second round the Arctic char, chub, dace, minnow, bullhead, barbel, rudd
## and Atlantic sturgeon, each in
## the water and the months that suit it (FishWaters), caught in the right
## traps, gutted, counted in the fish stock, with models, coats, sounds and
## a field guide page. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const NEW_FISH := ["salmon", "grayling", "roach", "bream", "tench", "burbot",
	"arctic_char", "chub", "dace", "minnow", "bullhead", "barbel", "rudd", "sturgeon"]


static func run(t) -> void:
	print("-- river and lake fish: salmon run, grayling, roach, bream, tench, burbot, char, chub, dace, minnow, bullhead, barbel, rudd, sturgeon")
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
	t.check(bool(sp["bullhead"].get("bottom", false)) and Animals.active("bullhead", 1.0) and not Animals.active("bullhead", 12.0)
		and (sp["bullhead"].get("beds", []) as Array).has("rock"), "the bullhead keeps to stony beds and comes out at night")
	t.check(bool(sp["barbel"].get("bottom", false)) and str(sp["barbel"]["current"]) == "fast" and Animals.active("barbel", 22.0)
		and not Animals.active("barbel", 12.0), "the barbel feeds on the bottom of fast water from dusk")
	t.check(int(AnimalGroups.group_range("minnow")[0]) >= 8 and str(sp["minnow"]["current"]) == "fast", "minnows swim in big shoals in running water")
	t.check(str(sp["rudd"]["current"]) == "still" and float((sp["rudd"]["swim_at"] as Array)[0]) > 0.7, "rudd feed at the top of still water")
	t.check(str(sp["sturgeon"]["waters"]) == "both" and bool(sp["sturgeon"].get("bottom", false))
		and int(sp["sturgeon"]["months"]["fresh"][0]) == 1 and int(sp["sturgeon"]["months"]["fresh"][1]) == 3, "the sturgeon lives at sea and runs up the rivers in late spring")
	t.check(FishWaters.months_by_water({"months": [4, 8]}).is_empty() and FishWaters.months_by_water(sp["sturgeon"]).has("fresh"),
		"months kept as a plain [from, to] by another system are no months by water")
	t.check(sp["arctic_char"].has("cold_c"), "the Arctic char keeps to cold water")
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
	var cold := float(Animals.spec("arctic_char")["cold_c"])
	var tc := Climate.cfg("temperature")
	var up_200 := (200.0 - float(tc["cool_from_m"])) * float(tc["c_per_m_up"])   # Climate.cool_c, which a fixed climate holds at 0
	t.check(FishWaters.warmest_c(0.0, 0.0) > cold and FishWaters.warmest_c(25.0, 0.0) <= cold
		and FishWaters.warmest_c(0.0, up_200) <= cold,
		"summers are too warm for the char at the start, cold enough far to the north or high up")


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
	t.check(Animals.in_waters(a, "sturgeon", fast.x, fast.y), "in late spring the sturgeon runs up the rivers")
	t.check(Animals.in_waters(a, "dace", fast.x, fast.y) and Animals.in_waters(a, "bullhead", fast.x, fast.y)
		and not Animals.in_waters(a, "dace", still.x, still.y), "dace and bullheads live in running water")
	t.check(Animals.in_waters(a, "rudd", still.x, still.y) and not Animals.in_waters(a, "rudd", fast.x, fast.y)
		and Animals.in_waters(a, "chub", fast.x, fast.y) and Animals.in_waters(a, "chub", still.x, still.y),
		"rudd keep to still water, chub to either")
	t.check(not Animals.in_waters(a, "arctic_char", still.x, still.y), "no char in the warm lowland lakes")
	a.clock.hours = _hours_in_month(keep, 6)
	t.check(not Animals.in_waters(a, "sturgeon", fast.x, fast.y), "out of its run the sturgeon is at sea")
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
