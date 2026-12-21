extends RefCounted
## Smoke checks for the wild berry bushes (asked for by Block, 2026-12-21:
## "Add berry bushes"): raspberry canes, blackberry brambles and the elder
## shrub grow in the world, show a look for every stage (flowering, fruiting,
## bare in winter), give berries only in their fruit months, keep their size
## when picked, and the berries dry on a rack or (elderberries) boil safe.
## Own file; run from smoke_test.gd with `t` = the smoke test.

const BUSHES := {"raspberry": "raspberries", "blackberry": "blackberries", "elderberry": "elderberries"}
const STAGES := ["young", "mature", "flowering", "fruiting", "dormant"]


## Game hours in the middle of month m (0 early spring to 11 late winter) of
## a later year, so the calendar and a bush's growth are well past the start.
static func _month_hours(m: int) -> float:
	var day := (float(m) + 0.5) * Calendar.month_days()
	return (day - float(Calendar.cfg()["start_day"]) + Calendar.year_days() * 3.0) * 24.0


static func run(t) -> void:
	print("-- wild berry bushes")
	var a: GameAuthority = t.authority
	_data(t)
	_world(t)
	var was_fixed := Climate.is_fixed()
	var was_hours := a.clock.hours
	Climate.set_fixed(false)
	_seasons(t)
	_picking(t, a)
	a.clock.hours = was_hours
	Climate.set_fixed(was_fixed)


static func _data(t) -> void:
	for sp in BUSHES:
		var d := GameData.plant(sp)
		var item: String = BUSHES[sp]
		t.check(not d.is_empty() and str(d.get("gives_stage", "")) == "fruiting", "%s only gives fruit in its fruiting stage" % sp)
		var gives: Array = d["gives"]
		t.check(gives.size() == 1 and str(gives[0]["item"]) == item and ItemDefs.item_name(item) != "", "%s gives %s" % [sp, item])
		t.check(BlockTextures.icon(item) != null, "%s has an icon" % item)
		t.check(VoxelItems.mesh(item) != null, "%s lies on the ground as its own model" % item)
		for st in STAGES:
			t.check(BlockTextures.entity_layer("plant.%s_%s" % [sp, st]) >= 0, "%s has a %s look" % [sp, st])
		t.check(bool(d.get("bee_forage", false)), "%s flowers feed bees" % sp)
	var raspb := GameData.items()["raspberries"] as Dictionary
	t.check(str(raspb["dries_into"]) == "berries_dried" and GameData.items().has("berries_dried") and not (GameData.items()["berries_dried"] as Dictionary).has("raw_risk"),
		"raspberries dry into dried berries, which keep for months")
	t.check(float(Survival.food_of("berries_dried").get("kcal", 0.0)) > 0.0 and float(((GameData.items()["berries_dried"] as Dictionary)["spoil"] as Dictionary)["keeps_h"]) > 24.0 * 30.0,
		"dried berries are food that keeps over a month")
	var eld := GameData.items()["elderberries"] as Dictionary
	t.check(eld.has("raw_risk") and str(eld["boils_into"]) == "elderberries_boiled" and not (GameData.items()["elderberries_boiled"] as Dictionary).has("raw_risk"),
		"raw elderberries make you ill, boiled ones are safe")
	t.check((GameData.items()["elderberries_dried"] as Dictionary).has("raw_risk") and str((GameData.items()["elderberries_dried"] as Dictionary)["boils_into"]) == "elderberries_boiled",
		"dried elderberries still need boiling")


static func _world(t) -> void:
	var n := {}
	for sp in BUSHES:
		n[sp] = 0
	for p in t.entities.of_type("plant"):
		var sp := str(p.get("species", ""))
		if n.has(sp):
			n[sp] += 1
	print("   berry bushes in the test world: %s" % [n])
	t.check(int(n["raspberry"]) + int(n["blackberry"]) + int(n["elderberry"]) > 0, "the world has berry bushes (%s)" % [n])


static func _seasons(t) -> void:
	var want := {"raspberry": {2: "flowering", 4: "fruiting", 5: "fruiting", 6: "mature", 9: "dormant"},
		"blackberry": {3: "flowering", 5: "fruiting", 7: "fruiting", 8: "mature", 10: "dormant"},
		"elderberry": {3: "flowering", 6: "fruiting", 7: "fruiting", 5: "mature", 8: "dormant", 11: "dormant"}}
	for sp in want:
		for m in want[sp]:
			var e := Gathering.make_plant(sp, Vector3(0.5, 30.0, 0.5))
			var got := PlantGrowth.stage(e, _month_hours(int(m)))
			t.check(got == want[sp][m], "%s in %s shows %s (%s)" % [sp, Calendar.month_label(int(m)), want[sp][m], got])
	var y := Gathering.make_plant("raspberry", Vector3(0.5, 30.0, 0.5))
	PlantGrowth.sow_young(y, 0.2)
	t.check(PlantGrowth.stage(y, GameClock.START_HOUR) == "young", "a young raspberry stand shows young canes")
	t.check(Calendar.month_label(4) == "mid summer" and PlantGrowth.month_range_text([4, 5]) == "mid summer to late summer",
		"fruit months read as words (%s)" % PlantGrowth.month_range_text([4, 5]))


static func _picking(t, a: GameAuthority) -> void:
	t._clear_inv()
	var spot := Vector3(0.5, 30.0, 0.5)
	var id := a.entities.add(Gathering.make_plant("raspberry", spot))
	var e: Dictionary = a.entities.get_entity(id)
	# Out of season: nothing to take, and the refusal says when.
	a.clock.hours = _month_hours(7)
	var r := Gathering.gather_plant(a, 1, id, e)
	t.check(not r.get("ok", false) and t._have("raspberries") == 0, "no raspberries in early autumn (%s)" % str(r.get("reason", "")))
	t.check(PlantGrowth.unripe_text(e).contains("mid summer to late summer"), "the refusal names the fruit months (%s)" % PlantGrowth.unripe_text(e))
	# In season: a handful of berries, and the bush keeps its size.
	a.clock.hours = _month_hours(4)
	var full := PlantGrowth.height(e, a.clock.hours)
	r = Gathering.gather_plant(a, 1, id, e)
	t.check(r.get("ok", false) and t._have("raspberries") == 6, "picking in mid summer gives 6 raspberries (%s)" % str(r))
	t.check(Gathering.plant_picked(e) and PlantGrowth.stage(e, a.clock.hours) == "mature", "a picked bush is bare of fruit: mature, not young")
	t.check(PlantGrowth.height(e, a.clock.hours) >= full * 0.9, "a picked bush keeps its size (%.2f m of %.2f m)" % [PlantGrowth.height(e, a.clock.hours), full])
	r = Gathering.gather_plant(a, 1, id, e)
	t.check(not r.get("ok", false), "a picked bush is picked clean")
	# It ripens again within the season.
	a.clock.hours += float(GameData.plant("raspberry")["regrow_days"]) * 24.0 + 1.0
	Gathering.regrow(a, id, e)
	t.check(not Gathering.plant_picked(e) and PlantGrowth.stage(e, a.clock.hours) == "fruiting", "after a few days it fruits again")
	t._clear_inv()
	a.entities.remove(id)
	# A young bush isn't ready.
	var yid := a.entities.add(PlantGrowth.sow_young(Gathering.make_plant("blackberry", spot), 0.1))
	a.clock.hours = GameClock.START_HOUR
	var ye: Dictionary = a.entities.get_entity(yid)
	var yr := Gathering.gather_plant(a, 1, yid, ye)
	t.check(not yr.get("ok", false) and t._have("blackberries") == 0, "a young bramble gives nothing")
	a.entities.remove(yid)
	t._clear_inv()
