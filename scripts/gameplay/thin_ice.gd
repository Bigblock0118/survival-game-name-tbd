class_name ThinIce
extends RefCounted
## Thin ice (Kyle, 2026-12-28: "thinner ice cracks if you run on it or if you
## walk if it is too thin"; Block agreed, passed on by Kyle, which changes the
## answer to question 3151; first draft). Numbers in data/climate.json
## "winter" "thin".
##
## How thick the ice is comes from `Ice`. From `hold_cm` it bears you at all.
## Under the winter's `walk_cm` it cracks when you walk on it; from there up
## to `run_cm` it bears a walker but cracks when you run; thicker is safe.
## Standing still never breaks it. The strain builds while you move
## (`crack_s` seconds from the first creak to the break) and eases when you
## stop, so the creak is a warning you can act on. Then the ice breaks for
## `hole_m` round you and you drop into the freezing water (ColdWater).
##
## A hole is the columns of `GameAuthority.ice_holes` (Vector2i -> game hour
## it broke), which `Ice.thick_cm` reads through the world, so you can climb
## out through it, drink or fill a pot there; it freezes over again in
## `refreeze_h`. Saved, and mirrored to co-op clients (NetSync "ice").

const META := "thin_ice_players"   # pid -> {"strain" 0-1, "told_h"}


static func cfg() -> Dictionary:
	return Snow.cfg()["thin"]


## What ice this thick does under you: "open", "walk" (cracks if you walk),
## "run" (cracks if you run) or "safe".
static func grade(cm: float) -> String:
	if cm < float(cfg()["hold_cm"]):
		return "open"
	if cm < float(Snow.cfg()["walk_cm"]):
		return "walk"
	return "run" if cm < float(cfg()["run_cm"]) else "safe"


## Words for the target box and the Surroundings panel.
static func words(cm: float) -> String:
	return str({"open": "a skin of ice that won't hold you", "walk": "too thin to walk on", "run": "holds you if you walk, cracks if you run",
		"safe": "thick enough to run on"}[grade(cm)])


## The share of its ice a column has with a hole broken in it: none at first,
## all of it again once it has frozen over (1 where nothing broke).
static func refrozen(holes: Dictionary, k: Vector2i, hours: float) -> float:
	if holes.is_empty() or not holes.has(k):
		return 1.0
	return clampf((hours - float(holes[k])) / maxf(0.01, float(cfg()["refreeze_h"])), 0.0, 1.0)


## Whether moving this fast strains ice of this grade. `slowed`: the player's
## own speed factor (deep snow, a load), so running is running however slow.
static func strains(what: String, speed: float, slowed: float) -> bool:
	if what == "walk":
		return speed >= float(cfg()["move_mps"])
	return what == "run" and speed / clampf(slowed, 0.3, 1.0) >= float(cfg()["run_mps"])


## Every frame on the host (GameAuthority.tick): strain and break the ice
## under players. Only a player with water under or round their feet costs
## more than two cell reads.
static func step(a: GameAuthority, dt: float) -> void:
	if a.world == null or a.world.ice_hours < 0.0:
		return
	_forget_frozen(a)
	var all: Dictionary = a.get_meta(META, {})
	for pid in a.players:
		if OneLife.is_out(a, pid) or not Canoes.riding(a, pid).is_empty():
			continue
		var pos: Vector3 = a.players[pid]["pos"]
		var mx := floori(pos.x * 2.0)
		var mz := floori(pos.z * 2.0)
		if a.world.get_micro(mx, floori((pos.y + 0.05) * 2.0), mz) == VoxelDefs.WATER:
			_free_swimmer(a, pos)
			all.erase(pid)
			continue
		var my := floori((pos.y - 0.03) * 2.0)
		if a.world.get_micro(mx, my, mz) != VoxelDefs.WATER:
			all.erase(pid)
			continue
		var st: Dictionary = all.get(pid, {"strain": 0.0, "told_h": -INF})
		var cm := Ice.thick_cm(a.world, mx >> 1, mz >> 1, a.clock.hours, my * 0.5)
		if not strains(grade(cm), AnimalSenses.speed_of(a, pid), a.speed_factor(pid)):
			st["strain"] = maxf(0.0, float(st["strain"]) - dt / float(cfg()["ease_s"]))
		else:
			if float(st["strain"]) <= 0.0:
				_sound(a, pid, "creak")
				if a.clock.hours - float(st["told_h"]) > float(cfg()["tell_again_h"]):
					st["told_h"] = a.clock.hours
					a.feedback.emit(pid, "The ice cracks under you! %s" % ("Stand still, then get off it: it is too thin to walk on." if cm < float(Snow.cfg()["walk_cm"]) else "Stop running: it only holds you at a walk."))
			st["strain"] = float(st["strain"]) + dt / float(cfg()["crack_s"])
			if float(st["strain"]) >= 1.0:
				break_at(a, pos, my)
				_sound(a, pid, "break")
				a.feedback.emit(pid, "The ice breaks and you go through! Swim to the edge, climb out and get dry by a fire.")
				st["strain"] = 0.0
		all[pid] = st
	a.set_meta(META, all)


## Break the ice for `hole_m` round a spot; `my` is the top water cell's height
## (micro coordinates). Returns how many columns broke.
static func break_at(a: GameAuthority, pos: Vector3, my: int) -> int:
	var r := float(cfg()["hole_m"])
	var n := 0
	for z in range(floori(pos.z - r), floori(pos.z + r) + 1):
		for x in range(floori(pos.x - r), floori(pos.x + r) + 1):
			var under := x == floori(pos.x) and z == floori(pos.z)
			if not under and Vector2(x + 0.5 - pos.x, z + 0.5 - pos.z).length() > r:
				continue
			if a.world.get_micro(x * 2, my, z * 2) == VoxelDefs.WATER:
				a.ice_holes[Vector2i(x, z)] = a.clock.hours
				n += 1
	a.world.ice_holes = a.ice_holes
	return n


## Water that froze round someone swimming in it would hold them fast: the
## ice they are in breaks.
static func _free_swimmer(a: GameAuthority, pos: Vector3) -> void:
	var surface := Swimming.surface_at(a.world, pos)
	if surface == -INF:
		return
	var my := floori((surface - 0.05) * 2.0)
	if pos.y + 1.7 <= my * 0.5:   # under the ice, not in it
		return
	for dz in [-0.3, 0.3]:
		for dx in [-0.3, 0.3]:
			var x := floori(pos.x + dx)
			var z := floori(pos.z + dz)
			if a.world.get_micro(x * 2, my, z * 2) == VoxelDefs.WATER and Ice.holds(a.world, x * 2, my, z * 2):
				a.ice_holes[Vector2i(x, z)] = a.clock.hours
				a.world.ice_holes = a.ice_holes


## Drop the holes that have frozen over.
static func _forget_frozen(a: GameAuthority) -> void:
	if a.ice_holes.is_empty():
		return
	for k in a.ice_holes.keys():
		if a.clock.hours - float(a.ice_holes[k]) >= float(cfg()["refreeze_h"]):
			a.ice_holes.erase(k)


## A creak or a break for Footsteps to play, on every player's screen: a
## count on the player, so each one is heard once.
static func _sound(a: GameAuthority, pid: int, what: String) -> void:
	var p: Dictionary = a.players[pid]
	p["ice_sound"] = [int((p.get("ice_sound", [0, ""]) as Array)[0]) + 1, what]


static func from_save(d: Variant) -> Dictionary:
	return (d as Dictionary).duplicate() if d is Dictionary else {}


## Checks for data/climate.json winter "thin" (GameData's validation).
static func validate(winter: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var c: Dictionary = winter.get("thin", {})
	for k in ["hold_cm", "run_cm", "move_mps", "run_mps", "crack_s", "ease_s", "hole_m", "refreeze_h", "tell_again_h"]:
		if float(c.get(k, 0.0)) <= 0.0:
			errors.append("climate.json winter thin: '%s' must be above 0" % k)
	if errors.is_empty() and not (float(c["hold_cm"]) < float(winter["walk_cm"]) and float(winter["walk_cm"]) < float(c["run_cm"])):
		errors.append("climate.json winter thin: hold_cm, walk_cm and run_cm must rise in that order")
	return errors
