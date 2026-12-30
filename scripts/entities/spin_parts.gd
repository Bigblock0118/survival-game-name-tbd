class_name SpinParts
extends RefCounted
## Turning parts (mill wheels and sails, shafts, cogs, pulleys, cams, drums,
## the rope walk's whirls), the stamps a stamp mill lifts and a trip hammer's
## helve are moved by the
## graphics card (`voxel_spin.gdshader`), not by GDScript turning each node
## every frame (the efficiency audit, item 9, 2026-12-21: 1,000 turning parts
## took about 2 ms of every frame on the main thread). A part keeps its axis,
## speed and the angle it had at a moment; the shader works the angle out
## from the `spin_time` shader global, and the CPU sends anything only when
## a speed changes (MillViews, DriveViews).
##
## `spin_time` counts seconds from `epoch()`, which starts again every
## REBASE_S so the shader's 32-bit floats stay exact; the views see the new
## epoch and anchor their parts to it again (`rebase`). One part's state is
## a dictionary: node (MeshInstance3D), axis, rate (radians a second), a0
## (its angle at t0, seconds on `now()`), lift and off (a stamp: metres it
## is lifted, and its phase offset). Main thread.

const SHADER := "res://scripts/entities/voxel_spin.gdshader"
const EPOCH_META := "survival_spin_epoch"
const STILL := "still"   # on a turning mesh: the material it has when it doesn't turn (BuildSiteViews)
const REBASE_S := 600.0
## A stamp rises through this share of its half turn, then drops.
const LIFT_SHARE := 0.8


static func now() -> float:
	return Time.get_ticks_usec() / 1000000.0


## When the shader clock last started from 0, on `now()`.
static func epoch() -> float:
	if not Engine.has_meta(EPOCH_META):
		Engine.set_meta(EPOCH_META, now())
	return float(Engine.get_meta(EPOCH_META))


## Once a frame, before the views: set the shader clock, starting it again
## from 0 every REBASE_S.
static func tick() -> void:
	var t := now()
	var e := epoch()
	if t - e >= REBASE_S:
		e = t
		Engine.set_meta(EPOCH_META, e)
	RenderingServer.global_shader_parameter_set("spin_time", t - e)


## The shared mesh `base` (cached under `key`) drawn with the turning shader,
## its look taken from base's own voxel material.
static func mesh(key: String, base: Mesh) -> Mesh:
	return VoxelShapes.cached("spin." + key, func() -> Mesh:
		var m := base.duplicate() as ArrayMesh
		var was := base.surface_get_material(0) as ShaderMaterial
		var sm := ShaderMaterial.new()
		sm.shader = load(SHADER)
		for k in ["albedo", "texel", "amount"]:
			if was != null and was.get_shader_parameter(k) != null:
				sm.set_shader_parameter(k, was.get_shader_parameter(k))
		m.surface_set_material(0, sm)
		m.set_meta(STILL, was)
		return m)


## A part of mesh `base` (key `key`) turning about its own origin on `axis`,
## or lifted `lift` metres with phase offset `off` (a stamp), or, with `lift`
## below 0, stroked up and down -lift metres by a crank (a saw's sash), or,
## with `rock`, rocked about `axis` through `rock` radians twice a turn and
## dropped back (a trip hammer's helve; `off` its phase). Its bounds
## cover every angle, and it casts no shadow (a moving shadow redraws the
## shadow map).
static func part(key: String, base: Mesh, axis: Vector3, lift := 0.0, off := 0.0, rock := 0.0) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = mesh(key, base)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := base.get_aabb()
	var r := 0.0
	for i in 8:
		r = maxf(r, box.get_endpoint(i).length())
	if rock != 0.0:
		mi.custom_aabb = AABB(Vector3(-r, -r, -r), Vector3(r, r, r) * 2.0)
	elif lift > 0.0:
		mi.custom_aabb = AABB(box.position, box.size + Vector3(0, lift, 0))
	elif lift < 0.0:
		mi.custom_aabb = AABB(box.position + Vector3(0, lift * 0.5, 0), box.size + Vector3(0, -lift, 0))
	else:
		mi.custom_aabb = AABB(Vector3(-r, -r, -r), Vector3(r, r, r) * 2.0)
	var s := {"node": mi, "axis": axis.normalized(), "rate": 0.0, "a0": 0.0, "t0": now(), "lift": lift, "off": off, "rock": rock}
	_send(s)
	return s


## Its angle now (or at time t on `now()`), radians.
static func angle(s: Dictionary, t := -1.0) -> float:
	if t < 0.0:
		t = now()
	return float(s["a0"]) + float(s["rate"]) * (t - float(s["t0"]))


## A stamp's lift at angle `ang`, metres (the shader does the same).
static func stamp_lift(s: Dictionary, ang: float) -> float:
	var ph := fposmod(ang * 2.0 + float(s["off"]), TAU)
	return float(s["lift"]) * ph / (TAU * LIFT_SHARE) if ph < TAU * LIFT_SHARE else 0.0


## A crank-worked part's rise at angle `ang`, metres from mid stroke (the
## shader does the same): at the top when the crank's angle is 0.
static func stroke_at(s: Dictionary, ang: float) -> float:
	return -float(s["lift"]) * 0.5 * cos(ang + float(s["off"]))


## A rocked part's angle on its axle at angle `ang` (the shader does the
## same): rising through LIFT_SHARE of each half turn, then dropped.
static func rock_at(s: Dictionary, ang: float) -> float:
	var ph := fposmod(ang * 2.0 + float(s["off"]), TAU)
	return float(s.get("rock", 0.0)) * ph / (TAU * LIFT_SHARE) if ph < TAU * LIFT_SHARE else 0.0


## Turn at `rate` from now on, going on from the angle it has reached.
static func set_rate(s: Dictionary, rate: float) -> void:
	var t := now()
	s["a0"] = fposmod(angle(s, t), TAU)
	s["t0"] = t
	s["rate"] = rate
	_send(s)


## Stand at the same angle as `lead` from now on, at its own speed.
static func follow(s: Dictionary, lead: Dictionary) -> void:
	var t := now()
	s["a0"] = fposmod(angle(lead, t), TAU)
	s["t0"] = t
	_send(s)


## Anchor it to the shader clock again (after `epoch()` changed).
static func rebase(s: Dictionary) -> void:
	set_rate(s, float(s["rate"]))


static func _send(s: Dictionary) -> void:
	var mi = s["node"]
	if not is_instance_valid(mi):
		return
	var ax: Vector3 = s["axis"]
	(mi as MeshInstance3D).set_instance_shader_parameter("spin", Vector4(ax.x, ax.y, ax.z, float(s["rate"])))
	(mi as MeshInstance3D).set_instance_shader_parameter("spin_at", Vector2(float(s["a0"]), float(s["t0"]) - epoch()))
	(mi as MeshInstance3D).set_instance_shader_parameter("lift", Vector2(float(s["lift"]), float(s["off"])))
	if float(s.get("rock", 0.0)) != 0.0:
		(mi as MeshInstance3D).set_instance_shader_parameter("rock", float(s["rock"]))
