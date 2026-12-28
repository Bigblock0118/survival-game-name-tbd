class_name Blizzards
extends RefCounted
## Blizzards (asked for by Kyle, 2026-12-28, "new winter dangers"; first
## draft). Numbers in data/climate.json "blizzard".
##
## A blizzard is heavy snow in a strong wind: `strength` reads it off a
## `Weather.report`, so it comes from the clock and the seed like the rest of
## the weather, nothing is saved and every co-op player gets the same storm.
## While one blows:
## - you see only `view_m` (WorldLighting thickens its fog toward it, less
##   when you look out from under a roof), and the flakes fly flat (WeatherView);
## - the wind chills up to `extra_chill_c` more in the open
##   (`Weather.wind_chill_for`), and you wade against it more slowly
##   (`walk_mult`, in GameAuthority.speed_factor);
## - drifting snow fills prints within the hour (Footprints.clearness).
## The sky warns about `warn_ahead_h` before (`warn`, and looking up says so,
## `sky_line`), long enough to get to shelter.

const META := "blizzard_players"   # pid -> {"warned": game hour, "on": in one now}
const WALK_META := "blizzard_walk"   # pid -> {"h", "v"}: the walking share, kept a moment
const WALK_KEEP_H := 0.01   # about a second


static func cfg() -> Dictionary:
	return GameData.climate("blizzard")


## 0-1 how strong a blizzard is in a weather report (0: none).
static func strength(w: Dictionary) -> float:
	if str(w.get("kind", "none")) != "snow":
		return 0.0
	var c := cfg()
	var p := float(w["precip"])
	var wind := float(w["wind"])
	if p < float(c["min_precip"]) or wind < float(c["min_wind"]):
		return 0.0
	var kp := inverse_lerp(float(c["min_precip"]), float(c["full_precip"]), p)
	var kw := inverse_lerp(float(c["min_wind"]), float(c["full_wind"]), wind)
	return lerpf(float(c["least"]), 1.0, clampf(minf(kp, kw), 0.0, 1.0))


## How strong a blizzard blows at a place and game time.
static func at(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	if Climate.is_fixed():
		return 0.0
	var where := Weather.place(world, pos)
	return strength(Weather.report(hours, float(where["lat"]), where))


## How thick the whiteout is at the eye: weaker under a roof or in a cave.
static func whiteout(world: VoxelWorld, eye: Vector3, hours: float) -> float:
	var s := at(world, eye, hours)
	if s > 0.0 and not Snow.exposed(world, eye):
		s *= float(cfg()["indoor_share"])
	return s


## Extra degrees the storm's wind takes off in the open.
static func chill_c(a: GameAuthority, pid: int) -> float:
	return float(cfg()["extra_chill_c"]) * at(a.world, a.players[pid]["pos"], a.clock.hours)


## Walking speed in the open: slower against the storm.
static func walk_mult(a: GameAuthority, pid: int) -> float:
	if a.clock == null or Climate.is_fixed():
		return 1.0
	var kept: Dictionary = a.get_meta(WALK_META, {})
	var mine: Dictionary = kept.get(pid, {})
	if mine.is_empty() or absf(a.clock.hours - float(mine["h"])) > WALK_KEEP_H:
		var pos: Vector3 = a.players[pid]["pos"]
		var s := at(a.world, pos, a.clock.hours)
		mine = {"h": a.clock.hours, "v": 1.0 - float(cfg()["walk_cut"]) * s if s > 0.0 and Snow.exposed(a.world, pos) else 1.0}
		kept[pid] = mine
		a.set_meta(WALK_META, kept)
	return float(mine["v"])


## Game hours until a blizzard begins at a place, looked for up to
## `warn_ahead_h` ahead; INF when none comes (or one blows already).
static func hours_until(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	if at(world, pos, hours) > 0.0:
		return INF
	var ahead := float(cfg()["warn_ahead_h"])
	var t := 0.5
	while t <= ahead + 0.001:
		if at(world, pos, hours + t) > 0.0:
			return t
		t += 0.5
	return INF


## Tell a player once that a blizzard is coming, when it hits and when it is
## over. Called each game minute (PlayerSurvival.step_all).
static func warn(a: GameAuthority, pid: int) -> void:
	if Climate.is_fixed():
		return
	var pos: Vector3 = a.players[pid]["pos"]
	var all: Dictionary = a.get_meta(META, {})
	var st: Dictionary = all.get(pid, {"warned": -INF, "on": false})
	var h := a.clock.hours
	var on := at(a.world, pos, h) > 0.0
	if on != bool(st["on"]):
		# A lull inside one storm isn't its end: both lines keep their distance.
		if h - float(st.get("told", -INF)) >= float(cfg()["tell_again_h"]):
			st["told"] = h
			a.feedback.emit(pid, "The blizzard is on you: you can barely see and the wind cuts to the bone. Get under a roof or behind walls, and stay there." if on
				else "The blizzard has blown itself out.")
		st["on"] = on
	elif not on and h - float(st["warned"]) >= float(cfg()["warn_again_h"]) and hours_until(a.world, pos, h) < INF:
		st["warned"] = h
		a.feedback.emit(pid, "The sky is going dark and the wind is getting up: a blizzard is coming within a few hours. Get to shelter and bring in firewood.")
	all[pid] = st
	a.set_meta(META, all)


## What looking up at the sky says while a blizzard is on its way ("" when none is).
static func sky_line(world: VoxelWorld, pos: Vector3, hours: float) -> String:
	if Climate.is_fixed():
		return ""
	if at(world, pos, hours) > 0.0:
		return "Nothing but driving snow. I can't tell sky from ground."
	var t := hours_until(world, pos, hours)
	if t == INF:
		return ""
	return "Heavy snow cloud, low and dark, and the wind is rising. A blizzard, %s." % ("any moment now" if t <= 1.0 else "within a few hours")


## Checks for data/climate.json "blizzard" (GameData's validation).
static func validate(c: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for k in ["min_precip", "full_precip", "min_wind", "full_wind", "least", "view_m", "indoor_share", "colour", "extra_chill_c", "walk_cut",
			"drift_cm_per_h", "flake_mps", "flakes", "billows", "billow_alpha", "warn_ahead_h", "warn_again_h", "tell_again_h"]:
		if not c.has(k):
			errors.append("climate.json blizzard: missing '%s'" % k)
	if errors.is_empty():
		for pair in [["min_precip", "full_precip"], ["min_wind", "full_wind"]]:
			if float(c[pair[1]]) <= float(c[pair[0]]):
				errors.append("climate.json blizzard: %s must be above %s" % [pair[1], pair[0]])
		if float(c["walk_cut"]) < 0.0 or float(c["walk_cut"]) >= 1.0:
			errors.append("climate.json blizzard: walk_cut must be 0 to under 1")
	return errors
