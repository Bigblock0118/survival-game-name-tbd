class_name ModelFade
## Plant and ground item models that fade by distance from the camera
## (fade_dither.gdshaderinc), so a model and the sprite or shape that stands
## in for it further off hand over by a dither instead of swapping (Block,
## 2026-12-19: plants popped in). Look only.
##
## Each instance carries its own band of distances (`band`, the MultiMesh's
## custom data), so the models keep the materials they share with the same
## things held or placed. The game's own model shaders (FADING) read it. A
## plain material from a pack file doesn't, so a model with one is copied
## with pack_tree.gdshader in its place, like the pack trees. A material
## that can't be carried over (see-through, glowing, unlit, another shader)
## is left as it is and that part doesn't fade.

const PLAIN_SHADER := "res://scripts/entities/pack_tree.gdshader"
## Shaders that include fade_dither.gdshaderinc and read the instance's band.
const FADING := [
	"res://scripts/entities/voxel_pixel.gdshader",
	"res://scripts/entities/surface_textured.gdshader",
	PLAIN_SHADER,
]
## "Always there" for one end of a band.
const NO_FADE_IN := Vector2(-2.0, -1.0)


## What marks custom data as a band (added to its last number), so the
## shaders don't take anything else's custom data for one.
const MARK := 1000.0


## An instance's band as MultiMesh custom data: shown from fade_in.x
## (nothing) to fade_in.y (all), hidden from fade_out.x (all) to fade_out.y
## (nothing), metres from the camera.
static func band(fade_in: Vector2, fade_out: Vector2) -> Color:
	return Color(fade_in.x, fade_in.y, fade_out.x, MARK + maxf(fade_out.y, 0.0))


## `src` as it is when all its materials read the band, else a copy with the
## plain ones swapped (`cache`, kept by the caller, shares the swapped
## materials between models: materials must not outlive the renderer).
static func mesh(src: Mesh, cache: Dictionary) -> Mesh:
	if src == null:
		return null
	var plain := false
	for s in src.get_surface_count():
		plain = plain or _swapped(src.surface_get_material(s), cache) != src.surface_get_material(s)
	if not plain:
		return src
	var out := ArrayMesh.new()
	var am := src as ArrayMesh
	for s in src.get_surface_count():
		var prim := am.surface_get_primitive_type(s) if am != null else Mesh.PRIMITIVE_TRIANGLES
		out.add_surface_from_arrays(prim, src.surface_get_arrays(s))
		out.surface_set_material(s, _swapped(src.surface_get_material(s), cache))
	return out


## True when material `m` reads an instance's band.
static func fades(m: Material) -> bool:
	var sm := m as ShaderMaterial
	return sm != null and sm.shader != null and FADING.has(sm.shader.resource_path)


## True when pack_tree.gdshader can draw a plain material as it looks:
## lit, opaque or cut out, nothing glowing.
static func can_carry(bm: BaseMaterial3D) -> bool:
	if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or bm.emission_enabled:
		return false
	return bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR


## The material to draw `m` with: itself, or pack_tree.gdshader with a plain
## material's look (white when there is none).
static func _swapped(m: Material, cache: Dictionary) -> Material:
	var bm := m as BaseMaterial3D
	if fades(m) or (m != null and (bm == null or not can_carry(bm))):
		return m
	var key := m.get_instance_id() if m != null else 0
	if cache.has(key):
		return cache[key]
	var mat := ShaderMaterial.new()
	mat.shader = load(PLAIN_SHADER)
	mat.set_shader_parameter("has_tex", false)
	if bm != null:
		var crisp := bm.texture_filter in [BaseMaterial3D.TEXTURE_FILTER_NEAREST, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC]
		if crisp and bm.albedo_texture != null:   # pixel art stays crisp
			mat.set_shader_parameter("albedo_px", bm.albedo_texture)
			mat.set_shader_parameter("px_tex", true)
		else:
			mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
			mat.set_shader_parameter("has_tex", bm.albedo_texture != null)
		mat.set_shader_parameter("albedo_color", bm.albedo_color)
		mat.set_shader_parameter("scissor", bm.alpha_scissor_threshold if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
		mat.set_shader_parameter("roughness_v", bm.roughness)
		mat.set_shader_parameter("use_vcol", bm.vertex_color_use_as_albedo)
		mat.set_shader_parameter("keep", DrearyDays.KEPT if bm.metallic > 0.0 else DrearyDays.DRAINED)
	cache[key] = mat
	return mat
