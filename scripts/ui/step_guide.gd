class_name StepGuide
extends Node3D
## The start steps in the world (Block, 2026-12-28): a soft outline round
## what the step still needs near the player, and after a few minutes without
## progress a line saying exactly where the nearest one is
## (docs/design/progression-hints.md). What is needed is StepNeeds'.
##
## Things lying about are outlined round their drawn shape (a shell of their
## own mesh, a little larger, only its far side drawn), trunks and logs with a
## sleeve that shows at its edges (step_rim.gdshader), and solid rock with a
## soft rim on its top.
## Read only: it never changes the world, so it needs no request_*.

const COLOR := Color(1.0, 0.9, 0.55)
const SLEEVE := preload("res://scripts/ui/step_rim.gdshader")
const ALPHA_LOW := 0.55
const ALPHA_HIGH := 0.9
const PULSE_S := 2.4          # one slow breath of the outline
const WIDTH := 0.018          # how far the shell stands out from the thing
const EVERY_S := 0.3          # how often the nearby targets are looked for
const ITEM_M := 18.0
const MAX_ITEMS := 10
const TREE_M := 18.0
const MAX_TREES := 3
const LOG_M := 20.0
const MAX_LOGS := 2
const TRUNK_SHOWN_M := 1.6    # the foot of a trunk that is outlined
const TRUNK_FIT := 0.85       # a drawn trunk is a little thinner than the one walked into
const ROCK_M := 10            # rock is outlined this near
const ROCK_FAR_M := 40        # and looked for this far once the player is stuck
const MAX_ROCKS := 3
const ROCK_COLUMNS := 30      # columns looked at a frame
const RIM := 0.16             # width of the soft rim on a rock's top
## Without progress this long, the tip says where to look.
## As built until a playtest (a tuning number).
const STUCK_S := 180.0
const HELP_NOTE := "Stuck? Turn on Tip help (Esc → Options → Gameplay) to see outlines and directions."
const FAR_STEPS := [32.0, 64.0, 128.0]
const WHERE_EVERY_S := 2.0

var authority: GameAuthority
var entities: EntityManager
var world: VoxelWorld
var views: EntityViews
var player: Player

var step := ""                # the step shown ("" none)
var wants: Array = []
var stuck_s := 0.0            # seconds on this step since anything was gained
var rocks: Array = []         # top of each solid rock found, nearest first

var _seen := {}               # StepNeeds.counts at the last look, to see gains
var _said_stuck := false      # this wait is already in the playtest log
var _fire := false
var _help := false
var _root := Node3D.new()
var _shells: Array = []       # MeshInstance3D, reused
var _rim := ImmediateMesh.new()
var _rim_node := MeshInstance3D.new()
var _rim_sig := ""
var _mat := StandardMaterial3D.new()
var _rim_mat := StandardMaterial3D.new()
var _sleeve_mat := ShaderMaterial.new()
var _hulls := {}              # [mesh id, width] -> ArrayMesh
var _built := false           # a shell was built in this look
var _every := 0.0
var _clock := 0.0
var _scan_from := Vector3i(1 << 30, 0, 0)
var _scan_i := 0
var _found: Array = []
var _columns: Array = []      # Vector2i offsets, nearest first
var _to := Vector3.INF         # the nearest of the first thing wanted, once stuck
var _to_water := false
var _to_t := 0.0


func _init() -> void:
	_root.top_level = true
	add_child(_root)
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_FRONT   # only the shell's far side: a rim round the thing
	_mat.albedo_color = COLOR
	_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rim_mat.vertex_color_use_as_albedo = true
	_rim_mat.vertex_color_is_srgb = true
	_rim_mat.albedo_color = Color.WHITE
	_sleeve_mat.shader = SLEEVE
	_rim_node.mesh = _rim
	_rim_node.material_override = _rim_mat
	_rim_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_rim_node)


func setup(p_authority: GameAuthority, p_views: EntityViews, p_player: Player) -> void:
	authority = p_authority
	entities = p_authority.entities
	world = p_authority.world
	views = p_views
	player = p_player


## The step's card (StepNeeds), with a line saying where help is switched on
## while it is off (Block, 2026-12-28: "a toggle set to off by default but
## mentioned in the tips so a player who needs them can find them").
func card(id: String, f: Dictionary, inv: Dictionary) -> Dictionary:
	var c := StepNeeds.card(id, f, inv)
	if not c.is_empty() and not helping():
		c["note"] = HELP_NOTE
	return c


## Options → Gameplay "Tip help": the outlines and where-to-look line, off
## until the player switches it on.
static func helping() -> bool:
	return bool(GameSettings.get_value("gameplay", "step_help"))


## The step now shown, with what the player carries (main, each slow HUD
## update). Returns the line saying where to look, "" until the player is
## stuck, and while help is off.
func update(id: String, f: Dictionary, inv: Dictionary) -> String:
	_help = helping()
	var counts := StepNeeds.counts(f, inv) if id != "" else {}
	var fire := bool(f.get("fire", false))
	if id != step:
		step = id
		stuck_s = 0.0
		_scan_from.x = 1 << 30
		rocks = []
	elif gained(_seen, counts) or (fire and not _fire):
		stuck_s = 0.0
	_seen = counts
	_fire = fire
	var next := StepNeeds.wants(id, f, inv) if id != "" else []
	if next != wants:
		wants = next
		_every = 0.0
		_to_t = 0.0
	if id == "" or stuck_s < STUCK_S or bool(f.get("asleep", false)) or player == null:
		_to_t = 0.0
		_said_stuck = false
		return ""
	if not _said_stuck:
		_said_stuck = true
		PlaytestLog.event("start_step_stuck", {"step": step})   # where testers get stuck (Block's outside playtest)
	return where_line(player.position, player.look_dir()) if _help else ""


## True when any count went up.
static func gained(before: Dictionary, now: Dictionary) -> bool:
	for k: String in now:
		if int(now[k]) > int(before.get(k, 0)):
			return true
	return false


func _process(delta: float) -> void:
	if authority == null or player == null:
		return
	_root.position = -WorldOrigin.at()   # drawn in world coordinates
	if step != "":
		stuck_s += delta
	_clock += delta
	var breath := 0.5 - 0.5 * cos(TAU * _clock / PULSE_S)
	var alpha := lerpf(ALPHA_LOW, ALPHA_HIGH, breath)
	_mat.albedo_color = Color(COLOR, alpha)
	_rim_mat.albedo_color = Color(1, 1, 1, alpha)
	_sleeve_mat.set_shader_parameter("color", Color(COLOR, alpha))
	var pos := player.position
	if _help and wants.has("rock"):
		_scan_rock(pos)
	elif not rocks.is_empty():
		rocks = []
	_every -= delta
	if _every <= 0.0:
		_every = EVERY_S
		show_near(pos)
	_to_t -= delta


## Outline what is wanted near `pos`.
func show_near(pos: Vector3) -> void:
	var used := 0
	_built = false
	if _help:
		var items := []
		for want: String in wants:
			match StepNeeds.type_of(want):
				"item":
					items.append(want)
				"tree":
					for e: Dictionary in _nearest(pos, TREE_M, want, MAX_TREES):
						used = _trunk(used, e)
				"log":
					for e: Dictionary in _nearest(pos, LOG_M, want, MAX_LOGS):
						used = _log(used, e)
		if not items.is_empty():
			var near := []
			for e: Dictionary in entities.within_xz(pos, ITEM_M, ["item"]):
				var d := pos.distance_squared_to(e["pos"])
				for want: String in items:
					if StepNeeds.matches(want, e):
						near.append([d, e])
						break
			near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			for i in mini(near.size(), MAX_ITEMS):
				used = _item(used, near[i][1])
	for i in range(used, _shells.size()):
		(_shells[i] as MeshInstance3D).visible = false
	_draw_rims(pos)


## The nearest `limit` entities of `want` within `radius` of `pos`.
func _nearest(pos: Vector3, radius: float, want: String, limit: int) -> Array:
	var near := []
	for e: Dictionary in entities.within_xz(pos, radius, [StepNeeds.type_of(want)]):
		if StepNeeds.matches(want, e):
			near.append([pos.distance_squared_to(e["pos"]), e])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	for i in mini(near.size(), limit):
		out.append(near[i][1])
	return out


func _shell(i: int, mesh: Mesh, xf: Transform3D, mat: Material = null) -> int:
	if i >= _shells.size():
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)
		_shells.append(mi)
	var node: MeshInstance3D = _shells[i]
	node.mesh = mesh
	node.material_override = _mat if mat == null else mat
	node.transform = xf
	node.visible = true
	return i + 1


func _item(used: int, e: Dictionary) -> int:
	if views == null:
		return used
	var drawn := views.drawn_model(e)
	if drawn.is_empty():
		return used
	var src: Mesh = drawn[0]
	for xf: Transform3D in drawn[1]:
		var scale := maxf(xf.basis.get_scale().x, 0.01)
		var shell := hull(src, snappedf(WIDTH / scale, 0.001))
		if shell == null:
			_every = 0.0   # built on the next look
			return used
		used = _shell(used, shell, xf)
	return used


func _cylinder(radius: float, length: float) -> Mesh:
	var key := [snappedf(radius, 0.01), snappedf(length, 0.1)]
	if not _hulls.has(key):
		var m := CylinderMesh.new()
		m.top_radius = key[0]
		m.bottom_radius = key[0]
		m.height = key[1]
		m.rings = 0
		m.cap_top = false
		m.radial_segments = 24
		m.cap_bottom = false
		_hulls[key] = m
	return _hulls[key]


func _trunk(used: int, e: Dictionary) -> int:
	var p: Vector3 = e["pos"]
	return _shell(used, _cylinder(float(e["radius"]) * TRUNK_FIT + WIDTH, TRUNK_SHOWN_M), Transform3D(Basis(), p + Vector3(0, TRUNK_SHOWN_M * 0.5, 0)), _sleeve_mat)


func _log(used: int, e: Dictionary) -> int:
	var dir: Vector3 = (e["dir"] as Vector3).normalized()
	var length := float(e["length"])
	var side := dir.cross(Vector3.UP).normalized()
	var basis := Basis(side, dir, side.cross(dir))
	return _shell(used, _cylinder(float(e["radius"]) + WIDTH * 2.0, length), Transform3D(basis, (e["pos"] as Vector3) + dir * length * 0.5), _sleeve_mat)


## The shell of `src` standing `grow` out from it, built once; null when
## another was already built in this look (the frame is kept short).
func hull(src: Mesh, grow: float) -> Mesh:
	var key := [src.get_instance_id(), grow]
	if not _hulls.has(key):
		if _built:
			return null
		_built = true
		_hulls[key] = grown(src, grow)
	return _hulls[key]


## `src` with every corner pushed out by `grow`, along the sum of the faces
## meeting there, so the shell has no cracks at its edges.

static func grown(src: Mesh, grow: float) -> ArrayMesh:
	var sum := {}     # corner -> the faces' directions added up
	var seen := {}    # [corner, direction] already added
	var parts := []   # [vertices, indices] of each surface
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		for i in v.size():
			var at := Vector3i((v[i] * 2000.0).round())
			var dir := Vector3i((n[i] * 8.0).round()) if i < n.size() else Vector3i.ZERO
			if not seen.has([at, dir]):
				seen[[at, dir]] = true
				sum[at] = (sum.get(at, Vector3.ZERO) as Vector3) + Vector3(dir) / 8.0
		parts.append([v, ix])
	var out := ArrayMesh.new()
	for p: Array in parts:
		var v: PackedVector3Array = p[0]
		var pushed := PackedVector3Array()
		pushed.resize(v.size())
		for i in v.size():
			var d: Vector3 = sum.get(Vector3i((v[i] * 2000.0).round()), Vector3.ZERO)
			pushed[i] = v[i] + d.limit_length(1.8) * grow
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pushed
		if not (p[1] as PackedInt32Array).is_empty():
			arrays[Mesh.ARRAY_INDEX] = p[1]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Look for solid rock round `pos`, a few columns a frame, nearest first:
## ROCK_M out, or ROCK_FAR_M once the player is stuck.
func _scan_rock(pos: Vector3) -> void:
	var here := Vector3i(floori(pos.x), floori(pos.y), floori(pos.z))
	if _scan_from.x == 1 << 30 or Vector3(here - _scan_from).length() > 3.0:
		_scan_from = here
		_scan_i = 0
		_found = []
	var reach := ROCK_FAR_M if stuck_s >= STUCK_S else ROCK_M
	if _columns.is_empty():
		for z in range(-ROCK_FAR_M, ROCK_FAR_M + 1):
			for x in range(-ROCK_FAR_M, ROCK_FAR_M + 1):
				if x * x + z * z <= ROCK_FAR_M * ROCK_FAR_M:
					_columns.append(Vector2i(x, z))
		_columns.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	for k in ROCK_COLUMNS:
		if _scan_i >= _columns.size() or _found.size() >= MAX_ROCKS or (_columns[_scan_i] as Vector2i).length() > reach:
			rocks = _found
			return
		var c: Vector2i = _columns[_scan_i]
		_scan_i += 1
		var top := rock_top(world, _scan_from.x + c.x, _scan_from.z + c.y, _scan_from.y)
		if top != Vector3.INF:
			_found.append(top)


## The top of block column (x, z) near height `y` when it is bare solid rock
## over the whole block (what a cobble can be laid on and struck), else
## Vector3.INF.
static func rock_top(w: VoxelWorld, x: int, z: int, y: int) -> Vector3:
	var top := -1
	for my in range((y + 4) * 2, (y - 5) * 2, -1):
		var m := w.get_micro(x * 2, my, z * 2)
		if m != VoxelDefs.AIR and m != VoxelDefs.WATER:
			top = my if _rock(w, m) else -1
			break
	if top < 0:
		return Vector3.INF
	for o: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var above := w.get_micro(x * 2 + o.x, top + 1, z * 2 + o.y)
		if above != VoxelDefs.AIR or not _rock(w, w.get_micro(x * 2 + o.x, top, z * 2 + o.y)):
			return Vector3.INF
	return Vector3(x + 0.5, (top + 1) * 0.5, z + 0.5)


static func _rock(w: VoxelWorld, m: int) -> bool:
	return VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE and not w.is_shape_state(m) \
		and ToolDefs.hits_per_cell(ToolDefs.HAND, m) == 0


func _draw_rims(pos: Vector3) -> void:
	var shown := []
	if _help:
		for r: Vector3 in rocks:
			if Vector2(r.x - pos.x, r.z - pos.z).length() <= ROCK_M:
				shown.append(r)
	var sig := str(shown)
	if sig == _rim_sig:
		return
	_rim_sig = sig
	_rim.clear_surfaces()
	if shown.is_empty():
		return
	_rim.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Vector3 in shown:
		var at := r + Vector3(0, 0.012, 0)
		var out := [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]
		for i in 4:
			var a: Vector3 = out[i]
			var b: Vector3 = out[(i + 1) % 4]
			var ai := a * (1.0 - 2.0 * RIM)
			var bi := b * (1.0 - 2.0 * RIM)
			for v: Array in [[a, 1.0], [b, 1.0], [bi, 0.0], [a, 1.0], [bi, 0.0], [ai, 0.0]]:
				_rim.surface_set_color(Color(COLOR, float(v[1])))
				_rim.surface_add_vertex(at + (v[0] as Vector3))
	_rim.surface_end()


## The nearest thing of `want` to `pos`, however far (128 m), or Vector3.INF.
func far_target(pos: Vector3, want: String) -> Vector3:
	if want == "rock":
		return Vector3.INF if rocks.is_empty() else rocks[0]
	for radius: float in FAR_STEPS:
		var near := _nearest(pos, radius, want, 1)
		if not near.is_empty():
			var e: Dictionary = near[0]
			var p: Vector3 = e["pos"]
			if str(e["type"]) == "log":
				p += (e["dir"] as Vector3) * float(e["length"]) * 0.5
			return p
	return Vector3.INF


## The exact tip for a stuck player: what they still need and where the
## nearest of it is.
func where_line(pos: Vector3, look: Vector3) -> String:
	if wants.is_empty():
		return "Hold left mouse on the laid tinder with the fire drill in hand. Green or rotting wood won't light." if step == "fire" else ""
	var want: String = wants[0]
	if want == "shelter_stuff":   # earth walls are the fastest way (Block, question 105101)
		if wants.has("stick") and int(_seen.get("boughs", 0)) + int(_seen.get("stake", 0)) + int(_seen.get("pole", 0)) > 0:
			want = "stick"   # part way to a brush wall
		elif int(_seen.get("sod_block", 0)) + int(_seen.get("dirt_block", 0)) > 0:
			return "Right-click your blocks into walls two high round you, then roof over. G shows how."
		else:
			return "Fastest: cut sod or dirt with a wooden spade (hold left mouse) and wall yourself in. G shows how."
	# The place is looked for now and then; the way there is said afresh, so
	# it follows the player turning.
	if _to_t <= 0.0:
		_to_t = WHERE_EVERY_S
		_to = far_target(pos, want)
		_to_water = _to != Vector3.INF and want == "hard_cobble" and _by_water(_to)
	var to := _to
	if to == Vector3.INF:
		if want == "knap_stone":
			var hill := ProgressHints.nearest_outcrop(pos, world.outcrops)
			if hill.x != INF:
				return "Chert lies on limestone hills: the nearest is %s." % where(pos, look, Vector3(hill.x, pos.y, hill.y))
		return line_for(want, "", false)
	return line_for(want, where(pos, look, to), _to_water)


## The line for `want`, `place` saying where ("" when none was found near).
static func line_for(want: String, place: String, by_water: bool) -> String:
	match want:
		"hard_cobble":
			if place == "":
				return "Hard cobbles lie along water: walk downhill to a stream or river and follow its bank."
			return "%s: a hard cobble lies %s." % ["Look along the bank" if by_water else "Look there", place]
		"knap_stone":
			return "Walk a stream's bank, or a limestone hill, for chert." if place == "" else "A chert stone lies %s." % place
		"rock":
			return "Look for bare grey rock on a hillside or along a bank." if place == "" else "Solid rock shows %s." % place
		"dry_stick", "stick":
			return "Dry sticks lie under trees: walk on through the woods." if place == "" else "A stick lies %s, under the trees." % place
		"birch":
			return "Look for a birch, the tree with white bark." if place == "" else "A birch, the tree with white bark, stands %s." % place
		"dead_log":
			return "Look in the woods for a fallen dead log." if place == "" else "A dead fallen log lies %s." % place
	return ""


## "about 30 m to the north-east, on your left".
static func where(pos: Vector3, look: Vector3, to: Vector3) -> String:
	var d := Vector2(to.x - pos.x, to.z - pos.z)
	var dist := d.length()
	var metres := snappedf(dist, 5.0) if dist > 20.0 else maxf(roundf(dist), 1.0)
	return "about %s to the %s, %s" % [Units.length(metres, 0), ProgressHints.direction_word(pos, Vector2(to.x, to.z)), side(look, d)]


## Where offset `d` is from a player looking along `look`.
static func side(look: Vector3, d: Vector2) -> String:
	var f := Vector2(look.x, look.z)
	if f.length() < 0.01 or d.length() < 0.01:
		return "ahead of you"
	var a := f.angle_to(d)   # positive to the right (x east, z south)
	if absf(a) <= PI * 0.25:
		return "ahead of you"
	if absf(a) >= PI * 0.75:
		return "behind you"
	return "on your right" if a > 0.0 else "on your left"


func _by_water(p: Vector3) -> bool:
	for dz in range(-4, 5, 2):
		for dx in range(-4, 5, 2):
			if world.water_surface(floori(p.x) + dx, floori(p.z) + dz) >= 0:
				return true
	return false
