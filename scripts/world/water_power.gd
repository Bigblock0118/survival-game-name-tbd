class_name WaterPower
extends RefCounted
## Flowing water as a power source (asked for by Block: set flowing water up
## so waterwheels plug in easily later). One query for everything that reads
## running water (waterwheels, panning and sluices, mills): what the water
## at a column is doing, how much flows down the channel, and how much power
## a wheel of a kind could take from it. Read-only and static: it changes
## nothing, so it needs no `request_*`, and co-op clients get the same
## answers from their mirrored world. Numbers in data/survival.json "water"
## "power". The wind thread's windmills follow the same shape (watts).
##
## Where the water comes from: the generator's current (`VoxelWorld.flow_at`)
## and water surface for the river and streams, and a dug channel's own
## (WaterRaces); still water (ponds, holes the player let fill) has no current. `flow_mult` is the hook for the seasons
## (spring floods, summer lows, frozen streams): 1 for now (question 166).

const KINDS := ["undershot", "breastshot", "overshot"]


static func cfg() -> Dictionary:
	return GameData.survival_cfg("water").get("power", {})


## What the water at block column (x, z) is doing, at game time `hours`:
## water (bool), kind ("running", "still" or "none"), surface_y (top water
## block, -1 without), surface_m (its height), depth_m, velocity (Vector2, m/s, x and z), speed
## (m/s), dir (unit Vector2 or zero) and slope (metres the surface falls per
## metre downstream, from the generator's levels).
static func sample(w: VoxelWorld, x: int, z: int, hours := 0.0) -> Dictionary:
	var out := {"water": false, "kind": "none", "surface_y": -1, "surface_m": 0.0, "depth_m": 0.0,
		"velocity": Vector2.ZERO, "speed": 0.0, "dir": Vector2.ZERO, "slope": 0.0}
	var top := w.water_surface(x, z)
	var depth := 0.0
	var surface := 0.0
	if top < 0:
		# Water in a channel or hole the player dug (WaterRaces).
		top = WaterRaces.dug_top(w, x, z)
		if top < 0:
			return out
		var sd := WaterRaces.surface_depth(w, x, top, z)
		surface = sd.x
		depth = sd.y
		if depth <= 0.0:
			return out
	else:
		if w.get_block(x, top, z) != VoxelDefs.WATER:
			return out
		surface = float(top + 1)
		var y := top
		while y > 0 and w.get_block(x, y, z) == VoxelDefs.WATER:
			depth += 1.0
			y -= 1
	var v := w.flow_at(x, z) * flow_mult(hours)
	out["water"] = true
	out["surface_y"] = top
	out["surface_m"] = surface
	out["depth_m"] = depth
	out["velocity"] = v
	out["speed"] = v.length()
	if v.length() > 0.01:
		out["kind"] = "running"
		out["dir"] = v.normalized()
		out["slope"] = _slope(w, x, z, v.normalized())
	else:
		out["kind"] = "still"
	return out


## How far the water surface falls per metre downstream: the surface
## slope_m along the current upstream and downstream (following the channel
## a metre at a time), over the distance between (0 where it ends sooner).
static func _slope(w: VoxelWorld, x: int, z: int, dir: Vector2) -> float:
	var d := int(cfg().get("slope_m", 64))
	var up := _follow(w, Vector2(x + 0.5, z + 0.5), -1.0, d)
	var down := _follow(w, Vector2(x + 0.5, z + 0.5), 1.0, d)
	var dist := (up as Vector3).z + (down as Vector3).z
	if dist < 1.0:
		return 0.0
	var ya := w.water_top(floori(up.x), floori(up.y))
	var yb := w.water_top(floori(down.x), floori(down.y))
	return maxf(0.0, float(ya - yb)) / dist


## Walk from p along (way +1) or against (-1) the current for up to n
## metres while there is running water: (x, z, metres walked).
static func _follow(w: VoxelWorld, p: Vector2, way: float, n: int) -> Vector3:
	var walked := 0
	for k in n:
		var v := w.flow_at(floori(p.x), floori(p.y))
		if v.length() < 0.01:
			break
		var q := p + v.normalized() * way
		if w.water_top(floori(q.x), floori(q.y)) < 0 or w.flow_at(floori(q.x), floori(q.y)).length() < 0.01:
			break
		p = q
		walked += 1
	return Vector3(p.x, p.y, walked)


## Water flowing down the channel through column (x, z), m^3 a second: the
## speed times the depth of every water column across the current, walked
## out to the banks (at most discharge_reach blocks each side).
static func discharge_m3s(w: VoxelWorld, x: int, z: int, hours := 0.0) -> float:
	var s := sample(w, x, z, hours)
	if s["kind"] != "running":
		return 0.0
	var dir: Vector2 = s["dir"]
	var across := Vector2(-dir.y, dir.x)
	var reach := int(cfg().get("discharge_reach", 24))
	var q := float(s["speed"]) * float(s["depth_m"])
	for side in [-1.0, 1.0]:
		for k in range(1, reach + 1):
			var cx := floori(x + 0.5 + across.x * k * side)
			var cz := floori(z + 0.5 + across.y * k * side)
			var c := sample(w, cx, cz, hours)
			if not c["water"]:
				break
			# Only the speed along this channel's current counts.
			q += maxf(0.0, (c["velocity"] as Vector2).dot(dir)) * float(c["depth_m"])
	return q


## Power in watts a wheel of `kind` takes at column (x, z):
## undershot: paddles `width_m` wide dipped `dip_m` into the current
## (half the water's kinetic power through the dipped area times the wheel's
## efficiency); breastshot and overshot: `head_m` of fall the builder gives
## the water (a dam or race), on `share` of the channel's discharge.
static func wheel_power_w(w: VoxelWorld, x: int, z: int, kind: String, width_m := 1.0, dip_m := 0.5,
		head_m := 0.0, share := 1.0, hours := 0.0) -> float:
	var c := cfg()
	var rho := float(c.get("water_kg_m3", 1000.0))
	var g := float(c.get("gravity", 9.81))
	var eff := float(c.get(kind + "_eff", 0.0))
	if kind == "undershot":
		var s := sample(w, x, z, hours)
		var v := float(s["speed"])
		var area := width_m * minf(dip_m, float(s["depth_m"]))
		return 0.5 * rho * area * v * v * v * eff
	var q := discharge_m3s(w, x, z, hours)
	if head_m <= 0.0:
		# Beside a dam's spill: its fall and the water over it (Dams); beside
		# a waterfall, its drop on the river's own water.
		var sp := Dams.head_near(w, x, z)
		head_m = sp.y
		if sp.z >= 0.0:
			q = sp.z
		elif q <= 0.0:
			# A wheel on the bank: the river's water running past the fall.
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					q = maxf(q, discharge_m3s(w, x + dx, z + dz, hours))
	return rho * g * q * clampf(share, 0.0, 1.0) * maxf(0.0, head_m) * eff


## How the current changes with the season and the weather at game time
## `hours` (Block, question 166: the current changes, levels stay). Spring
## melt runs strongest and summer weakest, eased between the middles of the
## seasons (`season_mult`), and rain over the last day raises it
## (`rain_gain` times the mean rain). 1 in a fixed climate (tests).
static func flow_mult(hours: float) -> float:
	if Climate.is_fixed():
		return 1.0
	var c: Dictionary = cfg().get("seasonal", {})
	var mults: Dictionary = c.get("season_mult", {})
	var names: Array = Calendar.cfg()["seasons"]
	# Position in the year in seasons, measured from the middle of spring.
	var pos := fposmod(Calendar.day_of_year(hours) / Calendar.season_days() - 0.5, 4.0)
	var i := int(floor(pos))
	var f := pos - float(i)
	f = f * f * (3.0 - 2.0 * f)
	var a := float(mults.get(str(names[i % 4]), 1.0))
	var b := float(mults.get(str(names[(i + 1) % 4]), 1.0))
	var m := lerpf(a, b, f)
	var rain := 0.0
	var n := int(c.get("rain_samples", 5))
	var span := float(c.get("rain_hours", 24.0))
	for k in n:
		rain += Weather.precip(hours - span * float(k) / float(maxi(1, n - 1)))
	m *= 1.0 + float(c.get("rain_gain", 0.6)) * rain / float(maxi(1, n))
	return clampf(m, float(c.get("min", 0.4)), float(c.get("max", 2.0)))
