class_name BloodViews
extends RefCounted
## How a blood drop from a wounded animal (`Wounds`, entity type "blood") is
## drawn: one of the four patterns of the blocky decal atlas
## (`assets/textures/fx/blood_drops_blocky_2x2.png`, `tools/fx/blood_art.py
## --blocky`; question 219, Block's rule that every texture is blocky), a flat
## quad just above the ground, turned and picked by its id, bigger where it
## bled more. It is drawn with nearest filtering so the pixels stay square.
##
## Cheap by design (CLAUDE.md, shared materials): the four quads are shared
## meshes, scaled and turned per node, and the look of a drop's age is one of
## `AGE_STEPS` shared materials (darker, browner and fainter as it dries), so
## a long trail costs no material of its own per drop. `EntityViews` calls
## `refresh` once a game hour to move drops on to the next age step. Client
## side only: the drop's entity carries nothing but where and when ("h"), so
## a co-op client draws the same trail from the replicated entities.

const ATLAS := "res://assets/textures/fx/blood_drops_blocky_2x2.png"
## The soft first version of the decal, kept until Block picks one.
const ATLAS_SOFT := "res://assets/textures/fx/blood_drops_2x2.png"
const AGE_STEPS := 8
const LIFT_M := 0.02   # above the ground, so it doesn't z-fight with it

var _mats: Array = []     # AGE_STEPS shared materials, built on first use
var _built := false
var _quads := {}          # pattern -> shared quad mesh


## The drop's quad half-width in metres: bigger where it bled more.
static func half_m(amount: float) -> float:
	return 0.18 + 0.14 * clampf(amount, 0.0, 1.0)


## Which of the four patterns, and how far it is turned (radians), from the id.
static func variant(id: int) -> int:
	return int(WorldGenerator.hash3(id, 3, 0, 8811) * 4.0) % 4


static func yaw(id: int) -> float:
	return WorldGenerator.hash3(id, 4, 0, 8811) * TAU


## 0 (fresh) to AGE_STEPS - 1 (nearly gone) for a drop laid at game hour `h`
## when the clock reads `now` and it fades over `fade_h` hours.
static func age_step(now: float, h: float, fade_h: float) -> int:
	var fresh := clampf(1.0 - (now - h) / maxf(0.01, fade_h), 0.0, 1.0)
	return clampi(int((1.0 - fresh) * float(AGE_STEPS)), 0, AGE_STEPS - 1)


## Put a blood drop's quad on `mi` and return the shared material for its age.
## Null when the atlas is missing (the caller draws plain splashes).
func build(e: Dictionary, mi: MeshInstance3D, now: float) -> Material:
	var mats := _materials()
	if mats.is_empty():
		return null
	var id := int(e.get("id", 0))
	mi.mesh = _quad(variant(id))
	var half := half_m(float(e.get("amount", 0.5)))
	mi.scale = Vector3(half, 1.0, half)
	mi.rotation.y = yaw(id)
	mi.position.y = LIFT_M
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mats[age_step(now, float(e.get("h", 0.0)), float(Wounds.cfg().get("fade_h", 24.0)))]


## Move every drop in `drops` (entity id -> its MeshInstance3D) on to the
## material of its current age. Cheap: a lookup and an assignment each.
func refresh(drops: Dictionary, entities: EntityManager, now: float) -> void:
	var mats := _materials()
	if mats.is_empty():
		return
	var fade_h := float(Wounds.cfg().get("fade_h", 24.0))
	for id in drops:
		var e := entities.get_entity(id)
		var mi: MeshInstance3D = drops[id]
		if e.is_empty() or not is_instance_valid(mi):
			continue
		var m: Material = mats[age_step(now, float(e.get("h", 0.0)), fade_h)]
		if mi.material_override != m:
			mi.material_override = m


## The materials and quads are built once and kept on this object (the
## `EntityViews` that owns it), not in Engine metadata, so they go with the
## renderer; an empty array means there is no atlas.
func _materials() -> Array:
	if _built:
		return _mats
	_built = true
	var tex: Texture2D = null
	if ResourceLoader.exists(ATLAS):
		tex = load(ATLAS)
	if tex != null:
		for s in AGE_STEPS:
			var age := float(s) / float(AGE_STEPS - 1)
			var m := StandardMaterial3D.new()
			m.roughness = 0.45
			m.albedo_texture = tex
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1, 1, 1).lerp(Color(0.55, 0.42, 0.36), age)
			m.albedo_color.a = lerpf(1.0, 0.55, age)
			_mats.append(m)
	return _mats


func _quad(v: int) -> Mesh:
	if _quads.has(v):
		return _quads[v]
	var u0 := 0.5 * float(v % 2)
	var v0 := 0.5 * float(v / 2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for tri in [[0, 1, 2], [0, 2, 3]]:   # clockwise seen from above: the front face in Godot
		for k in tri:
			var c: Vector2 = corners[k]
			st.set_uv(Vector2(u0 + (c.x + 1.0) * 0.25, v0 + (c.y + 1.0) * 0.25))
			st.add_vertex(Vector3(c.x, 0.0, c.y))
	var m := st.commit()
	_quads[v] = m
	return m
