extends SceneTree
## Bakes the far look of the built trees (pine, spruce, elm, yew: TreeModels,
## drawn by EntityViews from parts) the way bake_impostors.gd does for the
## pack birch and oak (Block, question 1122: lighter far versions of the
## built trees). Each tree is drawn from FRAMES directions round its trunk,
## orthographic and flat-lit, into an albedo atlas and a normal atlas
## (world-space normals 0..1; its alpha is how far out in the crown) under
## assets/models/trees/impostors/built/. EntityViews draws a tree beyond
## EntityViews.BUILT_NEAR_M as one quad showing the frame that faces the
## camera (tree_impostor.gdshader).
## Several trees of each species are baked (IDS: tree ids chosen so their
## crown width, TreeModels' `spread`, comes near 1 on average) and each
## standing tree takes one by its id.
## The numbers each view needs go into data/far_art.json "far_trees". The
## "shade" and "scissor" already there for a species are kept: shade evens
## the far view's brightness with the built tree's, measured side by side in
## the same light (see docs/design/trees-and-felling.md).
## A species that drops its leaves (SeasonLook.leaf_params) also gets a bare
## albedo atlas, `<species>_<id>_bare.png`: the same frames with the season
## set to full winter, so the game's own shaders drop the leaves and what is
## left is the tree's limbs and twigs. The far view shows it as the leaves
## fall (tree_impostor.gdshader `bare_tex`; Kyle, 2026-12-23: far bare trees
## were a speckle of crown pixels). `-- bare` (or `-- --only=elm,alder bare`) bakes only the bare
## atlases, in the frames far_art.json already has, and leaves the rest.
##
## Run (needs a display; the container uses xvfb):
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/trees/bake_built_impostors.gd [-- --only=beech,linden]
## then `godot --headless --path . --import`.
## (`--rendering-driver vulkan` works as well and is what the bare atlases
## were made with.)

const SPECIES := ["pine", "spruce", "elm", "yew", "beech", "linden", "ash", "maple", "hornbeam", "crab_apple", "wild_cherry", "alder"]
## The height each is baked at (metres); a standing tree's quad is scaled to its own height.
const HEIGHT := {"pine": 16.0, "spruce": 18.0, "elm": 17.0, "yew": 8.0, "beech": 18.0, "linden": 17.0,
	"ash": 19.0, "maple": 14.0, "hornbeam": 12.0, "crab_apple": 6.5, "wild_cherry": 12.5, "alder": 16.0}
const IDS := [29, 2, 31]    # TreeModels spread 0.933, 1.001, 1.077
const FRAMES := 16
const COLS := 4
const FRAME_MAX := 512      # longest side of one frame in pixels
const AMBIENT := 0.9        # the albedo pass is lit by ambient light alone
const OUT := "res://assets/models/trees/impostors/built/"
const FAR_ART := "res://data/far_art.json"

const NORMAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 crown_c = vec3(0.0, 6.0, 0.0);
uniform vec3 crown_r = vec3(3.0, 4.0, 3.0);
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = n * 0.5 + 0.5;
	ALPHA = clamp(length((wpos - crown_c) / crown_r), 0.05, 1.0);
}
"""

var _views: EntityViews
var _vp: SubViewport
var _cam: Camera3D
var _root3d: Node3D
var _jobs: Array = []
var _cur: Dictionary = {}
var _step := 0
var _wait := 0
var _mmis: Array = []
var _done: Dictionary = {}   # species -> [look dictionaries]
var _bare_only := false


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var ents := EntityManager.new()
	root.add_child(ents)
	_views = EntityViews.new(ents)
	root.add_child(_views)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = AMBIENT
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 0.1
	_cam.far = 300.0
	_vp.add_child(_cam)
	_root3d = Node3D.new()
	_vp.add_child(_root3d)
	root.add_child(_vp)
	# `-- --only=beech,linden` bakes just those species and leaves the others'
	# files and far_art.json entries as they are.
	var only := PackedStringArray()
	var args := OS.get_cmdline_user_args()
	_bare_only = args.has("bare")
	for arg in args:
		if arg == "bare":
			continue
		if arg.begins_with("--only="):
			only.append_array(arg.trim_prefix("--only=").split(","))
		elif not arg.begins_with("--"):
			only.append_array(arg.split(","))   # `-- alder,elm` works too
	for want in only:
		if not SPECIES.has(want):
			push_error("bake_built_impostors: no built tree species '%s' (known: %s)" % [want, ", ".join(SPECIES)])
			quit(1)
			return
	for sp in SPECIES:
		if not only.is_empty() and not only.has(sp):
			continue
		if _bare_only and SeasonLook.leaf_params(sp).is_empty():
			continue
		for id in IDS:
			_jobs.append([sp, id])


## The parts of one tree at the origin, as the game builds them.
func _tree_lists(sp: String, id: int, h: float) -> Dictionary:
	var e := TreeLogic.make_tree(sp, Vector3.ZERO, h, h * 0.0125 + 0.12)
	e["id"] = id
	var lists := {}
	for key in EntityViews.TREE_PARTS:
		lists[key] = []
	_views._tree_parts(e, lists)
	return lists


func _make_mmis(lists: Dictionary) -> Array:
	var made: Array = []
	for key in EntityViews.TREE_PARTS:
		var l: Array = lists[key]
		if l.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _views._part_mesh[key]
		mm.instance_count = l.size()
		mm.buffer = EntityViews._pack(l)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _views._material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root3d.add_child(mi)
		made.append(mi)
	return made


## A generous bound from the parts' own sizes (the real one comes from the
## covered pixels of a first pass).
func _bounds(lists: Dictionary) -> Array:
	var hw := 0.0
	var y1 := 0.0
	for key in lists:
		for part in lists[key]:
			var t: Transform3D = part[0]
			var r := maxf(t.basis.x.length(), maxf(t.basis.y.length(), t.basis.z.length()))
			hw = maxf(hw, Vector2(t.origin.x, t.origin.z).length() + r)
			y1 = maxf(y1, t.origin.y + r)
	return [hw, y1]


func _start(job: Array) -> void:
	var sp: String = job[0]
	var id: int = job[1]
	for c in _root3d.get_children():
		c.queue_free()
	var h: float = HEIGHT[sp]
	var lists := _tree_lists(sp, id, h)
	var b := _bounds(lists)
	_cur = {"sp": sp, "id": id, "h": h, "hw0": b[0], "pass": "probe"}
	_mmis = _make_mmis(lists)
	if _bare_only:
		var look := _old_look(sp, id)
		if look.is_empty():
			push_error("no far view of %s %d in %s to bake a bare atlas for" % [sp, id, FAR_ART])
			_cur = {}
			return
		_cur["look"] = look
		_bare_pass(float(look["half_w"]), float(look["y0"]), float(look["y1"]))
		return
	_frame_setup(float(b[0]), 0.0, float(b[1]))


## The bare atlas: the frames of the leafy one, in full winter.
func _bare_pass(half_w: float, y0: float, y1: float) -> void:
	_cur["pass"] = "bare"
	RenderingServer.global_shader_parameter_set("season_look", Vector4(1, 1, 0, 0))
	_frame_setup(half_w, y0, y1)


func _far_art() -> Dictionary:
	var f := FileAccess.open(FAR_ART, FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			return parsed
	return {}


## The far view far_art.json already has for this species and tree id.
func _old_look(sp: String, id: int) -> Dictionary:
	var trees: Dictionary = _far_art().get("far_trees", {})
	for look in trees.get(sp, []):
		if String((look as Dictionary).get("albedo", "")).ends_with("%s_%d_albedo.png" % [sp, id]):
			return look
	return {}


func _frame_setup(half_w: float, y0: float, y1: float) -> void:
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
	_cur["half_w"] = half_w
	_cur["y0"] = y0
	_cur["y1"] = y1
	_cur["fw"] = fw
	_cur["fh"] = fh
	_cur["atlas"] = [Image.create(fw * COLS, fh * rows, false, Image.FORMAT_RGBA8), Image.create(fw * COLS, fh * rows, false, Image.FORMAT_RGBA8)]
	_vp.size = Vector2i(fw, fh)
	_cam.size = y1 - y0
	_step = 0
	_shoot()


## Point the camera at frame _step and give the parts this pass's materials.
func _shoot() -> void:
	var pass_i := _step / FRAMES
	var f := _step % FRAMES
	if f == 0:
		for mi in _mmis:
			var m := mi as MultiMeshInstance3D
			if pass_i == 0:
				m.material_override = _views._material
			else:
				var sm := ShaderMaterial.new()
				var sh := Shader.new()
				sh.code = NORMAL_SHADER
				sm.shader = sh
				var hh := float(_cur["h"])
				sm.set_shader_parameter("crown_c", Vector3(0, hh * 0.62, 0))
				sm.set_shader_parameter("crown_r", Vector3(float(_cur["hw0"]) * 0.8, hh * 0.45, float(_cur["hw0"]) * 0.8))
				m.material_override = sm
	var th := TAU * float(f) / FRAMES
	var cy := (float(_cur["y0"]) + float(_cur["y1"])) * 0.5
	_cam.transform = Transform3D(Basis(Vector3.UP, th), Vector3(sin(th) * 100.0, cy, cos(th) * 100.0))
	_wait = 3


func _process(_dt: float) -> bool:
	if _cur.is_empty():
		if _jobs.is_empty():
			_write_far_art()
			quit()
			return true
		_start(_jobs.pop_front())
		return false
	if _wait > 0:
		_wait -= 1
		return false
	var pass_i := _step / FRAMES
	var f := _step % FRAMES
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var atlas: Image = _cur["atlas"][pass_i]
	var fw: int = _cur["fw"]
	var fh: int = _cur["fh"]
	atlas.blit_rect(img, Rect2i(0, 0, fw, fh), Vector2i((f % COLS) * fw, (f / COLS) * fh))
	_step += 1
	if _cur["pass"] == "bare":
		if _step >= FRAMES:
			_finish_bare()
			return false
	elif _step >= FRAMES * 2:
		if _cur["pass"] == "probe":
			_tighten()
		else:
			_finish()
		return false
	_shoot()
	return false


## From the albedo atlas of the generous pass: the union of the covered
## pixels gives the tight half width and top and bottom; then the real pass.
func _tighten() -> void:
	var albedo: Image = _cur["atlas"][0]
	var fw: int = _cur["fw"]
	var fh: int = _cur["fh"]
	var xmin := fw
	var xmax := 0
	var ymin := fh
	var ymax := 0
	for f in FRAMES:
		var ox := (f % COLS) * fw
		var oy := (f / COLS) * fh
		for y in range(0, fh, 2):
			for x in range(0, fw, 2):
				if albedo.get_pixel(ox + x, oy + y).a > 0.5:
					xmin = mini(xmin, x)
					xmax = maxi(xmax, x)
					ymin = mini(ymin, y)
					ymax = maxi(ymax, y)
	var span: float = float(_cur["y1"]) - float(_cur["y0"])
	var mpp: float = span / float(fh)
	var hw := maxf(absf(float(xmax - fw / 2)), absf(float(fw / 2 - xmin))) * mpp * 1.03 + 0.05
	var y1n: float = float(_cur["y1"]) - float(ymin) * mpp + 0.1
	var y0n: float = float(_cur["y0"]) + float(fh - ymax) * mpp - 0.05
	_cur["pass"] = "final"
	_frame_setup(hw, y0n, y1n)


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
	var tag := "%s_%d" % [sp, int(_cur["id"])]
	albedo.save_png(OUT + tag + "_albedo.png")
	normal.save_png(OUT + tag + "_normal.png")
	var look := {"albedo": "trees/impostors/built/%s_albedo.png" % tag, "normal": "trees/impostors/built/%s_normal.png" % tag,
		"frames": FRAMES, "cols": COLS, "half_w": snappedf(float(_cur["half_w"]), 0.001),
		"y0": snappedf(float(_cur["y0"]), 0.001), "y1": snappedf(float(_cur["y1"]), 0.001), "h": _cur["h"]}
	print("baked ", tag, " ", look)
	_cur["look"] = look
	if SeasonLook.leaf_params(sp).is_empty():
		_keep(look)
	else:
		_bare_pass(float(_cur["half_w"]), float(_cur["y0"]), float(_cur["y1"]))


func _finish_bare() -> void:
	RenderingServer.global_shader_parameter_set("season_look", Vector4(0, 0, 0, 0))
	var tag := "%s_%d" % [String(_cur["sp"]), int(_cur["id"])]
	var bare: Image = _cur["atlas"][0]
	fill_clear(bare, int(_cur["fw"]), int(_cur["fh"]))
	bare.save_png(OUT + tag + "_bare.png")
	var look: Dictionary = (_cur["look"] as Dictionary).duplicate()
	look["bare"] = "trees/impostors/built/%s_bare.png" % tag
	print("baked ", tag, " bare ", bare.get_size())
	_keep(look)


func _keep(look: Dictionary) -> void:
	var sp: String = _cur["sp"]
	if not _done.has(sp):
		_done[sp] = []
	(_done[sp] as Array).append(look)
	_cur = {}


## data/far_art.json "far_trees": the baked views, keeping each species'
## shade and scissor from the file.
func _write_far_art() -> void:
	var art := _far_art()
	var old: Dictionary = art.get("far_trees", {})
	var trees := old.duplicate()   # species not baked this run keep their entries
	for sp in _done:
		var keep: Dictionary = {}
		if old.has(sp) and (old[sp] as Array).size() > 0:
			keep = (old[sp] as Array)[0]
		var looks: Array = []
		for look in _done[sp]:
			var l: Dictionary = (look as Dictionary).duplicate()
			l["shade"] = keep.get("shade", 1.0)
			l["scissor"] = keep.get("scissor", 0.5)
			looks.append(l)
		trees[sp] = looks
	# Whole numbers stay whole in the file (a look read back from it is floats).
	for sp in trees:
		for look in trees[sp]:
			for k in ["cols", "frames"]:
				look[k] = int(look[k])
	art["far_trees"] = trees
	var w := FileAccess.open(FAR_ART, FileAccess.WRITE)
	w.store_string(JSON.stringify(art, "\t") + "\n")
	w.close()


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
