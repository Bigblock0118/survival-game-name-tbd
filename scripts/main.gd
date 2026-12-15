extends Node3D
## Milestone 0 entry point: builds the world, systems, player and HUD, and
## handles global keys (pause, saves, quality presets, benchmark, debug time).

const WORLD_SEED := 20261215
const AUTOSAVE_SECONDS := 300.0
const QUALITY_NAMES := ["Low", "Medium", "High"]

var clock: GameClock
var world: VoxelWorld
var renderer: ChunkRenderer
var entities: EntityManager
var views: EntityViews
var authority: GameAuthority
var player: Player
var hud: HUD
var benchmark: Benchmark
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var quality := 1
var startup_mesh_stats := {}
var _autosave_timer := 0.0
var _ready_done := false
var inv_panel: InventoryPanel
var debug_menu: DebugMenu
var craft_panel: CraftPanel
var _tool_q := -1.0
var _spawn_point := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_environment()
	hud = HUD.new()
	add_child(hud)
	hud.resume_pressed.connect(func(): _set_paused(false))
	hud.save_pressed.connect(_quicksave)
	hud.load_pressed.connect(_quickload)
	hud.quit_pressed.connect(func(): get_tree().quit())
	hud.show_loading("Generating world...")
	await get_tree().process_frame
	await get_tree().process_frame
	_start_world()
	hud.show_loading("")
	_ready_done = true


func _pausable(n: Node) -> Node:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)
	return n


func _start_world() -> void:
	clock = _pausable(GameClock.new())
	world = _pausable(VoxelWorld.new())
	world.generate(WORLD_SEED)
	entities = _pausable(EntityManager.new())
	views = _pausable(EntityViews.new(entities))
	for e in world.generated_entities:
		entities.add(e)
	renderer = _pausable(ChunkRenderer.new(world))
	startup_mesh_stats = renderer.build_all_now()
	authority = _pausable(GameAuthority.new())
	authority.setup(world, entities, clock)
	authority.feedback.connect(func(_pid, text): hud.message(text, 6.0))
	authority.player_respawned.connect(_on_respawned)
	var spawn := _find_spawn()
	_spawn_point = spawn
	authority.add_player(1, spawn)
	player = Player.new()
	player.setup(authority, world, entities)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.position = spawn
	player.yaw = PI * 0.5
	player._apply_look()
	benchmark = Benchmark.new()
	add_child(benchmark)
	benchmark.finished.connect(func(path, summary):
		hud.message("Benchmark done: %s" % summary, 10.0)
		hud.message("Report: %s" % path, 15.0))
	inv_panel = InventoryPanel.new()
	hud.add_child(inv_panel)
	inv_panel.setup(authority, player)
	debug_menu = DebugMenu.new()
	hud.add_child(debug_menu)
	debug_menu.setup(authority, clock)
	debug_menu.action.connect(_debug_action)
	craft_panel = CraftPanel.new()
	hud.add_child(craft_panel)
	craft_panel.setup(authority)
	craft_panel.finished.connect(_close_panels)
	player.workpiece_opened.connect(_open_workpiece)
	apply_quality(quality)
	hud.message("Early spring, day 1. You have nothing. F1 shows the controls, Tab opens the inventory.", 10.0)
	hud.message("Look for fallen sticks under the trees, stones along the stream and chert nodules on the limestone hill to the east.", 14.0)
	hud.message("Right-click a stick or nodule onto a rock, stump or the ground, then press E on it to choose what to make. F6 opens the debug menu (test kit, items, time).", 16.0)
	hud.message("Nights are near freezing. Watch your body heat, water, food and rest (top left). Drink at the stream with E; Z sleeps.", 18.0)
	for e in GameData.errors():
		hud.message("DATA ERROR: " + e, 30.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


## The authority moved the player back to their spawn point after death.
func _on_respawned(pid: int, pos: Vector3) -> void:
	if pid != player.player_id:
		return
	player.position = pos
	player.velocity = Vector3.ZERO
	_close_panels()


func _find_spawn() -> Vector3:
	var c := Vector2i(108, 128)
	for r in range(0, 60):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := c.x + dx
				var z := c.y + dz
				var y := world.surface_block_y(x, z)
				if world.get_block(x, y, z) != VoxelDefs.GRASS:
					continue
				var p := Vector3(x + 0.5, y + 1.0, z + 0.5)
				var clear := true
				for a in entities.colliders_near(p):
					if (a as AABB).grow(1.5).has_point(p + Vector3(0, 0.5, 0)):
						clear = false
						break
				if clear:
					return p
	return Vector3(c.x + 0.5, 40, c.y + 0.5)


func _build_environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.55, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.76, 0.80)
	sky_mat.ground_horizon_color = Color(0.55, 0.55, 0.52)
	sky_mat.ground_bottom_color = Color(0.25, 0.24, 0.22)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.75, 0.80)
	env.fog_sky_affect = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_color = Color(1.0, 0.96, 0.88)
	add_child(sun)


func quality_name() -> String:
	return QUALITY_NAMES[quality]


## Low: aimed at old/integrated GPUs. Medium: mid-range. High: your 4070 Ti.
func apply_quality(q: int) -> void:
	quality = q
	var vp := get_viewport()
	var shadows := q > 0
	match q:
		0:
			renderer.set_view_distance(96.0)
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = 0.75
			env.fog_density = 0.016
			env.ssao_enabled = false
		1:
			renderer.set_view_distance(160.0)
			vp.msaa_3d = Viewport.MSAA_2X
			vp.scaling_3d_scale = 1.0
			env.fog_density = 0.008
			env.ssao_enabled = false
			sun.directional_shadow_max_distance = 60.0
		2:
			renderer.set_view_distance(300.0)
			vp.msaa_3d = Viewport.MSAA_4X
			vp.scaling_3d_scale = 1.0
			env.fog_density = 0.004
			env.ssao_enabled = true
			sun.directional_shadow_max_distance = 100.0
	sun.shadow_enabled = shadows
	renderer.set_shadows(shadows)
	views.set_shadows(shadows)
	player.camera.far = renderer.view_distance + 20.0


## Tab toggles the inventory. Godot uses Tab to move focus between buttons,
## so it is caught here, before the GUI sees it (except while typing).
func _input(event: InputEvent) -> void:
	if not _ready_done or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_TAB and not get_tree().paused:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		_toggle_panel(inv_panel)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_done or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			if inv_panel.visible or debug_menu.visible or craft_panel.visible:
				_close_panels()
			else:
				_set_paused(not get_tree().paused)
		KEY_F6:
			if not get_tree().paused:
				_toggle_panel(debug_menu)
		KEY_F1:
			_debug_action("help")
		KEY_F2:
			_debug_action("quality")
		KEY_F3:
			_debug_action("perf")
		KEY_F5:
			_debug_action("save")
		KEY_F9:
			_debug_action("load")
		KEY_F10:
			_debug_action("benchmark")
		KEY_T:
			debug_menu.skip_hours(1.0)


## Debug and game actions shared by the hotkeys and the debug menu.
func _debug_action(what: String) -> void:
	match what:
		"help":
			hud.toggle_help()
		"quality":
			apply_quality((quality + 1) % 3)
			hud.message("Quality: %s" % quality_name())
		"perf":
			hud.toggle_perf()
		"save":
			_quicksave()
		"load":
			_quickload()
		"benchmark":
			if not benchmark.running and not get_tree().paused:
				_close_panels()
				hud.message("Benchmark running (about 25 s)...", 6.0)
				benchmark.run(self)
		"fly":
			player.flying = not player.flying
			player.velocity = Vector3.ZERO
			hud.message("Flying: %s" % ("on (Space up, Ctrl down)" if player.flying else "off"))
		"to_spawn":
			player.position = _spawn_point
			player.velocity = Vector3.ZERO
			authority.update_player_position(1, _spawn_point)
			hud.message("Back at the spawn point.")


func _toggle_panel(panel: Control) -> void:
	var opening := not panel.visible
	_close_panels()
	if opening:
		panel.call("open")
		player.input_enabled = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _close_panels() -> void:
	for panel in [inv_panel, debug_menu, craft_panel]:
		if panel.visible:
			panel.call("close")
	player.input_enabled = true
	if not get_tree().paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _open_workpiece(id: int) -> void:
	if get_tree().paused:
		return
	_close_panels()
	craft_panel.open_on(id)
	player.input_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _set_paused(p: bool) -> void:
	get_tree().paused = p
	hud.set_paused(p)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED)


func _player_view() -> Dictionary:
	return {"pos": player.position, "yaw": player.yaw, "pitch": player.pitch,
		"flying": player.flying}


func _save(path: String, label: String) -> void:
	var r := SaveSystem.save_game(path, world, entities, authority, clock, _player_view())
	if r["ok"]:
		hud.message("%s: %d edited chunks, %.1f KB, %.0f ms" % [label, r["chunks"], r["bytes"] / 1024.0, r["ms"]])
	else:
		hud.message(r["error"])


func _quicksave() -> void:
	_save(SaveSystem.QUICKSAVE, "Saved")


func _quickload() -> void:
	var r := SaveSystem.load_game(SaveSystem.QUICKSAVE, world, entities, authority, clock)
	if not r["ok"]:
		hud.message(r["error"])
		return
	var pv: Dictionary = r["player_view"]
	player.position = pv["pos"]
	player.yaw = pv["yaw"]
	player.pitch = pv["pitch"]
	player.flying = pv["flying"]
	player.velocity = Vector3.ZERO
	player._apply_look()
	hud.message("Loaded quicksave (%.0f ms)." % r["ms"])
	if get_tree().paused:
		_set_paused(false)


func _process(delta: float) -> void:
	if not _ready_done:
		return
	if not get_tree().paused:
		authority.tick(delta)
		_autosave_timer += delta
		if _autosave_timer >= AUTOSAVE_SECONDS:
			_autosave_timer = 0.0
			_save(SaveSystem.AUTOSAVE, "Autosaved")
	_update_lighting()
	_update_hud()


func _update_lighting() -> void:
	var h := clock.hour_of_day()
	var t := clampf((h - 6.33) / 12.33, 0.0, 1.0)
	var day := clock.daylight()
	var elev := sin(t * PI) * deg_to_rad(48.0)
	sun.rotation = Vector3(-maxf(elev, 0.05), lerpf(PI * 0.5, -PI * 0.5, t), 0.0)
	sun.light_energy = smoothstep(0.0, 0.15, day) * 1.25
	env.ambient_light_energy = lerpf(0.10, 0.9, day)
	env.background_energy_multiplier = lerpf(0.04, 1.0, day)
	env.fog_light_energy = lerpf(0.05, 1.0, day)


func _update_hud() -> void:
	var inv := authority.inventory(1)
	hud.set_clock(clock.label())
	var v := authority.vitals(1)
	hud.set_vitals(v, authority.air_c(), authority.felt_c(1), authority.warmth_breakdown(1))
	hud.set_sleeping(bool(v.get("asleep", false)), "Sleeping...  %s\nTime runs x%.0f.  %.0f h of tiredness left.  Z to get up." % [
		clock.label(), clock.time_scale, float(v["awake"])])
	hud.set_inventory(inv)
	hud.set_load(authority.carry_kg(1), authority.load_speed_factor(1), authority.can_sprint_load(1), authority.heavy_kg())
	var info := _target_info()
	hud.set_target(info[0], info[1])
	hud.set_progress(authority.work_progress(1, player.target) if not player.target.is_empty() else 0.0)
	if hud.perf_visible():
		hud.set_perf(_perf_text())


func _target_text() -> String:
	var info := _target_info()
	return info[0] if info[1] == "" else "%s  -  %s" % [info[0], info[1]]


## [title, detail] for the target box under the crosshair.
func _target_info() -> Array:
	var t := player.target
	if t.is_empty():
		return ["", ""]
	if t["kind"] == "water":
		return ["Water", "Hold E: drink (%d%% now)" % roundi(float(authority.vitals(1)["water"]))]
	if t["kind"] == "entity":
		var e := entities.get_entity(t["id"])
		if e.is_empty():
			return ["", ""]
		match e["type"]:
			"tree":
				var sp: Dictionary = TreeLogic.SPECIES[e["species"]]
				if e["species"] == "birch" and Gathering.can_strip(authority.held_tool(1)[0]):
					return ["%s (%s)" % [sp["name"], sp["wood"]], "Hold LMB: peel bark (%d left)" % Gathering.bark_left(e)]
				return ["%s (%s)" % [sp["name"], sp["wood"]], TreeLogic.cut_status(e, player.position)]
			"log":
				var lt := "%s log (%s, %.1f m)" % [TreeLogic.SPECIES[e["species"]]["name"], e.get("condition", "green"), float(e["length"])]
				var hints := PackedStringArray()
				if ToolDefs.can_chop(authority.held_tool(1)[0]):
					hints.append("Hold LMB: cut a billet (%d/%d)" % [int(e.get("buck", 0)), Gathering.buck_needed(e)])
				if e["species"] == "birch" and Gathering.can_strip(authority.held_tool(1)[0]):
					hints.append("Hold LMB: peel bark (%d left)" % Gathering.bark_left(e))
				hints.append("RMB with stock: work on it")
				return [lt, "  ·  ".join(hints)]
			"stump":
				return ["%s stump" % TreeLogic.SPECIES[e["species"]]["name"], "A good work surface: right-click stock onto it"]
			"plant":
				return ["Nettle patch", "E: gather the stalks by hand"]
			"workpiece":
				var wl := Crafting.describe(e)
				var r := Crafting.recipe_of(e)
				var how := "E: choose what to make"
				if not r.is_empty():
					how = "E: work it" if r["kind"] == "pattern" else "Hold LMB with %s  ·  E: details" % Crafting.tool_word(r)
				return [wl[0], ("%s  ·  " % wl[1] if wl.size() > 1 and not r.is_empty() else "") + how]
			"item":
				var st := GameAuthority.entity_stack(e)
				return [Inventory.label(st), "E: pick up   (%.1f kg)" % Inventory.stack_weight(st)]
		return ["", ""]
	var m: int = t["material"]
	var ht := authority.held_tool(1)
	var tool: String = ht[0]
	_tool_q = ht[1]
	var mc: Vector3i = t["micro"]
	var bm := world.get_block(mc.x >> 1, mc.y >> 1, mc.z >> 1)
	if ToolDefs.can_cut(tool, bm):
		var n := ToolDefs.cut_swings(tool, bm)
		var secs: float = n * ToolDefs.swing_time(tool, bm, true, _tool_q)
		return [VoxelDefs.material_name(bm), "Hold LMB: cut out an intact block, %d swings (~%.0f s)" % [n, secs]]
	var mname := VoxelDefs.material_name(m)
	if VoxelDefs.HARVEST_CLASS[m] == VoxelDefs.CLASS_UNBREAKABLE:
		return [mname, "Unbreakable"]
	var action := ToolDefs.action_for(m)
	if action == "scoop":
		var hand := "Hold E: scoop by hand, %s" % _step_text(ToolDefs.HAND, m)
		if ToolDefs.profile_for(tool, m).is_empty() or tool == ToolDefs.HAND:
			return [mname, hand]
		return [mname, "Hold LMB: scoop, %s.  %s" % [_step_text(tool, m), hand]]
	var hits := ToolDefs.hits_per_cell(tool, m)
	if hits == 0:
		var need := "Needs a hammerstone" if action == "break" else "Needs a digging tool"
		return [mname, "%s (holding %s)" % [need, ToolDefs.label(tool).to_lower()]]
	var into := VoxelDefs.material_name(VoxelDefs.BREAKS_TO[m]).to_lower()
	return [mname, "Hold LMB: %s into %s, %s" % ["loosen" if action == "loosen" else "break", into, _step_text(tool, m)]]


func _step_text(tool: String, m: int) -> String:
	var hits := ToolDefs.hits_per_cell(tool, m)
	var per_cell: float = hits * ToolDefs.swing_time(tool, m, false, _tool_q if tool != ToolDefs.HAND else -1.0)
	return "%d swing%s per cell (%.1f s)" % [hits, "" if hits == 1 else "s", per_cell]


func _perf_text() -> String:
	var r := renderer
	var avg := 0.0
	for s in r.mesh_ms_samples:
		avg += s
	if not r.mesh_ms_samples.is_empty():
		avg /= r.mesh_ms_samples.size()
	var p := player.position
	return "\n".join([
		"FPS %d   frame %.1f ms" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0],
		"Draw calls %d   primitives %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)],
		"RAM %.0f MB   VRAM %.0f MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0],
		"Chunks drawn %d   terrain tris %d" % [r.chunk_mesh_count(), r.total_tris],
		"Remesh last %.1f ms  avg %.1f ms   edit->visible %.0f ms" % [r.last_mesh_ms, avg, r.edit_latency_ms],
		"Remesh queue %d   entities %d" % [r.pending_count(), entities.entities.size()],
		"Quality %s   view %.0f m" % [quality_name(), r.view_distance],
		"Pos %.1f %.1f %.1f   %s" % [p.x, p.y, p.z, "flying" if player.flying else ("ground" if player.on_floor else "air")],
		"GPU %s" % RenderingServer.get_video_adapter_name(),
	])
