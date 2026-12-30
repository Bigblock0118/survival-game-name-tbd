class_name ActionFeedback
extends Node3D
## Placeholder "game feel" so action pacing can be judged: a textured held
## tool or item that swings, hit particles in the material's colour, and simple sounds
## synthesised at startup (no audio files). Real art and audio come later.

const RATE := 22050
## Where the held tool sits under the camera at rest (its pivot's parent).
const TOOL_ROOT := Vector3(0.34, -0.32, -0.55)
## Where the off-hand's model sits under the camera at rest, and its turn.
const OFF_ROOT := Vector3(-0.3, -0.36, -0.5)
const OFF_TURN := Vector3(0, 12, 0)
## The motion played while joining parts in the hands (HandAssembly).
const JOIN_MOTION := "join"

var _sounds := {}
var _players: Array[AudioStreamPlayer3D] = []
var _next_player := 0
var _particles: Array[CPUParticles3D] = []
var _next_particles := 0
var _tool_tint := Color.WHITE   # the held stacks' MaterialLook
var _off_tint := Color.WHITE
var _look_materials := {}
var _puffs: Array[CPUParticles3D] = []   # dust, steam and smoke (MaterialCues)
var _next_puff := 0
var _sparks: Array[CPUParticles3D] = []
var _next_spark := 0
var _tool_root: Node3D
var _tool_pivot: Node3D
var _tool_id := ""
var _pigment := ""
var _off_pigment := ""
var _hands_look: Array = []
## Draw your own hands round the held item (FpHands; Block, question 175).
var show_hands := true
var _off_root: Node3D
## Breathing, bob, sway and the raise of a new item (HandCarry).
var carry: HandCarry
## The hands working a piece (CraftStance).
var stance: CraftStance
var flow := MotionFlow.new()   # held motions run on; the lift of a finished craft
var _blend_s := 0.0   # seconds into the blend from the pose before
var _camera: Camera3D
var guard_up := false    # the off-hand's shield raised in front (Guard; set by the player each frame)
var _guard_k := 0.0      # how far it is raised, 0 to 1
var _joint := false          # a piece is held up and worked (show_joint)
var _joint_at := Vector3.ZERO
var _joint_up := 0.0        # how much higher than a haft the piece is held
var _joint_hid: Array = []   # the parts' models hidden meanwhile
var _jab := 0.0
var _off_id := "-"
var _off_look: Array = []
var _off_busy := false
## Joining parts in the hands (HandAssembly): both hands come up together
## while a "join" motion plays and a moment after (fp_join in motions.json).
var _join := 0.0
var _join_hold := 0.0
var _motion := ""          # ActionMotions motion playing on the held tool
var _motion_t := 0.0
var _motion_len := 0.5
var _hold_at := -1.0      # a motion waiting here (the raised spear); -1 = runs on
var _raised := "throw"   # the motion being held drawn (ThrowWindup)
var _rewind := false      # a raised throw being lowered again
var _loosed := false      # the thing thrown has left the hand: not drawn till the motion ends
var _arms_aimed := false  # a baked motion has turned the FpHands forearms
var _blend_from := Transform3D.IDENTITY
var _blend_arms := {}
var _blending := false
## The blow on its way (HitFeel): a swing's result, waiting for the motion's
## impact; asked of a co-op host, waiting for its answer.
var _pending: Array = []   # [] or [result, target]
var _awaiting := false
var _whooshed := false
var _hit_stop := 0.0       # seconds the tool stays stopped on what it hit
var _kick_t := -1.0        # seconds since the blow that dipped the view; -1 = still
var _kick_amp := Vector2.ZERO   # (dip, roll), radians
var _later: Array = []     # other players' blows: [seconds left, result, target]
## The view's kick from your own blow, (dip, roll) in radians (Player).
signal kicked(angles: Vector2)


func setup(camera: Camera3D) -> void:
	name = "ActionFeedback"
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 60.0
		p.bus = GameSettings.BUS_EFFECTS   # Options → Sound → Effects
		add_child(p)
		_players.append(p)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.07
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.vertex_color_is_srgb = true
	pm.roughness = 1.0
	cube.material = pm
	for i in 6:
		var cp := CPUParticles3D.new()
		cp.emitting = false
		cp.one_shot = true
		cp.amount = 12
		cp.lifetime = 0.6
		cp.explosiveness = 0.95
		cp.mesh = cube
		cp.spread = 55.0
		cp.initial_velocity_min = 1.5
		cp.initial_velocity_max = 3.2
		cp.gravity = Vector3(0, -9.8, 0)
		cp.scale_amount_min = 0.6
		cp.scale_amount_max = 1.3
		cp.top_level = true
		add_child(cp)
		_particles.append(cp)
	for i in 4:
		var sm := _puff_emitter()
		add_child(sm)
		_puffs.append(sm)
	for i in 3:
		var sk := FireModels.sparks(i + 1.0)
		sk.emitting = false
		sk.one_shot = true
		sk.preprocess = 0.0
		sk.lifetime = 0.25
		sk.explosiveness = 0.95
		sk.spread = 60.0
		sk.initial_velocity_min = 1.2
		sk.initial_velocity_max = 2.8
		sk.gravity = Vector3(0, -6.0, 0)
		sk.top_level = true
		add_child(sk)
		_sparks.append(sk)
	carry = HandCarry.new(TOOL_ROOT)
	camera.add_child(carry)
	_tool_root = Node3D.new()
	_tool_root.position = TOOL_ROOT
	stance = CraftStance.new(carry, _tool_root)
	carry.raise.add_child(stance)
	stance.add_child(_tool_root)
	_camera = camera
	_tool_pivot = Node3D.new()
	_tool_root.add_child(_tool_pivot)
	# The off-hand (Hands): what the left hand holds, lower left.
	_off_root = Node3D.new()
	_off_root.position = OFF_ROOT
	stance.set_off(_off_root)
	_off_root.rotation_degrees = OFF_TURN
	carry.add_child(_off_root)


## Short mono 16-bit sound: filtered noise with exponential decay, plus an
## optional decaying sine "body". `grainy` adds crumbly amplitude flutter.
func play(sound: String, at: Vector3, volume_db := 0.0) -> void:
	var stream: AudioStream = MaterialSounds.stream(sound)
	if stream == null:
		stream = _sounds.get(sound)
	if stream == null:
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	WorldOrigin.place(p, at)
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.9, 1.1)
	p.play()


func burst(at: Vector3, normal: Vector3, color: Color, amount := 12) -> void:
	var cp := _particles[_next_particles]
	_next_particles = (_next_particles + 1) % _particles.size()
	WorldOrigin.place(cp, at)
	cp.direction = normal if normal != Vector3.ZERO else Vector3.UP
	cp.color = color
	cp.amount = amount
	cp.restart()
	cp.emitting = true


## A soft little cloud: pale dust, white steam or smoke, drifting up.
static func _puff_emitter() -> CPUParticles3D:
	var p := FireModels.smoke(0.5, 3.0)
	p.remove_from_group(FireModels.SMOKE_GROUP)
	p.emitting = false
	p.one_shot = true
	p.preprocess = 0.0
	p.lifetime = 1.3
	p.explosiveness = 1.0   # all at once: puffs still waiting their turn are drawn black
	p.lifetime_randomness = 0.3
	p.emission_sphere_radius = 0.06
	p.spread = 35.0
	p.gravity = Vector3(0, 0.1, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.65
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.75))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	p.top_level = true
	return p


## `drift`: pulled along by a wind (Pounding's chaff).
func puff(at: Vector3, color: Color, amount: int, rise: float, drift := Vector3.ZERO) -> void:
	if _puffs.is_empty():
		return
	var p := _puffs[_next_puff]
	_next_puff = (_next_puff + 1) % _puffs.size()
	WorldOrigin.place(p, at)
	p.color = color
	p.amount = maxi(1, amount)
	p.gravity = Vector3(0, 0.1, 0) + drift
	p.initial_velocity_min = rise * 0.6
	p.initial_velocity_max = rise
	p.restart()
	p.emitting = true


func sparks(at: Vector3, normal: Vector3, color: Color, amount: int) -> void:
	if _sparks.is_empty():
		return
	var p := _sparks[_next_spark]
	_next_spark = (_next_spark + 1) % _sparks.size()
	WorldOrigin.place(p, at)
	p.direction = normal if normal != Vector3.ZERO else Vector3.UP
	p.color = color
	p.amount = amount
	p.restart()
	p.emitting = true


var _forge_fx: CPUParticles3D

## Small bright sparks off hot metal under the hammer, falling as they cool
## (Block, 2026-12-28: "a better heat visual"); a blow that moves the metal
## throws more.
func forge_sparks(at: Vector3, moved: bool) -> void:
	if _forge_fx == null:
		_forge_fx = FireModels.sparks(3.0)
		_forge_fx.preprocess = 0.0
		_forge_fx.one_shot = true
		_forge_fx.emitting = false
		_forge_fx.explosiveness = 0.95
		_forge_fx.lifetime = 0.55
		_forge_fx.emission_sphere_radius = 0.03
		_forge_fx.spread = 75.0
		_forge_fx.initial_velocity_min = 0.9
		_forge_fx.initial_velocity_max = 2.6
		_forge_fx.gravity = Vector3(0.0, -7.0, 0.0)
		_forge_fx.top_level = true
		add_child(_forge_fx)
	WorldOrigin.place(_forge_fx, at)
	_forge_fx.amount = 26 if moved else 12
	_forge_fx.restart()
	_forge_fx.emitting = true


## Rebuild the off-hand model when what it holds changes ("" = empty):
## its held model, else its voxel item model scaled to the hand, held in a
## left fist (FpHands.build_off) so the part shows in the left hand
## (Block, 2026-12-27: parts weren't visible while combining them).
func set_offhand(item_id: String, pigment := "", look := Color.WHITE) -> void:
	if (item_id == _off_id and pigment == _off_pigment and _hands_look == _off_look and look == _off_tint) or _off_root == null:
		return
	_off_tint = look
	if (item_id != "") != _off_busy:
		_off_busy = item_id != ""
		_tool_id = "-"   # the main hand's left grip comes and goes with it (set_tool next frame)
	_off_id = item_id
	_off_pigment = pigment
	_off_look = _hands_look
	for c in _off_root.get_children():
		_off_root.remove_child(c)
		c.queue_free()
	if item_id == "":
		return
	var model := HeldModels.build(item_id, _material)
	if model == null:
		model = FpHands.item_model(item_id)
	if model == null:
		model = HeldModels.painted_fallback(item_id, FpHands.item_size())
	if model != null:
		PlayerModel.paint_held(model, pigment)
		_off_root.add_child(model)
		MaterialLook.paint(model, look, _look_materials)
		LightViews.mark_holder(model, LightViews.HOLDER_LAYERS[0])
	if show_hands:
		FpHands.build_off(_off_root, _hands_look if not _hands_look.is_empty() else PlayerModel.SKIN, PlayerModel.body_material)


## Flames and light on a held torch or lamp (Lights.glow of the hand's and
## the off-hand's stacks; {} = unlit). Called every frame. They are your
## held lights (LightViews holder slot 0): your tool and hands never shadow them.
func set_lights(main_g: Dictionary, off_g: Dictionary) -> void:
	for pair in [[_tool_pivot, main_g], [_off_root, off_g]]:
		var at := LightViews.anchor(pair[0])
		LightViews.set_lit(at, pair[1], LightViews.HOLDER_LAYERS[0])
		LightViews.upright(at)


## Rebuild the held-tool model (and the hands holding it, FpHands) when the
## selection or the hands' look (bare skin or worn mitts) changes.
func set_tool(tool_id: String, hands_look: Array = PlayerModel.SKIN, pigment := "", look := Color.WHITE) -> void:
	if flow.lifting or _loosed or (tool_id == _tool_id and hands_look == _hands_look and pigment == _pigment and look == _tool_tint):
		return   # just thrown: the hands stay as they are till the arm has followed through
	var same_grip := tool_id == _tool_id
	var arm_pose := _arm_points() if same_grip else {}
	_tool_id = tool_id
	if carry != null:
		carry.hold(StoneLooks.split(tool_id)[0])
	_hands_look = hands_look
	if stance != null:
		stance.hands_look = hands_look
	for c in _tool_pivot.get_children():
		_tool_pivot.remove_child(c)
		c.queue_free()
	if pigment != "" and not HeldModels.has_model(tool_id) and not ToolDefs.is_tool_item(tool_id):
		_tool_pivot.add_child(HeldModels.painted_fallback(tool_id))
	else:
		_build_tool(tool_id)
	_pigment = pigment
	PlayerModel.paint_held(_tool_pivot, pigment)
	_tool_tint = look
	MaterialLook.paint(_tool_pivot, look, _look_materials)   # green wood, wet clay
	if show_hands:
		FpHands.build(_tool_pivot, StoneLooks.split(tool_id)[0], hands_look, PlayerModel.body_material, not _off_busy)
		if not arm_pose.is_empty():
			_aim_arms(arm_pose)
	LightViews.mark_holder(_tool_pivot, LightViews.HOLDER_LAYERS[0])
	_tool_pivot.remove_meta(WetLook.META)   # new meshes: WetLook puts its film back on


## The metal being forged that the held tongs grip ({}: none), at its heat
## (SmithModels.hold; Block, 2026-12-28: "the tongs should physically hold the
## iron"). Called every frame after set_tool.
func set_work(st: Dictionary, heat_c: float) -> void:
	SmithModels.hold(_tool_pivot, st, StoneLooks.split(_tool_id)[0], heat_c)


## What the right hand holds hangs under this (FishingLineViews).
func held_root() -> Node3D:
	return _tool_pivot


## The drop spindle hangs lower as its thread grows (SpinCue).
func sink_spindle(box: SpinCue) -> void:
	box.sink(_tool_pivot, get_process_delta_time())


## Wet hands and tool in first person (WetLook; Block, 2026-12-18), 0-1.
func set_wet(wet: float) -> void:
	if _tool_pivot != null:
		WetLook.apply(_tool_pivot, wet, false)


func _build_tool(tool_id: String) -> void:
	# Parts are sized in metres and textured from the shared texture array
	# (surface_textured.gdshader, projected from three sides), like the
	# built pieces in the world.
	var wood := ["surface.wood", Color(0.55, 0.40, 0.25), Color(0.82, 0.74, 0.64)]
	var haft := ["surface.wood", Color(0.5, 0.38, 0.26), Color(0.66, 0.55, 0.44)]
	var chert := ["detail.stone", Color(0.34, 0.33, 0.37), Color(0.42, 0.41, 0.46)]
	var stone := ["surface.stone", Color(0.45, 0.44, 0.46), Color(0.9, 0.9, 0.9)]
	var cord := ["detail.fibre", Color(0.6, 0.5, 0.36), Color(0.78, 0.66, 0.48)]
	var skin := ["detail.soft", Color(0.78, 0.60, 0.48), Color(0.98, 0.76, 0.62)]
	var model := HeldModels.build(tool_id, _material)   # tools: jointed, textured models
	if model != null:
		ActionMotions.turn_head(model, StoneLooks.split(tool_id)[0])
		_tool_pivot.add_child(model)
		return
	match StoneLooks.split(tool_id)[0]:
		"hands":
			if not show_hands:   # FpHands draws the bare hand
				_part(BoxMesh.new(), Vector3(0.09, 0.09, 0.16), Vector3(0, 0, 0), Vector3.ZERO, skin)
		"digging_stick_improvised", "digging_stick_basic", "digging_stick_refined":
			_part(CylinderMesh.new(), Vector3(0.022, 0.9, 0.022), Vector3(0, 0.15, -0.1), Vector3(-35, 0, 0), haft)
			if tool_id != "digging_stick_improvised":   # a carved point (fire-hardened: dark)
				var tip := wood if tool_id == "digging_stick_basic" else ["surface.char", Color(0.25, 0.18, 0.12), Color(1.4, 1.3, 1.2)]
				_part(CylinderMesh.new(), Vector3(0.022, 0.12, 0.0), Vector3(0, 0.51 * 0.82 + 0.15, -0.1 - 0.51 * 0.57), Vector3(-35, 0, 0), tip)
		"wooden_spade":
			_part(CylinderMesh.new(), Vector3(0.022, 0.8, 0.022), Vector3(0, 0.12, -0.05), Vector3(-35, 0, 0), haft)
			_part(BoxMesh.new(), Vector3(0.16, 0.22, 0.03), Vector3(0, -0.2, 0.17), Vector3(-35, 0, 0), wood)
		"wooden_hoe":
			_part(CylinderMesh.new(), Vector3(0.02, 0.8, 0.02), Vector3(0, 0.12, -0.05), Vector3(-35, 0, 0), haft)
			_part(BoxMesh.new(), Vector3(0.1, 0.03, 0.18), Vector3(0, 0.45, -0.25), Vector3(-35, 0, 0), wood)
		"hammerstone":
			_part(SphereMesh.new(), Vector3(0.055, 0.045, 0.05), Vector3(0, 0, -0.02), Vector3.ZERO, stone)
		"stone_hand_axe":
			# A hand axe has no handle: a shaped stone held in the hand.
			_part(BoxMesh.new(), Vector3(0.05, 0.10, 0.15), Vector3(0, 0.02, -0.06), Vector3(-30, 0, 0), chert)
		"hafted_stone_axe":
			_part(CylinderMesh.new(), Vector3(0.02, 0.55, 0.02), Vector3(0, 0.08, -0.05), Vector3(-30, 0, 0), haft)
			_part(BoxMesh.new(), Vector3(0.04, 0.12, 0.16), Vector3(0, 0.3, -0.2), Vector3(-30, 0, 0), chert)
			_part(CylinderMesh.new(), Vector3(0.026, 0.06, 0.026), Vector3(0, 0.3, -0.12), Vector3(-30, 0, 0), cord)
		"hafted_ground_axe":
			_part(CylinderMesh.new(), Vector3(0.02, 0.55, 0.02), Vector3(0, 0.08, -0.05), Vector3(-30, 0, 0), haft)
			_part(SphereMesh.new(), Vector3(0.04, 0.12, 0.17), Vector3(0, 0.3, -0.2), Vector3(-30, 0, 0), chert)
			_part(CylinderMesh.new(), Vector3(0.026, 0.06, 0.026), Vector3(0, 0.3, -0.12), Vector3(-30, 0, 0), cord)
		"hafted_stone_adze":
			_part(CylinderMesh.new(), Vector3(0.02, 0.55, 0.02), Vector3(0, 0.08, -0.05), Vector3(-30, 0, 0), haft)
			_part(SphereMesh.new(), Vector3(0.12, 0.03, 0.14), Vector3(0, 0.33, -0.22), Vector3(-30, 0, 0), chert)
			_part(CylinderMesh.new(), Vector3(0.026, 0.06, 0.026), Vector3(0, 0.3, -0.12), Vector3(-30, 0, 0), cord)
		"stone_knife":
			_part(CylinderMesh.new(), Vector3(0.018, 0.12, 0.018), Vector3(0, -0.02, 0), Vector3(-60, 0, 0), haft)
			_part(BoxMesh.new(), Vector3(0.012, 0.03, 0.1), Vector3(0, 0.03, -0.1), Vector3(-60, 0, 0), chert)
		"tongs":
			for sx in [-0.012, 0.012]:
				_part(CylinderMesh.new(), Vector3(0.01, 0.45, 0.01), Vector3(sx, 0.08, -0.12), Vector3(-40, 0, sx * 300.0), ["surface.wood", Color(0.5, 0.6, 0.35), Color(0.7, 0.85, 0.6)])
		"fire_drill":
			_part(CylinderMesh.new(), Vector3(0.012, 0.45, 0.012), Vector3(0, 0.1, -0.08), Vector3(-25, 0, 0), wood)
		"bow_drill":
			_part(CylinderMesh.new(), Vector3(0.014, 0.6, 0.014), Vector3(0, 0.05, -0.12), Vector3(0, 0, 80), haft)
			_part(CylinderMesh.new(), Vector3(0.012, 0.35, 0.012), Vector3(0, 0.1, -0.12), Vector3(-20, 0, 0), wood)
		_:
			# Any other item: its voxel item model scaled to the hand (a part
			# held to join in the hands, HandAssembly), else its ground shape
			# with its colour over the matching detail texture.
			var vm := FpHands.item_model(tool_id)
			if vm != null:
				_tool_pivot.add_child(vm)
				return
			var shape := EntityViews.shape_of(tool_id)
			var mesh := EntityViews._shape_mesh(shape)
			var col := ItemDefs.color(tool_id)
			var d := GameData.item(tool_id)
			if d.has("look") and d["look"].has("color"):
				var c: Array = d["look"]["color"]
				col = Color(float(c[0]), float(c[1]), float(c[2]))
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = _material(["detail." + EntityViews.ground_detail(tool_id), col, col * 1.25])
			var fit := 0.16 / maxf(0.05, mesh.get_aabb().get_longest_axis_size())
			mi.scale = Vector3.ONE * minf(1.0, fit) if not shape in ["rod", "bundle", "log"] else Vector3.ONE * minf(1.0, 0.35 / mesh.get_aabb().size.y)
			mi.position = Vector3(0, 0, -0.05)
			mi.rotation_degrees = Vector3(-30, 0, 0) if shape in ["rod", "bundle", "log"] else Vector3.ZERO
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tool_pivot.add_child(mi)


## One part of a held model, sized in metres: a box (size), a cylinder
## (radius, height; a zero third value makes it a cone tip) or a sphere
## (radii). look = [texture key, flat colour, tint].
func _part(mesh: PrimitiveMesh, size: Vector3, pos: Vector3, rot_deg: Vector3, look: Array) -> void:
	var mi := MeshInstance3D.new()
	if mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		cm.bottom_radius = size.x
		cm.top_radius = size.z
		cm.height = size.y
		cm.radial_segments = 8
	elif mesh is SphereMesh:
		var sm := mesh as SphereMesh
		sm.radius = size.x
		sm.height = size.y * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		mi.scale = Vector3(1, 1, size.z / size.x)
	elif mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _material(look)
	_tool_pivot.add_child(mi)


## A textured material for a held part, or the flat colour when the texture
## has no art. Close to the eye, so the texture repeats every 12.5 cm.
func _material(look: Array) -> Material:
	var layer := BlockTextures.entity_layer(String(look[0]))
	if layer < 0:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = look[1]
		mat.roughness = 1.0
		return mat
	var m := ShaderMaterial.new()
	m.shader = load(EntityViews.SURFACE_SHADER)
	BlockTextures.bind_entity_pages(m, BlockTextures.entity_texture_pages())
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("flat_colour", look[1])
	m.set_shader_parameter("tint", look[2])
	m.set_shader_parameter("tiles", 8.0)
	return m


## Play an action motion on the held tool (ActionMotions, data/motions.json)
## over about `seconds` (stretched to the motion's own limits). The pivot is
## posed each frame in _process from the render clock: visual only.
func play_motion(motion: String, seconds: float) -> void:
	if not ActionMotions.has_motion(motion):
		return
	_land(false)   # a blow still on its way lands before the next motion
	_awaiting = false
	_whooshed = false
	_hit_stop = 0.0
	if flow.lifting and motion != MotionFlow.LIFT:
		_stop_lift()
	var on := flow.goes_on(_motion, motion) and not _rewind
	flow.stroke(ActionMotions.duration(motion, seconds), on)
	if on:   # held: the motion runs on round its loop
		_motion_len = ActionMotions.duration(motion, seconds)
		return
	_end_throw()
	_blending = _motion != "" and _tool_pivot != null
	if _blending:
		_blend_from_here()
	_motion = motion
	_motion_len = ActionMotions.duration(motion, seconds)
	_motion_t = 0.0
	if motion == JOIN_MOTION:
		_join_hold = _motion_len + float(FpHands.join_cfg().get("hold_s", 0.4))


## The next pose is eased to from the one shown now.
func _blend_from_here() -> void:
	_blending = true
	_blend_s = 0.0
	_blend_from = _tool_pivot.transform
	_blend_arms = _arm_points()


## A button that works is down this frame: a motion with a loop runs on.
func keep_motion() -> void:
	flow.keep()


## A craft's result, from the player's own action or the host's answer: what it
## made is lifted in the hands once they are free.
func finish_beat(res: Dictionary) -> void:
	flow.made(res)


func _step_lift(delta: float) -> void:
	var item := flow.due(_motion == "" and stance.moving() == "" and stance.reached() < 0.35, delta)
	if item == "" or _tool_pivot == null:
		return
	set_tool(item, _hands_look)
	flow.lifting = true
	play_motion(MotionFlow.LIFT, MotionFlow.LIFT_S)


func _stop_lift() -> void:
	flow.lifting = false
	_tool_id = "-"   # set_tool draws what is in the hand now


## Draw back to throw, or draw a bow ("shoot"), and wait there (ThrowWindup)
## until let_fly. `draw_s` is how long a bow takes to draw.
func raise_throw(motion := "throw", draw_s := 0.0) -> void:
	_raised = motion
	play_motion(motion, draw_s if draw_s > 0.0 else 0.6)
	_hold_at = float(ActionMotions.windup(motion)["hold"])


## The arm is all the way back.
func throw_drawn() -> bool:
	return _motion == _raised and _motion_t >= _hold_at


func let_fly() -> void:
	_hold_at = -1.0
	if _raised == "throw":   # a slow draw (the sling) still follows through at a throw's pace
		_motion_len = ActionMotions.duration("throw", 0.6)


## Where the playing motion is, 0-1.
func motion_t() -> float:
	return _motion_t


## It left the hand: the hands follow through without it.
func loose() -> void:
	_loosed = true
	for c in _tool_pivot.get_children():
		if c is Node3D and not str(c.name).contains("FpHands"):
			(c as Node3D).visible = false


## Lower a raised throw again (let go of, not thrown).
func lower_throw() -> void:
	if _motion == _raised:
		_hold_at = -1.0
		_rewind = true


func _end_throw() -> void:
	_hold_at = -1.0
	_rewind = false
	if _loosed:
		_loosed = false
		_tool_id = "-"   # set_tool draws what is in the hand now


## Take the hands back to rest from a motion that was let go of (EatHold).
func stop_motion() -> void:
	if _motion != "":
		_hold_at = -1.0
		_rewind = true


## The motion playing now ("" at rest).
func current_motion() -> String:
	return _motion


func _process(delta: float) -> void:
	_pose_join(delta)
	_pose_guard(delta)
	_step_blows(delta)
	flow.step(delta)
	_step_lift(delta)
	if _motion == "" or _tool_pivot == null:
		return
	var held := minf(_hit_stop, delta)   # stopped on the contact
	_hit_stop -= held
	_motion_t += (delta - held) / maxf(0.05, _motion_len) * (-1.0 if _rewind else 1.0)
	var hit := ActionMotions.impact(_motion)
	if not _whooshed and not _pending.is_empty() and _motion_t >= hit * 0.45 and HitFeel.of(_motion).get("whoosh", false):
		_whooshed = true
		play("swoosh", (_pending[1] as Dictionary).get("position", Vector3.ZERO), -14.0)
	if not _pending.is_empty() and _motion_t >= hit:
		_motion_t = hit   # the contact is seen, however long the frame was
		_land(true)
	if _hold_at >= 0.0:
		_motion_t = minf(_motion_t, _hold_at)
	var round_t := flow.wrap(_motion, _motion_t) if not _rewind else _motion_t
	if round_t != _motion_t:
		_land(true)
		_blend_from_here()
		_motion_t = round_t
	if _motion_t >= 1.0 or (_rewind and _motion_t <= 0.0):
		_end_motion()
		return
	var fp := ActionMotions.fp_sample(_motion, _motion_t)
	var target := Transform3D(Basis.from_euler((fp[1] as Vector3) * PI / 180.0), fp[0])
	_blend_s += delta - held
	var w := ActionMotions.transition_weight(_blend_s, _motion_len) if _blending else 1.0
	_tool_pivot.transform = _blend_from.interpolate_with(target, w) if _blending else target
	# The baked endpoints are from the pack's grip, not necessarily ours.
	# Ease elbows and the left hand to the actual selected grip at each end.
	var rest := _arm_points(true, target)
	# The forearms stay on the shoulders: their elbows follow the pivot's move
	# (part of it, fp_hands "shoulder_follow") but not its turn, so a swing
	# bends the wrist instead of swinging the whole forearm round the grip
	# like part of the tool (Block, 2026-12-27: the hand didn't look attached).
	var shoulders := _arm_points(true, Transform3D(Basis.IDENTITY, target.origin * FpHands.shoulder_follow()))
	var authored := ActionMotions.fp_arms(_motion, _motion_t)
	var clip_w := smoothstep(0.0, 0.1, minf(_motion_t, 1.0 - _motion_t))
	var arms := {}
	for k in rest:
		var base: Vector3 = shoulders[k] if str(k).begins_with("arm_") else rest[k]
		var desired: Vector3 = base.lerp(authored.get(k, base), clip_w)
		arms[k] = (_blend_arms.get(k, rest[k]) as Vector3).lerp(desired, w) if _blending else desired
	_aim_arms(arms)
	if w >= 1.0:
		_blending = false
		_blend_arms.clear()


## Bring both hands up together while parts are joined in them, so what
## each hand holds stays in view through the hold of R; ease back after.
func _pose_join(delta: float) -> void:
	if _tool_root == null or _off_root == null:
		return
	_join_hold = maxf(0.0, _join_hold - delta)
	var want := 1.0 if _join_hold > 0.0 or _joint else 0.0   # held up: also through a long frame
	if want == 0.0 and _join == 0.0:
		return
	var c := FpHands.join_cfg()
	_join = move_toward(_join, want, delta * float(c.get("ease", 6.0)))
	var k := smoothstep(0.0, 1.0, _join)
	if _joint:
		# A piece held up and worked place by place (HandJoinView): the left
		# hand holds its end, the right one is where the player moves it.
		_jab = maxf(0.0, _jab - delta * 6.0)
		var press := Vector3(0.0, -0.012, -0.02) * sin(_jab * PI)
		_tool_root.position = TOOL_ROOT.lerp(_joint_at + FpHands._v(c.get("work_hand"), Vector3.ZERO), k) + press
		_off_root.position = OFF_ROOT.lerp(FpHands._v(c.get("hold_hand"), OFF_ROOT) + Vector3(0.0, _joint_up, 0.0), k)
		_off_root.rotation_degrees = OFF_TURN.lerp(FpHands._v(c.get("left_turn"), OFF_TURN), k)
		return
	var wob := sin(float(Time.get_ticks_msec()) * 0.012) * float(c.get("wobble_m", 0.006)) * k
	_tool_root.position = TOOL_ROOT.lerp(FpHands._v(c.get("right"), TOOL_ROOT), k) + Vector3(0, wob, 0)
	_off_root.position = OFF_ROOT.lerp(FpHands._v(c.get("left"), OFF_ROOT), k) - Vector3(0, wob, 0)
	_off_root.rotation_degrees = OFF_TURN.lerp(FpHands._v(c.get("left_turn"), OFF_TURN), k)


## Swing the off-hand's shield up before the body while it is raised, and
## back down after (Guard; data/motions.json "fp_guard").
func _pose_guard(delta: float) -> void:
	if _off_root == null or _join > 0.0 or (not guard_up and _guard_k == 0.0):
		return
	var c: Dictionary = GameData.motions().get("fp_guard", {})
	_guard_k = move_toward(_guard_k, 1.0 if guard_up else 0.0, delta * float(c.get("ease", 8.0)))
	var k := smoothstep(0.0, 1.0, _guard_k)
	_off_root.position = OFF_ROOT.lerp(FpHands._v(c.get("at"), OFF_ROOT), k)
	_off_root.rotation_degrees = OFF_TURN.lerp(FpHands._v(c.get("turn"), OFF_TURN), k)


## Hold a joined piece up and work it at `at` (before the camera): the models
## of the parts in the hands are hidden meanwhile, the hands stay
## (HandJoinView; Block, 2026-12-28). `on` false puts them back.
func show_joint(on: bool, at := Vector3.ZERO, up := 0.0) -> void:
	if on:
		_joint_at = at
		_joint_up = up
		_join_hold = maxf(_join_hold, 0.12)
		for root in [_tool_pivot, _off_root]:
			for c in root.get_children():
				if c is Node3D and (c as Node3D).visible and not str(c.name).begins_with("FpHands"):
					(c as Node3D).visible = false
					_joint_hid.append(c)
	elif _joint:
		for c in _joint_hid:
			if is_instance_valid(c):
				(c as Node3D).visible = true
		_joint_hid.clear()
	_joint = on
	if carry != null:
		carry.steady = on


## The working hand presses down for a stroke on the piece held up.
func joint_stroke() -> void:
	_jab = 1.0


## How far the hands are brought together for joining parts, 0 to 1.
func join_amount() -> float:
	return _join


func _arm_points(rest := false, pivot: Transform3D = Transform3D.IDENTITY) -> Dictionary:
	if _tool_pivot == null:
		return {}
	var points := FpHands.points(_tool_pivot.get_node_or_null("FpHands"), rest)
	var xf := pivot if rest else _tool_pivot.transform
	for k in points:
		points[k] = xf * (points[k] as Vector3)
	return points


## Baked motions (the motion pack) reach the forearms to the pack's shoulders
## apart from the tool: points from the tool root's space into the pivot's.
## {} puts them back.
func _aim_arms(arms: Dictionary) -> void:
	if arms.is_empty() and not _arms_aimed:
		return
	_arms_aimed = not arms.is_empty()
	var hands: Node3D = null
	for c in _tool_pivot.get_children():
		if str(c.name).contains("FpHands") and not c.is_queued_for_deletion():
			hands = c as Node3D
	var inv := _tool_pivot.transform.affine_inverse()
	for side in ["r", "l"]:
		var to = arms.get("arm_" + side)
		var hand = arms.get("hand_" + side)
		if to != null and hands != null:
			# Keep the elbow below the wrist and in front of the eye, so the
			# forearm runs on from the fist out of the bottom of the view
			# instead of pointing at the camera (FpHands.in_view).
			var wrist = FpHands.wrist_of(hands, side, null if hand == null else inv * (hand as Vector3))
			if wrist != null:
				to = FpHands.in_view(to as Vector3, _tool_pivot.transform * (wrist as Vector3), _tool_root.position)
		FpHands.aim(hands, side, null if to == null else inv * (to as Vector3), null if hand == null else inv * (hand as Vector3))


## A quick strike with whatever is held (no target result to pick by).
func swing(duration: float) -> void:
	play_motion(ActionMotions.pick(_tool_id, "swing"), duration)


## React to an authority result for a swing (or a scoop, kind "scoop") at
## `target`: the motion for the held tool and the result's action. The sounds
## and chips come when the tool arrives (HitFeel).
func on_swing(res: Dictionary, target: Dictionary, duration: float, kind := "swing") -> void:
	if res.get("reason", "") == "rate" and _motion != "":
		return   # asked again too soon: the swing in the air carries on
	if not res.get("stop", false):   # a held action stopped (HeldStop): the hands stay at rest
		play_motion(ActionMotions.pick(_tool_id, kind, str(res.get("action", ""))), duration)
	if res.get("pending", false):   # co-op client: effects come with the host's answer
		_awaiting = _motion != ""
	elif _motion != "" and HitFeel.waits(res) and res.get("reason", "") != "rate" and not flow.continued:
		_pending = [res, target]
	else:
		effects(res, target)


## A swing on a piece worked by hand moves: the hands make that move in place
## of the tool's swing (CraftStance). False when the tool's swing should play.
func craft_swing(move: String, res: Dictionary, target: Dictionary, duration: float) -> bool:
	var went: bool = res.get("ok", false) or res.get("pending", false)
	if not went or not stance.has_move(move):
		return false
	craft_stroke(move, duration, target.get("position", Vector3.ZERO), int(target.get("id", -1)))
	if not res.get("pending", false):
		effects(res, target)
	return true


## One stroke of the hands on the placed piece `id`, worked at `at`.
func craft_stroke(move: String, duration: float, at: Vector3, id: int) -> void:
	if _motion != "":   # a swing still in the air gives way to the work
		if not _pending.is_empty():
			_land(false)
		_end_motion()
	stance.stroke(move, duration, at, _camera.global_basis if _camera.is_inside_tree() else _camera.basis)
	stance.jolt_piece(id)


## The motion is over: the tool and arms back to rest.
func _end_motion() -> void:
	_end_throw()
	if flow.lifting:
		_stop_lift()
	_motion = ""
	_blending = false
	_blend_arms.clear()
	_tool_pivot.position = Vector3.ZERO
	_tool_pivot.rotation = Vector3.ZERO
	_aim_arms({})


## The co-op host's answer to a swing this client is making: it lands with
## the motion, or at once when the tool has already got there.
func answer(res: Dictionary, target: Dictionary) -> void:
	var waited := _awaiting
	_awaiting = false
	if waited and _motion != "" and HitFeel.waits(res) and not flow.continued:
		_pending = [res, target]   # _process lands it, at once if it is late
	else:
		effects(res, target)


## Another player's blow, `seconds` from now as their body gets there.
func later(seconds: float, res: Dictionary, target: Dictionary) -> void:
	if seconds <= 0.0 or not HitFeel.waits(res):
		effects(res, target)
	else:
		_later.append([seconds, res, target])


## Your own blow arrives: its sounds and chips, and on something solid (and
## `felt`: the tool is still there to stop) the hit stop and the view's kick.
func _land(felt: bool) -> void:
	if _pending.is_empty():
		return
	var res: Dictionary = _pending[0]
	var target: Dictionary = _pending[1]
	_pending = []
	effects(res, target)
	if not felt or not HitFeel.solid(res):
		return
	var f := HitFeel.of(_motion)
	_hit_stop = float(f.get("stop_ms", 0.0)) / 1000.0
	_kick_amp = Vector2(-deg_to_rad(float(f.get("dip_deg", 0.0))), deg_to_rad(float(f.get("roll_deg", 0.0))))
	_kick_t = 0.0


func _step_blows(delta: float) -> void:
	if _kick_t >= 0.0:
		_kick_t += delta
		kicked.emit(_kick_amp * HitFeel.spring(_kick_t))
		if _kick_t >= HitFeel.KICK_S:
			_kick_t = -1.0
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= delta
		if float(_later[i][0]) <= 0.0:
			var blow: Array = _later.pop_at(i)
			effects(blow[1], blow[2])


## Fresh wood, for the chips an axe throws.
const WOOD_CHIPS := Color(0.82, 0.70, 0.50)


## Sounds and chips for an authority result, at the moment of the blow.
func effects(res: Dictionary, target: Dictionary) -> void:
	var at: Vector3 = target.get("position", Vector3.ZERO)
	var normal := Vector3(target.get("normal", Vector3i.UP))
	if not res.get("ok", false):
		if res.get("reason", "") != "rate":
			play("whiff", at, -8.0)
		return
	match res.get("action", ""):
		"loosen", "break", "scoop", "cut":
			var m: int = res.get("material", VoxelDefs.DIRT)
			var stony: bool = VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE
			var col: Color = VoxelDefs.color(m)
			# Stone being worked rings or thuds by what it is (rubble picked
			# up by hand doesn't).
			var stone_feel := MaterialCues.feel(VoxelDefs.material_name(m)) if stony and res.get("action", "") != "scoop" else ""
			var spoke := MaterialCues.struck(self, stone_feel, at, normal, MaterialCues.sparks_with(_tool_id))
			if res.get("completed", false):
				play("crumble", at, -2.0)
				burst(at, normal, col, 24)
			else:
				if not spoke:
					play("chip" if stony else "thud", at, -4.0)
				burst(at, normal, col, 8)
		"strike_stone":   # a cobble struck on rock in the hand (StoneStriking): chips off the stone and the face
			var face: Color = VoxelDefs.color(int(res.get("material", VoxelDefs.DIRT)))
			if not MaterialCues.struck(self, MaterialCues.feel(VoxelDefs.material_name(int(res.get("material", VoxelDefs.DIRT)))), at, normal, true, -3.0):
				play("chip", at, -3.0)
			burst(at, normal, face, 8)
			burst(at, normal, face.lightened(0.35), 6)
			if res.get("completed", false):   # the last blow, or a soft stone crumbling
				play("crumble", at, -4.0)
				burst(at, normal, face.lightened(0.2), 16)
		"forge":   # a hammer or chisel on hot metal (Smithing): a ring and a spray of sparks
			play("ring", at, -4.0)
			forge_sparks(at, res.has("move"))
			if res.has("move"):
				play("thud", at, -8.0)
		"thrust", "blow":   # a spear's jab, or any strike along the look line (Thrust): a thud on a hit, a whiff past
			if res.get("hit", false):
				play("thud", at, -3.0)
				burst(at, normal, Color(0.45, 0.1, 0.08), 6)
			else:
				play("whiff", at, -6.0)
		"strike":   # knapping or carving a workpiece where it lies
			var stony := str(res.get("look", "")) == "stone"
			if not MaterialCues.struck(self, MaterialCues.feel(str(res.get("stone", ""))), at, Vector3.UP, true, -6.0):
				play("chip" if stony else "chop", at, -6.0)
			burst(at, Vector3.UP, res.get("color", Color(0.7, 0.6, 0.5)), 6 if stony else 4)
		"drill", "drill_light":   # smoke from a fire or torch drill
			MaterialCues.drilled(self, res, at)
			ProcessSounds.play(self, res, at)
		"craft", "hand_craft":   # a stroke on a piece worked by hand (HandMoves)
			MaterialCues.worked(self, res, at)
			ProcessSounds.play(self, res, at, ToolDefs.can_chop(_tool_id))
			if res["action"] == "craft" and str(res.get("move", "")) == "cut" and str(res.get("of", "")) in ["wood", "brush", ""]:
				stance.shave(at, WorkpieceModels.FRESH_WOOD[0])   # (chips would fill the view close up in the hands)
		"chop", "buck", "split", "kindle":   # wood struck: a standing tree, a felled log, raw timber on the ground
			var action := str(res["action"])
			play("chop", at, -9.0 if action == "kindle" else -3.0)
			burst(at, normal, WOOD_CHIPS, 8)
			if res.get("completed", false):
				match action:
					"chop":
						play("crash", at, 0.0)   # the tree comes down
					"buck":
						play("thud", at, -2.0)   # the cut length drops free
					"split":
						play("wood_snap", at, 0.0)   # the timber parts
		_:   # every other hand job that works a material
			if res.has("drift"):
				puff(at + Vector3(0, 0.45, 0), MaterialCues.CHAFF, 9, 0.9, res["drift"])   # grain tossed: the husks blow off (WindToss)
			ProcessSounds.play(self, res, at)
