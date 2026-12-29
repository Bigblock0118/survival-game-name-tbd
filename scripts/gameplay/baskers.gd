class_name Baskers
extends RefCounted
## The pond turtle (picked by Kyle, 2026-12-28): it lies in the sun at the
## water's edge and slips under when anyone comes near, then climbs out again
## at the same spot once it is quiet. State "dive" while it is in the water or
## on its way, with "bask" (where it lies), "under" (where it hides) and
## "back_h". Host only, from Animals.step; numbers in the species' "slips_in".


static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var c: Dictionary = Animals.spec(e["species"]).get("slips_in", {})
	if c.is_empty() or Husbandry.is_kept(e):
		return false
	var pos: Vector3 = e["pos"]
	var np := Animals._nearest_player(a, pos)
	var close: bool = np[0] >= 0 and float(np[1]) < Animals.flee_distance(a, e)
	if str(e["state"]) != "dive":
		if not close and str(e["state"]) != "flee":
			return false
		var w = _water_near(a, pos, float(c.get("look_m", 7.0)))
		if w == null:
			return false   # no water to reach: it crawls off like other prey
		e["bask"] = pos
		e["under"] = w
		e["state"] = "dive"
		e["back_h"] = a.clock.hours + _hide_h(a, e, c)
	if close:
		e["back_h"] = maxf(float(e.get("back_h", 0.0)), a.clock.hours + _hide_h(a, e, c))
	var home := a.clock.hours >= float(e.get("back_h", 0.0))
	var to: Vector3 = e["bask"] if home else e["under"]
	var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
	var d := flat.length()
	if d < 0.05:
		if home:
			e["state"] = "idle"
			e["until_h"] = a.clock.hours + 0.5
			for k in ["bask", "under", "back_h"]:
				e.erase(k)
		return true
	var s := Animals.spec(e["species"])
	var nxt := pos + flat / d * minf(d, float(s["walk"] if home else s["run"]) * dt)
	nxt.y = a.world.ground_height_at(nxt.x, nxt.z, pos.y + 1.1)   # along the bank and the bed
	e["pos"] = nxt
	e["yaw"] = atan2(flat.x, flat.z)
	a.entities.moved(int(e["id"]))
	return true


static func _hide_h(a: GameAuthority, e: Dictionary, c: Dictionary) -> float:
	var r: Array = c.get("under_h", [0.15, 0.4])
	return lerpf(float(r[0]), float(r[1]), Animals._rand(e, a, 9651))


## The nearest spot on the bed with water over it, or null.
static func _water_near(a: GameAuthority, pos: Vector3, look: float) -> Variant:
	var r := 1.0
	while r <= look:
		for k in 12:
			var ang := TAU * k / 12.0
			var x := pos.x + cos(ang) * r
			var z := pos.z + sin(ang) * r
			if Animals.water_spot(a, x, z, 0.5) != null:
				return Vector3(x, a.world.ground_height_at(x, z, pos.y + 1.1), z)
		r += 1.0
	return null
