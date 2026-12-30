class_name LookPitch
extends RefCounted
## Where each player looks up or down (radians, the camera's pitch), so their
## head and back lean that way on other screens (Block's animation notes,
## 2026-12-28). It comes with their position each net tick and is never saved.
## Numbers: data/motions.json "look_lean".

const META := "look_pitch"   # pid -> radians, on the authority (LoadReset)


static func keep(a: GameAuthority, pid: int, pitch: float) -> void:
	if not is_finite(pitch):
		return
	var d: Dictionary = a.get_meta(META, {})
	d[pid] = clampf(pitch, -1.6, 1.6)
	a.set_meta(META, d)


static func of(a: GameAuthority, pid: int) -> float:
	return float((a.get_meta(META, {}) as Dictionary).get(pid, 0.0))


## The joint turns (degrees, over whatever pose the body has) for a pitch.
## Looking down leans forward.
static func lean(pitch: float) -> Dictionary:
	var c: Dictionary = GameData.motions().get("look_lean", {})
	var max_deg := float(c.get("max_deg", 25.0))
	var deg := clampf(-rad_to_deg(pitch), -max_deg, max_deg)
	return {"torso": Vector3(deg * float(c.get("torso", 0.4)), 0, 0), "neck": Vector3(deg * float(c.get("neck", 0.6)), 0, 0)}
