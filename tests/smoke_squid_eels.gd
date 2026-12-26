extends RefCounted
## Smoke checks for squid, octopus and the eels' run (asked for by Kyle,
## 2026-12-24): the veined squid and curled octopus are sea animals that ink,
## with models, carcasses giving meat and squid ink (a water paint); the
## eels' autumn run brings more eels and fuller eel traps, most on dark
## nights (FishRuns); ink clouds drawn where an inking animal bolts
## (InkClouds). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const KINDS := ["veined_squid", "curled_octopus"]


static func run(t) -> void:
	print("-- squid, octopus and eel runs")
	var sp: Dictionary = Animals.cfg("species")
	var ok := true
	for k in KINDS:
		var d: Dictionary = sp.get(k, {})
		if d.is_empty() or str(d.get("waters", "")) != "sea" or not bool(d.get("inks", false)) \
				or not AnimalModels.has_model(k) or Butchery.carcass_cfg(str(d.get("carcass", ""))).is_empty():
			ok = false
	t.check(ok, "squid and octopus are sea animals that ink, with models and carcasses")
	t.check(bool(sp["curled_octopus"].get("bottom", false)) and (sp["curled_octopus"].get("beds", []) as Array).has("rock"),
		"the octopus keeps to rocky beds")
	var gives := {}
	for k in KINDS:
		for st in Butchery.carcass_cfg(str(sp[k]["carcass"]))["steps"]:
			for g in st["gives"]:
				gives[str(g[0])] = true
	t.check(gives.has("squid_ink") and gives.has("fish_raw"), "cleaning them gives meat and squid ink")
	t.check(Paint.is_paint("squid_ink") and not Paint.water_of("squid_ink").is_empty(), "squid ink paints like a water paint")
	_run(t)
	_ink(t)


static func _run(t) -> void:
	var month_h := Calendar.month_days() * 24.0
	# An autumn hour on a new moon and on a full moon, and a summer one.
	var autumn := month_h * 7.5
	var dark := -1.0
	var bright := -1.0
	for i in 200:
		var h := month_h * 6.0 + i * 6.0
		var lit := SkyLight.moon_lit(SkyLight.moon_phase(h))
		if not FishRuns.running("eel", h):
			continue
		if lit < 0.1 and dark < 0.0:
			dark = h
		if lit > 0.9 and bright < 0.0:
			bright = h
	var summer := month_h * 4.5
	t.check(FishRuns.running("eel", autumn) and not FishRuns.running("eel", summer), "eels run in autumn, not summer")
	t.check(dark >= 0.0 and bright >= 0.0, "the test finds a dark and a bright autumn night")
	if dark >= 0.0 and bright >= 0.0:
		var md := FishRuns.mult("eel", dark, "trap_mult")
		var mb := FishRuns.mult("eel", bright, "trap_mult")
		t.check(md > mb and mb > 1.0, "eel traps catch most on dark nights in the run, still more under a bright moon (%.2f vs %.2f)" % [md, mb])
	t.check(FishRuns.mult("eel", summer, "trap_mult") == 1.0 and FishRuns.mult("trout", autumn, "trap_mult") == 1.0,
		"no run outside the months, and none for other fish")
	var a: GameAuthority = t.authority
	var was: float = a.clock.hours
	var base := int(Animals.spec("eel")["max_near"])
	if dark >= 0.0:
		a.clock.hours = dark
		t.check(Animals.max_near_now(a, "eel") > base, "more eels are about in the run (%d, not %d)" % [Animals.max_near_now(a, "eel"), base])
	a.clock.hours = summer
	t.check(Animals.max_near_now(a, "eel") == base, "and the usual number outside it")
	a.clock.hours = was


static func _ink(t) -> void:
	var ink := InkClouds.new()
	ink.setup(t.authority, null)
	var c := ink.puff(Vector3(0, 100, 0), "veined_squid")
	t.check(c != null and c.get_child_count() == InkClouds.PUFFS, "a bolting squid leaves a cloud of ink")
	for i in InkClouds.MAX + 2:
		ink.puff(Vector3(i, 100, 0), "curled_octopus")
	t.check(ink._clouds.size() <= InkClouds.MAX, "only a few clouds are kept at once")
	ink._age(InkClouds.CLOUD_S + 0.1)
	t.check(ink._clouds.is_empty(), "the clouds thin away")
	ink.free()
