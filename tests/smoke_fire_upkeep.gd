extends RefCounted
## Smoke checks for fire upkeep (asked for by Block, 2026-12-22, questions
## 2300 to 2303): wood burns twice as long, embers last 3 game hours and can
## be banked under ash with a wooden spade, the fire shows how much wood it has
## left (its look, a "burning low" warning, the target box), and Shift with
## right-click puts a whole stack on. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Fire upkeep: burn times, embers, banking, fuel shown, whole stacks")
	var a: GameAuthority = t.authority
	var c := Fires.cfg()
	var p: Dictionary = a.players[1]
	var saved_pos: Vector3 = p["pos"]
	var at := Vector3(site.x + 0.5, a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 4.0), site.z + 0.5)
	p["pos"] = at + Vector3(1.2, 0, 0)

	# 2300: all wood burns twice as long as before (hours_per_kg 1.0).
	var stick_h := Fires.piece_hours({"item": "stick", "material": "birch", "condition": "deadwood"})
	var timber_h := Fires.piece_hours({"item": "billet", "material": "birch", "condition": "seasoned"})
	t.check(is_equal_approx(stick_h, 0.4) and is_equal_approx(timber_h, 3.0),
		"a birch stick burns 24 game minutes and raw timber 3 game hours (%.2f h, %.2f h)" % [stick_h, timber_h])

	# 2301: embers last 3 game hours, longer on a hearth.
	var fid := a.entities.add(Fires.make_fire(at), true)
	var e: Dictionary = a.entities.get_entity(fid)
	e["stage"] = "fuel"
	e["burn_h"] = 0.01
	e["heat_v"] = float(c["ref_heat_value"])
	var texts := Fires.step(e, 1.0 / 60.0)
	t.check(e["stage"] == "embers" and is_equal_approx(Fires.embers_hours(e), 3.0) and " ".join(texts).contains("bank"),
		"wood gone, it falls to embers for 3 game hours and says it can be banked (%s)" % " ".join(texts))
	Fires.step(e, 2.9)
	t.check(e["stage"] == "embers", "the embers still glow after 2.9 game hours")
	Fires.step(e, 0.2)
	t.check(e["stage"] == "out", "and are out after 3")
	e["brick_hearth"] = true
	t.check(is_equal_approx(Fires.embers_hours(e), 6.0) and " ".join(Fires.describe({"pos": at, "stage": "embers", "lay": [], "tinder": {}, "cook": [], "burn_h": 0.0, "heat_v": 72.0, "stage_h": 0.0, "brick_hearth": true})).contains("6 h 00 min"),
		"on a brick hearth embers last 6 game hours, and the box says so")
	e.erase("brick_hearth")

	# 2301: banking under ash with the wooden spade.
	e["stage"] = "embers"
	e["stage_h"] = 0.0
	e["ash"] = 0.0
	var r: Dictionary = t._swing("wooden_spade", {"kind": "entity", "id": fid})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("ash"), "embers with no ash can't be banked (%s)" % r.get("reason", ""))
	e["ash"] = 0.3
	e["heat_v"] = float(c["ref_heat_value"])
	var warm_open := Fires.warmth_at(e, at)
	var light_open := Fires.light_m(e)
	r = t._swing("wooden_spade", {"kind": "entity", "id": fid})
	t.check(r.get("ok", false) and str(r.get("action", "")) == "bank" and Fires.banked(e) and is_equal_approx(Fires.ash_kg(e), 0.3),
		"the spade rakes the ash over the embers: banked, the ash stays (%s)" % r.get("reason", r.get("action", "")))
	var warm_banked := Fires.warmth_at(e, at)
	t.check(warm_banked > 0.0 and warm_banked < warm_open * 0.5 and Fires.light_m(e) < light_open,
		"banked embers give a little warmth and less light (%.1f vs %.1f degrees, %.1f vs %.1f m)" % [warm_banked, warm_open, Fires.light_m(e), light_open])
	t.check(FireModels.parts(e)["show"].has("Ember bed") == false, "banked, the glowing ember bed is hidden under the ash")
	Fires.step(e, 7.5)
	t.check(e["stage"] == "embers" and Fires.banked(e), "banked embers still keep after 7.5 game hours")
	t.check(" ".join(Fires.describe(e)).contains("Banked embers"), "the box says they're banked")
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("stick", "birch", "deadwood", 2))
	r = Fires.add(a, 1, fid, e, t._addr_of("stick"))
	t.check(r.get("ok", false) and e["stage"] in Fires.BURNING and not Fires.banked(e),
		"a dry stick on banked embers brings the fire back with no drilling (%s)" % e["stage"])
	e["stage"] = "embers"
	e["stage_h"] = 0.0
	e["banked"] = true
	Fires.step(e, 8.1)
	t.check(e["stage"] == "out" and not e.has("banked"), "left past 8 game hours, banked embers go out too")

	# 2302: the fire shows its wood: bands, look, light, warning, box text.
	e["stage"] = "fuel"
	e["stage_h"] = 0.0
	e["burn_h"] = 3.0
	e["burn_kg"] = 3.0
	e["heat_v"] = float(c["ref_heat_value"])
	t.check(Fires.fuel_band(e) == 2, "with 3 game hours of wood burning it reads well loaded")
	var d := " ".join(Fires.describe(e))
	t.check(d.contains("well loaded") and d.contains(Units.mass(3.0)), "the box says well loaded and the weight burning (%s)" % d)
	t.check(" ".join(Fires.describe(e, 1.5)).contains("2 h 00 min") and " ".join(Fires.describe(e, 1.5)).contains("wind"),
		"in a wind that fans it 1.5 times, the box gives the shorter time and says why")
	e["burn_h"] = 1.0
	t.check(Fires.fuel_band(e) == 1 and FireModels.parts(e)["show"].has("Charred logs"), "an hour left reads half burned, logs still drawn")
	var light_mid := Fires.light_m(e)
	e["burn_h"] = 0.3
	texts = Fires.step(e, 0.1)
	t.check(Fires.fuel_band(e) == 0 and " ".join(texts).contains("burning low"), "under 15 game minutes it tells you it is burning low (%s)" % " ".join(texts))
	t.check(not FireModels.parts(e)["show"].has("Charred logs") and Fires.light_m(e) < light_mid,
		"nearly burned out, the logs are gone and the light reaches less far (%.1f vs %.1f m)" % [Fires.light_m(e), light_mid])
	texts = Fires.step(e, 0.05)
	t.check(not " ".join(texts).contains("burning low"), "the warning comes once, not every minute")

	# 2303: Shift with right-click puts the whole stack on.
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("stick", "birch", "deadwood", 5))
	t._select("stick")
	var h0 := float(e["burn_h"])
	r = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(r.get("ok", false) and int(r.get("pieces", 0)) == 1 and t._addr_of("stick") != "", "a plain right-click puts one stick on")
	r = a.request_place(1, "", {"kind": "entity", "id": fid, "lay": true})
	t.check(r.get("ok", false) and int(r.get("pieces", 0)) == 4 and t._addr_of("stick") == "",
		"Shift with right-click puts the other four on at once (%s)" % r.get("reason", r.get("pieces", "")))
	t.check(is_equal_approx(float(e["burn_h"]) - h0, 2.0), "five birch sticks add 2 game hours of fire (%.2f)" % (float(e["burn_h"]) - h0))
	t.check(Fires.fuel_band(e) == 2 and not e.has("low_told"), "loaded again, it reads well loaded and will warn again when low")
	a.entities.remove(fid)
	t._clear_inv()
	p["pos"] = saved_pos
