class_name WorldClues
extends Node3D
## Things in the world that show what is possible (asked for by Block,
## 2026-12-17; his progression aids 3 and 5). Client side, reads only:
##  - rock carvings (`Carvings`) drawn as decals on their limestone faces,
##    hidden once any of their four blocks is dug away;
##  - chert glints: chert nodules lying near water catch the light, a small
##    twinkle that tells them from plain cobbles.
## The stump's notch and the log's split lines are drawn with those entities
## in EntityViews. Numbers in data/discovery.json "clues".

var world: VoxelWorld
var entities: EntityManager
var focus_node: Node3D

var _decals: Array[MeshInstance3D] = []
var _drawn: Array = []   # the site each decal was made for, in order
var _edits := -1
var _glints: Array[Sprite3D] = []
var _spots: Array = []   # [[pos, id], ...] chert glints near the focus
var _scan_left := 0.0
var _time := 0.0


static func cfg() -> Dictionary:
	return GameData.discovery().get("clues", {})


func setup(w: VoxelWorld, ents: EntityManager, focus: Node3D) -> void:
	world = w
	entities = ents
	focus_node = focus
	_build_carvings()


# --- carvings ------------------------------------------------------------------

func _build_carvings() -> void:
	var sites := Carvings.sites_of(world)
	for i in range(_decals.size(), sites.size()):
		var s: Dictionary = sites[i]
		var tex: Texture2D = load(Carvings.decal_path(s)) if ResourceLoader.exists(Carvings.decal_path(s)) else null
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = decal_transform(s)
		add_child(mi)
		_decals.append(mi)
		_drawn.append(s)


## The decal's place: on the face, a hair out from the rock, facing the
## viewer (local +Z along the face normal, +X to the viewer's right).
static func decal_transform(s: Dictionary) -> Transform3D:
	var z := Vector3(s["dir"])
	var y := Vector3.UP
	var x := y.cross(z)
	return Transform3D(Basis(x, y, z), Carvings.centre(s) + z * 0.012)


func _update_carvings() -> void:
	# A world made again (joining a co-op game, a new world) starts a new list
	# of sites: the decals made for the old one would hang where its rock was,
	# in the new world's sky (Kyle, 2026-12-23, joined to Block's world).
	if not _drawn_match():
		clear_carvings()
	# Regions built on demand add carvings as players come near.
	if Carvings.sites_of(world).size() > _decals.size():
		_build_carvings()
		_edits = -1
	if world.edit_count == _edits:
		return
	_edits = world.edit_count
	var sites := Carvings.sites_of(world)
	for i in mini(sites.size(), _decals.size()):
		# Far sites in ground not loaded are as they were found: reading
		# their blocks would fill that ground on this thread (110-220 ms a
		# time, the frame hitches pass, 2026-12-19).
		_decals[i].visible = Carvings.untouched(world, sites[i]) or Carvings.intact(world, sites[i])


## True while the decals were made for the world's current sites: as many
## sites or more, and the first and last decal's sites still in their place
## (sites are only ever added at the end).
func _drawn_match() -> bool:
	var sites := Carvings.sites_of(world)
	var n := _drawn.size()
	if n == 0:
		return true
	return sites.size() >= n and sites[0] == _drawn[0] and sites[n - 1] == _drawn[n - 1]


## Drop every decal (made again for the current sites on the next update).
func clear_carvings() -> void:
	for d in _decals:
		d.queue_free()
	_decals.clear()
	_drawn.clear()
	_edits = -1


# --- chert glints --------------------------------------------------------------

## Chert nodules lying on the ground within `r` of `pos` and near water
## (wet gravel): [[position, id], ...], nearest first, at most `max_n`.
static func glint_spots(w: VoxelWorld, ents: EntityManager, pos: Vector3, r: float, wet_m: float, max_n: int) -> Array:
	var out: Array = []
	for e in ents.within_xz(pos, r, ["item"]):
		if str(e.get("item", "")) not in ["chert_nodule", "chert"]:
			continue
		var p: Vector3 = e["pos"]
		var xi := floori(p.x)
		var zi := floori(p.z)
		if not w.in_bounds_block(xi, 0, zi) or w.wdist(xi, zi) > wet_m:
			continue
		out.append([p, int(e["id"])])
	out.sort_custom(func(a, b): return (a[0] as Vector3).distance_squared_to(pos) < (b[0] as Vector3).distance_squared_to(pos))
	return out.slice(0, max_n)


## How bright a glint is at time `t` (0..1): short twinkles at a rhythm of
## its own, so a gravel bar doesn't flash in step.
static func twinkle(t: float, id: int) -> float:
	var period := 1.6 + float(id % 7) * 0.23
	var ph := fposmod(t + float(id % 13) * 0.37, period) / period
	return clampf(1.0 - absf(ph - 0.5) * 8.0, 0.0, 1.0)


func _glint_texture() -> Texture2D:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx := absf(x - n * 0.5 + 0.5) / (n * 0.5)
			var dy := absf(y - n * 0.5 + 0.5) / (n * 0.5)
			var a := maxf(maxf(0.0, 1.0 - dx * 6.0) * (1.0 - dy), maxf(0.0, 1.0 - dy * 6.0) * (1.0 - dx))
			a = maxf(a, maxf(0.0, 1.0 - sqrt(dx * dx + dy * dy) * 3.0))
			img.set_pixel(x, y, Color(1.0, 0.98, 0.9, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _update_glints(delta: float) -> void:
	_scan_left -= delta
	var c := cfg()
	if _scan_left <= 0.0 and focus_node != null:
		_scan_left = 0.5
		_spots = glint_spots(world, entities, focus_node.global_position, float(c.get("glint_m", 18.0)),
			float(c.get("wet_m", 3.0)), int(c.get("glint_max", 24)))
	while _glints.size() < _spots.size():
		Crumb.n = 33
		var sp := Sprite3D.new()
		if _glints.is_empty():
			sp.texture = _glint_texture()
		else:
			sp.texture = _glints[0].texture
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.pixel_size = 0.006
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sp)
		_glints.append(sp)
	for i in _glints.size():
		var sp := _glints[i]
		if i >= _spots.size():
			sp.visible = false
			continue
		var id := int(_spots[i][1])
		var b := twinkle(_time, id)
		sp.visible = b > 0.02
		sp.position = (_spots[i][0] as Vector3) + Vector3(0.03 * float(id % 3 - 1), 0.09, 0.03 * float(id % 5 - 2))
		sp.modulate = Color(1, 1, 1, b)


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("carvings and clues (WorldClues)", t0)   # F10 report: where frame time goes


func _process_step(delta: float) -> void:
	_time += delta
	_update_carvings()
	_update_glints(delta)


# --- stump and log marks (drawn by EntityViews with the entity) ----------------

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)


## A strip from p to q, `w` wide, lying flat at its points' height (y up) or
## across a log's end (normal along local y): both lie in the XZ plane.
static func _strip(st: SurfaceTool, p: Vector3, q: Vector3, w: float, col: Color) -> void:
	var along := q - p
	along.y = 0.0
	var side := Vector3(-along.z, 0.0, along.x).normalized() * w * 0.5
	_quad(st, p - side, q - side, q + side, p + side, col)


static func marks_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The top of a felled stump keeps how it was cut: the notch on the side it
## fell to, the step where the back cut met it and the torn hinge between.
## `e` has "fall" (direction) and "cut" (TreeLogic's fell quality); null for
## stumps without them (older saves).
static func stump_marks(e: Dictionary) -> ArrayMesh:
	if not e.has("fall"):
		return null
	var f: Vector3 = e["fall"]
	f.y = 0.0
	if f.length() < 0.01:
		return null
	f = f.normalized()
	var s := Vector3(-f.z, 0.0, f.x)
	var r := float(e["radius"])
	var y := float(e["height"]) + 0.004
	var top := Vector3(0, y, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.36, 0.26, 0.16)
	var torn := Color(0.80, 0.66, 0.46)
	if str(e.get("cut", "")) != "uncontrolled":
		# The notch: a wedge cut out of the fall side, lower than the rest.
		var tip := top + f * r * 0.2
		for k in 6:
			var a0 := -0.62 + 1.24 * k / 6.0
			var a1 := -0.62 + 1.24 * (k + 1) / 6.0
			var p0 := top + (f * cos(a0) + s * sin(a0)) * r * 0.97
			var p1 := top + (f * cos(a1) + s * sin(a1)) * r * 0.97
			for v in [tip, p0, p1]:
				st.set_color(dark)
				st.add_vertex(v)
		# The back cut's step, from the back edge to the hinge.
		_strip(st, top - f * r * 0.95 + Vector3(0, 0.001, 0), top + f * r * 0.02 + Vector3(0, 0.001, 0), 0.018, dark)
	# The hinge torn through when it went over.
	var hw := r * 0.12
	var hinge_c := top + f * (r * 0.1 if str(e.get("cut", "")) != "uncontrolled" else 0.0)
	_quad(st, hinge_c - f * hw * 0.5 - s * r * 0.7, hinge_c + f * hw * 0.5 - s * r * 0.7,
		hinge_c + f * hw * 0.5 + s * r * 0.7, hinge_c - f * hw * 0.5 + s * r * 0.7, torn)
	for k in 6:
		var o := -0.6 + 1.2 * k / 5.0
		_strip(st, hinge_c - f * hw * 0.45 + s * r * o + Vector3(0, 0.001, 0), hinge_c + f * hw * 0.45 + s * r * (o + 0.06) + Vector3(0, 0.001, 0), 0.006, dark)
	return st.commit()


## Checks on a felled log's cut ends: the lines it would split along, two
## cracks across each end at the log's own angle. In the log node's frame
## (its axis along local y, the butt at 0, the top end at `length`).
static func log_marks(e: Dictionary) -> ArrayMesh:
	var r := float(e["radius"])
	var length := float(e["length"])
	var dry := str(e.get("condition", "green")) != "green"
	var col := Color(0.16, 0.12, 0.08) if dry else Color(0.30, 0.22, 0.14)
	var w := 0.014 if dry else 0.009
	var a := float(int(e.get("id", 0)) % 17) * 0.37
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for end in [[-0.004, r], [length + 0.004, r * 0.85]]:
		var y := float(end[0])
		var rr := float(end[1]) * 0.94
		for ang in [a, a + 1.75]:
			var d := Vector3(cos(ang), 0.0, sin(ang)) * rr
			_strip(st, Vector3(0, y, 0) - d, Vector3(0, y, 0) + d, w, col)
	return st.commit()
