extends RefCounted
## Smoke checks for the winter dangers (Kyle, 2026-12-28): blizzards
## (Blizzards), frostbite (Frostbite), hungry winter wolves
## (Animals.at_season, Predators.kept_weight) and thin ice (ThinIce). Turns
## the seasons on and puts the fixed climate back at the end.

const DAY := 24.0


static func run(t) -> void:
	print("-- winter dangers: blizzards, frostbite, winter wolves, thin ice")
	var a: GameAuthority = t.authority
	var pos: Vector3 = a.players[1]["pos"]
	var hours: float = a.clock.hours
	var frozen: bool = a.survival_frozen
	a.survival_frozen = true
	t.check(Blizzards.at(a.world, pos, hours) == 0.0 and Animals.at_season("wolf", "night_from", 90.0 * DAY) == 21.0,
		"a fixed climate has no blizzards and no winter wolves")
	_frostbite(t)
	Climate.set_fixed(false)
	Snow.reset()
	_blizzards(t, a, pos)
	_wolves(t, a, pos)
	_thin_ice(t, a)
	Climate.set_weather_override("")
	Climate.set_fixed(true)
	Snow.reset()
	a.ice_holes = {}
	a.world.ice_holes = {}
	a.world.ice_hours = -1.0
	a.clock.hours = hours
	a.players[1]["pos"] = pos
	a.players[1].erase("ice_sound")
	a.survival_frozen = frozen
	for m in [Blizzards.META, Blizzards.WALK_META, ThinIce.META]:
		if a.has_meta(m):
			a.remove_meta(m)


## What the game says to player 1 while `what` runs.
static func _heard(a: GameAuthority, what: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	var said := [out]
	var hear := func(_pid, text) -> void: said[0] = (said[0] as PackedStringArray) + PackedStringArray([str(text)])
	a.feedback.connect(hear)
	what.call()
	a.feedback.disconnect(hear)
	return said[0]


static func _winter_start() -> float:
	return (28.0 - Calendar.day_of_year(0.0) + 56.0) * DAY


# --- frostbite ---------------------------------------------------------------------

static func _hours_to(v: Dictionary, felt: float, worn: Array, limit: float, done: Callable) -> float:
	var h := 0.0
	while h < limit and not done.call():
		Frostbite.step(v, 1.0 / 60.0, felt, worn)
		h += 1.0 / 60.0
	return h


static func _frostbite(t) -> void:
	var mitts := [{"item": "fur_mitts", "count": 1, "q": 60.0}, {"item": "foot_wraps", "count": 1, "q": 60.0, "stuffed": true}]
	var v := Survival.new_vitals()
	Frostbite.step(v, 10.0, 0.0, [])
	t.check(not v.has("frost_hands") and not v.has("frost_feet"), "cool air numbs nobody, and leaves nothing on the vitals")
	var bare := _hours_to(v, -10.0, [], 48.0, func() -> bool: return Frostbite.state(v, "hands") == "numb")
	t.check(bare > 0.5 and bare < 4.0 and Frostbite.work_mult(v) > 1.0 and Survival.craft_mult(v) < 1.0 and Survival.speed_mult(v) < 1.0,
		"bare hands and feet go numb at %s after %.1f game hours, slowing work and walking" % [Units.temp(-10.0), bare])
	var bitten := bare + _hours_to(v, -10.0, [], 48.0, func() -> bool: return Frostbite.state(v, "hands") == "bitten")
	t.check(bitten > bare and bitten < 8.0 and not Survival.can_sprint(v) and Survival.health(v) < 100.0 and Survival.health(v) > 50.0,
		"then frostbitten after %.1f: no sprinting, health %.0f" % [bitten, Survival.health(v)])
	t.check(HudStatus.badges(v, 10.0, {}).any(func(b: Array) -> bool: return b[0] == "Frostbitten hands"), "the HUD shows the frostbite")
	var warm := v.duplicate(true)
	var fast := _hours_to(warm, 15.0, [], 100.0, func() -> bool: return Frostbite.bitten_h(warm, "hands") <= 0.0)
	var slow := _hours_to(v, 2.0, [], 100.0, func() -> bool: return Frostbite.bitten_h(v, "hands") <= 0.0)
	t.check(fast < slow * 0.6 and slow < 60.0 and not warm.has("frost_hands") and not warm.has("bitten_hands"),
		"frostbite heals, faster kept warm (%.0f against %.0f game hours)" % [fast, slow])
	var w := Survival.new_vitals()
	Frostbite.step(w, 12.0, -8.0, mitts)
	t.check(Frostbite.numb(w, "hands") == 0.0 and Frostbite.numb(w, "feet") == 0.0, "fur mitts and stuffed foot wraps keep the frost out at %s" % Units.temp(-8.0))
	var low := Survival.new_vitals()
	low["health"] = 6.0
	Frostbite.step(low, 48.0, -30.0, [])
	t.check(Survival.health(low) >= 5.0 - 0.001 and Frostbite.state(low, "feet") == "bitten", "frostbite never takes the last of your health")
	var god := Survival.new_vitals()
	god[GodMode.KEY] = true
	Frostbite.step(god, 48.0, -30.0, [])
	t.check(not god.has("frost_hands"), "god mode keeps the frost off")
	var wet := Survival.new_vitals()
	wet["wet"] = 100.0
	var dry := Survival.new_vitals()
	Frostbite.step(wet, 1.0, -8.0, [])
	Frostbite.step(dry, 1.0, -8.0, [])
	t.check(Frostbite.numb(wet, "hands") > Frostbite.numb(dry, "hands") * 1.3, "wet hands freeze faster")


# --- blizzards ---------------------------------------------------------------------

static func _blizzards(t, a: GameAuthority, pos: Vector3) -> void:
	var w: VoxelWorld = a.world
	var winter := _winter_start()
	a.clock.hours = winter + 14.0 * DAY + 12.0
	Climate.set_weather_override("snow")
	t.check(Blizzards.at(w, pos, a.clock.hours) == 0.0, "ordinary snow is no blizzard")
	var calm_chill := Weather.wind_chill_for(a, 1)
	Climate.set_weather_override("blizzard")
	a.set_meta(Blizzards.WALK_META, {})
	var where := Weather.place(w, pos)
	var rep := Weather.report(a.clock.hours, float(where["lat"]), where)
	t.check(Blizzards.strength(rep) > 0.95 and str(rep["name"]) == "Blizzard", "the F6 preset is a full blizzard, and is called one (%s)" % rep["name"])
	var open := Vector3(pos.x, w.top_block_y(floori(pos.x), floori(pos.z)) + 2.0, pos.z)
	a.players[1]["pos"] = open
	t.check(Weather.wind_chill_for(a, 1) < calm_chill - 5.0, "its wind chills hard in the open (%.1f against %.1f)" % [Weather.wind_chill_for(a, 1), calm_chill])
	t.check(Blizzards.walk_mult(a, 1) < 0.85, "and slows your walking (x%.2f)" % Blizzards.walk_mult(a, 1))
	t.check(Blizzards.whiteout(w, open, a.clock.hours) > 0.95, "it whites out the view in the open")
	var roof := Vector3i(floori(open.x), floori(open.y) + 3, floori(open.z))
	var was := w.get_block(roof.x, roof.y, roof.z)
	w.set_block(roof.x, roof.y, roof.z, VoxelDefs.GRANITE)
	t.check(Blizzards.whiteout(w, open, a.clock.hours) < 0.5, "less from under a roof")
	w.set_block(roof.x, roof.y, roof.z, was)
	# The light: fog thick enough to hide everything past a few metres, and gone after.
	var wl := WorldLighting.new()
	(t.root as Node).add_child(wl)
	wl.apply_graphics(200.0, false, 60.0, false, 50.0)
	wl.update(a.clock.hours, open, 0.0)
	var clear: float = wl.env.fog_density
	wl.follow_blizzard(w, open, a.clock.hours, 1.0)
	wl.update(a.clock.hours, open, 0.0)
	var see := float(Blizzards.cfg()["view_m"])
	t.check(wl.env.fog_density > clear * 4.0 and is_equal_approx(wl.env.fog_density, SeaFog.density(see)), "the haze closes in to about %.0f m (density %.3f, was %.4f)" % [see, wl.env.fog_density, clear])
	t.check(see >= 25.0, "but the land close by isn't washed out: the blowing snow hides it (Kyle)")
	var bs := BlizzardSnow.new()
	t.root.add_child(bs)
	bs.update(0.0, Vector2.ZERO, Vector3.ZERO)
	t.check(not bs.visible and not bs.flakes.emitting, "no driven snow is drawn outside a blizzard")
	bs.update(1.0, Vector2(13.0, 0.0), Vector3.ZERO)
	var full := bs.flakes.amount_ratio
	t.check(bs.visible and bs.flakes.emitting and bs.billows.emitting, "a blizzard drives flakes and sheets of snow past")
	t.check((bs.flakes.process_material as ParticleProcessMaterial).direction.x > 0.9, "flat along the wind")
	bs.update(0.4, Vector2(13.0, 0.0), Vector3.ZERO)
	t.check(bs.flakes.amount_ratio < full, "a weaker one drives less")
	bs.update(0.0, Vector2.ZERO, Vector3.ZERO)
	t.check(not bs.flakes.emitting, "and it stops with the storm")
	bs.free()
	Climate.set_weather_override("clear")
	wl.follow_blizzard(w, open, a.clock.hours, 1.0)
	wl.update(a.clock.hours, open, 0.0)
	t.check(is_equal_approx(wl.env.fog_density, clear), "and it clears when the storm is over")
	wl.queue_free()
	Climate.set_weather_override("")
	# Natural ones: a few a winter, and the sky warns first.
	var storms := 0
	var first := -1.0
	var on := false
	var h := winter
	while h < winter + 112.0 * DAY * 3.0:
		if Calendar.season(h) == "winter":
			var now := Blizzards.at(w, open, h) > 0.0
			if now and not on:
				storms += 1
				if first < 0.0 and h > winter + 4.0:
					first = h
			on = now
		h += 1.0
	t.check(storms >= 2 and storms <= 24 and first > 0.0, "blizzards come a few times a winter (%d in four winters)" % storms)
	if first > 0.0:
		a.set_meta(Blizzards.META, {})
		var lines := _heard(a, func() -> void:
			var at := first - 6.0
			while at <= first + 1.0:
				a.clock.hours = at
				Blizzards.warn(a, 1)
				at += 0.1)
		t.check(lines.size() == 2 and lines[0].contains("is coming") and lines[1].contains("is on you"),
			"you are told once that it is coming and once that it is here (%s)" % " / ".join(lines))
		a.clock.hours = first - 2.0
		t.check(Blizzards.sky_line(w, open, a.clock.hours).contains("blizzard"), "looking up at the sky says so too")
	Climate.set_weather_override("blizzard")
	a.set_meta("footprint_rain", {})
	t.check(Footprints.drift_hours(a, open, a.clock.hours - 2.0, a.clock.hours) > 1.5, "its drifting snow counts against prints")
	a.set_meta("footprint_rain", {})
	Climate.set_weather_override("")
	a.players[1]["pos"] = pos


# --- wolves ------------------------------------------------------------------------

static func _wolves(t, a: GameAuthority, pos: Vector3) -> void:
	var summer := _winter_start() - 42.0 * DAY
	var winter := _winter_start() + 7.0 * DAY
	var on := [0, 0]
	for i in 21:
		for k in 2:
			a.clock.hours = floorf([summer, winter][k] / DAY + i) * DAY + 23.0
			if Animals.night_on(a, "wolf"):
				on[k] += 1
	t.check(on[1] > on[0] + 3, "wolves are about on more winter nights (%d of 21 against %d in summer)" % [on[1], on[0]])
	var dusk := floorf(winter / DAY) * DAY + 18.0
	t.check(Animals.out_at("wolf", dusk) and not Animals.out_at("wolf", floorf(summer / DAY) * DAY + 18.0), "and out from dusk in winter, not in summer")
	a.clock.hours = winter
	t.check(Animals.max_near_now(a, "wolf") == 5, "in bigger packs (up to %d)" % Animals.max_near_now(a, "wolf"))
	t.check(Raiders.hungry_mult("wolf", winter) > 1.0 and Raiders.hungry_mult("fox", winter) == 1.0 and Raiders.hungry_mult("wolf", summer) == 1.0,
		"and raid food stores more")
	# A kept goat: fair game in winter, left alone in summer, by a fire or with a dog.
	var goat := Animals.make("goat", pos + Vector3(4, 0, 0))
	goat["kept"] = true
	goat["owner"] = 1
	goat["fed"] = 1.0
	var gid := a.entities.add(goat)
	var wolf := Animals.make("wolf", pos)
	var wid := a.entities.add(wolf)
	wolf = a.entities.get_entity(wid)
	goat = a.entities.get_entity(gid)
	t.check(Predators.kept_weight(a, wolf, goat) > 0.0, "a winter wolf goes for a kept goat")
	a.clock.hours = summer
	t.check(Predators.kept_weight(a, wolf, goat) == 0.0, "but not in summer")
	a.clock.hours = winter
	var f := Fires.make_fire(pos + Vector3(5, 0, 1))
	f["stage"] = "fuel"
	var fid := a.entities.add(f)
	t.check(Predators.kept_weight(a, wolf, goat) == 0.0, "nor beside a burning fire")
	a.entities.remove(fid)
	Predators._rush(a, wolf, goat, Predators.cfg("wolf"))
	t.check(str(goat.get("state", "")) != "flee" and not goat.has("threat"), "a kept animal has nowhere to bolt to")
	var cids := []
	var lines := _heard(a, func() -> void: cids.append(Predators.kill(a, wolf, goat, Predators.cfg("wolf"))))
	t.check(a.entities.get_entity(gid).is_empty() and lines.size() == 1 and lines[0].contains("killed your"), "you are told when one is killed (%s)" % " ".join(lines))
	for id in [wid, cids[0]]:
		a.entities.remove(int(id))


# --- thin ice ----------------------------------------------------------------------

static func _thin_ice(t, a: GameAuthority) -> void:
	var w: VoxelWorld = a.world
	var c := ThinIce.cfg()
	t.check(ThinIce.grade(1.0) == "open" and ThinIce.grade(3.0) == "walk" and ThinIce.grade(6.0) == "run" and ThinIce.grade(12.0) == "safe",
		"ice is graded by its thickness")
	t.check(not ThinIce.strains("walk", 0.0, 1.0) and ThinIce.strains("walk", 2.0, 1.0) and not ThinIce.strains("run", 4.3, 1.0)
		and ThinIce.strains("run", 6.8, 1.0) and ThinIce.strains("run", 4.0, 0.6) and not ThinIce.strains("safe", 9.0, 1.0),
		"too thin cracks at a walk, thinner ice at a run, thick ice never, and standing still never")
	var pond := _pond(w)
	t.check(pond.x >= 0, "found a pond for the thin ice tests")
	if pond.x < 0:
		return
	var top := pond.y
	while w.get_block(pond.x, top + 1, pond.z) == VoxelDefs.WATER:
		top += 1
	var my := top * 2 + 1
	while w.get_micro(pond.x * 2, my, pond.z * 2) != VoxelDefs.WATER:
		my -= 1
	var stand := Vector3(pond.x + 0.5, (my + 1) * 0.5, pond.z + 0.5)
	var thin := _when(w, pond, my, float(c["hold_cm"]) + 0.3, float(Snow.cfg()["walk_cm"]) - 0.3)
	var middling := _when(w, pond, my, float(Snow.cfg()["walk_cm"]) + 0.3, float(c["run_cm"]) - 0.3)
	t.check(thin > 0.0 and middling > 0.0, "the pond has ice of both thin grades some winter")
	if thin < 0.0 or middling < 0.0:
		return
	for run in [["thin ice", thin, 2.0, true], ["thin ice, standing", thin, 0.0, false], ["thinner ice, walking", middling, 4.0 * 0.6, false], ["thinner ice, running", middling, 6.8, true]]:
		a.ice_holes = {}
		w.ice_holes = {}
		a.set_meta(ThinIce.META, {})
		a.clock.hours = float(run[1])
		Ice.refresh(w, a.clock.hours)
		a.players[1]["pos"] = stand
		t.check(Ice.holds(w, pond.x * 2, my, pond.z * 2), "%s bears you at first" % run[0])
		var lines := _heard(a, func() -> void:
			for i in 40:
				AnimalSenses.set_speed(a, 1, float(run[2]))
				ThinIce.step(a, 0.05)
				if not a.ice_holes.is_empty():
					break)
		var broke := not a.ice_holes.is_empty()
		t.check(broke == bool(run[3]) and broke != Ice.holds(w, pond.x * 2, my, pond.z * 2), "%s: %s" % [run[0], "it breaks" if broke else "it holds"])
		if broke:
			t.check(lines.size() == 2 and lines[0].contains("cracks") and lines[1].contains("breaks"), "with a crack as warning first")
			t.check(str(a.players[1]["ice_sound"][1]) == "break", "and a sound for everyone near")
	# The hole: open water for the mover, co-op and the save, then frozen again.
	var mover := VoxelMover.new(w, null)
	var fell := mover.move(stand + Vector3(0, 0.3, 0), Vector3(0, -1.0, 0), false)
	t.check((fell["pos"] as Vector3).y < stand.y - 0.3, "you drop into the water through the hole")
	var got := false
	for i in 12:
		var out := mover.move(fell["pos"], Vector3(0, 0.1, 0), false)
		fell["pos"] = out["pos"]
		got = (fell["pos"] as Vector3).y > stand.y
	t.check(got, "and can come up through it again")
	var sync := NetSync.new(w, a.entities, a, a.clock)
	t.check((sync.shared_part("ice")["holes"] as Dictionary).size() == a.ice_holes.size(), "co-op clients are sent the holes")
	t.check(ThinIce.from_save(a.ice_holes) == a.ice_holes and ThinIce.from_save(null).is_empty(), "holes are saved, and older saves have none")
	t.check(ThinIce.refrozen(a.ice_holes, Vector2i(pond.x, pond.z), a.clock.hours + float(c["refreeze_h"])) == 1.0, "a hole freezes over again")
	a.players[1]["pos"] = stand + Vector3(500, 40, 0)
	a.clock.hours += float(c["refreeze_h"]) + 0.1
	ThinIce.step(a, 0.05)
	t.check(a.ice_holes.is_empty(), "and is forgotten")
	# Ice that forms round a swimmer doesn't hold them fast.
	a.clock.hours = middling
	Ice.refresh(w, a.clock.hours)
	a.players[1]["pos"] = stand - Vector3(0, 1.2, 0)
	ThinIce.step(a, 0.05)
	t.check(not a.ice_holes.is_empty() and not mover.collides(stand - Vector3(0, 1.2, 0)), "ice freezing round a swimmer breaks")


## A game hour when the pond's ice is between lo and hi cm (-1: never).
static func _when(w: VoxelWorld, pond: Vector3i, my: int, lo: float, hi: float) -> float:
	var h := _winter_start() - 14.0 * DAY
	while h < _winter_start() + 112.0 * DAY * 4.0:
		var cm := Ice.thick_cm(w, pond.x, pond.z, h, my * 0.5)
		if cm >= lo and cm <= hi:
			return h
		h += 1.0
	return -1.0


## Still water at least 2 m deep and 5 m across.
static func _pond(w: VoxelWorld) -> Vector3i:
	for z in range(40, w.size_blocks.z - 40, 3):
		for x in range(20, w.size_blocks.x - 20, 3):
			var h := w.surface_block_y(x, z)
			var ok := w.flow_at(x, z).length() < 0.01
			for d in [Vector2i.ZERO, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				ok = ok and w.get_block(x + d.x, h + 1, z + d.y) == VoxelDefs.WATER and w.get_block(x + d.x, h + 2, z + d.y) == VoxelDefs.WATER
			if ok:
				return Vector3i(x, h + 1, z)
	return Vector3i(-1, -1, -1)
