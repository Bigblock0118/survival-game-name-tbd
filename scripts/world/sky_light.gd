class_name SkyLight
extends RefCounted
## World lighting maths (look only, no gameplay): where the sun and moon are,
## the moon's phase, and the sky, fog and light colours for a moment of the
## day. Static and read-only, so tests can call it without a scene. Numbers in
## `data/lighting.json` (GameData.lighting()); `WorldLighting` applies them.
##
## Directions are in world space: east +X, south +Z, up +Y (the sun rises in
## +X and stands in +Z at noon). Hooks for later: `declination` is the season
## (world generation phase 2 moves it through the year) and `latitude` the
## region; `overcast` (0-1) is weather.

const COLOR_KEYS := ["sky_top", "sky_horizon", "ground", "sun", "ambient", "fog"]
const FLOAT_KEYS := ["sun_energy", "ambient_energy", "fog_energy", "stars"]


static func cfg() -> Dictionary:
	return GameData.lighting()


## Unit vector from the ground toward a body at hour angle `ha` (radians, 0 at
## its highest), for a declination and latitude in degrees.
static func body_dir(ha: float, decl_deg: float, lat_deg: float) -> Vector3:
	var d := deg_to_rad(decl_deg)
	var l := deg_to_rad(lat_deg)
	var east := -cos(d) * sin(ha)
	var up := sin(d) * sin(l) + cos(d) * cos(l) * cos(ha)
	var north := sin(d) * cos(l) - cos(d) * sin(l) * cos(ha)
	return Vector3(east, up, -north).normalized()


## The sun's hour angle at an hour of the day (0-24).
static func sun_hour_angle(hour: float) -> float:
	return (hour - float(cfg()["sun"]["noon_hour"])) / 24.0 * TAU


## Direction to the sun at an hour of the day. `decl_deg` NAN reads the data.
static func sun_dir(hour: float, decl_deg := NAN, lat_deg := NAN) -> Vector3:
	var s: Dictionary = cfg()["sun"]
	var d := float(s["declination_deg"]) if is_nan(decl_deg) else decl_deg
	var l := float(s["latitude_deg"]) if is_nan(lat_deg) else lat_deg
	return body_dir(sun_hour_angle(hour), d, l)


## The turning sky (Kyle, 2026-12-24: finding your way at sea; data/lighting.json
## "star_sky"). Stars sit at a right ascension and declination, like a real
## star chart, and turn once a day round the still star over north.
static func star_cfg() -> Dictionary:
	return cfg().get("star_sky", {})


## The sky's latitude for the stars at world z: the lighting latitude plus how
## far north of the start band z is, so the still star climbs going north.
static func star_lat_deg(z: float) -> float:
	var c := star_cfg()
	var base := float(cfg()["sun"]["latitude_deg"])
	return clampf(base + WorldGenerator.latitude_deg(z), 0.0, float(c.get("pole_max_deg", 80.0)))


## How far the sky has turned (radians) at a game time: the hour angle of a
## star at right ascension 0. It goes round with the sun each day and one turn
## more a year (year_turns), as the real sky does.
static func star_turn(total_hours: float) -> float:
	var hour := fposmod(total_hours, 24.0)
	var year := total_hours / 24.0 / maxf(1.0, Calendar.year_days())
	return sun_hour_angle(hour) + fposmod(year * float(star_cfg().get("year_turns", 1.0)), 1.0) * TAU


## Direction to a star at right ascension `ra_h` (hours) and declination `dec`.
static func star_dir(ra_h: float, dec: float, turn: float, lat_deg: float) -> Vector3:
	return body_dir(turn - ra_h / 24.0 * TAU, dec, lat_deg)


## Direction to the still star (the pole star) at a latitude.
static func pole_dir(lat_deg: float) -> Vector3:
	return body_dir(0.0, 90.0, lat_deg)


## Every named star as [direction, brightness, group name], the still star
## first.
static func named_stars(turn: float, lat_deg: float) -> Array:
	var c := star_cfg()
	var out: Array = []
	var pole: Dictionary = c.get("pole", {})
	if not pole.is_empty():
		out.append([star_dir(float(pole["ra_h"]), float(pole["dec"]), turn, lat_deg), float(pole.get("bright", 1.0)), str(pole.get("name", ""))])
	for g in c.get("groups", []):
		for st in g["stars"]:
			out.append([star_dir(float(st[0]), float(st[1]), turn, lat_deg), float(st[2]), str(g["name"])])
	return out


## Sun elevation in degrees (negative below the horizon).
static func elevation_deg(dir: Vector3) -> float:
	return rad_to_deg(asin(clampf(dir.y, -1.0, 1.0)))


## Moon phase at a game time in hours since the start: 0 new, 0.25 first
## quarter, 0.5 full, 0.75 last quarter. One cycle a month (a third of a
## season, Block).
static func moon_phase(total_hours: float) -> float:
	var m: Dictionary = cfg()["moon"]
	return fposmod(float(m["start_phase"]) + total_hours / 24.0 / float(m["cycle_days"]), 1.0)


## Share of the moon's face that is lit (0 new, 1 full).
static func moon_lit(phase: float) -> float:
	return 0.5 - 0.5 * cos(phase * TAU)


## Direction to the moon: it trails the sun by its phase (new with the sun,
## full opposite it, first quarter highest at sunset).
static func moon_dir(total_hours: float, decl_deg := NAN, lat_deg := NAN) -> Vector3:
	var s: Dictionary = cfg()["sun"]
	var d := float(s["declination_deg"]) if is_nan(decl_deg) else decl_deg
	var l := float(s["latitude_deg"]) if is_nan(lat_deg) else lat_deg
	var ha := sun_hour_angle(fposmod(total_hours, 24.0)) - moon_phase(total_hours) * TAU
	return body_dir(ha, d, l)


static func _col(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))


## The look at a sun elevation (degrees): every key of `COLOR_KEYS` as a
## Color and `FLOAT_KEYS` as floats, blended between the two nearest keys.
static func look_at_elevation(elev: float) -> Dictionary:
	var keys: Array = cfg()["keys"]
	var lo: Dictionary = keys[0]
	var hi: Dictionary = keys[keys.size() - 1]
	var t := 0.0
	if elev <= float(lo["elev"]):
		hi = lo
	elif elev >= float(hi["elev"]):
		lo = hi
	else:
		for i in keys.size() - 1:
			var a: Dictionary = keys[i]
			var b: Dictionary = keys[i + 1]
			if elev >= float(a["elev"]) and elev <= float(b["elev"]):
				lo = a
				hi = b
				t = (elev - float(a["elev"])) / maxf(0.001, float(b["elev"]) - float(a["elev"]))
				break
	t = smoothstep(0.0, 1.0, t)
	var out := {}
	for k in COLOR_KEYS:
		out[k] = _col(lo[k]).lerp(_col(hi[k]), t)
	for k in FLOAT_KEYS:
		out[k] = lerpf(float(lo[k]), float(hi[k]), t)
	return out


## Everything the world's light needs at a game time (hours since the start).
## `night_mult` scales how bright the night is (Graphics "Night brightness").
## `overcast` (0-1, weather hook) dims the sun, greys the sky and thickens fog.
## `decl_deg` is the sun's declination for the season (NAN reads the data).
## `dreary` (0-1, DrearyDays.strength) drains the sky and haze of colour.
static func state(total_hours: float, night_mult := 1.0, overcast := 0.0, decl_deg := NAN, dreary := 0.0) -> Dictionary:
	var c := cfg()
	var hour := fposmod(total_hours, 24.0)
	var sd := sun_dir(hour, decl_deg)
	var md := moon_dir(total_hours, decl_deg)
	var elev := elevation_deg(sd)
	var look := look_at_elevation(elev)
	var phase := moon_phase(total_hours)
	var lit := moon_lit(phase)
	var mc: Dictionary = c["moon"]
	var moon_up := smoothstep(-2.0, 10.0, elevation_deg(md))
	# How far the sky has gone to night: the moon only lights the world (and
	# throws the shadows) once the sun is well down, so the one shadowed light
	# can swap from sun to moon while both are faint.
	var dark := smoothstep(-2.0, -8.0, elev)
	var moon_e := float(mc["energy"]) * lit * moon_up * dark * night_mult
	var use_moon := elev < -2.0
	var light_dir := md if use_moon else sd
	var light_e := moon_e if use_moon else float(look["sun_energy"])
	var light_col: Color = _col(mc["color"]) if use_moon else look["sun"]
	# Night ambient: a floor of starlight plus the moon's share.
	var nt: Dictionary = c["night"]
	var amb_e := float(look["ambient_energy"])
	var night_amb := (float(nt["min_ambient"]) + float(mc["ambient"]) * lit * moon_up) * night_mult
	amb_e = maxf(amb_e, night_amb * dark + amb_e * (1.0 - dark))
	var sky_top: Color = look["sky_top"]
	var sky_hor: Color = look["sky_horizon"]
	# Moonlit sky: a little lifted toward a deep blue.
	var moon_sky := lit * moon_up * dark * 0.6
	sky_top = sky_top.lerp(Color(0.05, 0.08, 0.16), moon_sky * 0.5)
	sky_hor = sky_hor.lerp(Color(0.08, 0.10, 0.16), moon_sky * 0.5)
	var fog_col: Color = look["fog"]
	fog_col = fog_col.lerp(Color(0.07, 0.09, 0.14), moon_sky * 0.5)
	if overcast > 0.0:
		var grey := Color(0.55, 0.57, 0.60) * (0.15 + 0.85 * (1.0 - dark))
		sky_top = sky_top.lerp(grey, overcast * 0.8)
		sky_hor = sky_hor.lerp(grey, overcast * 0.8)
		fog_col = fog_col.lerp(grey, overcast * 0.7)
		light_e *= 1.0 - 0.75 * overcast
		amb_e *= 1.0 + 0.2 * overcast
	if dreary > 0.0:
		sky_top = DrearyDays.tone(sky_top, dreary)
		sky_hor = DrearyDays.tone(sky_hor, dreary)
		fog_col = DrearyDays.tone(fog_col, dreary)
	return {
		"hour": hour, "elev": elev, "sun_dir": sd, "moon_dir": md, "phase": phase, "moon_lit": lit,
		"light_dir": light_dir, "light_energy": light_e, "light_color": light_col, "light_is_moon": use_moon,
		"ambient": look["ambient"], "ambient_energy": amb_e,
		"sky_top": sky_top, "sky_horizon": sky_hor, "ground": look["ground"],
		"fog": fog_col, "fog_energy": float(look["fog_energy"]),
		"stars": float(look["stars"]) * float(nt["stars"]) * (1.0 - overcast),
		"mist": mist(hour) * (1.0 + overcast),
	}


## Morning mist strength (0-1) at an hour: rises from `mist_hours[0]`, thickest
## at [1], gone by [2]. Weather will scale it later.
static func mist(hour: float) -> float:
	var h: Array = cfg()["fog"]["mist_hours"]
	var a := float(h[0])
	var p := float(h[1])
	var b := float(h[2])
	if hour <= a or hour >= b:
		return 0.0
	if hour < p:
		return smoothstep(a, p, hour)
	return 1.0 - smoothstep(p, b, hour)


## Name of a moon phase, for the HUD or the guide.
static func phase_name(phase: float) -> String:
	var names := ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous",
		"Full moon", "Waning gibbous", "Last quarter", "Waning crescent"]
	return names[int(fposmod(phase * 8.0 + 0.5, 8.0))]


## Rough light reaching the eye (ambient plus direct light), for eye
## adaptation: less of the sky's light inside a shelter (`eyes.open` by
## structure class), more beside a fire or a lit torch.
static func eye_light(s: Dictionary, shelter := "none", local_light := false) -> float:
	var ey: Dictionary = cfg()["eyes"]
	var open := float(ey["open"].get(shelter, 1.0))
	var l := (float(s["ambient_energy"]) + float(s["light_energy"]) * 0.5) * open
	if local_light:
		l += float(ey["local_light"])
	return l


## How far the eye opens for that light (Block, question 152): not at all at
## `full_light` or brighter, and at most `max_boost` in the dark, so a
## moonless night stays too dark to work in without a light.
static func eye_target(s: Dictionary, shelter := "none", local_light := false) -> float:
	var ey: Dictionary = cfg()["eyes"]
	var l := eye_light(s, shelter, local_light)
	return clampf(float(ey["full_light"]) / maxf(l, 0.001), 1.0, float(ey["max_boost"]))
