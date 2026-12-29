extends RefCounted
## Smoke checks for the first winter as the big goal
## (docs/roadmap/first-winter.md; Block, 2026-12-28). Step 1: acorns and beech
## nuts fall in autumn only, so they have to be gathered before winter.
## Own file; run from smoke_test.gd with `t` = the smoke test.

const NUTS := {"oak_acorns": "acorns", "beech_mast": "beech_nuts"}
const AUTUMN := [6, 7, 8]


## Game hours in the middle of month m (0 early spring to 11 late winter),
## `years` years on from the start.
static func _month_hours(m: int, years := 3) -> float:
	var day := (float(m) + 0.5) * Calendar.month_days()
	return (day - float(Calendar.cfg()["start_day"]) + Calendar.year_days() * float(years)) * 24.0


static func run(t) -> void:
	print("-- first winter: the autumn nut harvest")
	var a: GameAuthority = t.authority
	var was_fixed := Climate.is_fixed()
	var was_hours := a.clock.hours
	Climate.set_fixed(false)
	for sp in NUTS:
		_seasons(t, sp)
		_picking(t, a, sp)
	a.clock.hours = was_hours
	Climate.set_fixed(was_fixed)


static func _seasons(t, sp: String) -> void:
	var e := Gathering.make_plant(sp, Vector3(0.5, 30.0, 0.5))
	t.check(Mushrooms.hidden(e, GameClock.START_HOUR), "no %s lie under the trees in the first spring" % NUTS[sp])
	var wrong := []
	for m in 12:
		var want := "mature" if AUTUMN.has(m) else "hidden"
		if PlantGrowth.stage(e, _month_hours(m)) != want:
			wrong.append(Calendar.month_label(m))
	t.check(wrong.is_empty(), "%s lie there in autumn and in no other season (wrong in %s)" % [NUTS[sp], wrong])


static func _picking(t, a: GameAuthority, sp: String) -> void:
	var item: String = NUTS[sp]
	var count := int((GameData.plant(sp)["gives"] as Array)[0]["count"])
	t._clear_inv()
	var id := a.entities.add(Gathering.make_plant(sp, Vector3(0.5, 30.0, 0.5)))
	var e: Dictionary = a.entities.get_entity(id)
	a.clock.hours = _month_hours(1)
	var r := Gathering.gather_plant(a, 1, id, e)
	t.check(not r.get("ok", false) and t._have(item) == 0, "nothing to gather in spring (%s)" % str(r.get("reason", "")))
	a.clock.hours = _month_hours(6)
	r = Gathering.gather_plant(a, 1, id, e)
	t.check(r.get("ok", false) and t._have(item) == count, "E in early autumn gathers %d %s (%s)" % [count, item, str(r)])
	a.clock.hours += 11.0 * 24.0
	Gathering.regrow(a, id, e)
	t.check(PlantGrowth.stage(e, a.clock.hours) == "mature", "%s fall again later in the same autumn" % item)
	# Picked at the end of autumn: none until the next one.
	a.clock.hours = _month_hours(8)
	Gathering.gather_plant(a, 1, id, e)
	var back := []
	for d in [11, 20, 40, 60]:
		a.clock.hours = _month_hours(8) + float(d) * 24.0
		Gathering.regrow(a, id, e)
		if not Mushrooms.hidden(e, a.clock.hours):
			back.append(d)
	t.check(back.is_empty(), "no %s come back in winter or spring (back after days %s)" % [item, back])
	a.clock.hours = _month_hours(7, 4)
	Gathering.regrow(a, id, e)
	t.check(PlantGrowth.stage(e, a.clock.hours) == "mature" and PlantGrowth.ready(e, a.clock.hours), "%s fall again the next autumn" % item)
	a.entities.remove(id)
	t._clear_inv()
