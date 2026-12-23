class_name Snow
extends RefCounted
## Lying snow (Block, question 200; first draft). Numbers in
## data/climate.json "winter".
##
## Stateless like the weather: the snow depth (and the ice on still water,
## `Ice`) is worked out hour by hour from the weather and air temperature
## since the last midsummer, when there is none, for each whole degree of
## latitude. The hourly series is kept in Engine metadata (the shared-table
## rule) and only grows forward as the clock runs, so a query costs a lookup;
## nothing is saved and co-op clients get the host's snow.
##
## Snow lies only where nothing covers overhead (`Weather.exposed`). It slows
## walking (`walk_mult`, in GameAuthority.speed_factor) and makes a sledge
## much easier to drag (Haulers.ground_at "snow"; question 150).

const META := "survival_winter_series"
## Most hours one query will simulate before giving up on catching up
## (more than a year: a query never needs that).
const MAX_STEPS := 4000


static func cfg() -> Dictionary:
	return GameData.climate("winter")


static func _state() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {"seed": -1, "fixed": false, "b": {}})
	var s: Dictionary = Engine.get_meta(META)
	if int(s["seed"]) != Climate.weather_seed() or bool(s["fixed"]) != Climate.is_fixed():
		s["seed"] = Climate.weather_seed()
		s["fixed"] = Climate.is_fixed()
		s["b"] = {}
	return s


## Forget every series (tests that change the climate numbers).
static func reset() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


## The whole game hour of the last midsummer at or before `hours`.
## Worked out from whole years after the first midsummer, not as `hours`
## less the time since midsummer: that subtraction rounds either side of the
## whole hour as the clock moves, and each flip started the series again
## (about 2,000 steps, a 70 ms hitch every few frames while walking).
static func anchor_hour(hours: float) -> int:
	var year_h := Calendar.year_days() * 24.0
	var first := (float(Calendar.cfg()["longest_day"]) - float(Calendar.cfg()["start_day"])) * 24.0
	return floori(first + floorf((hours - first) / year_h) * year_h)


## The series for one degree of latitude, run up to the hour after `hours`:
## {"start": first hour, "snow", "ice", "water": PackedFloat32Array per hour
## (the value at the start of that hour)}.
static func series(hours: float, lat_b: int) -> Dictionary:
	var st := _state()
	var bs: Dictionary = st["b"]
	var start := anchor_hour(hours)
	var s: Dictionary = bs.get(lat_b, {})
	if s.is_empty() or int(s["start"]) != start:
		s = _new_series(start)
		bs[lat_b] = s
	var need := floori(hours) - start + 2
	var have := (s["snow"] as PackedFloat32Array).size()
	if need > have:
		_run(s, start, have, mini(need, have + MAX_STEPS), float(lat_b))
	return s


## Run the series of the latitudes either side of `lat`'s a few hours
## further each call (SnowView, every frame): walking into the next degree
## of latitude otherwise started its series from midsummer in one frame
## (about 100 ms; the frame hitches pass, 2026-12-19). `series` finishes
## whatever is still missing when the value is asked for.
static func warm_near(hours: float, lat: float, steps := 24) -> void:
	if Climate.is_fixed():
		return
	var st := _state()
	var bs: Dictionary = st["b"]
	var start := anchor_hour(hours)
	for lat_b in [roundi(lat) - 1, roundi(lat) + 1]:
		var s: Dictionary = bs.get(lat_b, {})
		if s.is_empty() or int(s["start"]) != start:
			s = _new_series(start)
			bs[lat_b] = s
		var need := floori(hours) - start + 2
		var have := (s["snow"] as PackedFloat32Array).size()
		if need > have:
			_run(s, start, have, mini(need, have + steps), float(lat_b))


## An empty series starting at midsummer: no snow or ice, the water warm.
## "ice" and "water" are shallow water (a pond, a lake's edge), "deep_ice"
## and "deep" deep water (a lake's middle), "spell" the air's mean over the
## last day or so (Kyle, 2026-12-23: ice mostly in winter).
static func _new_series(start: int) -> Dictionary:
	var w0 := float(cfg()["water_start_c"])
	return {"start": start, "snow": PackedFloat32Array([0.0]), "ice": PackedFloat32Array([0.0]),
		"water": PackedFloat32Array([w0]), "deep_ice": PackedFloat32Array([0.0]),
		"deep": PackedFloat32Array([w0]), "spell": PackedFloat32Array([w0]),
		"sea_ice": PackedFloat32Array([0.0]), "sea": PackedFloat32Array([w0])}


## Steps a series from index `from` (exclusive of its last value) to `to`.
static func _run(s: Dictionary, start: int, from: int, to: int, lat: float) -> void:
	var c := cfg()
	var snow_below := float(Weather.cfg()["snow_below_c"])
	var fall := float(c["snow_cm_per_h"])
	var melt := float(c["melt_cm_per_deg_h"])
	var rain_melt := float(c["rain_melt_cm_per_h"])
	var cap := float(c["max_cm"])
	var cool := float(c["water_cool_per_h"])
	var where := Weather.place_lat(lat)   # the band's weather (local weather, question 203)
	var deep_cool := float(c["deep_cool_per_h"])
	var spell_k := 1.0 / maxf(1.0, float(c["freeze_spell_h"]))
	var sn: PackedFloat32Array = s["snow"]
	var ic: PackedFloat32Array = s["ice"]
	var wa: PackedFloat32Array = s["water"]
	var di: PackedFloat32Array = s["deep_ice"]
	var dw: PackedFloat32Array = s["deep"]
	var sp: PackedFloat32Array = s["spell"]
	# Sea water (Kyle, question 2455): salt water freezes at sea_freeze_c,
	# not 0, so its ice starts later.
	var sfz := float(c.get("sea_freeze_c", -1.9))
	var sea_fk := float(c["freeze_k"])
	var sea_thaw := float(c["thaw_cm_per_deg_h"])
	var si: PackedFloat32Array = s["sea_ice"]
	var sw: PackedFloat32Array = s["sea"]
	si.resize(to)
	sw.resize(to)
	var sea_ice := si[from - 1]
	var sea := sw[from - 1]
	sn.resize(to)
	ic.resize(to)
	wa.resize(to)
	di.resize(to)
	dw.resize(to)
	sp.resize(to)
	var snow := sn[from - 1]
	var ice := ic[from - 1]
	var water := wa[from - 1]
	var deep_ice := di[from - 1]
	var deep := dw[from - 1]
	var spell := sp[from - 1]
	for i in range(from, to):
		var t := float(start + i - 1) + 0.5
		var w := Weather.at(t, where)
		var air := Climate.air_c(t, lat)
		spell += (air - spell) * spell_k
		var sun := Calendar.daylight(t, lat) * clampf(0.5 + 0.5 * Calendar.light_phase(t), 0.0, 1.0)
		var p := float(w["precip"])
		if p > 0.0 and air < snow_below:
			snow += fall * p
		elif p > 0.0 and snow > 0.0:
			snow -= rain_melt * p
		if air > 0.0:
			snow -= melt * air
		snow = clampf(snow, 0.0, cap)
		# Still water, shallow and deep: it cools to 0 before ice forms, and
		# ice insulates (`_water_hour`).
		var b := _water_hour(c, water, ice, air, spell, sun, cool, p)
		water = b.x
		ice = b.y
		b = _water_hour(c, deep, deep_ice, air, spell, sun, deep_cool, p)
		deep = b.x
		deep_ice = b.y
		if sea_ice <= 0.0:
			sea = maxf(sfz, sea + (air - sea) * cool)
			if sea < sfz + 0.5 and air < sfz:
				sea_ice = sea_fk * (sfz - air)
		elif air < sfz:
			sea_ice += sea_fk * (sfz - air) / maxf(sea_ice, 1.0)
		else:
			sea_ice -= sea_thaw * (air - sfz)
			if sea_ice <= 0.0:
				sea_ice = 0.0
				sea = sfz
		si[i] = sea_ice
		sw[i] = sea
		sn[i] = snow
		ic[i] = ice
		wa[i] = water
		di[i] = deep_ice
		dw[i] = deep
		sp[i] = spell
	s["sea_ice"] = si
	s["sea"] = sw
	s["snow"] = sn
	s["ice"] = ic
	s["water"] = wa
	s["deep_ice"] = di
	s["deep"] = dw
	s["spell"] = sp


## One hour of a body of still water: Vector2(its temperature, its ice in
## cm). It cools toward the air by `cool` of the gap (never below 0); ice
## starts only once it is at 0 and the air has stayed below freezing for a
## spell (`spell`, the air's mean over about freeze_spell_h), not on one
## frosty night (Kyle, 2026-12-23: ice mostly in winter). Ice grows by
## Stefan's law, melts by the degrees above freezing, by the sun (`sun`,
## 0-1, weak in winter and strong from spring) and by rain on it.
static func _water_hour(c: Dictionary, water: float, ice: float, air: float, spell: float,
		sun: float, cool: float, rain: float) -> Vector2:
	var fk := float(c["freeze_k"])
	if ice <= 0.0:
		water = maxf(0.0, water + (air - water) * cool)
		if water < 0.5 and air < 0.0 and spell < float(c["freeze_spell_c"]):
			ice = fk * -air
		return Vector2(water, ice)
	if air < 0.0:
		ice += fk * -air / maxf(ice, 1.0)
	else:
		ice -= float(c["thaw_cm_per_deg_h"]) * air + float(c["ice_rain_melt_cm_per_h"]) * rain
	ice -= float(c["sun_melt_cm_per_h"]) * sun
	if ice <= 0.0:
		return Vector2(0.0, 0.0)
	return Vector2(water, ice)


## A series value at a game time, between its hours.
static func value(hours: float, lat: float, key: String) -> float:
	if Climate.is_fixed():
		return 0.0
	var lat_b := roundi(lat)
	var s := series(hours, lat_b)
	var arr: PackedFloat32Array = s[key]
	var x := hours - float(int(s["start"]))
	var i := clampi(floori(x), 0, arr.size() - 1)
	var j := mini(i + 1, arr.size() - 1)
	return lerpf(arr[i], arr[j], clampf(x - float(i), 0.0, 1.0))


## Depth of snow on open ground (cm) at a time and latitude.
static func depth_cm(hours: float, lat := 0.0) -> float:
	return value(hours, lat, "snow")


## Depth of snow lying at a spot (cm): 0 under cover or in water.
static func lying_cm(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	if Climate.is_fixed():
		return 0.0
	var d := depth_cm(hours, Climate.latitude_at(world, pos))
	if d <= 0.0:
		return 0.0
	if world != null:
		var b := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
		if world.in_bounds_block(b.x, b.y, b.z) \
				and world.get_micro(floori(pos.x * 2.0), floori((pos.y + 0.05) * 2.0), floori(pos.z * 2.0)) == VoxelDefs.WATER:
			return 0.0
	if not exposed(world, pos):
		return 0.0
	return d


## Is a spot open to the sky? Cached per block until a block changes, since
## walking asks every frame.
static func exposed(world: VoxelWorld, pos: Vector3) -> bool:
	if world == null:
		return true
	var st := _state()
	var key := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
	var cache: Dictionary = st.get("exp", {})
	if int(st.get("exp_edit", -1)) != world.edit_count or cache.size() > 4096:
		cache = {}
		st["exp"] = cache
		st["exp_edit"] = world.edit_count
	if not cache.has(key):
		cache[key] = Weather.exposed(world, pos)
	return bool(cache[key])


## Walking speed multiplier for the snow at a player's feet.
static func walk_mult(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	var d := lying_cm(world, pos, hours)
	if d < float(cfg()["show_cm"]):
		return 1.0
	var c := cfg()
	return 1.0 - minf(float(c["walk_cut_max"]), d * float(c["walk_cut_per_cm"]))


## Words for the Surroundings panel ("" without snow).
static func describe(cm: float) -> String:
	if cm < float(cfg()["show_cm"]):
		return ""
	return "Snow lying, %s deep" % Units.small(cm)
