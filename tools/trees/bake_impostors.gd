extends SceneTree
## Bakes the far look of Block's pack trees (birch and oak, v04): each model is
## drawn from FRAMES directions round its trunk, orthographic and flat-lit,
## into an albedo atlas and a normal atlas (model-space normals, 0..1) under
## assets/models/trees/impostors/ (its alpha: how far out in the crown, for
## shading the inside like the model's own shadow). EntityViews draws a tree further off as one
## quad showing the frame that faces the camera, so a tree keeps its shape and
## colours at any distance (Block: "trees shouldn't change as you get
## closer"). The numbers each atlas needs (half_w, y0, y1, frames, cols) are
## printed for data/textures.json "models" "tree.<species>" "impostor".
## A third pass draws the albedo again without the leaf surfaces (the ones
## EntityViews marks `leafy`) into `<species>_bare.png`, the same frames: the
## far view shows it as the leaves fall (tree_impostor.gdshader `bare_tex`;
## Kyle, 2026-12-23). `-- bare` writes only the bare atlases.
##
## Run (needs a display; the container uses xvfb):
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/trees/bake_impostors.gd
## then `godot --headless --path . --import`.

const FRAMES := 16
const COLS := 4
const FRAME_MAX := 512    # longest side of one frame in pixels
const OUT := "res://assets/models/trees/impostors/"
const SPECIES := {
	"birch": "res://assets/models/trees/silver_birch_attached_v04_lod1.glb",
	"oak": "res://assets/models/trees/pedunculate_oak_attached_v04_lod1.glb",
}

const NORMAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool has_tex = true;
uniform float scissor = 0.5;
uniform vec3 crown_c = vec3(0.0, 6.0, 0.0);
uniform vec3 crown_r = vec3(3.0, 4.0, 3.0);
varying vec3 pos;
void vertex() {
	pos = VERTEX;
}
void fragment() {
	float a = has_tex ? texture(tex, UV).a : 1.0;
	if (a < scissor) {
		discard;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 enc = n * 0.5 + 0.5;
	ALBEDO = enc;   // the Compatibility renderer stores unshaded albedo as is
	// Alpha: how far out in the crown this surface is (0 its middle, 1 its
	// edge), so the far view shades its inside like the model's own shadow.
	ALPHA = clamp(length((pos - crown_c) / crown_r), 0.05, 1.0);
}
"""

var _jobs: Array = []
var _vp: SubViewport
var _cam: Camera3D
var _mi: MeshInstance3D
var _step := 0
var _wait := 0
var _cur: Dictionary = {}
var _bare_only := false


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 0.1
	_cam.far = 200.0
	_vp.add_child(_cam)
	_mi = MeshInstance3D.new()
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vp.add_child(_mi)
	root.add_child(_vp)
	_bare_only = OS.get_cmdline_user_args().has("bare")
	for sp in SPECIES:
		_jobs.append(sp)


func _process(_dt: float) -> bool:
	if _cur.is_empty():
		if _jobs.is_empty():
			quit()
			return true
		_start(String(_jobs.pop_front()))
		return false
	if _wait > 0:
		_wait -= 1
		return false
	# Read the frame just drawn, then set up the next one.
	var pass_i := _step / FRAMES   # 0 albedo, 1 normal, 2 bare albedo
	var f := _step % FRAMES
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var atlas: Image = _cur["atlas"][pass_i]
	var fw: int = _cur["fw"]
	var fh: int = _cur["fh"]
	atlas.blit_rect(img, Rect2i(0, 0, fw, fh), Vector2i((f % COLS) * fw, (f / COLS) * fh))
	_step += 1
	if _step >= FRAMES * 3:
		_finish()
		return false
	_shoot()
	return false


func _start(sp: String) -> void:
	var mesh := ModelMeshes.merged(SPECIES[sp])
	var half_w := 0.0
	var crown := AABB()
	var crown_first := true
	var y0 := INF
	var y1 := -INF
	for s in mesh.get_surface_count():
		var v: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in v:
			half_w = maxf(half_w, Vector2(p.x, p.z).length())
			y0 = minf(y0, p.y)
			y1 = maxf(y1, p.y)
	# The crown: the box round everything above a third of the height.
	for s in mesh.get_surface_count():
		var v: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in v:
			if p.y > y0 + (y1 - y0) * 0.35:
				if crown_first:
					crown = AABB(p, Vector3.ZERO)
					crown_first = false
				else:
					crown = crown.expand(p)
	half_w *= 1.02
	var pad := (y1 - y0) * 0.01
	y0 -= pad
	y1 += pad
	var aspect := 2.0 * half_w / (y1 - y0)
	var fw := FRAME_MAX
	var fh := FRAME_MAX
	if aspect < 1.0:
		fw = int(round(FRAME_MAX * aspect / 4.0)) * 4
	else:
		fh = int(round(FRAME_MAX / aspect / 4.0)) * 4
	# Fit the numbers to whole pixels so the quad and the frame agree.
	half_w = (y1 - y0) * float(fw) / float(fh) * 0.5
	var rows := int(ceil(float(FRAMES) / COLS))
	_cur = {"sp": sp, "mesh": mesh, "crown": crown, "half_w": half_w, "y0": y0, "y1": y1, "fw": fw, "fh": fh,
		"atlas": [Image.create(fw * COLS, fh * rows, false, Image.FORMAT_RGBA8), Image.create(fw * COLS, fh * rows, false, Image.FORMAT_RGBA8),
			Image.create(fw * COLS, fh * rows, false, Image.FORMAT_RGBA8)]}
	_vp.size = Vector2i(fw, fh)
	_cam.size = y1 - y0
	_mi.mesh = mesh
	_step = 0
	_shoot()


## Point the camera at frame _step and give the surfaces this pass's materials.
func _shoot() -> void:
	var pass_i := _step / FRAMES
	var f := _step % FRAMES
	var mesh: Mesh = _cur["mesh"]
	if f == 0:
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as BaseMaterial3D
			if pass_i == 0 or pass_i == 2:
				var m := src.duplicate() as BaseMaterial3D
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				# The bare pass leaves the leaves out (EntityViews' `leafy` test).
				if pass_i == 2 and (src.resource_name == "leaf" or (src.albedo_texture != null and src.albedo_texture.resource_path.contains("_leaf"))):
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color = Color(0, 0, 0, 0)
					m.albedo_texture = null
				_mi.set_surface_override_material(s, m)
			else:
				var sm := ShaderMaterial.new()
				var sh := Shader.new()
				sh.code = NORMAL_SHADER
				sm.shader = sh
				sm.set_shader_parameter("tex", src.albedo_texture)
				sm.set_shader_parameter("has_tex", src.albedo_texture != null)
				sm.set_shader_parameter("scissor", src.alpha_scissor_threshold)
				var crown: AABB = _cur["crown"]
				sm.set_shader_parameter("crown_c", crown.get_center())
				sm.set_shader_parameter("crown_r", crown.size * 0.5)
				_mi.set_surface_override_material(s, sm)
	var th := TAU * float(f) / FRAMES
	var cy := (float(_cur["y0"]) + float(_cur["y1"])) * 0.5
	_cam.transform = Transform3D(Basis(Vector3.UP, th), Vector3(sin(th) * 80.0, cy, cos(th) * 80.0))
	_wait = 3


func _finish() -> void:
	var sp: String = _cur["sp"]
	var albedo: Image = _cur["atlas"][0]
	var normal: Image = _cur["atlas"][1]
	# The normal atlas's alpha is the crown depth (bake shader), 0 where the
	# albedo is empty so the importer's alpha-border fix fills those pixels.
	for y in normal.get_height():
		for x in normal.get_width():
			if albedo.get_pixel(x, y).a < 0.5:
				normal.set_pixel(x, y, Color(0, 0, 0, 0))
	if not _bare_only:
		albedo.save_png(OUT + "%s_albedo.png" % sp)
		normal.save_png(OUT + "%s_normal.png" % sp)
	var bare: Image = _cur["atlas"][2]
	fill_clear(bare, int(_cur["fw"]), int(_cur["fh"]))
	bare.save_png(OUT + "%s_bare.png" % sp)
	print("impostor %s: {\"albedo\": \"trees/impostors/%s_albedo.png\", \"normal\": \"trees/impostors/%s_normal.png\", \"bare\": \"trees/impostors/%s_bare.png\", \"frames\": %d, \"cols\": %d, \"half_w\": %.3f, \"y0\": %.3f, \"y1\": %.3f}" % [
		sp, sp, sp, sp, FRAMES, COLS, float(_cur["half_w"]), float(_cur["y0"]), float(_cur["y1"])])
	_cur = {}


## Gives the clear pixels of a bare atlas the mean colour of the frame's wood
## (alpha stays 0). Left black, the filter and every mipmap mix black into
## the thin twigs' edges; the importer's alpha-border fix only reaches a few
## pixels.
static func fill_clear(img: Image, fw: int, fh: int) -> void:
	for oy in range(0, img.get_height(), fh):
		for ox in range(0, img.get_width(), fw):
			var sum := Vector3.ZERO
			var n := 0
			for y in fh:
				for x in fw:
					var c := img.get_pixel(ox + x, oy + y)
					if c.a > 0.5:
						sum += Vector3(c.r, c.g, c.b)
						n += 1
			if n == 0:
				continue
			var mean := Color(sum.x / n, sum.y / n, sum.z / n, 0.0)
			for y in fh:
				for x in fw:
					if img.get_pixel(ox + x, oy + y).a <= 0.0:
						img.set_pixel(ox + x, oy + y, mean)
