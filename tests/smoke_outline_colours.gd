extends RefCounted
## Smoke checks for the colour-blind outline setting (OutlineColours; the
## review Block went through on 2026-12-24). Own file; run from smoke_test.gd
## with `t` = the smoke test. Never writes the player's settings file.

## Colour-vision simulation matrices (Machado et al. 2009, severity 1.0), applied to linear RGB.
const PROTAN := [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]
const DEUTAN := [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]
const TRITAN := [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]]


static func run(t) -> void:
	print("-- colour-blind outline colours")
	var saved: Dictionary = (GameSettings._values() as Dictionary).duplicate()
	GameSettings.reset(false)
	_standard(t)
	_sets(t)
	_setting(t)
	Engine.set_meta(GameSettings.META, saved)


static func _standard(t) -> void:
	var s: Dictionary = OutlineColours.named("standard")
	t.check(OutlineColours.current() == s and not bool(s["double"]), "outline colours start on the standard set, with a single box for a place that won't work")
	t.check(s["ok"] == PlaceGhost.OK_COLOR and s["no"] == PlaceGhost.NO_COLOR, "the standard set keeps the green and red the place outline always had")
	t.check(OutlineColours.work(0.0).is_equal_approx(Color(1, 0.9, 0.4, 0.95)) and OutlineColours.work(1.0).is_equal_approx(Color(1.0, 0.55, 0.1, 1.0))
		and OutlineColours.work(2.0).is_equal_approx(OutlineColours.work(1.0)), "the standard work outline runs yellow to orange, held to 0..1")
	t.check(OutlineColours.risk(true) == Color(1.0, 0.25, 0.15, 1.0) and OutlineColours.risk(false) == Color(1.0, 0.7, 0.2, 1.0),
		"the standard workpiece risk colours are the amber and red they were")
	t.check(OutlineColours.no_boxes(AABB(Vector3.ZERO, Vector3.ONE)).size() == 1, "the standard set draws a 'can't' outline as one box")


static func _sets(t) -> void:
	var keys: Array = OutlineColours.keys()
	t.check(keys.size() == OutlineColours.SETS.size() and keys[0] == "standard", "every colour set is in the option's list, standard first")
	for k in keys:
		var s: Dictionary = OutlineColours.named(k)
		for f in ["label", "ok", "no", "work_a", "work_b", "risk_amber", "risk_red", "double"]:
			t.check(s.has(f), "outline set %s has its %s" % [k, f])
		if k == "standard":
			continue
		t.check(bool(s["double"]), "outline set %s draws a place that won't work twice (shape as well as colour)" % k)
		var box := AABB(Vector3(2, 3, 4), Vector3(1, 2, 1))
		var bx: Array = OutlineColours.no_boxes(box, s)
		t.check(bx.size() == 2 and (bx[1] as AABB).size.x < box.size.x and box.encloses(bx[1]), "outline set %s: the second 'can't' box lies inside the first" % k)
		# Seen by someone who can't tell red from green (or blue from yellow),
		# "can" and "can't", and the work outline and "can't", still differ.
		for sim in [["protanopia", PROTAN], ["deuteranopia", DEUTAN], ["tritanopia", TRITAN]]:
			t.check(_apart(s["ok"], s["no"], sim[1]) >= 0.25, "outline set %s: can and can't differ for %s" % [k, sim[0]])
			t.check(_apart(s["work_a"], s["no"], sim[1]) >= 0.15, "outline set %s: the work outline and can't differ for %s" % [k, sim[0]])


static func _setting(t) -> void:
	GameSettings.set_value("accessibility", "outline_colours", "blue_vermillion", false)
	t.check(OutlineColours.current()["label"] == OutlineColours.SETS["blue_vermillion"]["label"] and OutlineColours.ok() == OutlineColours.SETS["blue_vermillion"]["ok"],
		"choosing a colour set changes the outline colours")
	t.check(GameSettings.value_text("accessibility", "outline_colours") == "Blue and orange-red", "the option reads as the set's name")
	GameSettings.set_value("accessibility", "outline_colours", "nonsense", false)
	t.check(str(GameSettings.get_value("accessibility", "outline_colours")) == "standard" and OutlineColours.named("nonsense") == OutlineColours.named("standard"),
		"an unknown colour set falls back to standard")
	GameSettings.reset(false)
	t.check(OutlineColours.current() == OutlineColours.named("standard"), "Reset puts the outline colours back to standard")


## How far apart two colours look through a colour-vision simulation: the
## distance in simulated linear RGB (0 to about 1.7), plus the lightness gap.
static func _apart(a: Color, b: Color, m: Array) -> float:
	var sa := _sim(a, m)
	var sb := _sim(b, m)
	return sa.distance_to(sb)


static func _sim(c: Color, m: Array) -> Vector3:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r, l.g, l.b)
	var out := Vector3(
		(m[0][0] as float) * v.x + (m[0][1] as float) * v.y + (m[0][2] as float) * v.z,
		(m[1][0] as float) * v.x + (m[1][1] as float) * v.y + (m[1][2] as float) * v.z,
		(m[2][0] as float) * v.x + (m[2][1] as float) * v.y + (m[2][2] as float) * v.z)
	return out.clamp(Vector3.ZERO, Vector3.ONE)
