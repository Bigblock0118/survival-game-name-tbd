extends RefCounted
## Smoke checks for footprints and animal tracks (Block, questions 78 and
## 2214): Footprints and FootprintViews. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test. Turns
## seasons on for the snow and puts the fixed climate back.


static func run(t, site: Vector3i) -> void:
	print("-- Footprints: tracks in snow, mud and sand")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the footprint tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_h := a.clock.hours
	var saved_trails := a.trails
	a.trails = Trails.new_state()
	var b := Vector3i(site.x + 2, w.surface_block_y(site.x + 2, site.z + 2), site.z + 2)
	for dx in range(-1, 5):
		for dz in range(-1, 3):
			w.set_block(b.x + dx, b.y, b.z + dz, VoxelDefs.SAND)
			w.set_block(b.x + dx, b.y + 1, b.z + dz, VoxelDefs.AIR)
	_every_animal(t, a, b)
	_sand(t, a, w, b)
	_rain(t, a, w, b)
	_shoes(t, a, b)
	_mud(t, a, w, b)
	_sync(t, a, b)
	_snow(t, a, b)
	a.trails = saved_trails
	a.clock.hours = saved_h


## A step onto the column `dx` east of block b, heading east.
static func _step(a: GameAuthority, walker: String, b: Vector3i, dx := 0) -> Vector2i:
	var z := b.z + 0.5
	Trails.step(a, walker, Vector3(b.x + dx - 0.05, b.y + 1.0, z), Vector3(b.x + dx + 0.05, b.y + 1.0, z))
	return Vector2i(b.x + dx, b.z)


## Every land animal has a print; one without leaves none and reads as none.
static func _every_animal(t, a: GameAuthority, b: Vector3i) -> void:
	var none := Footprints.missing(GameData._db()["animals"])
	t.check(none.is_empty(), "every land animal has a print in animals.json footprints (missing: %s)" % ", ".join(none))
	var made_up := {"species": {"yeti": {"habitat": "open"}, "trout": {"habitat": "water"}}, "footprints": {"walkers": {}}}
	t.check(Footprints.missing(made_up) == ["yeti"], "a land animal without one is named, a fish is not")
	var k := _step(a, "yeti", b)
	t.check(not Footprints.all(a).has(k), "and leaves no tracks")
	Trails.put(a, "prints", k, ["yeti", a.clock.hours, b.x + 0.5, b.y + 1.0, b.z + 0.5, 0.0, "sand", 0.0])
	t.check(Footprints.reading(a, b) == "", "tracks of an animal the game doesn't know read as nothing")
	Trails.drop(a, "prints", k)


static func _sand(t, a: GameAuthority, w: VoxelWorld, b: Vector3i) -> void:
	var k := _step(a, "red_deer", b)
	t.check(Footprints.all(a).has(k), "a deer stepping onto sand leaves its tracks")
	t.check(Footprints.reading(a, b) == "Red deer tracks in the sand, fresh, heading east", "and the crosshair reads them (%s)" % Footprints.reading(a, b))
	t.check(Footprints.reading(a, b + Vector3i(0, -1, 0)) == "" and Footprints.reading(a, b + Vector3i(1, 0, 0)) == "", "only on the ground they are on")
	a.clock.hours += 5.0
	t.check(Footprints.reading(a, b).contains("a few hours old"), "five hours later they read as a few hours old")
	var p: Array = Footprints.all(a)[k]
	t.check(absf(Footprints.clearness(a, p) - 0.5) < 0.01, "and are half faded on sand")
	var bear := _step(a, "bear", b, 1)
	t.check(Footprints.all(a)[bear][Footprints.WALKER] == "bear", "a bear, which wears no trail, leaves tracks too")
	t.check(not Footprints.lay(a, "trout", Vector3(b.x, b.y + 1.0, b.z), Vector3(b.x + 1.5, b.y + 1.0, b.z)), "a fish leaves none")
	t.check(not Footprints.lay(a, "player", Vector3(b.x, b.y + 2.0, b.z), Vector3(b.x + 0.5, b.y + 2.0, b.z + 0.5)), "nor does a player in the air")
	Trails.step(a, "player", Vector3(b.x + 1.95, b.y + 1.0, b.z + 0.5), Vector3(b.x + 2.05, b.y + 1.0, b.z + 0.5), false)
	t.check(not Footprints.all(a).has(Vector2i(b.x + 2, b.z)), "nor a dragged load")
	_step(a, "player", b)
	t.check(Footprints.reading(a, b).begins_with("Footprints in the sand, fresh") and Footprints.all(a).keys()[-1] == k, "a newer print takes the old one's place, last in line")
	# Drawn, and gone from sight once the ground is dug away.
	var views := FootprintViews.new()
	t.root.add_child(views)
	views.set_process(false)
	views.setup(a, null)
	var at := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	views.scan(at)
	t.check(views.drawn() == 2, "both prints are drawn (%d)" % views.drawn())
	w.set_block(b.x + 1, b.y, b.z, VoxelDefs.AIR)
	views.scan(at)
	t.check(views.drawn() == 1, "a print goes with the ground it was on")
	w.set_block(b.x + 1, b.y, b.z, VoxelDefs.SAND)
	views.scan(at + Vector3(200, 0, 0))
	t.check(views.drawn() == 0, "and none are drawn from far off")
	views.queue_free()
	# Fading forgets them, oldest first.
	a.clock.hours += Footprints.max_life_h()
	t.check(Footprints.reading(a, b) == "", "a day later the sand is smooth")
	_step(a, "hare", b, 2)
	a.clock.hours += 10.0
	a.trails["fade_h"] = -1.0
	Trails.fade(a)
	t.check(Footprints.all(a).keys() == [Vector2i(b.x + 2, b.z)], "the hourly fade forgets old prints and keeps young ones")


## Heavy rain in the open cuts a sand print's time left, and the cut stays
## once it is dry again; under a roof it is not cut; held heavy rain (F6)
## that was seen falling stays fallen when it is let go (Block, question
## 3552 (a); the review of pull request 767).
static func _rain(t, a: GameAuthority, w: VoxelWorld, b: Vector3i) -> void:
	var was_fixed := Climate.is_fixed()
	var saved_h := a.clock.hours
	Climate.set_fixed(false)
	Snow.reset()
	var pos := Vector3(b.x + 3.5, b.y + 1.0, b.z + 0.5)
	var life := float(Footprints.cfg()["life_h"]["sand"])
	var cut := float(Footprints.cfg()["heavy_rain_age"])
	# A whole hour on sand with two of the next three hours heavy rain and the
	# two after them dry.
	var h := floorf(a.clock.hours) + 48.0
	var end := h + Calendar.year_days() * 24.0
	while h < end:
		a.clock.hours = h + 5.0
		if Footprints.rain_hours(a, pos, h, h + 3.0) >= 2.0 and Footprints.rain_hours(a, pos, h + 3.0, h + 5.0) == 0.0:
			a.clock.hours = h
			if Footprints.ground_at(a, pos) == "sand":
				break
		h += 1.0
	a.clock.hours = h
	t.check(h < end, "a spell of heavy rain over sand was found")
	var k := _step(a, "red_deer", b, 3)
	t.check(Footprints.all(a).has(k), "a deer leaves its tracks on the sand before the rain")
	var p: Array = Footprints.all(a).get(k, [])
	if p.is_empty():
		Climate.set_fixed(was_fixed)
		Snow.reset()
		a.clock.hours = saved_h
		return
	a.clock.hours = h + 3.0
	var rained := Footprints.rain_hours(a, pos, h, h + 3.0)
	var wet := Footprints.clearness(a, p)
	t.check(absf(wet - (1.0 - (3.0 + rained * cut) / life)) < 0.01, "heavy rain in the open takes %.1f h off their time left (%.2f)" % [rained * cut, wet])
	t.check(wet < 1.0 - 3.0 / life - 0.1, "so they are fainter than three hours alone would leave them")
	a.clock.hours = h + 5.0
	var dry := Footprints.clearness(a, p)
	t.check(absf(dry - (wet - 2.0 / life)) < 0.01, "two dry hours later they are as faded as the rain left them, and two hours more (%.2f)" % dry)
	Climate.set_weather_override("clear")
	t.check(absf(Footprints.clearness(a, p) - dry) < 0.01, "and held clear weather doesn't bring them back")
	Climate.set_weather_override("")
	# The same print under a roof: no cut.
	w.set_block(b.x + 3, b.y + 3, b.z, VoxelDefs.LIMESTONE)
	t.check(absf(Footprints.clearness(a, p) - (1.0 - 5.0 / life)) < 0.01, "under a roof the rain takes nothing off")
	w.set_block(b.x + 3, b.y + 3, b.z, VoxelDefs.AIR)
	# Held heavy rain (F6): what fell stays when it is let go.
	a.clock.hours = h + 6.0
	_step(a, "red_deer", b, 3)
	var q: Array = Footprints.all(a).get(k, [])
	Climate.set_weather_override("heavy_rain")
	a.clock.hours = h + 8.0
	var held := Footprints.clearness(a, q)
	t.check(absf(held - (1.0 - (2.0 + 2.0 * cut) / life)) < 0.01, "two hours of held heavy rain cut a fresh print as much (%.2f)" % held)
	Climate.set_weather_override("")
	t.check(absf(Footprints.clearness(a, q) - held) < 0.01, "and it stays as faded when the weather goes back (%.2f)" % Footprints.clearness(a, q))
	Trails.drop(a, "prints", k)
	Climate.set_fixed(was_fixed)
	Snow.reset()
	a.clock.hours = saved_h

## A player's shoes show in the print, through the real position update.
static func _shoes(t, a: GameAuthority, b: Vector3i) -> void:
	var none := Footprints.shoes_missing(GameData.items())
	t.check(none.is_empty(), "everything worn on the feet has a print (missing: %s)" % ", ".join(none))
	var pl: Dictionary = a.players[1]
	var worn: Array = pl["inv"]["worn"]
	var slot := Inventory.WORN_SLOTS.find("shoes")
	var saved = worn[slot]
	var saved_pos: Vector3 = pl["pos"]
	for want in [["", "Footprints"], ["rough_fibre_wraps", "Fibre-wrapped footprints"], ["foot_wraps", "Fur-wrapped footprints"], ["moccasins", "Moccasin footprints"]]:
		worn[slot] = null if want[0] == "" else {"item": want[0], "count": 1}
		pl["pos"] = Vector3(b.x - 0.05, b.y + 1.0, b.z + 0.5)
		a.update_player_position(1, Vector3(b.x + 0.05, b.y + 1.0, b.z + 0.5))
		t.check(Footprints.reading(a, b).begins_with(want[1] + " in the "), "wearing '%s' leaves its own print (%s)" % [want[0], Footprints.reading(a, b)])
	worn[slot] = saved
	pl["pos"] = saved_pos


static func _mud(t, a: GameAuthority, w: VoxelWorld, b: Vector3i) -> void:
	a.trails["prints"] = {}
	w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	var at := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	var dry := w.wdist(b.x, b.z) > float(Footprints.cfg()["mud_water_m"])
	t.check(dry and Footprints.ground_at(a, at) == "", "dry earth takes no prints")
	a.set_meta("footprint_wet", {"slot": floori(a.clock.hours * 4.0), "fixed": Climate.is_fixed(),
		"at": {Vector2i(floori(at.x / Footprints.WET_CELL_M), floori(at.z / Footprints.WET_CELL_M)): 0.8}})
	t.check(Footprints.ground_at(a, at) == "mud", "earth wet from rain does")
	_step(a, "boar", b)
	t.check(Footprints.reading(a, b) == "Boar tracks in the mud, fresh, heading east", "boar tracks in the mud (%s)" % Footprints.reading(a, b))
	a.remove_meta("footprint_wet")
	w.set_block(b.x, b.y, b.z, VoxelDefs.SAND)


static func _sync(t, a: GameAuthority, b: Vector3i) -> void:
	a.trails["prints"] = {}
	Trails.track_changes(a.trails)
	var k := _step(a, "wolf", b)
	var notes: Dictionary = Trails.take_changes(a.trails)
	Trails.stop_tracking(a.trails)
	t.check((notes["prints"] as Dictionary).has(k) and NetInterest.TRAIL_PARTS.has("prints"), "co-op: a new print is noted for the clients near it")
	var back := Trails.from_save(Trails.to_save(a.trails))
	t.check(back["prints"] == a.trails["prints"], "prints are saved and loaded")
	t.check((Trails.from_save({"wear": {}})["prints"] as Dictionary).is_empty(), "a save from before prints loads with none")
	# The cap drops the oldest.
	var most: int = int(Footprints.cfg()["max"])
	var full := {}
	for i in most:
		full[Vector2i(i, -5000)] = [
			"hare", a.clock.hours, float(i), 1.0, -5000.0, 0.0, "sand", 0.0]
	a.trails["prints"] = full
	_step(a, "wolf", b)
	t.check(Footprints.all(a).size() == most and not Footprints.all(a).has(Vector2i(0, -5000)), "past the cap the oldest print is dropped")
	a.trails["prints"] = {}


static func _snow(t, a: GameAuthority, b: Vector3i) -> void:
	Climate.set_fixed(false)
	Snow.reset()
	var pos := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	var show := float(Snow.cfg()["show_cm"])
	# The first winter hour from which snow lies on for ten hours without more
	# than half the depth that buries a print falling, with no blizzard drifting
	# over it in the five hours a print is left there, and the first thaw after.
	var from := a.clock.hours
	var h := from
	var bury := float(Footprints.cfg()["bury_cm"])
	while h < from + Calendar.year_days() * 24.0:
		var d := Snow.lying_cm(a.world, pos, h)
		if d >= show + 1.0 and Snow.lying_cm(a.world, pos, h + 5.0) >= show and Snow.lying_cm(a.world, pos, h + 5.0) < d + bury * 0.5 and not _drifts(a, pos, h):
			break
		h += 1.0
	a.clock.hours = h
	t.check(Footprints.ground_at(a, pos) == "snow", "a time with snow lying was found")
	_step(a, "fox", b)
	t.check(Footprints.reading(a, b) == "Fox tracks in the snow, fresh, heading east", "fox tracks in the snow (%s)" % Footprints.reading(a, b))
	var p: Array = Footprints.all(a).get(Vector2i(b.x, b.z), [])
	if not p.is_empty():
		a.clock.hours = h + 5.0
		t.check(Footprints.reading(a, b).contains("a few hours old"), "still there five hours on")
		var under := p.duplicate()
		under[Footprints.DEPTH] = Snow.lying_cm(a.world, pos, a.clock.hours) - bury
		t.check(Footprints.clearness(a, under) == 0.0, "new snow buries them")
		t.check(Footprints.clearness(a, p, {floori(pos.y / 4.0): 0.0}) == 0.0, "and a thaw melts them away")
	Climate.set_fixed(true)
	Snow.reset()


## Whether a blizzard's drifting snow counts against a print made at game hour
## `h` within five hours: it buries one, whatever the depth says.
static func _drifts(a: GameAuthority, pos: Vector3, h: float) -> bool:
	for i in 6:
		if Blizzards.at(a.world, pos, floorf(h) + float(i) + 0.5) > 0.0:
			return true
	return false
