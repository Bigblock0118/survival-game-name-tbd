class_name PlayerRig
extends RefCounted
## What other players' bodies do between actions (asked for by Block,
## question 176): a walk and run cycle from how fast they move, a slow breath
## standing still, a swim stroke in deep water, sitting down by a burning
## fire, and crouching while they work a workpiece. RemotePlayers keeps one
## state dictionary per player and calls step() each frame; the pose it
## returns goes under the action motions (ActionMotions.pose's base).
## Numbers in data/motions.json "stances". Visual only: render clock, and it
## reads the world and entities but changes nothing.


static func cfg() -> Dictionary:
	return (GameData.motions().get("stances", {}) as Dictionary)


## A fresh state for one player.
static func new_state() -> Dictionary:
	return {"speed": 0.0, "phase": 0.0, "t": 0.0, "still_s": 0.0, "worked_s": 999.0, "work": {}, "last": null, "stance": "stand"}


## A held pose from the data as joint -> Vector3 (degrees; hips_pos metres).
static func held(name: String) -> Dictionary:
	var out := {}
	var d: Dictionary = cfg().get(name, {})
	for j in d:
		var a: Array = d[j]
		out[j] = Vector3(float(a[0]), float(a[1]), float(a[2]))
	return out


## Which stance a player is in: "climb" (holding on to a rope ladder; Block,
## question 1745), "swim", "sneak" (holding the sneak key, Block's question
## 216: crouched, walking or still), "sit", "crouch" (or "work": fitted to the
## job, `st.work`, WorkFit), "move" or "stand".
## near_fire: a burning fire within the stance's fire_m; deep: in water deeper
## than chest height; seated: sitting in a dugout canoe (Canoes), always "sit".
static func stance_of(st: Dictionary, near_fire: bool, deep: bool, sneak := false, climb := false, seated := false) -> String:
	var c := cfg()
	if climb:
		return "climb"
	if seated:
		return "sit"
	if deep:
		return "swim"
	if sneak:
		return "sneak"
	if float(st["speed"]) > 0.4:
		return "move"
	if float(st["worked_s"]) < float(c.get("crouch_s", 2.5)):
		return "crouch" if (st.get("work", {}) as Dictionary).is_empty() else "work"
	if near_fire and float(st["still_s"]) >= float(c.get("sit_after_s", 3.0)):
		return "sit"
	return "stand"


## Advance a player's state to where they now stand and give the pose for this
## frame (joint -> degrees, "hips_pos" -> metres) and the body's face-down tilt
## in radians (swimming): {"pose", "tilt"}.
static func step(st: Dictionary, pos: Vector3, delta: float, near_fire: bool, deep: bool, sneak := false, climb := false, seated := false) -> Dictionary:
	var c := cfg()
	st["t"] = float(st["t"]) + delta
	if st["last"] != null and delta > 0.0:
		var last: Vector3 = st["last"]
		# A respawn or large network correction is not a sprint or climb.
		if pos.distance_to(last) > 4.0:
			st["speed"] = 0.0
			st["phase"] = 0.0
			st["rise"] = 0.0
			st.erase("displayed")
			st.erase("blend_from")
		else:
			st["rise"] = float(st.get("rise", 0.0)) + absf(pos.y - last.y)
			var v := Vector2(pos.x - last.x, pos.z - last.z).length() / delta
			st["speed"] = lerpf(float(st["speed"]), minf(v, 12.0), 1.0 - exp(-8.0 * delta))
	st["last"] = pos
	var speed: float = st["speed"]
	st["still_s"] = 0.0 if speed > 0.4 else float(st["still_s"]) + delta
	st["worked_s"] = float(st["worked_s"]) + delta
	var stance := stance_of(st, near_fire, deep, sneak, climb, seated)
	var previous := str(st["stance"])
	st["stance"] = stance
	var g: Dictionary = c.get("gait", {})
	st["phase"] = fmod(float(st["phase"]) + delta * speed / maxf(0.2, float(g.get("stride_m", 1.5))) * TAU, TAU * 64.0)
	var p: float = st["phase"]
	var target := _stance_pose(c, st, stance, g, p, speed)
	# Transition from the last displayed pose, even when a second change
	# interrupts a blend. A newly visible player starts in the correct stance.
	var refit := bool(st.get("refit", false))   # a job at another height
	st.erase("refit")
	if st.has("displayed") and (previous != stance or refit):
		st["blend_from"] = st["displayed"]
		st["blend_s"] = 0.0
	if st.has("blend_from"):
		var duration := maxf(0.01, float(c.get("transition_s", 0.24)))
		st["blend_s"] = float(st["blend_s"]) + delta
		var w := clampf(float(st["blend_s"]) / duration, 0.0, 1.0)
		if w >= 1.0:
			st.erase("blend_from")
		else:
			target = _blend_stance(st["blend_from"], target, smoothstep(0.0, 1.0, w))
	st["displayed"] = target
	return target


static func _blend_stance(from: Dictionary, to: Dictionary, w: float) -> Dictionary:
	var a: Dictionary = from["pose"]
	var b: Dictionary = to["pose"]
	var pose := {}
	for j in a.keys() + b.keys():
		pose[j] = (a.get(j, Vector3.ZERO) as Vector3).lerp(b.get(j, Vector3.ZERO), w)
	return {"pose": pose, "tilt": lerpf(float(from["tilt"]), float(to["tilt"]), w)}


static func _stance_pose(c: Dictionary, st: Dictionary, stance: String, g: Dictionary, p: float, speed: float) -> Dictionary:
	match stance:
		"swim":
			var sw: Dictionary = c.get("swim", {})
			var pose := {}
			for j in (sw.get("pose", {}) as Dictionary):
				var a: Array = sw["pose"][j]
				pose[j] = Vector3(float(a[0]), float(a[1]), float(a[2]))
			var k := float(sw.get("stroke", 45.0)) * sin(float(st["t"]) * 2.4)
			pose["shoulder_l"] = (pose.get("shoulder_l", Vector3.ZERO) as Vector3) + Vector3(k, 0, 0)
			pose["shoulder_r"] = (pose.get("shoulder_r", Vector3.ZERO) as Vector3) + Vector3(k, 0, 0)
			pose["hip_l"] = Vector3(k * 0.4, 0, 0)
			pose["hip_r"] = Vector3(-k * 0.4, 0, 0)
			return {"pose": pose, "tilt": deg_to_rad(float(sw.get("tilt", 70.0)))}
		"climb":
			return {"pose": _climb(c.get("climb", {}), float(st.get("rise", 0.0))), "tilt": 0.0}
		"sit", "crouch":
			return {"pose": held(stance), "tilt": 0.0}
		"work":
			return {"pose": st["work"], "tilt": 0.0}
		"sneak":
			return {"pose": _sneak(c.get("sneak", {}), _gait(g, p, speed)), "tilt": 0.0}
		"move":
			return {"pose": _gait(g, p, speed), "tilt": 0.0}
	return {"pose": _idle(c.get("idle", {}), float(st["t"])), "tilt": 0.0}


## The walk-to-run cycle at phase p and speed (m/s).
static func _gait(g: Dictionary, p: float, speed: float) -> Dictionary:
	var w := clampf(speed / 1.2, 0.0, 1.0)                                       # into the stride
	var run := clampf((speed - 2.0) / maxf(0.1, float(g.get("run_m_s", 4.2)) - 2.0), 0.0, 1.0)
	var hip := lerpf(float(g.get("walk_hip", 26.0)), float(g.get("run_hip", 42.0)), run) * w
	var knee := lerpf(float(g.get("walk_knee", 30.0)), float(g.get("run_knee", 70.0)), run) * w
	var arm := lerpf(float(g.get("walk_arm", 20.0)), float(g.get("run_arm", 45.0)), run) * w
	var elbow := lerpf(-10.0, float(g.get("run_elbow", -70.0)), run) * w
	var lean := lerpf(float(g.get("walk_lean", 3.0)), float(g.get("run_lean", 12.0)), run) * w
	var s := sin(p)
	var twist := lerpf(float(g.get("walk_twist", 5.0)), float(g.get("run_twist", 9.0)), run) * w * s
	var sway := float(g.get("sway_m", 0.018)) * w * cos(p)
	return {
		"hip_l": Vector3(-hip * s, 0, 0), "hip_r": Vector3(hip * s, 0, 0),
		# A knee bends as its leg swings through, forward of the body.
		"knee_l": Vector3(knee * maxf(0.0, sin(p + 1.2)), 0, 0), "knee_r": Vector3(knee * maxf(0.0, -sin(p + 1.2)), 0, 0),
		"shoulder_l": Vector3(arm * s, 0, 0), "shoulder_r": Vector3(-arm * s, 0, 0),
		"elbow_l": Vector3(elbow - 8.0 * w * maxf(0, -s), 0, 0), "elbow_r": Vector3(elbow - 8.0 * w * maxf(0, s), 0, 0),
		"hips": Vector3(0, twist * 0.6, 0),
		"torso": Vector3(lean, -twist, -sway * 90.0),
		"neck": Vector3(-lean * 0.65, twist * 0.4, sway * 90.0),
		"hips_pos": Vector3(sway, -float(g.get("bob_m", 0.03)) * w * (1.0 + run) * absf(s), 0),
	}


## Climbing a ladder (Block, question 1745): facing the rungs, hands up on
## them and knees bent on a lower rung; going up or down, each hand reaches
## for the next rung with the other side's foot, one hand-over-hand cycle
## every two rungs climbed. `rise` is how far the body has moved up or down.
static func _climb(k: Dictionary, rise: float) -> Dictionary:
	var pose := {}
	var base: Dictionary = k.get("pose", {})
	for j in base:
		var a: Array = base[j]
		pose[j] = Vector3(float(a[0]), float(a[1]), float(a[2]))
	var s := sin(rise / maxf(0.1, float(k.get("cycle_m", 0.6))) * TAU)
	var reach := float(k.get("reach", 25.0)) * s
	var stepk := float(k.get("step", 25.0)) * s
	pose["shoulder_l"] = (pose.get("shoulder_l", Vector3.ZERO) as Vector3) + Vector3(-reach, 0, 0)
	pose["shoulder_r"] = (pose.get("shoulder_r", Vector3.ZERO) as Vector3) + Vector3(reach, 0, 0)
	pose["elbow_l"] = (pose.get("elbow_l", Vector3.ZERO) as Vector3) + Vector3(reach * 0.8, 0, 0)
	pose["elbow_r"] = (pose.get("elbow_r", Vector3.ZERO) as Vector3) + Vector3(-reach * 0.8, 0, 0)
	pose["hip_l"] = (pose.get("hip_l", Vector3.ZERO) as Vector3) + Vector3(stepk, 0, 0)
	pose["hip_r"] = (pose.get("hip_r", Vector3.ZERO) as Vector3) + Vector3(-stepk, 0, 0)
	pose["knee_l"] = (pose.get("knee_l", Vector3.ZERO) as Vector3) + Vector3(-stepk * 1.4, 0, 0)
	pose["knee_r"] = (pose.get("knee_r", Vector3.ZERO) as Vector3) + Vector3(stepk * 1.4, 0, 0)
	return pose


## Sneaking: the walk cycle (or standing) bent low, hips down, knees bent.
static func _sneak(k: Dictionary, gait: Dictionary) -> Dictionary:
	var pose := gait.duplicate()
	var hp: Array = k.get("hips_pos", [0, -0.28, 0])
	pose["hips_pos"] = (pose.get("hips_pos", Vector3.ZERO) as Vector3) + Vector3(float(hp[0]), float(hp[1]), float(hp[2]))
	for j in ["torso", "neck"]:
		var a: Array = k.get(j, [0, 0, 0])
		pose[j] = (pose.get(j, Vector3.ZERO) as Vector3) + Vector3(float(a[0]), float(a[1]), float(a[2]))
	for side in ["_l", "_r"]:
		pose["hip" + side] = (pose.get("hip" + side, Vector3.ZERO) as Vector3) + Vector3(float(k.get("hip", -35.0)), 0, 0)
		pose["knee" + side] = (pose.get("knee" + side, Vector3.ZERO) as Vector3) + Vector3(float(k.get("knee", 50.0)), 0, 0)
	return pose


## Standing still: a slow breath in the chest and arms.
static func _idle(i: Dictionary, t: float) -> Dictionary:
	var b := sin(t * TAU / maxf(0.5, float(i.get("breath_s", 4.0))))
	var a := float(i.get("arms", 2.5)) * b
	return {"torso": Vector3(-float(i.get("torso", 1.5)) * b, 0, 0),
		"shoulder_l": Vector3(0, 0, a), "shoulder_r": Vector3(0, 0, -a)}
