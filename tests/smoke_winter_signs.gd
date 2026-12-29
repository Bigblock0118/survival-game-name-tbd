extends RefCounted
## Smoke checks for the signs that winter is coming (WinterSigns;
## docs/design/first-winter.md): frost when the air is near freezing, geese
## flying south early in late autumn, the sky thought and camp talk in autumn
## only, and none of it in a fixed climate. Own file; run from smoke_test.gd.


## Game hours at `hour` o'clock, `day` days (a whole number) into month `m`
## (0 early spring to 11 late winter), a year on from the start.
static func _at(m: int, day: int, hour: float) -> float:
	var from_spring := floorf(float(m) * Calendar.month_days() + 1.0) + float(day)
	var d := from_spring - float(Calendar.cfg()["start_day"]) + Calendar.year_days()
	return floorf(d) * 24.0 + hour


static func run(t: Variant) -> void:
	print("-- first winter: the signs that it is coming")
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(true)
	t.check(WinterSigns.frost(_at(8, 0, 5.0)) == 0.0 and WinterSigns.geese(_at(8, 0, 9.0)).is_empty()
		and WinterSigns.sky_thought(_at(7, 0, 12.0)) == "" and WinterSigns.camp_talk(_at(7, 0, 12.0)) == "",
		"a fixed climate shows no signs of winter")
	Climate.set_fixed(false)
	_words(t)
	_frost(t)
	_geese(t)
	Climate.set_fixed(was_fixed)


static func _words(t: Variant) -> void:
	var said := {}
	for m: int in 12:
		var sky := WinterSigns.sky_thought(_at(m, 2, 12.0))
		var talk := WinterSigns.camp_talk(_at(m, 2, 12.0))
		t.check((sky != "") == (m >= 6 and m <= 8) and (talk != "") == (m >= 6 and m <= 8), "%s: a sky thought and camp talk in autumn only" % Calendar.month_label(m))
		if sky != "":
			said[sky] = true
			said[talk] = true
	t.check(said.size() == 6, "early, mid and late autumn each say their own (%d lines)" % said.size())
	var digit := RegEx.create_from_string("[0-9]")
	t.check(said.keys().all(func(s: String) -> bool: return digit.search(s) == null), "no line gives a number of days (question 116503)")
	var up := Vector3(0, 1, 0.2)
	var noon := _at(7, 2, 12.5)
	t.check(SkyReading.line(up, noon, 0.0, 0.0, 0.0).contains(WinterSigns.sky_thought(noon)), "looking up in autumn says it")
	t.check(SkyReading.line(Vector3(1, 0, 0), noon, 0.0, 0.0, 0.0) == "", "looking ahead says nothing")


static func _frost(t: Variant) -> void:
	var white := {0: 0, 4: 0, 8: 0, 10: 0}
	var noon_over_night := 0
	for m: int in white:
		for d in 8:
			var night := WinterSigns.frost(_at(m, d, 5.0))
			if night > 0.0:
				white[m] += 1
			if WinterSigns.frost(_at(m, d, 14.0)) > night:
				noon_over_night += 1
	t.check(white[4] == 0, "no frost on summer mornings")
	t.check(white[10] > white[0] and white[8] > 0, "frost on late autumn and winter mornings (%s of 8 by month)" % str(white))
	t.check(noon_over_night <= 4, "the afternoon is seldom whiter than the night (%d of 32)" % noon_over_night)


static func _geese(t: Variant) -> void:
	var seen := {}
	var months := {}
	var days := int((WinterSigns.cfg("geese") as Dictionary)["days"])
	var h := _at(0, 0, 0.0)
	var end := h + Calendar.year_days() * 24.0
	while h < end:
		var g := WinterSigns.geese(h)
		if not g.is_empty():
			seen[g["key"]] = g["birds"]
			months[Calendar.month(h)] = true
		h += 0.1
	t.check(months.keys() == [8], "geese fly over in late autumn only (months %s)" % str(months.keys()))
	var per := (WinterSigns.cfg("geese") as Dictionary)["passes_h"] as Array
	t.check(seen.size() >= (days - 1) * per.size() and seen.size() <= days * per.size(), "a skein about twice a day for %d days (%d seen)" % [days, seen.size()])
	t.check(seen.values().all(func(n: Variant) -> bool: return int(n) >= 9 and int(n) <= 15), "of 9 to 15 birds")
	t.check(Animals.in_months(Animals.spec("goose").get("months"), 9), "grey geese stay on the shores in winter")
	var v := GeeseView.new()
	v.setup(t.authority, null, null)
	t.root.add_child(v)
	h = _at(8, 0, 0.0)
	while WinterSigns.geese(h).is_empty() and h < end + 24.0 * 60.0:
		h += 0.05
	v.show_at(h, Vector3(0, 40, 0), 0.1)
	var n := int(WinterSigns.geese(h)["birds"])
	t.check(v.visible and v._bodies.multimesh.instance_count == n and v._wings.multimesh.instance_count == n * 2, "the skein is drawn: %d bodies, two wings each" % n)
	v.show_at(_at(4, 0, 9.0), Vector3(0, 40, 0), 0.1)
	t.check(not v.visible, "and hidden in summer")
	v.free()
