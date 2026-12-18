class_name WetLook
extends RefCounted
## How wet a player looks (asked for by Block, 2026-12-18: "wetness should
## have a visual effect on the character"; first draft). Visual only: reads
## the player's wetness (vitals "wet", 0-100) and never changes the game.
##
## `apply(node, wet)` puts a dark, glossy film over every mesh under `node`
## (a PlayerModel, the first-person hands or the Tab view's model) as a
## material overlay (wet_look.gdshader), and while they are wet enough,
## drops fall from them (`drips`, a CPUParticles3D under the node). Cheap to
## call every frame: it only touches the meshes when the look changes by a
## step.

const SHADER := "res://scripts/player/wet_look.gdshader"
const STEP := 0.05            # redo the overlay when wetness moves this much (0-1)
const DRIP_FROM := 0.35       # drops start falling above this wetness (0-1)
const META := "wet_look"


## The 0-1 wetness a player's vitals show (vitals "wet" is 0-100).
static func share(vitals: Dictionary) -> float:
	return clampf(float(vitals.get("wet", 0.0)) / 100.0, 0.0, 1.0)


## Show `node` (and everything under it) at wetness `wet` (0-1). `drips`
## adds falling drops from the body (off for first-person hands, which have
## their own few) and `drip_at` is where they start, in the node's space.
static func apply(node: Node3D, wet: float, drips := true, drip_at := Vector3(0, 1.0, 0), drip_size := Vector3(0.22, 0.5, 0.14)) -> void:
	if node == null:
		return
	wet = clampf(wet, 0.0, 1.0)
	var shown := float(node.get_meta(META, -1.0))
	var stepped := snappedf(wet, STEP)
	if is_equal_approx(shown, stepped):
		return
	node.set_meta(META, stepped)
	var mat: ShaderMaterial = null
	if stepped > 0.0:
		if node.has_meta(META + "_mat"):
			mat = node.get_meta(META + "_mat")
		else:
			mat = ShaderMaterial.new()
			mat.shader = load(SHADER)
			node.set_meta(META + "_mat", mat)
		mat.set_shader_parameter("wet", stepped)
	_overlay(node, mat)
	var p := node.get_node_or_null("wet_drips") as CPUParticles3D
	if drips and stepped >= DRIP_FROM:
		if p == null:
			p = _make_drips(drip_size)
			p.position = drip_at
			node.add_child(p)
		var n := 6 + roundi(18.0 * clampf((stepped - DRIP_FROM) / (1.0 - DRIP_FROM), 0.0, 1.0))
		if p.amount != n:
			p.amount = n
		p.emitting = true
	elif p != null:
		p.emitting = false


static func _overlay(n: Node, mat: Material) -> void:
	if n is MeshInstance3D and n.name != "wet_drips":
		(n as MeshInstance3D).material_overlay = mat
	for c in n.get_children():
		if c is CPUParticles3D or c is GPUParticles3D or c is Light3D:
			continue
		_overlay(c, mat)


## Small drops falling off the body and clothes.
static func _make_drips(box: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "wet_drips"
	p.amount = 24
	p.lifetime = 0.7
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3.DOWN
	p.spread = 6.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.82, 0.86, 0.92, 0.55)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	return p
