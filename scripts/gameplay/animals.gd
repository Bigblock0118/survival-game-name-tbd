class_name Animals
extends RefCounted
## Animals (M4.1, first draft; the animal milestone decided by Block). Hares,
## grouse and trout keep their distance and run from a player who comes too
## close; wolves come at night, close in on a player and bite, keep away from
## a burning fire, and give up when hurt. Called through GameAuthority, so
## every change still goes through it. Numbers in data/animals.json.
##
## An animal is an entity {"type": "animal", "species", "pos", "hp", "yaw",
## "state" (idle, walk, flee, hunt, leave), "goal", "until_h", "hits",
## "bite_h"}. Animals are kept near each player (spawned out of sight, and
## removed once every player is far away); an animal's timers run on game
## time. Movement runs every frame on the frame's real time, capped, so it
## looks smooth; that is the only thing not on the game clock.

const MAX_DT := 0.2
const SALT_SPAWN := 7711
const SALT_WANDER := 7712
const SALT_NIGHT := 7713
const SALT_LAY := 7714


static func cfg(section: String) -> Dictionary:
	return GameData.animals_cfg(section)


static func spec(species: String) -> Dictionary:
	return cfg("species").get(species, {})


static func make(species: String, pos: Vector3) -> Dictionary:
	return {"type": "animal", "species": species, "pos": pos, "hp": float(spec(species)["hp"]), "yaw": 0.0,
		"state": "idle", "goal": pos, "until_h": 0.0, "hits": 0, "bite_h": -1.0}


static func size_of(e: Dictionary) -> Vector3:
	var s: Array = spec(e["species"]).get("size", [0.4, 0.3, 0.2])
	return Vector3(float(s[0]), float(s[1]), float(s[2])) * Husbandry.scale_of(e)


static func aabb_of(e: Dictionary) -> AABB:
	var s := size_of(e)
	var r := maxf(s.x, s.z) * 0.5
	return AABB((e["pos"] as Vector3) - Vector3(r, 0, r), Vector3(2.0 * r, s.y, 2.0 * r))


static func name_of(e: Dictionary) -> String:
	return str(spec(e["species"]).get("name", e["species"]))


## Is hour-of-day h inside [from, to) (wrapping past midnight)?
static func in_hours(h: float, from: float, to: float) -> bool:
	if from <= to:
		return h >= from and h < to
	return h >= from or h < to


static func active(species: String, hour: float) -> bool:
	var ac: Array = spec(species)["active"]
	return in_hours(hour, float(ac[0]), float(ac[1]))


## Wolves: is tonight a wolf night? Rolled once per night from the seed.
static func night_on(a: GameAuthority, species: String) -> bool:
	var s := spec(species)
	if not bool(s.get("night", false)):
		return true
	var h := a.clock.hours
	if not in_hours(fmod(h, 24.0), float(s["night_from"]), float(s["night_to"])):
		return false
	var night := int(floor((h - float(s["night_from"])) / 24.0))
	if night + 2 < int(s.get("first_day", 1)):
		return false
	return WorldGenerator.hash3(night, 0, 0, SALT_NIGHT) < float(s["night_chance"])


static func _rand(e: Dictionary, a: GameAuthority, salt: int) -> float:
	return WorldGenerator.hash3(int(e.get("id", 0)), int(a.clock.hours * 600.0), salt, 0)


# --- where an animal can be ----------------------------------------------

static func _water_at(a: GameAuthority, p: Vector3) -> bool:
	return a.world.get_micro(floori(p.x * 2.0), floori(p.y * 2.0), floori(p.z * 2.0)) == VoxelDefs.WATER


static func _in_world(a: GameAuthority, p: Vector3) -> bool:
	return a.world.in_bounds_block(floori(p.x), 0, floori(p.z))


## Where a land animal at `from_y` would stand at (x, z), or null when it
## can't (a step over 1 m, or water).
static func land_spot(a: GameAuthority, x: float, z: float, from_y: float) -> Variant:
	var p := Vector3(x, 0, z)
	if not _in_world(a, p):
		return null
	var g := a.world.ground_height_at(x, z, from_y + 1.6)
	if absf(g - from_y) > 1.05:
		return null
	p.y = g
	if _water_at(a, p + Vector3(0, 0.1, 0)):
		return null
	return p


## A swimming spot at (x, z): mid-water, at least min_depth deep, or null.
static func water_spot(a: GameAuthority, x: float, z: float, min_depth: float) -> Variant:
	var p := Vector3(x, 0, z)
	if not _in_world(a, p):
		return null
	var bed := a.world.ground_height_at(x, z, float(a.world.size_blocks.y) - 1.0)
	var top := bed
	while _water_at(a, Vector3(x, top + 0.25, z)) and top < bed + 8.0:
		top += 0.5
	if top - bed < min_depth:
		return null
	return Vector3(x, bed + (top - bed) * 0.5, z)


## Is (x, z) in a pond or the river rather than a stream? At least two thirds
## of the 5 x 5 points 2 m apart around it are water.
static func wide_water(a: GameAuthority, x: float, z: float) -> bool:
	var n := 0
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if water_spot(a, x + dx * 2.0, z + dz * 2.0, 0.5) != null:
				n += 1
	return n >= 17


## Metres from (x, z) to the nearest water (generation's distance field).
static func water_m(a: GameAuthority, x: float, z: float) -> float:
	var xi := floori(x)
	var zi := floori(z)
	if a.world.water_dist.is_empty() or not a.world.in_bounds_block(xi, 0, zi):
		return INF
	return a.world.water_dist[xi + zi * a.world.size_blocks.x]


## Does this ground suit the species' habitat? Returns its position or null.
## water: a swimming spot (wide_water species, pike and perch, only in the
## ponds and the river, not the narrow streams); shore: dry land within spawn.shore_m of water; open / forest by the
## trees within 6 m.
static func habitat_spot(a: GameAuthority, species: String, x: float, z: float) -> Variant:
	var s := spec(species)
	var hab: String = s["habitat"]
	if hab == "water":
		if bool(s.get("wide_water", false)) and not wide_water(a, x, z):
			return null
		return water_spot(a, x, z, float(cfg("spawn")["min_water_depth_m"]))
	var top := float(a.world.size_blocks.y) - 1.0
	var g := a.world.ground_height_at(x, z, top)
	var p = land_spot(a, x, z, g)
	if p == null:
		return null
	var trees := a.entities.near(p, 6.0, "tree").size()
	if hab == "shore":
		return p if water_m(a, x, z) <= float(cfg("spawn").get("shore_m", 4.0)) else null
	if hab == "open" and trees > 0:
		return null
	if hab == "forest" and trees < 2:
		return null
	return p


# --- population ------------------------------------------------------------

## Spawn animals near players up to each species' max_near, and remove those
## that every player has left far behind.
static func keep_population(a: GameAuthority) -> void:
	var sc := cfg("spawn")
	var far := float(sc["despawn_m"])
	for e in a.entities.typed("animal"):
		if Husbandry.is_kept(e):
			continue
		var near_any := false
		for pid in a.players:
			if (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) <= far:
				near_any = true
		if not near_any:
			a.entities.remove(int(e["id"]))
	var hour := a.clock.hour_of_day()
	for pid in a.players:
		var pp: Vector3 = a.players[pid]["pos"]
		for sp in cfg("species"):
			if not night_on(a, sp):
				continue
			var n := 0
			for e in a.entities.typed("animal"):
				if e["species"] == sp and not Husbandry.is_kept(e) and not Husbandry.is_young(e) and (e["pos"] as Vector3).distance_to(pp) <= far:
					n += 1
			if n >= int(spec(sp)["max_near"]):
				continue
			for t in int(sc["tries"]):
				var r1 := WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN)
				var r2 := WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN + 1)
				var ang := r1 * TAU
				var d := lerpf(float(sc["radius_min_m"]), float(sc["radius_max_m"]), r2)
				var p = habitat_spot(a, sp, pp.x + cos(ang) * d, pp.z + sin(ang) * d)
				if p != null:
					var e := make(sp, p)
					e["until_h"] = hour
					Husbandry.spawn_young(a, a.entities.add(e), e)
					break


# --- stepping --------------------------------------------------------------

## Step every animal by `dt` real seconds (capped). Called each frame.
static func step_all(a: GameAuthority, dt: float) -> void:
	dt = minf(dt, MAX_DT)
	for e in a.entities.typed("animal"):
		step(a, e, dt)


static func _nearest_player(a: GameAuthority, p: Vector3) -> Array:
	var best := -1
	var bd := INF
	for pid in a.players:
		var d := (a.players[pid]["pos"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = pid
	return [best, bd]


static func flee_distance(a: GameAuthority, e: Dictionary) -> float:
	var s := spec(e["species"])
	var d := float(s["flee_m"])
	if not active(e["species"], a.clock.hour_of_day()):
		d *= float(s["rest_flee_mult"])
	return d


static func step(a: GameAuthority, e: Dictionary, dt: float) -> void:
	var lay_s := spec(e["species"])
	if lay_s.has("lays") and Husbandry.can_lay(e):
		lay(a, e, lay_s["lays"])
	if Husbandry.step_move(a, e, dt):
		return
	if Husbandry.is_young(e) and _step_young(a, e, dt):
		return
	if e["species"] == "wolf":
		_step_wolf(a, e, dt)
		return
	var s := spec(e["species"])
	if bool(s.get("charge", false)) and _step_charge(a, e, s, dt):
		return
	var pos: Vector3 = e["pos"]
	var np := _nearest_player(a, pos)
	var fd := flee_distance(a, e)
	if np[0] >= 0 and (float(np[1]) < fd or (e["state"] == "flee" and float(np[1]) < fd * 1.8)):
		var away := pos - (a.players[np[0]]["pos"] as Vector3)
		away.y = 0.0
		if away.length() < 0.01:
			away = Vector3(1, 0, 0)
		e["state"] = "flee"
		e["goal"] = pos + away.normalized() * 12.0
		_move(a, e, float(s["run"]), dt)
		return
	if e["state"] == "flee":
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
	match e["state"]:
		"idle":
			if active(e["species"], a.clock.hour_of_day()) and a.clock.hours >= float(e["until_h"]):
				var route = route_goal(a, e) if _rand(e, a, SALT_WANDER + 3) < float(cfg("routes").get("chance", 0.0)) else null
				if route != null:
					e["goal"] = route
				else:
					var ang := _rand(e, a, SALT_WANDER) * TAU
					var d := 2.0 + _rand(e, a, SALT_WANDER + 1) * 5.0
					e["goal"] = pos + Vector3(cos(ang) * d, 0, sin(ang) * d)
				e["state"] = "walk"
		"walk":
			if not _move(a, e, float(s["walk"]), dt) or Vector2(pos.x, pos.z).distance_to(Vector2((e["goal"] as Vector3).x, (e["goal"] as Vector3).z)) < 0.3:
				e["state"] = "idle"
				e["until_h"] = a.clock.hours + 0.02 + _rand(e, a, SALT_WANDER + 2) * 0.1


## A wild young one: it runs from a close player (slower than its mother)
## and otherwise keeps beside its mother. True when handled; never bites or
## charges.
static func _step_young(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var s := spec(e["species"])
	var pos: Vector3 = e["pos"]
	var mult := float(Husbandry.young_cfg(e["species"]).get("run_mult", 0.5))
	var np := _nearest_player(a, pos)
	if np[0] >= 0 and float(np[1]) < float(s["flee_m"]) * 0.6:
		var away := pos - (a.players[np[0]]["pos"] as Vector3)
		away.y = 0.0
		if away.length() < 0.01:
			away = Vector3(1, 0, 0)
		e["state"] = "flee"
		e["goal"] = pos + away.normalized() * 6.0
		_move(a, e, float(s["run"]) * mult, dt)
		return true
	var g = Husbandry.follow_mother(a, e)
	e["state"] = "idle"
	if g != null:
		e["goal"] = g
		e["state"] = "walk"
		_move(a, e, float(s["run"]) * mult * 0.6, dt)
	return true


## Habitual routes (Block, Q76): a land animal goes back and forth between
## water and cover ("route": "water" or "cover"), each leg a few metres at a
## time, and prefers ground that is already worn into a trail. Because every
## animal picks the same best step from the same place, their walks fall into
## the same lines and wear game trails. Returns the next goal, or null (wander).
static func route_goal(a: GameAuthority, e: Dictionary) -> Variant:
	var s := spec(e["species"])
	var hab := str(s.get("habitat", ""))
	if hab == "water" or e["species"] == "wolf" or a.world.water_dist.is_empty():
		return null
	var rc := cfg("routes")
	var pos: Vector3 = e["pos"]
	var here := water_m(a, pos.x, pos.z)
	var to := str(e.get("route", "water"))
	if to == "water" and here <= float(rc.get("at_water_m", 5.0)):
		to = "cover"
	elif to == "cover" and (here >= float(rc.get("cover_m", 25.0)) or (hab != "open" and a.entities.near(pos, 6.0, "tree").size() >= 3)):
		to = "water"
	e["route"] = to
	var step_m := float(rc.get("step_m", 6.0))
	var best = null
	var best_score := -INF
	for i in 12:
		var ang := TAU * i / 12.0
		var x := pos.x + cos(ang) * step_m
		var z := pos.z + sin(ang) * step_m
		var p = land_spot(a, x, z, pos.y)
		if p == null:
			continue
		var wd := water_m(a, x, z)
		var score := (here - wd) if to == "water" else (wd - here)
		score += minf(Trails.wear_at(a, Vector2i(floori(x), floori(z))), 60.0) / 60.0 * float(rc.get("trail_pull_m", 3.0))
		if score > best_score:
			best_score = score
			best = p
	return best


## Move toward e["goal"] at `speed` m/s. False when blocked (it then idles).
static func _move(a: GameAuthority, e: Dictionary, speed: float, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var to: Vector3 = e["goal"] - pos
	to.y = 0.0
	var len := to.length()
	if len < 0.05:
		return false
	var stepv := to / len * minf(len, speed * dt)
	var nxt = null
	if spec(e["species"])["habitat"] == "water":
		var w := Vector3(pos.x + stepv.x, pos.y, pos.z + stepv.z)
		if _in_world(a, w) and _water_at(a, w):
			nxt = w
	else:
		nxt = land_spot(a, pos.x + stepv.x, pos.z + stepv.z, pos.y)
		# Deer and boar won't push through a drive fence: they slide along it.
		# No land animal gets through a pen hurdle (M5 stakes).
		if nxt != null and fenced_off(a, e["species"], nxt):
			nxt = null
			for sv in [Vector3(stepv.x, 0, 0), Vector3(0, 0, stepv.z)]:
				var v: Vector3 = sv
				if v.length() < 0.001:
					continue
				var alt = land_spot(a, pos.x + v.x, pos.z + v.z, pos.y)
				if alt != null and not fenced_off(a, e["species"], alt):
					nxt = alt
					stepv = v
					break
	if nxt == null:
		e["goal"] = pos
		return false
	e["pos"] = nxt
	e["yaw"] = atan2(stepv.x, stepv.z)
	Trails.step(a, e["species"], pos, nxt)
	a.entities.moved(int(e["id"]))
	return true


# --- eggs from live birds (M4.1 leftovers) ------------------------------------------

## A live bird lays an egg where it stands every so often ("lays" on its
## species): the first one comes 0.5-1.5 x every_h after it is first seen,
## the next 0.75-1.25 x every_h later. Not while it flees, and not where
## 3 eggs already lie within 4 m. Returns the egg item's entity id or -1.
static func lay(a: GameAuthority, e: Dictionary, cfg_lay: Dictionary) -> int:
	var every := float(cfg_lay.get("every_h", 36.0))
	if not e.has("lay_h"):
		e["lay_h"] = a.clock.hours + every * (0.5 + _rand(e, a, SALT_LAY))
		return -1
	if a.clock.hours < float(e["lay_h"]) or e["state"] == "flee":
		return -1
	e["lay_h"] = a.clock.hours + every * (0.75 + 0.5 * _rand(e, a, SALT_LAY + 1))
	var item := str(cfg_lay.get("item", "bird_egg"))
	var pos: Vector3 = e["pos"]
	var lying := 0
	for it in a.entities.near(pos, 4.0, "item"):
		if str(it.get("item", "")) == item:
			lying += 1
	if lying >= 3:
		return -1
	return a._spawn_item(Quality.make_stack(item, 1), pos)


# --- drive fences (M4.1 leftovers, decided by Block 2026-12-17) -----------------

static func turned_by_fence(species: String) -> bool:
	return (GameData.animals_cfg("drive_fences").get("turns", []) as Array).has(species)


## Does a fence stop this species stepping to p? Drive fences turn the
## species listed in "drive_fences" "turns"; pen hurdles stop every land animal.
static func fenced_off(a: GameAuthority, species: String, p: Vector3) -> bool:
	var s := a.world.get_block(floori(p.x), floori(p.y + 0.1), floori(p.z))
	if not VoxelDefs.is_shape(s):
		return false
	match BlockRegistry.type_name(s):
		"pen_hurdle":
			return true
		"drive_fence":
			return turned_by_fence(species)
	return false


## Is there a drive fence piece in the block an animal standing at p is in?
static func fence_at(a: GameAuthority, p: Vector3) -> bool:
	var s := a.world.get_block(floori(p.x), floori(p.y + 0.1), floori(p.z))
	return VoxelDefs.is_shape(s) and BlockRegistry.type_name(s) == "drive_fence"


# --- wolves ----------------------------------------------------------------

static func _burning_fire_near(a: GameAuthority, p: Vector3, r: float) -> Dictionary:
	for f in a.entities.near(p, r, "fire"):
		if str(f["stage"]) in Fires.BURNING or str(f["stage"]) == "embers":
			return f
	return {}


static func bite_hours(s: Dictionary) -> float:
	return float(s["bite_s"]) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func _step_wolf(a: GameAuthority, e: Dictionary, dt: float) -> void:
	var s := spec(e["species"])
	var pos: Vector3 = e["pos"]
	var np := _nearest_player(a, pos)
	if e["state"] != "leave" and not in_hours(a.clock.hour_of_day(), float(s["night_from"]), float(s["night_to"])):
		e["state"] = "leave"
	if np[0] < 0:
		return
	var pp: Vector3 = a.players[np[0]]["pos"]
	if e["state"] == "leave" or e["state"] == "flee":
		var away := pos - pp
		away.y = 0.0
		if away.length() < 0.01:
			away = Vector3(1, 0, 0)
		e["goal"] = pos + away.normalized() * 12.0
		_move(a, e, float(s["run"]), dt)
		return
	if float(np[1]) > float(s["sense_m"]):
		e["state"] = "idle"
		return
	e["state"] = "hunt"
	var fear := float(s["fire_fear_m"])
	var fire := _burning_fire_near(a, pp, fear)
	if fire.is_empty():
		fire = _burning_fire_near(a, pos, fear)
	if not fire.is_empty():
		# Keep to the edge of the firelight, facing the player.
		var fp: Vector3 = fire["pos"]
		var out := pos - fp
		out.y = 0.0
		if out.length() < 0.01:
			out = Vector3(1, 0, 0)
		e["goal"] = fp + out.normalized() * (fear + 1.0)
		_move(a, e, float(s["walk"]), dt)
		return
	if float(np[1]) > float(s["bite_m"]):
		e["goal"] = pp
		_move(a, e, float(s["run"]) if float(np[1]) < 15.0 else float(s["walk"]) * 2.0, dt)
		return
	if a.clock.hours - float(e["bite_h"]) >= bite_hours(s):
		e["bite_h"] = a.clock.hours
		bite(a, np[0], e)


static func bite(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var s := spec(e["species"])
	var v := a.vitals(pid)
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)
	Survival.hurt(v, float(s["bite_damage"]))
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, str(e["species"]))
		e["state"] = "leave" if e["species"] == "wolf" else "flee"
		return
	if bool(s.get("charge", false)):
		a.feedback.emit(pid, "The %s gores you (health %d). Strike it hard or get clear." % [name_of(e).to_lower(), roundi(Survival.health(v))])
		return
	a.feedback.emit(pid, "The %s bites you (health %d). Fight it off, or get to a fire." % [name_of(e).to_lower(), roundi(Survival.health(v))])


# --- chargers (the boar) ---------------------------------------------------

## A charging species turns on a player who hurt it, or who comes within
## charge_m: it runs at them and gores every bite_s within bite_m. True while
## it is charging (the normal prey step is skipped).
static func _step_charge(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var np := _nearest_player(a, pos)
	if np[0] < 0:
		return false
	if e["state"] == "flee":
		return false   # beaten off: it runs like other prey until it calms down
	if e["state"] != "charge":
		if float(np[1]) >= float(s["charge_m"]):
			return false
		e["state"] = "charge"
	if float(np[1]) > float(s["flee_m"]) * 2.0:
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
		return true
	var pp: Vector3 = a.players[np[0]]["pos"]
	if float(np[1]) > float(s["bite_m"]):
		e["goal"] = pp
		_move(a, e, float(s["run"]), dt)
		return true
	if a.clock.hours - float(e["bite_h"]) >= bite_hours(s):
		e["bite_h"] = a.clock.hours
		bite(a, np[0], e)
	return true


## Hurt by a player: wolves give up after enough hits or wounds; others run.
static func hurt(a: GameAuthority, e: Dictionary, dmg: float) -> bool:
	e["hp"] = float(e["hp"]) - dmg
	e["hits"] = int(e.get("hits", 0)) + 1
	if float(e["hp"]) <= 0.0:
		return true
	var s := spec(e["species"])
	if e["species"] == "wolf" or bool(s.get("charge", false)):
		e["bite_h"] = a.clock.hours   # knocked back: no bite straight away
		if int(e["hits"]) >= int(s["flee_after_hits"]) or float(e["hp"]) < float(s["hp"]) * float(s["flee_hp"]):
			e["state"] = "flee"
		elif bool(s.get("charge", false)):
			e["state"] = "charge"
	else:
		e["state"] = "flee"
	return false


static func describe(a: GameAuthority, e: Dictionary) -> String:
	var s := spec(e["species"])
	var t := name_of(e)
	if float(e["hp"]) < float(s["hp"]):
		t += " (wounded)"
	match str(e["state"]):
		"flee":
			t += ", running"
		"hunt":
			t += ", closing in"
		"charge":
			t += ", charging"
		"leave":
			t += ", slinking off"
		_:
			if not active(e["species"], a.clock.hour_of_day()):
				t += ", resting"
	return t
