class_name AnimalModels
extends RefCounted

## Wildlife models (M4.1 batch 1: hare, grouse, brown trout, wolf), built from
## joined primitives in real metres, like HeldModels. A model faces +Z with
## its feet at y 0 (a fish is centred on y 0, its swimming depth). Fur,
## feathers and skin come from the texture array (surface.fur_hare,
## surface.fur_wolf, surface.feathers_grouse, surface.skin_trout and
## surface.flesh) through surface_textured.gdshader; small parts such as
## eyes and noses are flat colours.
##
## build(e) takes an "animal" entity (live model with an AnimalRig that moves
## the legs, head and tail from how fast EntityViews moves it) or a
## "carcass" entity (lying on its side; skinned or plucked once its first
## butchery step is done, smaller once gutted, darker as it goes off).

const SURFACE_SHADER := "res://scripts/entities/surface_textured.gdshader"
const META := "survival_animal_model_materials"
const SPECIES := ["hare", "grouse", "trout", "wolf"]

## Per species: texture layer, tiles per metre, and tints for the roles
## fur (main coat), pale (belly, muzzle, throat) and dark (tips, wings, fins).
const LOOK := {
	"hare": {"layer": "surface.fur_hare", "tiles": 7.0, "flat": Color(0.55, 0.47, 0.36),
		"fur": Color(1, 1, 1), "pale": Color(1.5, 1.42, 1.32), "dark": Color(0.55, 0.5, 0.45)},
	"grouse": {"layer": "surface.feathers_grouse", "tiles": 8.0, "flat": Color(0.4, 0.32, 0.24),
		"fur": Color(1, 1, 1), "pale": Color(1.25, 1.18, 1.08), "dark": Color(0.62, 0.58, 0.55)},
	"trout": {"layer": "surface.skin_trout", "tiles": 7.0, "flat": Color(0.48, 0.5, 0.42),
		"fur": Color(0.74, 0.68, 0.52), "pale": Color(1.0, 0.95, 0.78), "dark": Color(0.6, 0.54, 0.42)},
	"wolf": {"layer": "surface.fur_wolf", "tiles": 3.5, "flat": Color(0.42, 0.4, 0.37),
		"fur": Color(0.72, 0.7, 0.68), "pale": Color(1.0, 0.95, 0.85), "dark": Color(0.4, 0.38, 0.36)},
}
const EYE := Color(0.05, 0.04, 0.03)
const NOSE := Color(0.1, 0.09, 0.08)
const WHITE := Color(0.78, 0.76, 0.72)
const COMB := Color(0.72, 0.16, 0.1)
const BEAK := Color(0.2, 0.18, 0.16)
const LEGS := Color(0.45, 0.4, 0.36)
const PLUCKED := Color(0.55, 0.4, 0.34)


static func has_model(species: String) -> bool:
	return species in SPECIES


## The model for an "animal" or "carcass" entity, or null for a species
## without one. steps_total: the carcass's number of butchery steps (from
## Butchery.steps(e).size()), so its look follows the work done.
static func build(e: Dictionary, steps_total := 0) -> Node3D:
	var sp := String(e.get("species", ""))
	if not has_model(sp):
		return null
	var dead := String(e.get("type", "animal")) == "carcass"
	var step := int(e.get("step", 0)) if dead else 0
	var ctx := {
		"sp": sp,
		"skinned": dead and step >= 1,
		"gutted": dead and (step >= 2 or (steps_total > 0 and step >= steps_total)),
		"mul": Color.WHITE,
	}
	if dead:
		# Going off: duller and greyer-green, darker still once rotten.
		var spoil := clampf(float(e.get("spoil", 0.0)) - 0.6, 0.0, 1.4) / 1.4
		ctx["mul"] = Color.WHITE.lerp(Color(0.55, 0.58, 0.42), spoil)
	var root: Node3D
	if dead:
		root = Node3D.new()
	else:
		root = AnimalRig.new()
		(root as AnimalRig).jitter = float(int(e.get("id", 0)) % 97) * 0.37
	root.name = "Animal_" + sp
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var rig: AnimalRig = root as AnimalRig
	match sp:
		"hare":
			_hare(body, ctx, rig)
		"grouse":
			_grouse(body, ctx, rig)
		"trout":
			_trout(body, ctx, rig)
		"wolf":
			_wolf(body, ctx, rig)
	if dead:
		_lay_down(body, sp, ctx)
	return root


## Lay a carcass on its right side, resting on the ground.
static func _lay_down(body: Node3D, sp: String, ctx: Dictionary) -> void:
	var size: Vector3 = {"hare": Vector3(0.22, 0.3, 0.5), "grouse": Vector3(0.2, 0.3, 0.4),
		"trout": Vector3(0.08, 0.1, 0.35), "wolf": Vector3(0.35, 0.8, 1.1)}[sp]
	var sc := Vector3(0.85, 0.85, 1.0) if bool(ctx["gutted"]) else Vector3.ONE
	var centre_y := 0.0 if sp == "trout" else size.y * 0.5
	var b := Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(sc)
	# Rotating about Z puts the old +Y along -X: shift the body's middle back
	# over the entity position and rest its side on the ground.
	body.transform = Transform3D(b, Vector3(centre_y, size.x * 0.5 * sc.x, 0.0))
	for c in body.get_children():
		if c.name.begins_with("LegF"):
			(c as Node3D).rotation.x = -0.45
		elif c.name.begins_with("LegH"):
			(c as Node3D).rotation.x = 0.45


# --- materials ---------------------------------------------------------------

static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## The material for a body role: fur, pale or dark (textured), or a flat
## colour for small parts.
static func _m(ctx: Dictionary, role: String) -> Material:
	var sp: String = ctx["sp"]
	var look: Dictionary = LOOK[sp]
	var mul: Color = ctx["mul"]
	var key: String = look["layer"]
	var tint: Color = look.get(role, Color.WHITE)
	var tiles: float = look["tiles"]
	if bool(ctx["skinned"]) and role in ["fur", "pale", "dark"]:
		if sp == "grouse":
			return _flat(PLUCKED * mul)
		key = "surface.flesh"
		tint = Color(0.62, 0.46, 0.45) if role != "dark" else Color(0.5, 0.38, 0.37)
		tiles = 6.0
	return _tex(key, look["flat"], tint * mul, tiles)


static func _tex(key: String, flat: Color, tint: Color, tiles: float) -> Material:
	var cache := _cache()
	var ck := "t|%s|%s|%s" % [key, tint.to_html(), tiles]
	if cache.has(ck):
		return cache[ck]
	var layer := BlockTextures.entity_layer(key)
	var m: Material
	if layer < 0:
		m = _flat(flat * Color(tint.r, tint.g, tint.b).clamp())
	else:
		var w := ShaderMaterial.new()
		w.shader = load(SURFACE_SHADER)
		w.set_shader_parameter("textures", BlockTextures.texture_array())
		w.set_shader_parameter("layer", float(layer))
		w.set_shader_parameter("tint", tint)
		w.set_shader_parameter("flat_colour", flat)
		w.set_shader_parameter("tiles", tiles)
		m = w
	cache[ck] = m
	return m


static func _flat(c: Color, gloss := false) -> Material:
	var cache := _cache()
	var ck := "f|%s|%s" % [c.to_html(), gloss]
	if cache.has(ck):
		return cache[ck]
	var sm := StandardMaterial3D.new()
	sm.albedo_color = c
	sm.roughness = 0.3 if gloss else 1.0
	cache[ck] = sm
	return sm


# --- parts -------------------------------------------------------------------

## An ellipsoid with semi-axes r centred at c, turned by rot (Euler, radians).
## The mesh is built at real size (only Z is scaled) so the fur texture keeps
## its density.
static func blob(parent: Node3D, c: Vector3, r: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r.x
	sm.height = r.y * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(1, 1, r.z / r.x)), c)
	parent.add_child(mi)
	return mi


static func _pivot(parent: Node3D, at: Vector3, pname: String) -> Node3D:
	var n := Node3D.new()
	n.name = pname
	n.position = at
	parent.add_child(n)
	return n


static func _eyes(head: Node3D, x: float, y: float, z: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		blob(head, Vector3(x * s, y, z), Vector3(r, r, r), _flat(EYE, true))


static func _legs(rig: AnimalRig, pivots: Array[Node3D], phases: Array[float], stride: float, gait: String) -> void:
	if rig == null:
		return
	rig.gait = gait
	rig.stride_m = stride
	rig.legs = pivots
	rig.leg_phase = PackedFloat32Array(phases)


# --- species -----------------------------------------------------------------

## Brown hare: long body higher at the haunches, long black-tipped ears,
## long hind feet, white scut.
static func _hare(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	blob(b, Vector3(0, 0.165, -0.03), Vector3(0.085, 0.09, 0.17), fur, Vector3(0.15, 0, 0))
	blob(b, Vector3(0, 0.125, 0.0), Vector3(0.068, 0.055, 0.13), pale)
	blob(b, Vector3(0, 0.17, 0.08), Vector3(0.065, 0.075, 0.08), fur)
	for s: float in [-1.0, 1.0]:
		blob(b, Vector3(0.058 * s, 0.155, -0.11), Vector3(0.042, 0.075, 0.08), fur)
	var head := _pivot(b, Vector3(0, 0.215, 0.12), "Head")
	blob(head, Vector3(0, 0.035, 0.05), Vector3(0.048, 0.05, 0.07), fur, Vector3(0.25, 0, 0))
	blob(head, Vector3(0, 0.012, 0.075), Vector3(0.035, 0.03, 0.045), pale)
	blob(head, Vector3(0, 0.022, 0.118), Vector3(0.012, 0.01, 0.008), _flat(NOSE * ctx["mul"]))
	_eyes(head, 0.038, 0.05, 0.07, 0.011)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.02 * s, 0.075, 0.03), "Ear")
		ear.rotation = Vector3(-0.35, 0, -0.18 * s)
		blob(ear, Vector3(0, 0.07, 0), Vector3(0.019, 0.075, 0.008), fur)
		blob(ear, Vector3(0, 0.138, 0), Vector3(0.013, 0.014, 0.0085), _flat(NOSE * ctx["mul"]))
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, 0.19, -0.19), "Tail")
	blob(tail, Vector3(0, 0, -0.02), Vector3(0.028, 0.032, 0.028), _flat(WHITE * ctx["mul"]) if not bool(ctx["skinned"]) else pale)
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(0.035 * s, 0.12, 0.1), "LegF")
		HeldModels.seg(fl, Vector3(0, 0.01, 0), Vector3(0, -0.105, 0.012), 0.017, 0.011, fur, 7)
		blob(fl, Vector3(0, -0.11, 0.025), Vector3(0.014, 0.01, 0.026), fur)
		legs.append(fl)
	for s: float in [-1.0, 1.0]:
		var hl := _pivot(b, Vector3(0.062 * s, 0.12, -0.1), "LegH")
		HeldModels.seg(hl, Vector3(0, 0.0, 0.0), Vector3(0, -0.095, -0.045), 0.024, 0.014, fur, 7)
		HeldModels.seg(hl, Vector3(0, -0.105, -0.05), Vector3(0, -0.11, 0.07), 0.014, 0.011, fur, 7)
		legs.append(hl)
	_legs(rig, legs, [0.0, 0.25, PI, PI + 0.25], 0.35, "bound")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Grouse: plump mottled body, small head with a red brow comb, short dark
## beak, fanned tail, short feathered legs.
static func _grouse(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	blob(b, Vector3(0, 0.15, -0.01), Vector3(0.075, 0.072, 0.14), fur, Vector3(-0.2, 0, 0))
	blob(b, Vector3(0, 0.145, 0.07), Vector3(0.064, 0.07, 0.07), pale)
	for s: float in [-1.0, 1.0]:
		blob(b, Vector3(0.062 * s, 0.165, -0.02), Vector3(0.02, 0.05, 0.11), dark, Vector3(-0.25, 0, 0.1 * s))
	HeldModels.seg(b, Vector3(0, 0.18, 0.08), Vector3(0, 0.235, 0.11), 0.036, 0.026, fur, 8)
	var head := _pivot(b, Vector3(0, 0.24, 0.115), "Head")
	blob(head, Vector3(0, 0.012, 0.012), Vector3(0.03, 0.029, 0.036), fur)
	HeldModels.seg(head, Vector3(0, 0.008, 0.04), Vector3(0, 0.0, 0.064), 0.009, 0.0015, _flat(BEAK), 6)
	_eyes(head, 0.025, 0.02, 0.02, 0.0065)
	if not bool(ctx["skinned"]):
		for s: float in [-1.0, 1.0]:
			blob(head, Vector3(0.022 * s, 0.03, 0.015), Vector3(0.006, 0.0065, 0.013), _flat(COMB * ctx["mul"]))
	var tail := _pivot(b, Vector3(0, 0.165, -0.12), "Tail")
	if not bool(ctx["skinned"]):
		blob(tail, Vector3(0, 0.01, -0.035), Vector3(0.07, 0.012, 0.075), dark, Vector3(-0.35, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.026 * s, 0.09, 0.015), "Leg")
		HeldModels.seg(leg, Vector3(0, 0.0, 0), Vector3(0, -0.085, 0), 0.011, 0.006, pale if not bool(ctx["skinned"]) else _flat(LEGS), 6)
		for t: float in [-0.5, 0.0, 0.5]:
			HeldModels.seg(leg, Vector3(0, -0.086, 0), Vector3(sin(t) * 0.03, -0.088, cos(t) * 0.03), 0.003, 0.002, _flat(LEGS), 4)
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.12, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Brown trout: spindle body, olive back with dark and red spots, pale belly,
## fins, and a tail that beats.
static func _trout(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "dark")
	blob(b, Vector3(0, 0.0, 0.0), Vector3(0.027, 0.04, 0.14), fur)
	blob(b, Vector3(0, -0.017, 0.01), Vector3(0.025, 0.028, 0.1), pale)
	blob(b, Vector3(0, 0.0, 0.1), Vector3(0.026, 0.035, 0.05), fur)
	_eyes(b, 0.022, 0.01, 0.12, 0.007)
	blob(b, Vector3(0, 0.048, 0.0), Vector3(0.004, 0.024, 0.032), fin, Vector3(0.5, 0, 0))
	blob(b, Vector3(0, -0.043, -0.06), Vector3(0.004, 0.016, 0.02), fin)
	for s: float in [-1.0, 1.0]:
		blob(b, Vector3(0.024 * s, -0.026, 0.07), Vector3(0.018, 0.004, 0.024), fin, Vector3(0, 0, 0.4 * s))
	var tail := _pivot(b, Vector3(0, 0, -0.08), "Tail")
	blob(tail, Vector3(0, 0.0, -0.045), Vector3(0.016, 0.026, 0.06), fur)
	blob(tail, Vector3(0, 0.0, -0.115), Vector3(0.004, 0.045, 0.028), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Grey wolf: deep chest, pale muzzle, throat and belly, upright ears, long
## legs, bushy dark-tipped tail.
static func _wolf(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	blob(b, Vector3(0, 0.56, 0.17), Vector3(0.14, 0.17, 0.23), fur)
	blob(b, Vector3(0, 0.55, -0.13), Vector3(0.12, 0.13, 0.26), fur)
	blob(b, Vector3(0, 0.47, 0.04), Vector3(0.1, 0.075, 0.28), pale)
	blob(b, Vector3(0, 0.57, -0.33), Vector3(0.115, 0.12, 0.12), fur)
	blob(b, Vector3(0, 0.52, 0.33), Vector3(0.09, 0.12, 0.08), pale)
	blob(b, Vector3(0, 0.64, 0.1), Vector3(0.11, 0.06, 0.26), dark)
	HeldModels.seg(b, Vector3(0, 0.6, 0.3), Vector3(0, 0.72, 0.44), 0.1, 0.075, fur, 10)
	var head := _pivot(b, Vector3(0, 0.73, 0.44), "Head")
	blob(head, Vector3(0, 0.03, 0.05), Vector3(0.078, 0.075, 0.095), fur)
	for s: float in [-1.0, 1.0]:
		blob(head, Vector3(0.06 * s, 0.0, 0.03), Vector3(0.03, 0.05, 0.06), pale)
	HeldModels.seg(head, Vector3(0, 0.005, 0.1), Vector3(0, -0.012, 0.235), 0.048, 0.026, pale, 9)
	blob(head, Vector3(0, -0.008, 0.24), Vector3(0.017, 0.014, 0.014), _flat(NOSE * ctx["mul"], true))
	_eyes(head, 0.043, 0.055, 0.115, 0.01)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.045 * s, 0.09, 0.03), "Ear")
		ear.rotation = Vector3(-0.15, 0, -0.2 * s)
		HeldModels.seg(ear, Vector3(0, 0, 0), Vector3(0, 0.085, -0.01), 0.03, 0.003, fur, 6)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, 0.6, -0.42), "Tail")
	HeldModels.seg(tail, Vector3(0, 0, 0), Vector3(0, -0.15, -0.13), 0.045, 0.06, fur, 9)
	HeldModels.seg(tail, Vector3(0, -0.15, -0.13), Vector3(0, -0.3, -0.19), 0.06, 0.025, dark, 9)
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(0.08 * s, 0.5, 0.24), "LegF")
		HeldModels.seg(fl, Vector3(0, 0.02, 0), Vector3(0, -0.22, -0.02), 0.06, 0.038, fur, 8)
		HeldModels.seg(fl, Vector3(0, -0.22, -0.02), Vector3(0, -0.46, 0.0), 0.034, 0.026, pale, 8)
		blob(fl, Vector3(0, -0.475, 0.02), Vector3(0.028, 0.02, 0.04), pale)
		legs.append(fl)
	for s: float in [-1.0, 1.0]:
		var hl := _pivot(b, Vector3(0.08 * s, 0.52, -0.32), "LegH")
		HeldModels.seg(hl, Vector3(0, 0.02, 0), Vector3(0, -0.18, 0.08), 0.08, 0.048, fur, 8)
		HeldModels.seg(hl, Vector3(0, -0.18, 0.08), Vector3(0, -0.33, -0.06), 0.044, 0.03, fur, 8)
		HeldModels.seg(hl, Vector3(0, -0.33, -0.06), Vector3(0, -0.48, -0.03), 0.028, 0.024, pale, 8)
		blob(hl, Vector3(0, -0.495, -0.01), Vector3(0.028, 0.02, 0.04), pale)
		legs.append(hl)
	_legs(rig, legs, [0.0, PI, PI, 0.0], 0.9, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears
