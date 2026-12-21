extends Node3D
## Milestone 0 entry point: builds the world, systems, player and HUD, and
## handles global keys (pause, saves, quality presets, benchmark, debug time).

const WORLD_SEED := SaveSlots.DEFAULT_SEED
## The start screen and main menu (StartMenu; Block, 2026-12-19).
const START_SCENE := "res://scenes/start_menu.tscn"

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
var lighting: WorldLighting
var quality := 1
var startup_mesh_stats := {}
var _autosave_timer := 0.0
var _ready_done := false
var inv_panel: InventoryPanel
var debug_menu: DebugMenu
var craft_picker: CraftPicker   # what to make, by the crosshair (knapping and carving in the world)
var woodpile_panel: WoodpilePanel   # E on a woodpile of mixed wood: pick what to take
var map_panel: MapPanel
var guide_panel: GuidePanel
var _guide_return_wp := -1   # workpiece to reopen when the guide closes
var _guide_return_inv := false   # reopen the inventory when the guide closes (a link in its details)
var _tool_q := -1.0
var _spawn_point := Vector3.ZERO
## Co-op (M6 playtest): the network session, the other players' models and
## which player this machine plays (1 solo and on the host; the host's id
## for us when joined).
var net: NetSession
var remote_players: RemotePlayers
var emote_wheel: EmoteWheel
var hit_marks: HitMarks   # red marks at the screen edge toward what threw you (Block, question 1112)
var hurt_fx: HurtEffects   # getting hurt: red flash, flinch, low-health heartbeat (Kyle)
var coop_panel: CoopPanel
var local_pid := 1
var _menu_open := false
var ambience: Ambience
## The sun's declination at midsummer, in degrees (the seasons' sun path).
const MAX_DECLINATION := 23.44
## The world folder being played (SaveSlots; "" when main runs without the
## start screen, which keeps the old quicksave and autosave paths), and the
## seconds played since its last save (its world.cfg's play time).
var world_id := ""
var _played_s := 0.0
var weather_view: WeatherView   # rain and snow around the camera (seasons and weather)
var fall_mist: FallMist         # spray and mist at the nearest waterfalls' feet (Kyle, question 644)
var snow_view: SnowView         # lying snow and ice in the block and water shaders (question 200)


func _ready() -> void:
	UserDataMove.run()   # main.tscn run on its own skips the start screen
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The window's close button saves first, like Esc → Quit game (Block,
	# question 752): main handles the close request (_notification).
	get_tree().set_auto_accept_quit(false)
	GameSettings.apply_audio()
	GameSettings.apply_window(get_window())
	_build_environment()
	hud = HUD.new()
	add_child(hud)
	hurt_fx = HurtEffects.new()   # over the HUD, under its panels and menus
	hud.add_child(hurt_fx)
	hit_marks = HitMarks.new()
	hud.add_child(hit_marks)
	hud.options.changed.connect(_option_changed)
	hud.resume_pressed.connect(func(): _set_paused(false))
	hud.save_pressed.connect(_quicksave)
	hud.load_pressed.connect(_quickload)
	hud.quit_pressed.connect(func(): _leave_game(true))
	hud.menu_pressed.connect(func(): _leave_game(false))
	hud.coop_pressed.connect(_open_coop)
	hud.world_pause_pressed.connect(func(): net.set_world_paused(not net.world_paused))
	hud.death.wake_pressed.connect(_close_death)
	hud.death.load_pressed.connect(func(): if _quickload(): _close_death())
	hud.death.menu_pressed.connect(func(): _leave_game(false))
	hud.show_loading("Generating world...")
	await get_tree().process_frame
	await get_tree().process_frame
	_start_world()
	hud.show_loading("")
	_ready_done = true


## Make the regions the authority would otherwise build at once in its first
## frames (within keep_m + ENSURE_AHEAD_M of the player) now, behind the
## loading screen or the load: building them on the spot froze the game for
## seconds just after it started.
func _ready_regions(at: Vector3) -> void:
	world.ensure_regions_near([at], world.keep_m + GameAuthority.ENSURE_AHEAD_M)
	# Start the next ring in the background now, not at the first region
	# check 5 s in: a player who set off at once reached a diagonal region
	# before it was begun, and it was made in one frame (0.6 s here; 2026-12-19
	# bug test).
	world.queue_regions_near([at], world.keep_m + GameAuthority.REGION_AHEAD_M)


func _pausable(n: Node) -> Node:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)
	return n


func _start_world() -> void:
	clock = _pausable(GameClock.new())
	world = _pausable(VoxelWorld.new())
	# The map past the first 1024 m (world generation phase 2): regions open
	# on every side of the start (WorldGenerator.SPAN_REGIONS).
	var span := WorldGenerator.SPAN_REGIONS
	world.set_span(span, span, span, span)
	# Only the regions around the start are made now; the rest are made as
	# players come near (world generation phase 2, regions on demand).
	world_id = str(SaveSlots.launch().get("world", ""))
	world.generate(int(SaveSlots.launch().get("seed", WORLD_SEED)), true, [SPAWN_HINT])
	# How far land is kept follows the view distance: set it before the first
	# regions are made (`_ready_regions`), or a larger view (High) made the
	# first region check, a few seconds in, build the rest in one frame
	# (2 to 3 s; Block's F10 runs, 2026-12-20).
	world.keep_m = keep_m_for(float(GameSettings.get_value("graphics", "view_m")))
	entities = _pausable(EntityManager.new())
	views = _pausable(EntityViews.new(entities))
	views.clock = clock
	GeneratedEntities.spawn_all(world, entities)
	world.region_built.connect(func(_r: Vector2i, list: Array) -> void:
		GeneratedEntities.add_region(world, entities, list, world.region_in_background))
	renderer = _pausable(ChunkRenderer.new(world))
	var launch := NetSession.launch()
	authority = _pausable(ReplicaAuthority.new() if launch["mode"] == "join" else GameAuthority.new())
	authority.setup(world, entities, clock)
	authority.feedback.connect(func(pid, text): if pid == local_pid: hud.message(text, 6.0))
	authority.player_respawned.connect(_on_respawned)
	authority.player_died.connect(_on_died)
	var spawn := _find_spawn()
	_spawn_point = spawn
	authority.add_player(1, spawn)
	_ready_regions(spawn)
	player = Player.new()
	player.setup(authority, world, entities)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.position = spawn
	player.yaw = PI * 0.5
	player._apply_look()
	# Chunk streaming (world generation phase 2): only the chunks around the
	# player are meshed, nearest first.
	renderer.focus_node = player
	startup_mesh_stats = renderer.build_all_now()
	views.focus_node = player
	EntityViews.prewarm_models()
	views.build_near_now()
	ambience = Ambience.new()
	add_child(ambience)
	weather_view = WeatherView.new()
	weather_view.world = world
	weather_view.entities = entities
	add_child(weather_view)
	snow_view = SnowView.new(world, renderer.opaque_material, renderer.water_material)
	add_child(snow_view)
	fall_mist = FallMist.new(world)
	add_child(fall_mist)
	ambience.setup(authority, local_pid)
	weather_view.lightning_struck.connect(ambience.thunder)
	var clues := WorldClues.new()   # rock carvings and chert glints (Block's progression aids)
	clues.setup(world, entities, player)
	_pausable(clues)
	var paint_views := PaintViews.new()
	paint_views.setup(world, authority.clock)
	_pausable(paint_views)
	var sap_views := SapViews.new()   # spouts and hung containers on tapped birches
	sap_views.setup(authority, player)
	_pausable(sap_views)
	var bee_nests := BeeNestViews.new()   # bee nests, opened hollows and combs (Kyle's honeycomb plan)
	bee_nests.setup(authority, player)
	_pausable(bee_nests)
	var grass_view := TallGrassView.new()
	grass_view.setup(world, authority, player)
	_pausable(grass_view)
	benchmark = Benchmark.new()
	add_child(benchmark)
	benchmark.finished.connect(func(path, summary):
		hud.message("Benchmark done: %s" % summary, 10.0)
		hud.message("Report: %s" % path, 15.0))
	inv_panel = InventoryPanel.new()
	hud.add_child(inv_panel)
	inv_panel.goals = goals
	inv_panel.setup(authority, player)
	inv_panel.guide_requested.connect(_guide_from_inventory)
	debug_menu = DebugMenu.new()
	hud.add_child(debug_menu)
	debug_menu.setup(authority, clock)
	debug_menu.action.connect(_debug_action)
	woodpile_panel = WoodpilePanel.new()
	hud.add_child(woodpile_panel)
	woodpile_panel.setup(authority)
	woodpile_panel.finished.connect(_close_panels)
	map_panel = MapPanel.new()
	hud.add_child(map_panel)
	map_panel.setup(authority)
	guide_panel = GuidePanel.new()
	hud.add_child(guide_panel)
	guide_panel.setup()
	guide_panel.journal_text = func() -> String: return Journal.page_text(authority, local_pid)
	# E on a workpiece: the short list by the crosshair (Block, question 780).
	craft_picker = CraftPicker.new()
	hud.add_child(craft_picker)
	craft_picker.setup(authority)
	craft_picker.chosen.connect(_on_pick_chosen)
	craft_picker.take_back.connect(func(id): authority.request_craft_take_back(local_pid, id))
	craft_picker.guide_requested.connect(func(page): _open_guide(page, craft_picker.wp_id))
	craft_picker.closed.connect(func(): if not _menu_open: player.input_enabled = true)
	craft_picker.preview_changed.connect(func(): player.set_outline_preview(craft_picker.preview()))
	# Hold B: the emote wheel (co-op emotes, Emotes; Block).
	emote_wheel = EmoteWheel.new()
	hud.add_child(emote_wheel)
	emote_wheel.can_open = _can_emote
	emote_wheel.picked.connect(func(id): player.emote(id))
	authority.player_pushed.connect(func(pid, push):
		if pid == player.player_id:
			player.knockback(push)
			hit_marks.add_push(push))
	hurt_fx.hurt.connect(func(lost): player.flinch(HurtEffects.kick_deg(lost), float(HurtEffects.cfg()["kick_s"])))
	hurt_fx.heartbeat.connect(func(share): player.feedback.play("heartbeat", player.eye_position(), lerpf(-14.0, -3.0, share)))
	player.workpiece_opened.connect(_open_workpiece)
	player.inspected.connect(_on_inspected)
	player.storage_opened.connect(_open_storage)
	player.woodpile_opened.connect(_open_woodpile)
	_start_net(launch)
	var loaded := _open_launched_world(launch)
	apply_graphics()
	if not loaded:
		hud.tip("Early spring, day 1. You have nothing. F1 shows the controls, Tab opens the inventory, G the field guide.", 10.0)
		if GameSettings.get_value("gameplay", "start_tips"):
			_start_tips()
	for e in GameData.errors():
		hud.message("DATA ERROR: " + e, 30.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


## The world the start screen chose (SaveSlots.launch): load its save, or save
## a new world at once so Continue finds it. Not when joining a host. A save
## that fails to load goes back to the start screen with the reason, so the
## world's folder is never written over by a fresh world. True if loaded.
func _open_launched_world(launch: Dictionary) -> bool:
	if world_id == "" or launch["mode"] == "join":
		return false
	var path := str(SaveSlots.launch().get("load", ""))
	if path == "":
		OneLife.set_on(authority, bool(SaveSlots.launch().get("one_life", false)))   # one life only (Block, question 1062)
		_save(SaveSlots.save_path(world_id), "New world saved")
		return false
	var err := _load_save(path)
	if err != "":
		world_id = ""
		_back_to_menu(err)
		return false
	renderer.build_all_now()
	views.build_near_now()
	return true


## Esc → Main menu or Quit game: save first (alone or as the host of a world
## from the start screen), stop co-op, then go to the start screen or quit.
## A save that fails keeps the game open, with the reason on screen.
func _leave_game(quit: bool) -> void:
	var client := net.is_client()
	if net.online():
		net.stop()
	if world_id != "" and not client and not _save(SaveSlots.save_path(world_id), "Saved"):
		return
	if quit:
		get_tree().quit()
	else:
		_back_to_menu("")


## Back to the start screen, with `notice` shown there ("" for none).
func _back_to_menu(notice: String) -> void:
	NetSession.set_launch(NetSession.launch().merged({"mode": "", "notice": notice}, true))
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(START_SCENE)


## The emote wheel opens only in play: no menu or panel open, the mouse
## captured and the player awake.
func _can_emote() -> bool:
	if _menu_open or not player.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return false
	for panel in [inv_panel, debug_menu, woodpile_panel, map_panel, guide_panel, coop_panel, craft_picker]:
		if panel != null and panel.visible:
			return false
	return not bool(authority.vitals(local_pid).get("asleep", false))


## The first-day tips (Options → Gameplay → Tips at the start).
func _start_tips() -> void:
	hud.tip("Look for fallen sticks under the trees, stones along the stream and chert stones on limestone hills. G → \"Your first day\" walks you through the first tools.", 14.0)
	hud.tip("Right-click a stick or knapping stone onto a rock, stump or the ground, then press E on it to choose what to make. F6 opens the debug menu (test kit, items, time).", 16.0)
	hud.tip("Nights are near freezing: have a fire going by dusk and sleep beside it (Z). The first day stays dry. Watch your body heat, water, food and rest (top left); drink at the stream with E.", 18.0)


# --- co-op (M6 playtest; NetSession does the networking) ---------------------

func _start_net(launch: Dictionary) -> void:
	net = NetSession.new()
	net.name = "Net"
	net.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(net)
	net.setup(world, entities, authority, clock)
	net.spawn_point = _spawn_point
	remote_players = RemotePlayers.new()
	_pausable(remote_players)
	remote_players.setup(authority)
	coop_panel = CoopPanel.new()
	hud.add_child(coop_panel)
	coop_panel.setup(net, launch)
	coop_panel.host_requested.connect(func(port, nm): net.host(port, nm))
	coop_panel.join_requested.connect(func(addr, port, nm):
		NetSession.set_launch({"mode": "join", "address": addr, "port": port, "name": nm})
		get_tree().paused = false
		get_tree().reload_current_scene())
	coop_panel.leave_requested.connect(_leave_coop)
	net.status.connect(func(t): hud.message(t, 8.0))
	authority.feedback.connect(net.host_feedback)
	authority.player_respawned.connect(net.host_respawned)
	authority.player_died.connect(net.host_died)
	authority.player_died.connect(_note_one_life_end)
	authority.player_pushed.connect(net.host_pushed)
	net.joined.connect(_on_net_joined)
	net.left.connect(_back_to_menu)
	net.result_arrived.connect(_on_net_result)
	net.acted.connect(_on_net_acted)
	net.world_pause_changed.connect(_on_world_pause)
	player.swing_result.connect(func(res, t): net.host_action(local_pid, "request_swing", res, t))
	player.acted.connect(func(method, res, t): net.host_action(local_pid, method, res, t))
	if str(launch.get("notice", "")) != "":
		hud.message(str(launch["notice"]), 12.0)
	match launch["mode"]:
		"host":
			net.host(int(launch["port"]), str(launch["name"]))
		"join":
			player.input_enabled = false
			hud.show_loading("Joining %s..." % launch["address"])
			net.join(str(launch["address"]), int(launch["port"]), str(launch["name"]))


## Joined a host: this machine now plays the id the host gave it.
func _on_net_joined(pid: int) -> void:
	local_pid = pid
	player.player_id = pid
	remote_players.local_pid = pid
	for panel in [inv_panel, debug_menu, woodpile_panel, map_panel, craft_picker]:
		panel.set("pid", pid)
	debug_menu.spawn.pid = pid
	player.position = authority.players[pid]["pos"]
	player.velocity = Vector3.ZERO
	player.input_enabled = true
	hud.show_loading("")
	hud.message("Joined as %s. The host saves the game." % str(authority.players[pid].get("name", "")), 8.0)


## The host's answer to something this client asked for.
func _on_net_result(method: String, args: Array, res: Dictionary) -> void:
	match method:
		"request_swing", "request_scoop":
			player.feedback.effects(res, args[0])
		"request_place":
			if res.get("ok", false):
				player.feedback.play("place", res["position"], -4.0)
		"request_interact":
			if res.get("action", "") == "workpiece":
				_open_workpiece(int(res["id"]))
			elif res.get("action", "") == "open_storage":
				_open_storage(int(res["id"]))
			elif res.get("action", "") == "open_woodpile":
				_open_woodpile(int(res["id"]))
			elif res.has("lie_at"):
				player.lie_at(res["lie_at"])


## Another player swung, scooped, struck, placed, threw, ate or drank: play
## the motion on their body (ActionMotions), and the sounds and chips at what
## they hit.
func _on_net_acted(pid: int, method: String, res: Dictionary, target: Dictionary) -> void:
	remote_players.act(pid, method, res)
	if method in ["request_swing", "request_scoop", "request_thrust"] and target.has("position"):
		player.feedback.effects(res, target)
	elif method == "request_place" and res.get("ok", false) and res.has("position"):
		player.feedback.play("place", res["position"], -4.0)


## The host paused or resumed the world for everyone (Block, question 88).
func _on_world_pause(_paused: bool, _by: String) -> void:
	_apply_pause()


## The tree stops for the Esc menu when playing alone, and for everyone when
## the host paused the world. Online, your own menu stops nobody.
func _apply_pause() -> void:
	var online := net != null and net.online()
	var shared := net != null and net.world_paused
	get_tree().paused = shared or (_menu_open and not online)
	var hosting := online and not net.is_client()
	var note := ""
	if shared:
		note = "You paused the game for everyone.\nEsc → Resume for everyone" if hosting else "%s paused the game." % net.paused_by
	hud.set_world_pause(hosting, shared, note)


func _open_coop() -> void:
	_set_paused(false)
	_toggle_panel(coop_panel)


func _leave_coop() -> void:
	if net.is_client():
		net.stop()
		_back_to_menu("You left the co-op game.")
		return
	net.stop()
	hud.message("Stopped hosting. The others' characters stay in the save for when they rejoin.", 8.0)
	_close_panels()


## The authority moved the player back to their spawn point after death.
func _on_respawned(pid: int, pos: Vector3) -> void:
	if pid != player.player_id:
		return
	player.position = pos
	player.velocity = Vector3.ZERO
	hurt_fx.reset()
	hit_marks.reset()
	if hud.death.visible:
		# Where you wake: your camp's bed or the start (HomeCamp). On a co-op
		# client this comes after the death itself, so the screen is told now.
		_death_info["spawn"] = pos
		_death_info["camp"] = HomeCamp.woke_at(authority.players.get(pid, {}).get("camp"), pos)
		hud.death.refresh(_death_info)
	if not hud.death.visible:   # the death screen closed the panels and holds the mouse
		_close_panels()


## The local player died: the death screen (Kyle, 2026-12-20) covers the
## move back to the spawn point until they press Get up. Playing alone the
## world waits meanwhile, like the Esc menu.
var _death_info := {}   # what the death screen shows (DeathScreen.open)


func _on_died(pid: int, cause: String, at: Vector3) -> void:
	if pid != local_pid:
		return
	_close_panels()
	if _menu_open:
		hud.set_paused(false)
	var p: Dictionary = authority.players.get(pid, {})
	var online := net != null and net.online()
	var wake: Vector3 = p.get("spawn", _spawn_point)
	if bool(p.get("woke_at_camp", false)):
		wake = p["pos"]
	_death_info = {"cause": cause, "at": at, "spawn": wake, "camp": HomeCamp.woke_at(p.get("camp"), wake),
		"lived_h": float(p.get("last_life_h", -1.0)), "deaths": int(p.get("deaths", 0)),
		"can_load": not online and SaveSlots.newest_save(world_id) != "" and not OneLife.is_on(authority)}
	if OneLife.is_over(authority):   # the world is over (Block, question 1062)
		_death_info["one_life_over"] = OneLife.ended(authority).merged({"mine": true})
		_one_life_shown = true
	hud.death.open(_death_info)
	_menu_open = true
	player.input_enabled = false
	_apply_pause()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


var _one_life_shown := false   # the end of a one-life world is on screen


## Host: a death that ends a one-life world marks the world's folder, so the
## start screen won't load it again (SaveSlots.mark_ended; Block, question 1062).
func _note_one_life_end(_pid: int, _cause: String, _at: Vector3) -> void:
	if OneLife.is_over(authority) and not net.is_client() and world_id != "":
		SaveSlots.mark_ended(world_id, OneLife.ended(authority))


## Every frame: another player's death ended the one-life world we are in, so
## the same end screen opens for us (the dying player's own comes from `_on_died`).
func _check_one_life_end() -> void:
	if _one_life_shown or not OneLife.is_over(authority):
		return
	_one_life_shown = true
	_close_panels()
	var rec := OneLife.ended(authority).merged({"mine": int(OneLife.ended(authority).get("pid", -1)) == local_pid})
	_death_info = {"one_life_over": rec, "cause": str(rec.get("cause", ""))}
	hud.death.open(_death_info)
	_menu_open = true
	player.input_enabled = false
	_apply_pause()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## Get up after dying: back to playing at the spawn point.
func _close_death() -> void:
	if not hud.death.visible:
		return
	hud.death.close()
	_set_paused(false)


## Where the spawn search starts (also where the first regions are made).
const SPAWN_HINT := Vector3(108, 0, 128)


func _find_spawn() -> Vector3:
	var c := Vector2i(int(SPAWN_HINT.x), int(SPAWN_HINT.z))
	for r in range(0, 60):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := c.x + dx
				var z := c.y + dz
				var y := world.surface_block_y(x, z)
				if world.ground_block(x, y, z) != VoxelDefs.GRASS:
					continue
				var p := Vector3(x + 0.5, y + (0.5 if world.is_half_block(x, y, z) else 1.0), z + 0.5)
				var clear := true
				for a in entities.colliders_near(p):
					if (a as AABB).grow(1.5).has_point(p + Vector3(0, 0.5, 0)):
						clear = false
						break
				if clear:
					return p
	return Vector3(c.x + 0.5, 40, c.y + 0.5)


## The world's light: sky, sun and moon, fog (WorldLighting).
func _build_environment() -> void:
	lighting = WorldLighting.new()
	add_child(lighting)
	env = lighting.env
	sun = lighting.sun


func quality_name() -> String:
	return GameSettings.preset_name()


## F2 (debug): a graphics preset. Low: aimed at old/integrated GPUs. Medium:
## mid-range. High: a recent card. `persist` false leaves the settings file.
func apply_quality(q: int, persist := true) -> void:
	GameSettings.use_preset(q, persist)
	apply_graphics()


## How far untouched land is kept (VoxelWorld.keep_m) for a view distance.
static func keep_m_for(view: float) -> float:
	return maxf(VoxelWorld.KEEP_M, view + 160.0)


## Apply every graphics option (GameSettings) to the scene.
func apply_graphics() -> void:
	quality = int(GameSettings.get_value("graphics", "preset"))
	var vp := get_viewport()
	var view := float(GameSettings.get_value("graphics", "view_m"))
	var shadows := bool(GameSettings.get_value("graphics", "shadows"))
	renderer.set_view_distance(view)
	views.set_view_distance(view)
	# Untouched far terrain is dropped beyond what the renderer may still draw.
	var keep := keep_m_for(view)
	var grew := keep > world.keep_m
	world.keep_m = keep
	if grew and _ready_done and authority != null and authority.players.has(local_pid):
		# A longer view while playing: its regions now, on the settings change,
		# not a few seconds later in the middle of play.
		_ready_regions(authority.players[local_pid]["pos"])
	vp.msaa_3d = GameSettings.msaa_mode(int(GameSettings.get_value("graphics", "msaa")))
	vp.scaling_3d_scale = float(GameSettings.get_value("graphics", "render_scale")) / 100.0
	lighting.apply_graphics(view, shadows, float(GameSettings.get_value("graphics", "shadow_m")),
		bool(GameSettings.get_value("graphics", "bloom")), float(GameSettings.get_value("graphics", "night_brightness")),
		bool(GameSettings.get_value("graphics", "eye_adaptation")))
	env.ssao_enabled = bool(GameSettings.get_value("graphics", "ssao"))
	views.set_light_shadows(bool(GameSettings.get_value("graphics", "light_shadows")))
	renderer.set_shadows(shadows)
	views.set_shadows(shadows)
	player.camera.far = view + 20.0
	player.camera.fov = float(GameSettings.get_value("graphics", "fov"))
	GameSettings.apply_window(get_window())


## An option changed in Esc → Options...
func _option_changed(section: String, _key: String) -> void:
	match section:
		"graphics":
			if renderer != null:
				apply_graphics()
		"sound":
			GameSettings.apply_audio()
		"gameplay":
			if _key == "hints" and ProgressHints.on():
				hints.show_hidden()   # turning hints on again shows the hidden ones


var _close_asked := false   # a close request already tried to save (a second one quits)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Save and quit; if the save fails the game stays open with the
		# reason, and closing again quits without saving.
		if not _ready_done or _close_asked:
			get_tree().quit()
			return
		_close_asked = true
		_leave_game(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		GameSettings.apply_audio(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		GameSettings.apply_audio(true)


## Tab toggles the inventory. Godot uses Tab to move focus between buttons,
## so it is caught here, before the GUI sees it (except while typing).
func _input(event: InputEvent) -> void:
	if not _ready_done or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if hud.death.visible:   # only the death screen's buttons while it is up
		return
	if event.keycode == KEY_TAB and not _menu_open:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		_toggle_panel(inv_panel)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_done or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if hud.death.visible:
		return
	match event.keycode:
		KEY_ESCAPE:
			if hud.options_open():
				hud.options.close()
			elif guide_panel.visible:
				_close_guide()
			elif inv_panel.visible or debug_menu.visible or woodpile_panel.visible or map_panel.visible or coop_panel.visible:
				_close_panels()
			else:
				_set_paused(not _menu_open)
		KEY_G:
			if _menu_open:
				pass
			elif guide_panel.visible:
				_close_guide()
			elif _aimed_workpiece() >= 0:
				# G at a piece being worked in the world: its recipe's page.
				_open_guide(CraftInWorld.guide_page(entities.get_entity(_aimed_workpiece())))
			else:
				_open_guide("")
		KEY_F6:
			if not _menu_open:
				_toggle_panel(debug_menu)
		KEY_M:
			_toggle_map()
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
		KEY_H:
			if not _menu_open and _hint_id != "":
				hints.dismiss(_hint_id)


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
			if not benchmark.running and not _menu_open:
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
			authority.update_player_position(local_pid, _spawn_point)
			hud.message("Back at the spawn point.")
		"coop":
			_open_coop()


## M: read the map in hand (or in the off-hand) full-screen (Maps).
func _toggle_map() -> void:
	if _menu_open or map_panel.visible:
		_close_panels()
		return
	_close_panels()
	if not map_panel.open():
		hud.message("Hold a map in your hand or off-hand to read it (M).")
		return
	player.input_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _toggle_panel(panel: Control) -> void:
	var opening := not panel.visible
	_close_panels()
	if opening:
		panel.call("open")
		player.input_enabled = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## Open the field guide on `page` ("" = where it was). When it was opened
## from a workpiece, closing it returns to that workpiece.
func _open_guide(page: String, return_wp := -1) -> void:
	_close_panels()
	_guide_return_wp = return_wp
	guide_panel.open_on(page)
	player.input_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _close_guide() -> void:
	var back_to := _guide_return_wp
	var to_inv := _guide_return_inv
	_close_panels()
	if back_to >= 0 and not entities.get_entity(back_to).is_empty():
		_open_workpiece(back_to)
	elif to_inv:
		_toggle_panel(inv_panel)


## A guide link in the inventory's item details: open that page, and come back
## to the inventory when the guide closes.
func _guide_from_inventory(page: String) -> void:
	_open_guide(page)
	_guide_return_inv = true


func _close_panels() -> void:
	_guide_return_wp = -1
	_guide_return_inv = false
	for panel in [inv_panel, debug_menu, woodpile_panel, guide_panel, map_panel, coop_panel, craft_picker]:
		if panel.visible:
			panel.call("close")
	player.input_enabled = true
	if not _menu_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _open_workpiece(id: int) -> void:
	if _menu_open:
		return
	_close_panels()
	if entities.get_entity(id).is_empty():
		return
	# Everything is worked on the piece where it lies: E only opens the short
	# list of what to make (question 780). Weaving and coil pots too, and
	# there is no crafting window any more (Block, questions 781 and 782).
	craft_picker.pid = local_pid
	craft_picker.open_on(id)
	player.input_enabled = false


## A recipe taken from the short list: say how to go on in the world.
func _on_pick_chosen(id: int, rid: String) -> void:
	var res := authority.request_craft_choose(local_pid, id, rid)
	if not res.get("ok", false):
		return
	var r := GameData.recipe(rid)
	if Weaving.is_weave(r):
		hud.tip("Weave it where it lies, row by row: left click passes the weft over a crossing, right click under it. On the row marked out, a gold bar shows over and a blue mark under.", 10.0)
	elif Coiling.is_coil(r):
		hud.tip("Build the pot where it stands, from the base up: aim beside it at the next coil's height, as far out as the gold outline, and left click to lay the coil; right click smooths it into the one below.", 10.0)
	elif r["kind"] == "pattern":
		hud.tip("Strike off the stock outside the gold outline, cell by cell from the rim (left click). Before the first strike, R turns the outline and right click moves it.", 10.0)


## The workpiece under the crosshair, or -1.
func _aimed_workpiece() -> int:
	var t := player.target
	if t.get("kind", "") != "entity":
		return -1
	return int(t["id"]) if entities.get_entity(int(t["id"])).get("type", "") == "workpiece" else -1


## E on a woodpile of more than one kind of wood: the list to pick from.
func _open_woodpile(id: int) -> void:
	if _menu_open:
		return
	_close_panels()
	woodpile_panel.open_on(id)
	if woodpile_panel.visible:
		player.input_enabled = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## E on placed storage: the inventory opens with its slot grid on top.
func _open_storage(_id: int) -> void:
	if _menu_open:
		return
	_close_panels()
	inv_panel.open_store()
	player.input_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _set_paused(p: bool) -> void:
	_menu_open = p
	player.input_enabled = not p
	_apply_pause()
	hud.set_paused(p)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED)


func _player_view() -> Dictionary:
	return {"pos": player.position, "yaw": player.yaw, "pitch": player.pitch,
		"flying": player.flying}


func _save(path: String, label: String) -> bool:
	if net.is_client():
		hud.message("Only the host saves the game.")
		return false
	if OneLife.is_over(authority):   # an ended one-life world keeps the save it had (question 1062)
		return true
	var r := SaveSystem.save_game(path, world, entities, authority, clock, _player_view())
	if r["ok"]:
		hud.message("%s: %d edited chunks, %.1f KB, %.0f ms" % [label, r["chunks"], r["bytes"] / 1024.0, r["ms"]])
		SaveSlots.note_saved(world_id, clock.hours, _played_s)
		_played_s = 0.0
	else:
		hud.message(r["error"])
	return bool(r["ok"])


## F5 / Esc → Save: the world's save (SaveSlots), or the quicksave without
## the start screen.
func _quicksave() -> void:
	_save(SaveSlots.save_path(world_id), "Saved")


## F9 / Esc → Load last save: the newer of the world's save and autosave.
## Says whether it loaded.
func _quickload() -> bool:
	if net.is_client():
		hud.message("Only the host loads a save.")
		return false
	if net.client_count() > 0:
		hud.message("Can't load while others are connected: stop hosting first (Esc → Co-op).")
		return false
	var refusal := OneLife.reload_refusal(authority)
	if refusal != "":
		hud.message(refusal)
		return false
	var path := SaveSlots.newest_save(world_id)
	var err := _load_save(path) if path != "" else "No save yet: Esc → Save (F5) makes one."
	if err != "":
		hud.message(err)
		return false
	if _menu_open:
		_set_paused(false)
	return true


## Load the save at `path` into the running world and put the player where it
## was saved. Returns "" or why it couldn't load.
func _load_save(path: String) -> String:
	var r := SaveSystem.load_game(path, world, entities, authority, clock)
	if not r["ok"]:
		return str(r["error"])
	var pv: Dictionary = r["player_view"]
	_ready_regions(pv["pos"])
	player.position = pv["pos"]
	player.yaw = pv["yaw"]
	player.pitch = pv["pitch"]
	player.flying = pv["flying"]
	player.velocity = Vector3.ZERO
	player._apply_look()
	hurt_fx.reset()   # a save with less health is not a hit
	hit_marks.reset()
	var sp = authority.players.get(local_pid, {}).get("spawn")
	if sp is Vector3:
		_spawn_point = sp
		if net != null:
			net.spawn_point = sp
	hud.message("Loaded %s (%.0f ms)." % ["the autosave" if path.get_file() == SaveSlots.AUTO_FILE or path == SaveSystem.AUTOSAVE else "the save", r["ms"]])
	if not (r["unknown_blocks"] as PackedStringArray).is_empty():
		hud.message("Unknown blocks in the save became placeholders: %s" % ", ".join(r["unknown_blocks"]))
	return ""


var _structure_t := 0.0   # seconds until the HUD's structure class is checked again
var _cave_t := 0.0        # seconds until the eye's daylight underground is checked again
var _cave_sky := 1.0      # the eye's daylight share underground (Caves.eye_sky)
var _structure := {}      # the last structure class where the local player stands
var hints := ProgressHints.new()   # next-step hints for the local player (H hides one)
var goals := ProgressGoals.new()   # the local player's early goals (Tab, under Surroundings)


## I at a thing (or at nothing, for the held item): the character's remark,
## if one fits what they carry (Thoughts; Block, question 141), or a line
## saying nothing comes to mind.
func _on_inspected(target: Dictionary) -> void:
	var th := Thoughts.remark(authority, local_pid, target)
	if not th.is_empty():
		hud.thought(Thoughts.quoted(th))
	elif not Thoughts.subjects(authority, local_pid, target).is_empty():
		hud.thought(Thoughts.nothing_text())


var _hint_id := ""
## CraftChoices.likely by stock item and surface, for the crosshair box: a
## stick's list costs about a millisecond to work out, so it is kept until
## what the player carries changes (count and held item in the key).
var _likely_cache := {}


func _process(delta: float) -> void:
	if not _ready_done:
		return
	var t := Time.get_ticks_usec()   # FrameTimes laps: the F10 report's breakdown
	if not get_tree().paused:
		authority.tick(delta)
		t = FrameTimes.lap("game tick (GameAuthority.tick)", t)
		_played_s += delta
		_autosave_timer += delta
		var every := GameSettings.autosave_s()
		if every > 0.0 and _autosave_timer >= every and not net.is_client():
			_autosave_timer = 0.0
			SaveSlots.rotate_autosaves(world_id)   # keep the last few (Block, question 753)
			_save(SaveSlots.autosave_path(world_id), "Autosaved")
			t = FrameTimes.lap("autosave", t)
	_update_lighting(delta)
	LightViews.pick_shadows(get_tree(), player.camera.global_position, views.light_shadows)
	t = FrameTimes.lap("sky and lighting", t)
	weather_view.update(clock.hours, player.camera.global_position, delta, player.camera.far)
	weather_view.set_light(lighting.last)
	lighting.flash = weather_view.flash
	Ice.refresh(world, clock.hours)
	snow_view.update(clock.hours, player.camera.global_position)
	fall_mist.update(player.camera.global_position, delta)
	fall_mist.set_light(lighting.last)
	t = FrameTimes.lap("weather, snow and ice", t)
	_hud_slow_t -= delta
	if not get_tree().paused:
		var hv := authority.vitals(local_pid)
		hurt_fx.step(Survival.health(hv), bool(hv.get("asleep", false)), delta)
		hit_marks.step(delta, player.yaw)
	_check_one_life_end()
	_update_hud(_hud_slow_t <= 0.0)
	t = FrameTimes.lap("HUD text (main._update_hud)", t)
	ambience.pid = local_pid
	hud.set_captions(ambience.captions_text if GameSettings.get_value("accessibility", "captions") else "")
	_structure_t -= delta
	if _structure_t <= 0.0:
		_structure_t = 0.5
		_structure = Shelters.evaluate(world, authority.players[local_pid]["pos"])
		hud.set_structure(_structure)
	FrameTimes.lap("shelter check and the rest of main", t)


func _update_lighting(delta: float) -> void:
	var lit := not Lights.held_glow(authority, local_pid).is_empty() or Fires.burning_light_near(entities, player.position)
	# Seasons and weather drive the sky: cloud cover and the sun's path
	# through the year (a fixed climate keeps the lighting data's values).
	if not Climate.is_fixed():
		lighting.overcast = float(Weather.at(clock.hours, Weather.place(world, player.position))["cloud"])
		lighting.declination = MAX_DECLINATION * Calendar.light_phase(Climate.season_hours(clock.hours))
	# Underground (caves, question 661): the eye's daylight share.
	_cave_t -= delta
	if _cave_t <= 0.0:
		_cave_t = 0.25
		_cave_sky = Caves.eye_sky(world, player.camera.global_position)
		ambience.cave_sky = _cave_sky   # cave sounds hear by the same share
	lighting.cave_sky = lerpf(lighting.cave_sky, _cave_sky, clampf(delta * 3.0, 0.0, 1.0))
	lighting.update(clock.hours, player.camera.global_position, delta, String(_structure.get("class", "none")), lit)


## How often the meters and status badges are worked out again (seconds):
## they change slowly, and their warmth sums and text cost about a fifth of
## the game's own frame time when redone every frame (the frame hitches
## pass, 2026-12-19). The rest of the HUD follows every frame.
const HUD_SLOW_S := 0.2
var _hud_slow_t := 0.0


## `slow`: also the meters and the status badges (`_process` passes true
## every HUD_SLOW_S; a direct call refreshes everything).
func _update_hud(slow := true) -> void:
	var inv := authority.inventory(local_pid)
	hud.set_clock(clock.label(), clock.hour_of_day())
	var v := authority.vitals(local_pid)
	var worn := Inventory.worn_stacks(inv)
	if slow:
		_hud_slow_t = HUD_SLOW_S
		var felt := authority.felt_c(local_pid)
		var warmth := authority.warmth_breakdown(local_pid)
		hud.set_vitals(v, authority.air_c(local_pid), felt, warmth, worn)
		hud.set_status(HudStatus.badges(v, felt, warmth, authority.load_speed_factor(local_pid), authority.can_sprint_load(local_pid), worn, bool(authority.players.get(local_pid, {}).get("smoky", false))))
	hud.set_sleeping(bool(v.get("asleep", false)), "Sleeping...  %s\nTime runs x%.0f.  %.0f h of exhaustion left.  Z to get up." % [
		clock.label(), clock.time_scale, float(v["awake"])])
	hud.set_inventory(inv)
	hud.set_load(authority.carry_kg(local_pid), authority.load_speed_factor(local_pid), authority.can_sprint_load(local_pid), authority.heavy_kg())
	var info := _target_info()
	var awp := _aimed_workpiece()
	hud.target_low = awp >= 0 and str(Crafting.recipe_of(entities.get_entity(awp)).get("kind", "")) in ["pattern", "weave", "coil"]
	if craft_picker.visible:
		info = ["", "", []]   # the pick list stands in for the crosshair box
	hud.set_target(info[0], info[1], info[2])
	var hf := ProgressHints.facts(authority, local_pid, player.target, _structure)
	goals.observe(hf)
	var hint := hints.hint(hf)
	_hint_id = str(hint.get("id", ""))
	hud.set_hint(str(hint.get("text", "")))
	hud.set_progress(maxf(maxf(Maps.work_progress(authority, local_pid), maxf(player.take_up_progress(), HandAssembly.progress(authority, local_pid))),
		authority.work_progress(local_pid, player.target) if not player.target.is_empty() else 0.0))
	hud.set_minimap(Maps.minimap_view(authority, local_pid))
	if hud.perf_visible():
		hud.set_perf(_perf_text())


func _target_text() -> String:
	var info := _target_info()
	var parts := PackedStringArray([info[0]])
	if info[1] != "":
		parts.append(info[1])
	for act in info[2]:
		parts.append("[%s] %s%s" % [act[0], act[1], "" if act[2] else " (not possible)"])
	return "  -  ".join(parts)


## [title, detail, actions] for the target box under the crosshair. Each
## action is [key, text, possible]; an impossible one says what's missing.
func _target_info() -> Array:
	var t := player.target
	if t.is_empty():
		return ["", "", []]
	if t["kind"] == "water":
		var w := roundi(float(authority.vitals(local_pid)["water"]))
		var wacts: Array = [["Hold E", "Drink: a sip about every second", true]]
		var held = Inventory.held(authority.inventory(local_pid))
		var wrmb: Array = _rmb_action(t) if held != null and WaterContainers.holds_water(held["item"]) else []
		if not wrmb.is_empty():
			wacts.append(wrmb)
		return ["Water", "You're at %d%% water" % w, wacts]
	var ht := authority.held_tool(local_pid)
	var tool: String = ht[0]
	_tool_q = ht[1]
	var acts: Array = []
	var title := ""
	var info := ""
	if t["kind"] == "entity":
		var e := entities.get_entity(t["id"])
		if e.is_empty():
			return ["", "", []]
		match e["type"]:
			"tree":
				var sp: Dictionary = TreeLogic.SPECIES[e["species"]]
				title = "%s tree (%s)" % [sp["name"], sp["wood"]]
				info = TreeLogic.cut_status(e, player.position)
				if ToolDefs.can_chop(tool):
					acts.append(["Hold LMB", "Chop: notch the side it should fall toward first, then back-cut", true])
				else:
					acts.append(["Hold LMB", "Felling needs an axe (stone hand axe or hafted stone axe)", false])
				if e["species"] == "birch":
					acts.append(_strip_action(e, tool))
				if Resin.scrapes(e):
					var rl := Resin.left(authority, e)
					if not Gathering.can_strip(tool):
						acts.append(["Hold LMB", "Scraping resin needs a sharp flake", false])
					elif rl <= 0:
						acts.append(["Hold LMB", "No resin left (it weeps more in a couple of days)", false])
					else:
						acts.append(["Hold LMB", "Scrape resin (%d left)" % rl, true])
				var held_st = Inventory.held(authority.inventory(local_pid))
				var sap: Array = SapTaps.actions(authority, local_pid, e, "" if held_st == null else str(held_st["item"]))
				if str(sap[1]) != "":
					info += "  " + str(sap[1])
				acts.append_array(sap[0])
				if SapTaps.tapped(e):
					pass   # E is taken by the tap (SapTaps.actions)
				elif Bees.has_hive(e):
					var bn := BeeNests.actions(authority, e, "" if held_st == null else str(held_st["item"]))   # Kyle's honeycomb plan
					info += "  " + str(bn[0])
					acts.append_array(bn[1])
				elif Embers.fungus_left(e) > 0:
					acts.append(["E", "Knock off horse-hoof fungus (%d on it)" % Embers.fungus_left(e), true])
				elif WildFoods.grubs_left(e) == 0 and Boughs.can_lop(tool):
					acts.append(Boughs.action(authority, e, tool))   # early building (Block, 2026-12-20)
				else:
					acts.append(["E", "Inspect", true])
			"log":
				title = "%s log (%s, %s)" % [TreeLogic.SPECIES[e["species"]]["name"], e.get("condition", "green"), Units.length(float(e["length"]))]
				if ToolDefs.can_chop(tool):
					acts.append(["Hold LMB", "Cut raw timber (%d/%d)" % [int(e.get("buck", 0)), Gathering.buck_needed(e)], true])
				else:
					acts.append(["Hold LMB", "Cutting raw timber needs an axe", false])
				if e["species"] == "birch":
					acts.append(_strip_action(e, tool))
				info = "A work surface: right-click craft stock onto it"
				if not BeeNests.log_nest(e).is_empty():
					var ln := BeeNests.actions(authority, e, tool)   # a felled bee tree (Q1045)
					info = str(ln[0])
					acts.append_array(ln[1])
				elif Embers.fungus_left(e) > 0:
					acts.append(["E", "Knock off horse-hoof fungus (%d on it)" % Embers.fungus_left(e), true])
				elif WildFoods.grubs_left(e) > 0:
					acts.append(["E", "Break it open for beetle grubs", true])
				else:
					acts.append(Boughs.action(authority, e, tool))
			"stump":
				title = "%s stump" % TreeLogic.SPECIES[e["species"]]["name"]
				info = "A good work surface, best for carving: right-click craft stock onto it"
			"plant":
				var pd := GameData.plant(e["species"])
				title = str(pd.get("name", e["species"]))
				if bool(e.get("crop", false)):
					info = Farming.crop_info(authority, e)
					acts.append(["E", "Harvest it" if float(e.get("g", 0.0)) >= 1.0 else "Still growing (%d%%)" % roundi(100.0 * float(e.get("g", 0.0))), float(e.get("g", 0.0)) >= 1.0])
					var crmb := _rmb_action(t)
					if not crmb.is_empty():
						acts.append(crmb)
					return [title, info, acts]
				var pg := PackedStringArray()
				for g in Gathering.plant_gives(e, authority.clock.hours):
					pg.append("%d %s" % [int(g["count"]), ItemDefs.item_name(g["item"]).to_lower()])
				if Gathering.plant_picked(e) and not e.has("left"):
					info = "Picked clean: grows back in about %s" % Fires.game_time(Gathering.regrow_left(authority, e))
					acts.append(["E", "Nothing to gather yet", false])
				elif Gathering.plant_dug(e) and not e.has("left"):
					var verb := "Cut" if Gathering.dig_action(e) == "cut" else "Dig out"
					if Gathering.can_dig_plant(tool, e):
						acts.append(["Hold LMB", "%s %s (%d/%d)" % [verb, ", ".join(pg), int(e.get("dig_work", 0)), Gathering.dig_plant_swings(e, tool)], true])
					else:
						acts.append(["Hold LMB", Gathering.dig_hint(e).trim_suffix("."), false])
				else:
					acts.append(["E", "Gather %s by hand" % ", ".join(pg), true])
				if Uprooting.can_uproot(e) and not (Gathering.plant_dug(e) and not Gathering.plant_picked(e)):
					if Uprooting.wants(e, tool):
						acts.append(["Hold LMB", "Pull it up, roots and all (%d/%d)" % [int(e.get("uproot_work", 0)), Uprooting.pulls_needed(e)], true])
					else:
						acts.append(["Hold LMB", Uprooting.hint(e).trim_suffix("."), false])
			"workpiece":
				var wl := Crafting.describe(e)
				var r := Crafting.recipe_of(e)
				title = wl[0]
				if r.is_empty():
					info = "Nothing chosen yet"
					# Name the likely craft so the list rarely needs reading (CraftChoices; Block).
					var lk := _likely_craft(e)
					acts.append(["E", "Choose what to make" if lk == "" else "Choose what to make (likely: %s)" % str(GameData.recipe(lk)["name"]).get_slice(" (", 0).to_lower(), true])
				else:
					info = wl[1] if wl.size() > 1 else ""
					if r["kind"] == "weave":
						return CraftInWorld.weave_target(authority, local_pid, e, int(t.get("cell", -1)))
					elif r["kind"] == "coil":
						return CraftInWorld.coil_target(authority, local_pid, e, int(t.get("cell", -1)))
					elif r["kind"] == "pattern":
						return CraftInWorld.pattern_target(authority, local_pid, e, int(t.get("cell", -1)))
					else:
						var sg := Crafting.current_stage(e)
						var ss := Crafting.stages(r)
						var si := int(e.get("stage", 0))
						info = "%s  ·  step %d of %d (%d/%d)" % [r["name"], si + 1, ss.size(), int(e["hits"]), int(sg["hits"])]
						var miss := Workpieces.missing(authority, local_pid, sg.get("uses", {}), bool(r.get("dry_wood", false)))
						if bool(sg.get("optional", false)) and miss != "" and int(e["hits"]) == 0:
							acts.append(["Hold LMB", "Skip this optional step (no %s)" % Crafting._uses_text(sg["uses"]), true])
						elif not Crafting.tool_ok(sg, tool):
							acts.append(["Hold LMB", "%s: needs %s" % [sg["verb"], Crafting.tool_word(sg)], false])
						elif bool(sg.get("fire", false)) and not Resin.fire_near(authority, e["pos"]):
							acts.append(["Hold LMB", "%s: needs a fire right beside it" % sg["verb"], false])
						elif miss != "":
							acts.append(["Hold LMB", "%s: needs %s" % [sg["verb"], miss], false])
						else:
							acts.append(["Hold LMB", str(sg["verb"]), true])
						acts.append(["E", "What to make  ·  take it apart", true])
			"fire":
				var fl := Fires.describe(e)
				title = "Fire: " + fl[0].trim_suffix(".")
				var smg := Smudge.describe(e, clock.hours)
				if smg != "":
					fl.append(smg)
				info = "  ".join(fl.slice(1))
				if Fires.can_clear(tool):
					var cr := Fires.clear_refusal(e)
					if cr != "":
						acts.append(["Hold LMB", "Clear the ash: " + cr.trim_suffix("."), false])
					elif Fires.ash_kg(e) > 0.0001:
						acts.append(["Hold LMB", "Scoop out the ash (%s)" % Units.mass(Fires.ash_kg(e)), true])
					else:
						acts.append(["Hold LMB", "Fill in the fire pit", true])
				elif HotStones.can_tong(tool):
					var held := HotStones.held_stone(Inventory.held(authority.inventory(local_pid)))
					if not held.is_empty():
						acts.append(["Hold LMB", "Put the stone back in the fire to heat", true])
					elif HotStones.hot_count(e) > 0:
						acts.append(["Hold LMB", "Lift out a hot stone (%d hot)" % HotStones.hot_count(e), true])
					else:
						acts.append(["Hold LMB", "No hot stones in it yet", false])
				elif e["stage"] == "laid":
					var need := Fires.strokes_needed(e, tool, _tool_q, Survival.craft_mult(authority.vitals(local_pid)))
					if need > 0 and Sparks.is_spark(tool):
						var why := Sparks.refusal(authority, local_pid, e, tool) if not (e.get("tinder", {}) as Dictionary).is_empty() else "Put tinder on it first"
						need = Sparks.strokes(authority, local_pid, tool, need)
						if why == "":
							acts.append(["Hold LMB", "Strike sparks: %d strikes (~%.0f s)" % [need, need * Fires.stroke_seconds(tool, _tool_q)], true])
						else:
							acts.append(["Hold LMB", why, false])
					elif need > 0:
						acts.append(["Hold LMB", "Drill an ember: %d strokes (~%.0f s)" % [need, need * Fires.stroke_seconds(tool, _tool_q)], true])
					else:
						acts.append(["Hold LMB", "Light it: needs a fire drill, bow drill or pyrite", false])
				if not FireHardening.list(e).is_empty():
					var hx: Dictionary = FireHardening.list(e)[FireHardening.list(e).size() - 1]
					acts.append(["E", {"hardened": "Take the hardened stick off", "charred": "Take the charring stick off"}.get(
						FireHardening.state_of(float(hx["h"])), "Take the stick off (not done yet)"), true])
				elif Boiling.boiled_count(e) > 0:
					acts.append(["E", "Take the boiled food out of the pot", true])
				elif Boiling.has_pot(e) and (e["pot"]["food"] as Array).is_empty():
					acts.append(["E", "Take the pot off", true])
				acts.append(["E", "Take cooked food" if Fires.cooked_count(e) > 0 else ("Take back the last piece" if e["stage"] in ["laid", "out"] and not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()) else "Inspect"), true])
			"item":
				var st := GameAuthority.entity_stack(e)
				title = Inventory.label(st)
				var wact := Firewood.action_for(tool, st["item"])
				if wact != "":
					var outs := Firewood.outputs(tool, _tool_q, wact, st["item"])
					var verb := "Split it" if wact == "split" or Firewood.can_split(tool) else "Shave it"
					acts.append(["Hold LMB", "%s into %s (%d/%d)" % [verb, Firewood.outputs_text(outs), int(e.get("split_work", 0)),
						Firewood.swings_needed(tool, wact)], true])
				elif st["item"] == "billet":
					acts.append(["Hold LMB", "Splitting into firewood needs an axe", false])
				elif Firewood.kindles(st["item"]):
					acts.append(["Hold LMB", "Kindling needs an axe or a sharp flake", false])
				if int(st["count"]) > 1:   # one at a time; hold E takes the pile (Block, 2026-12-20)
					acts.append(["E", "Pick up one (%s)" % Units.mass(Inventory.unit_weight(str(st["item"]))), true])
					var per_stack := mini(int(st["count"]), Inventory.stack_limit(str(st["item"])))
					if per_stack > 1:   # Shift+E: one inventory stack's worth (Block, question 1160)
						acts.append(["Shift+E", "Pick up a stack (%d, %s)" % [per_stack, Units.mass(Inventory.unit_weight(str(st["item"])) * per_stack)], true])
				else:
					acts.append(["E", "Pick up (%s)" % Units.mass(Inventory.stack_weight(st)), true])
			"woodpile":
				var wl := Woodpiles.describe(e)
				title = wl[0].trim_suffix(".")
				if Charcoal.is_clamp(e):
					title = "Charcoal mound"
					wl = Charcoal.describe(authority, e)
					info = "  ·  ".join(wl)
					if not Charcoal.lit(e):
						acts.append(["E", "Take the top load of earth back", true])
					elif Charcoal.can_open(authority, e):
						acts.append(["E", "Open it and take the charcoal", true])
				else:
					info = "  ·  ".join(wl.slice(1))
					acts.append(["E", "Take the driest piece" if (e["stacks"] as Array).size() <= 1 else "Choose which wood to take", true])
			"storage":
				var sl := Storage.describe(e)
				title = sl[0].get_slice(":", 0)
				info = sl[0].get_slice(": ", 1)
				if Haulers.is_hauler(e):
					info = Haulers.describe(authority, e)
				acts.append(["E", "Open it (Hitch up to drag it)" if Haulers.is_hauler(e) else "Open it", true])
			"sluice":
				var sl := Sluices.describe(e)
				title = sl[0]
				info = "  ·  ".join(sl.slice(1))
				acts.append(["E", "Take the catch" if int(e.get("grains", 0)) + int(e.get("nuggets", 0)) > 0 else "Pick it up", true])
			"mortar":
				var ml := Mortars.describe(e)
				title = ml[0].get_slice(":", 0)
				info = "  ·  ".join([ml[0].get_slice(": ", 1)] + Array(ml.slice(1)))
				if Mortars.loaded(e) > 0:
					acts.append(["Hold LMB", "Pound with the hammerstone" if Mortars.is_pestle(tool) else "Pound it with a hammerstone", Mortars.is_pestle(tool)])
				var nothing: bool = Mortars.loaded(e) == 0 and (e["done"] as Array).is_empty()
				acts.append(["E", "Pick up the mortar" if nothing else "Take the food out", true])
			"beehive":
				var bl := Bees.describe(authority, e)
				var bh = Inventory.held(authority.inventory(local_pid))
				var bhi: String = str(bh["item"]) if bh != null else ""
				title = bl.get_slice(":", 0)
				info = bl.get_slice(": ", 1)
				acts.append_array(BeeNests.actions(authority, e, bhi)[1])   # cap, comb, brood, tipped (BeeNests, HiveRaiders)
			"animal":
				title = Animals.describe(authority, e)
				if Husbandry.is_kept(e):
					title = Husbandry.name_of(e)
					info = Husbandry.describe(e)
					var kh = Inventory.held(authority.inventory(local_pid))
					var khi: String = str(kh["item"]) if kh != null else ""
					var foods: Array[String] = []
					for f in Husbandry.eats(e["species"]).slice(0, 3):
						foods.append(ItemDefs.item_name(str(f)).to_lower())
					acts.append(["RMB", "Feed it (%s...)" % ", ".join(foods), Husbandry.eats(e["species"]).has(khi)])
					if Husbandry.live_item(e["species"], Husbandry.is_young(e)) != "" and not Husbandry.is_dog(e):
						acts.append(["E", "Pick it up", true])
				elif Husbandry.is_young(e):
					title = "Young " + title.to_lower()
					acts.append(["E", "Grab it (its mother may turn on you)", true])
				if Thrust.can_thrust(tool):
					acts.append(["LMB", "Thrust the %s" % ItemDefs.item_name(tool).to_lower(), true])
				elif Hunting.can_strike(tool):
					acts.append(["LMB", "Strike it", true])
				else:
					acts.append(["LMB", "Strike it (weak: a club, throwing stick or spear hits harder)", true])
				if Hunting.can_throw(tool):
					acts.append(["RMB", "Throw the %s" % ItemDefs.item_name(tool).to_lower(), true])
			"light":
				var ls: Dictionary = e["stack"]
				title = ItemDefs.item_name(str(ls["item"]))
				info = Lights.describe(authority, ls)
				acts.append(["E", "Take it (it stays %s)" % ("lit" if Lights.is_lit(authority, ls) else "as it is"), true])
			"trap":
				title = Traps.describe(e)
				acts.append(["E", "Take the catch" if str(e["catch"]) != "" else "Take up the trap", true])
			"carcass":
				title = Butchery.describe(e)
				var cur := Butchery.current(e)
				if Butchery.can_butcher(tool):
					acts.append(["Hold LMB", "%s it" % str(cur.get("verb", "Butcher")), true])
				else:
					acts.append(["Hold LMB", "Butcher it with a sharp flake, stone knife, scraper or hand axe", false])
			"rack":
				var rl := DryingRacks.describe(e)
				title = rl[0].trim_suffix(".")
				info = "  ·  ".join(rl.slice(1))
				acts.append(["E", "Take the driest piece" if DryingRacks.piece_count(e) > 0 else "Take the rack down", true])
			"vessel":
				title = ItemDefs.item_name(e["stack"]["item"])
				info = HotStones.describe(e).trim_prefix(title + ": ")
				if HotStones.can_tong(tool):
					var hs := HotStones.held_stone(Inventory.held(authority.inventory(local_pid)))
					if not hs.is_empty():
						acts.append(["Hold LMB", "Drop the stone in" + ("" if HotStones.stone_hot(authority, hs) else " (it has gone cold)"), true])
					elif not (e["stones"] as Array).is_empty():
						acts.append(["Hold LMB", "Lift out a spent stone", true])
				else:
					acts.append(["Hold LMB", "Move hot stones into it with tongs", false])
				var vfood: Array = e["food"]
				var ready := vfood.filter(func(f): return bool(f.get("boiled", false))).size()
				if ready > 0:
					acts.append(["E", "Take the boiled food (%d)" % ready, true])
				elif vfood.is_empty() and (e["stones"] as Array).is_empty():
					acts.append(["E", "Pick it up", true])
				else:
					acts.append(["E", "Inspect", true])
		if TakeUp.holds(e):
			acts.append(["Hold E", TakeUp.label(e), true])   # pick it up whole (Block, 2026-12-19)
		var rmb := _rmb_action(t)
		if not rmb.is_empty():
			acts.append(rmb)
		return [title, info, acts]
	var m: int = t["material"]
	var mc: Vector3i = t["micro"]
	var bm := world.get_block(mc.x >> 1, mc.y >> 1, mc.z >> 1)
	title = VoxelDefs.material_name(m)
	if Shapes.is_bedding(bm):
		# E lies down on it and sleeps (Kyle, 2026-12-20).
		title = VoxelDefs.material_name(bm)
		var tired := float(authority.vitals(local_pid)["awake"]) >= float(Survival.cfg("fatigue")["min_to_sleep"])
		var rest := float(GameData.item(VoxelDefs.drops(bm)).get("bed_rest", 1.0))
		var faster := "" if rest <= 1.0 else " (clears exhaustion %d%% faster)" % roundi((rest - 1.0) * 100.0)
		acts.append(["E", "Lie down and sleep" + faster if tired else "Sleep: you're not exhausted enough yet", tired])
		# Hold E makes camp here (HomeCamp; Block, 2026-12-20).
		var camp_hint := HomeCamp.hint(world, entities, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1),
			authority.players.get(local_pid, {}).get("camp"))
		acts.append(["Hold E", camp_hint[0], camp_hint[1]])
	if Farming.is_tilled(bm):
		info = Farming.reading(authority, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1))
	var grass_g := TallGrass.at_block(authority, Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1))
	if grass_g >= 0.0:
		title = "Tall grass on %s" % VoxelDefs.material_name(bm).to_lower()
		var n_grass := TallGrass.yield_at(grass_g)
		if n_grass > 0:
			acts.append(["E", "Pull the grass by hand (%d cut grass)" % n_grass, true])
		else:
			acts.append(["E", "Pull the grass: still growing back (%d%%)" % roundi(grass_g * 100.0), false])
	if ToolDefs.can_cut(tool, bm):
		var n := ToolDefs.cut_swings(tool, bm)
		var secs: float = n * ToolDefs.swing_time(tool, bm, true, _tool_q)
		title = VoxelDefs.material_name(bm)
		acts.append(["Hold LMB", "Cut out an intact block: %d swings (~%.0f s)" % [n, secs], true])
	elif VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_UNBREAKABLE:
		info = "Unbreakable"
	elif not Tamping.tamper(authority, local_pid).is_empty() and Tamping.tamps(m):
		acts.append(Tamping.hint(authority, local_pid, m))
		acts.append(["Hold E", "Scoop it up by hand: %s" % _step_text(ToolDefs.HAND, m), true])
	else:
		var action := ToolDefs.action_for(m)
		if action == "scoop":
			if not (ToolDefs.profile_for(tool, m).is_empty() or tool == ToolDefs.HAND):
				acts.append(["Hold LMB", "Scoop it up: %s" % _step_text(tool, m), true])
			acts.append(["Hold E", "Scoop it up by hand: %s" % _step_text(ToolDefs.HAND, m), true])
		else:
			var verb := "Loosen" if action == "loosen" else "Break"
			if ToolDefs.hits_per_cell(tool, m) == 0:
				var need := "a hammerstone" if action == "break" else "a digging tool"
				acts.append(["Hold LMB", "%s it: needs %s (you hold %s)" % [verb, need, ToolDefs.label(tool).to_lower()], false])
			else:
				var into := VoxelDefs.material_name(VoxelDefs.breaks_to(m)).to_lower()
				acts.append(["Hold LMB", "%s into %s: %s" % [verb, into, _step_text(tool, m)], true])
	var rmb2 := _rmb_action(t)
	if not rmb2.is_empty():
		acts.append(rmb2)
	return [title, info, acts]


func _strip_action(e: Dictionary, tool: String) -> Array:
	if Gathering.bark_left(e) <= 0:
		return ["Hold LMB", "No bark left to peel", false]
	if Gathering.can_strip(tool):
		return ["Hold LMB", "Peel bark (%d left)" % Gathering.bark_left(e), true]
	return ["Hold LMB", "Peeling bark needs a sharp flake", false]


## What right-click would do here with the held item ([] = nothing to say).
## RMB with a torch, a lamp or fat for a lamp (Lights).
func _light_hint(t: Dictionary, st: Dictionary) -> Array:
	var item: String = st["item"]
	var name := ItemDefs.item_name(item).to_lower()
	if t.get("kind", "") == "voxel":
		return ["RMB", "Push the %s into the ground" % name if Lights.is_torch(item) else "Set the %s down" % name, true]
	var e := entities.get_entity(t["id"])
	if Lights.is_fuel(item):
		return ["RMB", "Fill the lamp with the %s" % name, true]
	var lit := Lights.is_lit(authority, st)
	if e["type"] == "fire":
		if lit:
			return ["RMB", "Light the tinder with the %s" % name, str(e["stage"]) in ["laid", "out"] and not (e.get("tinder", {}) as Dictionary).is_empty()]
		return ["RMB", "Light the %s at the fire" % name, (str(e["stage"]) in Smokehouses.BURNING or str(e["stage"]) == "tinder") and Lights.hours_left(authority, st) > 0.0]
	var ps: Dictionary = e["stack"]
	if lit and not Lights.is_lit(authority, ps):
		return ["RMB", "Light it from your %s" % name, Lights.hours_left(authority, ps) > 0.0]
	return ["RMB", "Light the %s from it" % name, not lit and Lights.is_lit(authority, ps) and Lights.hours_left(authority, st) > 0.0]


## RMB hints for Block's 2026-12-18 answers: mending a weir, water paint,
## scraping and tinting with paint, melting fat and filling a lamp with it.
func _liquid_paint_hint(t: Dictionary, st: Dictionary) -> Array:
	var item: String = st["item"]
	if Weirs.wants_mend(authority, item, t):
		var wb := Weirs.aimed(authority, t)
		var cond := Weirs.condition(world, wb, authority.clock.hours)
		return ["RMB", "Mend the weir hurdle with fresh withies (%d%% sound)" % roundi(cond * 100.0), cond < float(Weirs.cfg().get("mend_below", 0.9))]
	if Paint.wants_mix(authority, local_pid, item, t):
		return ["RMB", "Stir the powder into water: water paint", true]
	if Paint.wants_scrape(authority, item, t):
		return ["RMB", "Scrape the painted mark off", true]
	if Paint.wants_tint(authority, item, t):
		return ["RMB", "Rub the paint in: tint it", true]
	if FoodLiquids.wants_lamp(authority, st, t):
		return ["RMB", "Pour rendered fat into the lamp", true]
	if t.get("kind", "") == "entity" and FoodLiquids.wants_melt(authority, local_pid, item, entities.get_entity(t["id"])):
		return ["RMB", "Melt it into your container as rendered fat", true]
	return []


func _rmb_action(t: Dictionary) -> Array:
	var st = Inventory.held(authority.inventory(local_pid))
	if st == null:
		return []
	var item: String = st["item"]
	var name := ItemDefs.item_name(item).to_lower()
	var liq := _liquid_paint_hint(t, st)
	if not liq.is_empty():
		return liq
	if Lights.wants(authority, item, t):
		return _light_hint(t, st)
	if Farming.wants(authority, item, t):
		return Farming.hint(authority, item, t)
	if WallFinishes.wants(authority, item, t):
		return WallFinishes.hint(authority, item, t)
	if DryStone.fits(item) and t.get("kind", "") == "voxel" and not Input.is_key_pressed(KEY_SHIFT):
		return ["RMB", ("Fit the %s as dry stone (C: tip it loose instead)" if player.fitted() else "Tip the %s loose (C: fit it as dry stone)") % name, true]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "fire":
		var fe := entities.get_entity(t["id"])
		if FireHardening.hardenable(item):
			if FireHardening.is_hardened(st):
				return ["RMB", "Its point is already fire-hardened", false]
			if fe["stage"] != "embers":
				return ["RMB", "Fire-harden the point once the fire is down to embers", false]
			return ["RMB", "Lay the point in the embers to fire-harden it", FireHardening.list(fe).size() < int(GameData.fire_cfg()["max_hardening"])]
		if HeatTreating.would_bury(fe, item):
			var broom := HeatTreating.buried(fe).size() < int(HeatTreating.cfg()["max_buried"])
			return ["RMB", "Bury the %s under the pit to heat-treat it" % name if broom else "No room to bury more stones here", broom]
		if HotStones.is_stone(item):
			var room := (fe.get("stones", []) as Array).size() < int(GameData.fire_cfg()["max_stones"])
			return ["RMB", "Lay the %s in the fire to heat (%d%% chance it cracks)" % [name, roundi(100.0 * HotStones.crack_chance(st))] if room
				else "No room for more stones in the fire", room]
		if WaterContainers.holds_water(item):
			if Boiling.has_pot(fe):
				return ["RMB", "There's already a pot on it", false]
			if fe["stage"] in Fires.BURNING:
				return ["RMB", "Set it on as a pot once the fire is down to embers", false]
			return ["RMB", "Set the %s on as a pot" % name, WaterContainers.water_l(st) > 0.0001]
		if Boiling.has_pot(fe) and Boiling.boils(item):
			return ["RMB", "Put the %s in the pot to boil" % name, true]
		if GameData.item(item).has("cooks_into"):
			return ["RMB", "Put the %s on to cook" % name, true]
		if Fires.is_tinder(item):
			return ["RMB", "Lay the tinder", true]
		match Fires.piece_kind(item):
			"kindling":
				return ["RMB", "Add the %s as kindling" % name, true]
			"fuel":
				return ["RMB", "Add the %s as fuel" % name, true]
		return ["RMB", "The %s won't help the fire" % name, false]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "woodpile" and Charcoal.wants(item, entities.get_entity(t["id"])):
		var cl := entities.get_entity(t["id"])
		if Charcoal.is_cover_item(item):
			return ["RMB", "Heap the %s over the pile to make a charcoal mound" % name, not Charcoal.lit(cl)]
		if Embers.is_ember(item) or Lights.is_light(item):
			if Charcoal.loads(authority, cl) < Charcoal.cover_need(authority, cl):
				return ["RMB", "Light it (too little earth: it will burn away)", not Charcoal.lit(cl)]
			return ["RMB", "Light the mound through its earth", not Charcoal.lit(cl)]
		return ["RMB", "No more wood goes on a charcoal mound", false]
	if t.get("kind", "") == "water" and Panning.is_pan(item):
		if Inventory.count_item(authority.inventory(local_pid), "crushed_ore") > 0:
			return ["RMB", "Wash a panful of crushed ore", true]
		return ["RMB", "Swirl a panful from the bed", true]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "sluice":
		return ["RMB", "Shovel the %s into the sluice" % name if Sluices.feeds(item) else "Only gravel, sand or crushed ore goes in a sluice", Sluices.feeds(item)]
	if t.get("kind", "") == "water" and Sluices.is_sluice_item(item):
		return ["RMB", "Set the sluice in the stream", true]
	if Mining.wants_quench(authority, Inventory.get_slot(authority.inventory(local_pid), Inventory.selected_addr(authority.inventory(local_pid))), t):
		return ["RMB", "Throw water on the hot rock to crack it", true]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "woodpile":
		if Woodpiles.stackable(item):
			return ["RMB", "Stack the %s on the woodpile to dry" % name, true]
		return ["RMB", "Only wood goes on a woodpile", false]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "rack":
		if DryingRacks.hangs(item):
			var rk := entities.get_entity(t["id"])
			var smoky := not Smoking.fire_at(authority, rk["pos"]).is_empty() or not Smokehouses.smoke_at(authority, rk["pos"], bool(rk.get("hung", false))).is_empty()
			var verb := "smoke" if Smoking.smokes(item) and smoky else "dry"
			return ["RMB", "Hang the %s on the %s to %s" % [name, "cord" if bool(rk.get("hung", false)) else "rack", verb], DryingRacks.piece_count(rk) < DryingRacks.max_pieces(rk)]
		return ["RMB", "Only birch bark and raw fish, meat, cattail roots or nettle tops dry on the rack", false]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "mortar":
		if Mortars.grinds(item):
			return ["RMB", "Put the %s in the mortar" % name, Mortars.loaded(entities.get_entity(t["id"])) < Mortars.MAX_LOAD]
		return ["RMB", "Only acorns, dried cattail roots, cereal ears and grain, and red ochre grind in the mortar", false]
	if Smokehouses.wants_hang(authority, item, t):
		return ["RMB", "Hang a cord from the beam (food hung on it smokes fastest in a smokehouse)", true]
	if Storage.wants_pit(authority, local_pid, item, t):
		return ["RMB", "Line the pit with %d %s to store food" % [Storage.lining_count(item), name], true]
	if Mortars.is_mortar_item(item):
		return ["RMB", "Set the mortar down here", t.get("kind", "") == "voxel"]
	if DryingRacks.is_rack_item(item):
		return ["RMB", "Set up the drying rack here", t.get("kind", "") == "voxel"]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "storage":
		return ["RMB", "Put the %s in" % name, true]
	if Storage.is_placeable(item):
		return ["RMB", "Set the %s down here as storage" % name, t.get("kind", "") == "voxel"]
	if t.get("kind", "") == "entity" and entities.get_entity(t["id"]).get("type", "") == "vessel":
		if WaterContainers.holds_water(item):
			var vs: Dictionary = entities.get_entity(t["id"])["stack"]
			var vn := ItemDefs.item_name(vs["item"]).to_lower()
			if Input.is_key_pressed(KEY_SHIFT) or Liquids.amount(st) <= 0.0001 or Liquids.room(vs) <= 0.0001:
				return ["RMB", "Draw from the %s into the %s" % [vn, name], Liquids.amount(vs) > 0.0001 and Liquids.room(st) > 0.0001]
			return ["RMB", "Pour the %s into the %s (Shift: draw from it)" % [name, vn], true]
		if Boiling.boils(item):
			return ["RMB", "Put the %s in the tub to boil" % name, true]
		return []
	if WaterContainers.holds_water(item):
		if HotStones.is_vessel_item(item) and t.get("kind", "") == "voxel":
			return ["RMB", "Set the %s down here (%s)" % [name, WaterContainers.level_text(st)], true]
		if t.get("kind", "") == "water":
			if HotStones.is_vessel_item(item) and WaterContainers.water_l(st) >= WaterContainers.capacity(item) - 0.001:
				return ["RMB", "Set the %s in the stream (for leaching acorns)" % name, true]
			return ["RMB", "Fill the %s" % name, WaterContainers.water_l(st) < WaterContainers.capacity(item) - 0.0001]
		if WaterContainers.water_l(st) > 0.0001:
			return ["RMB", "Drink from the %s (%s left)" % [name, Units.volume(WaterContainers.water_l(st))], true]
		return ["RMB", "The %s is empty: fill it at water" % name, false]
	if Woodpiles.starts_pile(item):
		return ["RMB", "Start a woodpile here (wood dries only in a woodpile)", t.get("kind", "") == "voxel"]
	if Fires.is_tinder(item):
		return ["RMB", "Lay the tinder here to start a fire", t.get("kind", "") == "voxel"]
	if Remedies.is_remedy(item) and not Survival.is_food(item) and Remedies.wants(authority.vitals(local_pid), item):
		var rwhy := Remedies.refusal(authority.vitals(local_pid), item)
		return ["RMB", "Use the %s" % name if rwhy == "" else rwhy, rwhy == ""]
	if Survival.is_food(item):
		var why := Survival.refuse_eat(authority.vitals(local_pid), item)
		return ["RMB", "Eat the %s (%d kcal)" % [name, int(Survival.food_of(item).get("kcal", 0))] if why == "" else why, why == ""]
	if not GameData.recipes_for_input(item).is_empty() and Crafting.refuse_lay(st) == "" and ItemDefs.placeable(item) and not Input.is_key_pressed(KEY_SHIFT):
		if t.get("kind", "") == "voxel":
			return ["RMB", "Place the %s (Shift+RMB lays it down to craft with)" % name, true]
		return []
	if not GameData.recipes_for_input(item).is_empty() and Crafting.refuse_lay(st) == "":
		var spot := Workpieces.surface_at(authority, t)
		if not spot.has("error"):
			if Crafting.repair_only(item):
				return ["RMB", "Lay the %s here to re-edge it" % name, true]
			var lk := _likely_craft(Crafting.make_workpiece(st, Vector3.ZERO, str(spot["surface"])))
			return ["RMB", "Lay the %s here to craft with it%s" % [name, "" if lk == "" else " (likely: %s)" % str(GameData.recipe(lk)["name"]).get_slice(" (", 0).to_lower()], true]
		if t.get("kind", "") == "voxel":
			return ["RMB", str(spot["error"]), false]
		return []
	if t.get("kind", "") == "voxel" and ItemDefs.placeable(item):
		return ["RMB", "Place the %s" % name, true]
	return []


## The likely craft from this (stand-in) workpiece's stock, cached (see
## _likely_cache).
func _likely_craft(e: Dictionary) -> String:
	var inv := authority.inventory(local_pid)
	var held = Inventory.held(inv)
	var key := "%s|%s|%s|%s|%s" % [e["src"]["item"], e["surface"], "" if held == null else str(held["item"]),
		str(Inventory.weight(inv)), CraftChoices.last_pick(authority, local_pid, str(e["src"]["item"]))]
	if not _likely_cache.has(key):
		if _likely_cache.size() > 32:
			_likely_cache.clear()
		_likely_cache[key] = CraftChoices.likely(authority, local_pid, e)
	return str(_likely_cache[key])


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
		"Quality %s   view %s" % [quality_name(), Units.length(r.view_distance, 0)],
		"Pos %.1f %.1f %.1f   %s" % [p.x, p.y, p.z, "flying" if player.flying else ("ground" if player.on_floor else "air")],
		"GPU %s" % RenderingServer.get_video_adapter_name(),
	])
