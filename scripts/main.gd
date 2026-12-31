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
var trade_panel: TradePanel   # E on one of a band's people: the trade window (Settlements)
var map_panel: MapPanel
var guide_panel: GuidePanel
var _guide_return_wp := -1   # workpiece to reopen when the guide closes
var _guide_return_inv := false   # reopen the inventory when the guide closes (a link in its details)
var _spawn_point := Vector3.ZERO
## Co-op (M6 playtest): the network session, the other players' models and
## which player this machine plays (1 solo and on the host; the host's id
## for us when joined).
var net: NetSession
var remote_players: RemotePlayers
var thrown_views: ThrownViews
var emote_wheel: EmoteWheel
var chat_box: ChatBox
var hit_marks: HitMarks   # red marks at the screen edge toward what threw you (Block, question 1112)
var spectator: Spectator   # out of a one-life world: watch the others, or look round an ended one (questions 1700, 1391)
var one_life_hud: OneLifeHud   # the one-life badge and the watching line (question 1392)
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
var loading: LoadingScreen       # up while a world is made or loaded (Kyle, 2026-12-22)
var weather_view: WeatherView   # rain and snow around the camera (seasons and weather)
var fall_mist: FallMist         # spray and mist at the nearest waterfalls' feet (Kyle, question 644)
var leak_markers: LeakMarkers   # red outlines on a leaking room's open gaps (the building review, round 2)
var load_markers: LoadMarkers   # green, amber or red outlines on a beam or rafter by how much of its span it uses
var snow_view: SnowView         # lying snow and ice in the block and water shaders (question 200)


func _ready() -> void:
	UserDataMove.run()   # main.tscn run on its own skips the start screen
	PadInput.ensure(get_tree())   # gamepads (PadInput); the start screen adds it first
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
	hud.bug_report.context = bug_context
	hud.world_pause_pressed.connect(func(): net.set_world_paused(not net.world_paused))
	hud.death.wake_pressed.connect(_close_death)
	hud.death.load_pressed.connect(func(): if _quickload(): _close_death())
	hud.death.menu_pressed.connect(func(): _leave_game(false))
	loading = LoadingScreen.take(self, "Joining a co-op game" if NetSession.launch()["mode"] == "join" else "")
	await get_tree().process_frame
	await get_tree().process_frame
	var ids := LoadingScreen.START.duplicate()
	if NetSession.launch()["mode"] != "join" and str(SaveSlots.launch().get("load", "")) != "":
		ids.append_array(LoadingScreen.RELOAD)
	loading.follow(ids)
	_start_world()
	_ready_done = true
	_start_frame_budget()
	if net.mode != "client" and is_instance_valid(loading) and not loading.is_queued_for_deletion():
		loading.finish()   # a client's stays up until the host's world is in (_on_net_joined)


## Background work shares one budget a frame, filled up to the frame target
## (FrameBudget; Block, 2026-12-21): each frame's pool is worked out as it
## starts, and its own time stops where the drawing begins.
func _start_frame_budget() -> void:
	FrameBudget.install(get_viewport().get_viewport_rid())
	get_tree().process_frame.connect(_frame_started)
	RenderingServer.frame_pre_draw.connect(_frame_drawing)


func _frame_started() -> void:
	FrameBudget.begin_frame()


func _frame_drawing() -> void:
	FrameBudget.mark_end()


func _exit_tree() -> void:
	PlaytestLog.end()
	if RenderingServer.frame_pre_draw.is_connected(_frame_drawing):
		RenderingServer.frame_pre_draw.disconnect(_frame_drawing)
	FrameBudget.uninstall()


## Make the regions round `at` now, behind the loading screen or the load
## (WorldStart.ready_regions).
func _ready_regions(at: Vector3) -> void:
	if net != null:
		net.long_step_ahead()   # online, the links wait out the long frame this is (NetSession; Kyle, pull request 1029)
	WorldStart.ready_regions(world, at)


func _pausable(n: Node) -> Node:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)
	return n


## Build the world, the player and the HUD's panels (WorldStart, which holds
## what used to be written out here), then start co-op and open the world the
## start screen chose.
func _start_world() -> void:
	var launch := NetSession.launch()
	WorldStart.world(self, launch)
	WorldStart.surroundings(self)
	WorldStart.panels(self)
	_start_net(launch)
	Cheats.set_on(authority, Cheats.for_world(world_id, launch["mode"] == "join"))
	if not Cheats.is_on(authority):
		Cheats.clear(authority)
	var loaded := _open_launched_world(launch)
	if launch["mode"] != "join":
		CharacterCreator.open_if_needed(self)   # the look is chosen once per world (question 3201)
	_resume_one_life(launch)
	apply_graphics()
	_begin_playtest_log(launch)
	# A plan for the first night, each step held until done or skipped, in every
	# new world and for a new player joining (Block, 2026-12-25; a joiner's
	# start in _on_net_joined).
	if launch["mode"] != "join":
		start_tips.start(hud, world_id, not loaded, bool(GameSettings.get_value("gameplay", "start_tips")))
		unlock_notes.start(world_id)
	for e in GameData.errors():
		hud.message("DATA ERROR: " + e, 30.0)
	for e in Mods.problems():   # mods left out, with why (Block, 2026-12-24)
		hud.message(e, 30.0)
	Input.set_mouse_mode(mouse_for_play())


## Open the local playtest log for this play (PlaytestLog; Block, 2026-12-24).
func _begin_playtest_log(launch: Dictionary) -> void:
	var role := "alone"
	if net.is_client():
		role = "co-op, joined a host"
	elif net.online():
		role = "co-op, hosting"
	PlaytestLog.begin({"role": role, "mode": str(launch.get("mode", "")), "seed": world.world_seed,
		"one_life": OneLife.is_on(authority), "quality": quality_name()})


## The mouse mode play starts in: captured to look round, but free while the
## character creator is up, or its buttons can't be clicked (Kyle, 2026-12-23:
## the creator opened above, then this line captured the mouse again).
func mouse_for_play() -> Input.MouseMode:
	return Input.MOUSE_MODE_VISIBLE if CharacterCreator.is_open(self) else Input.MOUSE_MODE_CAPTURED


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
	if bool(SaveSlots.launch().get("look", false)):   # an ended one-life world, opened to look around (question 1391)
		OneLife.end_from_info(authority, SaveSlots.info(world_id))
	LoadProgress.stage("camp")
	renderer.build_all_now()
	views.build_near_now()
	return true


## A world opened where the local player is already out of it (one life):
## an ended world opened to look around flies freely from where its last
## player died; a world that goes on (the host left while watching) watches
## the others, or flies while nobody else is here.
func _resume_one_life(_launch: Dictionary) -> void:
	if OneLife.is_over(authority):
		_one_life_shown = true
		var at := OneLife.died_at(OneLife.ended(authority))
		spectator.start(true, at + Vector3(0, 4, 0) if at != Vector3.INF else Vector3.INF)
		hud.message("This world has ended: you can look around it, but not play. Esc → Main menu to leave.", 12.0)
	elif OneLife.is_out(authority, local_pid):
		spectator.start(false)
		hud.message("You're out of this world. Host it (Esc → Co-op) so the others can play on, and watch them.", 12.0)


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
	if close_waiting:   # the window was closed while this load ran: close, not the start screen
		get_tree().quit()
		return
	if is_instance_valid(loading):
		loading.drop()
	NetSession.set_launch(NetSession.launch().merged({"mode": "", "notice": notice, "password": ""}, true))
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(START_SCENE)


## The emote wheel opens only in play: no menu or panel open, the mouse
## captured and the player awake.
func _can_emote() -> bool:
	if _menu_open or not player.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return false
	for panel in [inv_panel, debug_menu, woodpile_panel, trade_panel, map_panel, guide_panel, coop_panel, craft_picker]:
		if panel != null and panel.visible:
			return false
	return not bool(authority.vitals(local_pid).get("asleep", false))


# --- co-op (M6 playtest; NetSession does the networking) ---------------------

func _start_net(launch: Dictionary) -> void:
	net = NetSession.new()
	net.name = "Net"
	net.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(net)
	SteamLink.ensure(get_tree())   # before setup, which reads it
	net.setup(world, entities, authority, clock)
	net.spawn_point = _spawn_point
	remote_players = RemotePlayers.new()
	_pausable(remote_players)
	remote_players.setup(authority)
	coop_panel = CoopPanel.new()
	hud.add_child(coop_panel)
	coop_panel.setup(net, launch)
	coop_panel.host_requested.connect(func(port, nm, open_port):
		if OneLife.is_over(authority):   # an ended one-life world is only looked around (question 1391)
			hud.message("This one-life world has ended: it can't be hosted.")
		elif net.host(port, nm, open_port, coop_panel.password(), coop_panel.through_steam()) == OK:
			NetSession.remember_name(nm))   # "Your name" starts with it next time (question 2431)
	coop_panel.join_requested.connect(func(addr, port, nm):
		# Joining leaves this world for the host's: save it first (Block, 2026-12-28).
		if world_id != "" and not net.online() and not _save(SaveSlots.save_path(world_id), "Saved before joining"):
			return
		NetSession.set_launch({"mode": "join", "address": addr, "port": port, "name": nm, "password": coop_panel.password()})
		get_tree().paused = false
		get_tree().reload_current_scene())
	coop_panel.leave_requested.connect(_leave_coop)
	coop_panel.invite_status.connect(func(t): hud.message(t, 12.0))
	net.status.connect(func(t): hud.message(t, 8.0))
	net.put_back.connect(_on_put_back)
	hud.cheats_toggled.connect(_set_cheats)
	authority.feedback.connect(net.host_feedback)
	authority.player_respawned.connect(net.host_respawned)
	authority.player_died.connect(net.host_died)
	authority.player_died.connect(_note_one_life_end)
	authority.player_pushed.connect(net.host_pushed)
	authority.prank_struck.connect(net.host_prank_struck)   # PRANK: remove before release (Kyle, 2026-12-24)
	net.joined.connect(_on_net_joined)
	net.left.connect(_back_to_menu)
	net.result_arrived.connect(_on_net_result)
	net.result_arrived.connect(func(method, _args, res): chat_box.on_result(method, res))
	net.result_arrived.connect(func(_method: String, _args: Array, res: Dictionary) -> void: player.feedback.finish_beat(res))   # a joined player's crafts
	net.acted.connect(_on_net_acted)
	net.world_pause_changed.connect(_on_world_pause)
	player.swing_result.connect(func(res, t): net.host_action(local_pid, "request_swing", res, t))
	player.acted.connect(func(method, res, t): net.host_action(local_pid, method, res, t))
	if str(launch.get("notice", "")) != "":
		hud.message(str(launch["notice"]), 12.0)
	match launch["mode"]:
		"host":
			if net.host(int(launch["port"]), str(launch["name"]), bool(launch.get("upnp", CoopPrefs.upnp())), str(launch.get("password", "")), CoopPrefs.steam_host()) == OK:
				NetSession.remember_name(str(launch["name"]))   # question 2431
		"join":
			player.input_enabled = false
			var invited := int(launch.get("lobby", 0))   # by a Steam invite
			loading.title = "Joining %s" % (launch.get("from", "a friend") if invited != 0 else launch["address"])
			loading.wait_for("Looking for the host")
			loading.cancelled.connect(func(): _leave_game(false))
			net.status.connect(func(t):
				if is_instance_valid(loading) and loading.can_cancel:
					loading.note = t.trim_suffix("...").trim_suffix("."))
			net.connected.connect(func():
				if invited == 0:
					CoopPrefs.remember_join(str(launch["address"]), int(launch["port"]))   # the box starts with it next time (question 2081)
				if is_instance_valid(loading):
					loading.follow(["host", "ground", "views"])
					LoadProgress.stage("host"))
			# The name only once the host has taken the join (question 2431): a
			# refused join (another build, the name in use) leaves it as it was.
			net.joined.connect(func(_pid: int): NetSession.remember_name(str(launch["name"])))
			if invited != 0:
				net.join_steam(invited, str(launch["name"]), str(launch.get("password", "")))
			else:
				net.join(str(launch["address"]), int(launch["port"]), str(launch["name"]), str(launch.get("password", "")))
	if net.steam != null:   # an invite accepted while playing, or while this scene loaded
		net.steam.invited.connect(_on_steam_invite)
		_on_steam_invite.call_deferred()


## A Steam invite was accepted: leave this game for the friend's, saving this
## world first as Join does.
func _on_steam_invite() -> void:
	var invite := net.steam.take_invite()
	if invite.is_empty():
		return
	while LoadProgress.active():   # not in the middle of loading
		await get_tree().process_frame
	if world_id != "" and not net.is_client() and not _save(SaveSlots.save_path(world_id), "Saved before joining"):
		return
	net.stop()
	NetSession.set_launch(SteamLink.join_launch(invite, coop_panel.player_name(), coop_panel.password()))
	get_tree().paused = false
	get_tree().reload_current_scene()


## Joined a host: this machine now plays the id the host gave it.
func _on_net_joined(pid: int) -> void:
	local_pid = pid
	player.player_id = pid
	remote_players.local_pid = pid
	authority.ui_pid = pid
	player.position = authority.players[pid]["pos"]
	player.velocity = Vector3.ZERO
	# The host's world is in, made over the one this game started with: make
	# its land and draw it as a load does, behind the loading screen (Kyle,
	# 2026-12-22: the first world's ground stayed on screen after joining).
	# The snapshot made the regions within the land kept round this player
	# (`apply_snapshot`'s `near`); a client makes any other region when it
	# first needs it, so the ring a host makes ahead isn't made here.
	renderer.set_process(true)
	LoadProgress.stage("ground")
	startup_mesh_stats = renderer.build_all_now()
	LoadProgress.stage("views")
	views.build_near_now()
	player.input_enabled = true
	# A player new to this world (no look chosen yet) gets the start tips too (Block, 2026-12-25).
	start_tips.start(hud, "", PlayerLook.needs_choice(authority, pid), bool(GameSettings.get_value("gameplay", "start_tips")))
	CharacterCreator.open_if_needed(self)   # the first time in this world: choose a look (question 3201)
	hud.reset_gains()
	hud.message("Joined as %s. The host saves the game." % str(authority.players[pid].get("name", "")), 8.0)
	# The first frames make the land around where the host has us, which can
	# take seconds: they still belong to the loading screen.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(loading) and not loading.is_queued_for_deletion():
		loading.finish()


## The host's answer to something this client asked for.
func _on_net_result(method: String, args: Array, res: Dictionary) -> void:
	player.held_stopped(method, res)   # a held left click or E the host stopped (HeldStop)
	if method == "request_farm_work":
		player.farm.answered(player, str(args[0]), res)
	if not method in ["request_swing", "request_scoop"]:   # (a swing's lands with the motion)
		var aimed: Dictionary = args.back() if not args.is_empty() and args.back() is Dictionary else {}
		ProcessSounds.play(player.feedback, res, ProcessSounds.place_of(res, aimed, player.eye_position() + player.look_dir() * 0.5))
	match method:
		"request_throw":
			thrown_views.show_throw(local_pid, res)
		"request_swing", "request_scoop":
			player.feedback.answer(res, args[0])
		"request_craft_strike":   # a joined player's knapping: heard when the host answers
			var we := entities.get_entity(int(args[0]))
			if not we.is_empty():
				res["look"] = CraftLook.kind_of(we)
				res["color"] = EntityViews.item_color(we["src"])
			player.feedback.answer(res, {"position": we.get("pos", player.position)})
		"request_place":
			# Most ways of placing answer without a "position" (a script
			# error on the client at every such place; the bug hunt,
			# 2026-12-24): the sound then plays where the client aimed.
			var at = res.get("position", (args[1] as Dictionary).get("position") if args.size() > 1 and args[1] is Dictionary else null)
			if res.get("ok", false) and at is Vector3:
				if not ProcessSounds.handles(res):
					player.feedback.play("place", at, -4.0)
				MaterialCues.after(player.feedback, res, at)
		"request_interact":
			if args.size() > 1 and args[1] is Dictionary:
				MaterialCues.after(player.feedback, res, (args[1] as Dictionary).get("position", player.position))
			if res.get("action", "") == "workpiece":
				_open_workpiece(int(res["id"]))
			elif res.get("action", "") == "open_storage":
				_open_storage(int(res["id"]))
			elif res.get("action", "") == "open_woodpile":
				_open_woodpile(int(res["id"]))
			elif res.get("action", "") == "open_trade":
				_open_trade(int(res["id"]))
			elif res.has("lie_at"):
				player.lie_at(res["lie_at"])
		"request_board":
			if res.get("ok", false) and args[0] == true and inv_panel.visible:
				_close_panels()   # seated from the boat's panel: back to the game, as at the host


## Another player swung, scooped, struck, placed, threw, ate or drank: play
## the motion on their body (ActionMotions), and the sounds and chips at what
## they hit.
func _on_net_acted(pid: int, method: String, res: Dictionary, target: Dictionary) -> void:
	var lands := remote_players.act(pid, method, res)   # seconds till their tool gets there
	WoundLook.after(authority.entities, res, lands)   # and the animal's flinch with it
	if method == "request_throw":
		thrown_views.show_throw(pid, res)
	if method in ["request_swing", "request_scoop", "request_thrust"] and target.has("position"):
		player.feedback.later(lands, res, target)
		return
	var theirs: Vector3 = authority.players.get(pid, {}).get("pos", player.position) + Vector3.UP
	ProcessSounds.play(player.feedback, res, ProcessSounds.place_of(res, target, theirs))
	if method == "request_place" and res.get("ok", false) and res.has("position"):
		if not ProcessSounds.handles(res):
			player.feedback.play("place", res["position"], -4.0)
		MaterialCues.after(player.feedback, res, res["position"])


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


## Esc → Allow debug / cheats: the world's switch, the host's in co-op.
func _set_cheats(on: bool) -> void:
	if net.is_client():
		return
	Cheats.switch(authority, on)
	SaveSlots.set_cheats(world_id, on)


## The world's cheats are off (switched off, or a save made while flying):
## come down, and close the F6 menu.
func _keep_cheats_off() -> void:
	if Cheats.is_on(authority):
		return
	if player.flying:
		Cheats.land(player)
	if debug_menu.visible:
		_close_panels()


func _on_put_back(pos: Vector3) -> void:
	player.position = pos
	Cheats.land(player)
	hud.message(Cheats.HOST_OFF)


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
	elif OneLife.is_on(authority):   # out for good; the others play on (Block, questions 1390 and 1700)
		_death_info["one_life_out"] = {"lived_h": _death_info["lived_h"], "host": not net.is_client()}
	hud.death.open(_death_info)
	_menu_open = true
	player.input_enabled = false
	_apply_pause()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


var _one_life_shown := false   # the end of a one-life world is on screen


## Host: a death that ends a one-life world marks the world's folder, so the
## start screen won't load it again (SaveSlots.mark_ended; Block, question 1062).
## The world is saved once more first, with its end in it, so looking round
## it later shows it as it ended (question 1391); then no more saves.
func _note_one_life_end(_pid: int, _cause: String, _at: Vector3) -> void:
	if OneLife.is_over(authority) and not net.is_client():
		_save_the_end()


## The ended world's last save and the closing of its folder, tried again by
## each later save until the save works.
func _save_the_end() -> bool:
	return OneLife.close_world(authority, world_id,
		_save.bind(SaveSlots.save_path(world_id), "The world has ended. Last save", false, true))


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


## Get up after dying: back to playing at the spawn point. Out of a one-life
## world instead: watch the others, or look around once it has ended.
func _close_death() -> void:
	if not hud.death.visible:
		return
	hud.death.close()
	_set_paused(false)
	if OneLife.is_over(authority):
		# Look around from just above where the world's last player fell.
		var at := OneLife.died_at(OneLife.ended(authority))
		spectator.start(true, at + Vector3(0, 4, 0) if at != Vector3.INF and not spectator.active else Vector3.INF)
	elif OneLife.is_on(authority):
		spectator.start(false)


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
	return maxf(VoxelWorld.SHORT_KEEP_M if view <= VoxelWorld.SHORT_VIEW_M else VoxelWorld.KEEP_M, view + 160.0)


## Apply every graphics option (GameSettings) to the scene.
func apply_graphics() -> void:
	quality = int(GameSettings.get_value("graphics", "preset"))
	var vp := get_viewport()
	var view := float(GameSettings.get_value("graphics", "view_m"))
	var shadows := bool(GameSettings.get_value("graphics", "shadows"))
	renderer.set_view_distance(view)
	views.set_view_distance(view)
	views.set_tree_distance(float(GameSettings.get_value("graphics", "tree_m")))
	views.set_animal_distance(float(GameSettings.get_value("graphics", "animal_m")))
	# Untouched far terrain is dropped beyond what the renderer may still draw.
	var keep := keep_m_for(view)
	var grew := keep > world.keep_m
	world.keep_m = keep
	if grew and _ready_done and authority != null and authority.players.has(local_pid):
		# A longer view while playing: its regions now, on the settings change,
		# not a few seconds later in the middle of play.
		_ready_regions(authority.players[local_pid]["pos"])
	vp.msaa_3d = GameSettings.msaa_mode(int(GameSettings.get_value("graphics", "msaa")))
	vp.scaling_3d_mode = GameSettings.scaling_mode_for(String(GameSettings.get_value("graphics", "scaling_mode")))
	vp.scaling_3d_scale = float(GameSettings.get_value("graphics", "render_scale")) / 100.0
	lighting.apply_graphics(view, shadows, float(GameSettings.get_value("graphics", "shadow_m")),
		bool(GameSettings.get_value("graphics", "bloom")), float(GameSettings.get_value("graphics", "night_brightness")),
		bool(GameSettings.get_value("graphics", "eye_adaptation")))
	env.ssao_enabled = bool(GameSettings.get_value("graphics", "ssao"))
	views.set_light_shadows(bool(GameSettings.get_value("graphics", "light_shadows")))
	views.set_heat_shimmer(bool(GameSettings.get_value("graphics", "bloom")))   # heat haze over hot fires follows Bloom (question 3740)
	renderer.set_shadows(shadows)
	views.set_shadows(shadows)
	# Out past the view for FarSea's sheet, which fills in the open sea to its
	# corners; nothing else is made out there, so nothing else draws farther.
	player.camera.far = maxf(view + 20.0, FarSea.FAR_M)
	player.camera.fov = float(GameSettings.get_value("graphics", "fov"))
	player.move_feel.fov_reset()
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
				authority.request_show_hints(local_pid)
			if _key == "step_help":
				GhostPart.show_all(get_tree())


var _close_asked := false   # a close request already tried to save (a second one quits)
## The window was closed while a load was running: acted on from _process once
## the load is over. It used to call itself again deferred, but Godot runs a
## call queued during the deferred flush in that same flush, so a load that
## needs the next frame to finish never did and the game hung at 100% of a core.
var close_waiting := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Save and quit; if the save fails the game stays open with the
		# reason, and closing again quits without saving.
		if LoadProgress.active() and _ready_done:   # asked in the middle of loading a save: never save a half-loaded world
			close_waiting = true
			return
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
	if not _ready_done or not KeyBinds.is_press(event):
		return
	if hud.death.visible or CharacterCreator.is_open(self):   # only the death screen's or the character creator's buttons while up
		return
	if KeyBinds.hit(event, "inventory") and not _menu_open and not spectator.active:   # out of a one-life world there is no pack to open
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		_toggle_panel(inv_panel)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_done or not KeyBinds.is_press(event):
		return
	if hud.death.visible or CharacterCreator.is_open(self):
		return
	match KeyBinds.action_or_key(event):
		KEY_ESCAPE:
			if hud.options_open():
				hud.options.close()
			elif hud.bug_report_open():
				hud.bug_report.close()
			elif guide_panel.visible:
				_close_guide()
			elif inv_panel.visible or debug_menu.visible or woodpile_panel.visible or trade_panel.visible or map_panel.visible or coop_panel.visible:
				_close_panels()
			else:
				_set_paused(not _menu_open)
		"guide":
			if _menu_open:
				pass
			elif guide_panel.visible:
				_close_guide()
			else:
				# G opens the page for what the crosshair is on (a workpiece:
				# its recipe), or the guide where it was (question 3001).
				_open_guide(GuideTarget.page(player.target, entities, _target_info()[0]))
		KEY_F6:
			if not _menu_open:
				if Cheats.is_on(authority):
					_toggle_panel(debug_menu)
				else:
					hud.message(Cheats.OFF)
		"map":
			_toggle_map()
		"coords":
			if not _menu_open:
				GameSettings.set_value("gameplay", "coordinates", not bool(GameSettings.get_value("gameplay", "coordinates")))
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
		KEY_F8:
			_open_bug_report()
		KEY_F10:
			_debug_action("benchmark")
		"chat":
			# T opens the co-op chat line (Block, question 3230); Shift+T
			# is the debug hour skip that T used to be.
			if event.shift_pressed and Cheats.is_on(authority):
				debug_menu.skip_hours(1.0)
			else:
				_open_chat()
		"hint":
			if _menu_open:
				pass
			elif start_tips.showing():
				start_tips.skip()   # H skips the start step shown (Block, 2026-12-25)
				_hints_due = true
			elif _hint_id != "":
				hints.dismiss(_hint_id)
				authority.request_hide_hint(local_pid, _hint_id)   # saved with the world (question 136)
				_hints_due = true


## T: the text chat line (Chat, ChatBox), in a co-op game only. The player
## stands still while typing, as with a panel open.
func _open_chat() -> void:
	if _menu_open:
		return
	if net == null or not net.online():
		hud.message("T opens the chat in a co-op game (Esc → Co-op...)." + (" Shift+T skips an hour (debug)." if Cheats.is_on(authority) else ""))
		return
	if not chat_box.is_open():
		_close_panels()
		player.input_enabled = false
	chat_box.open()


## F8: Esc → Report a bug... from anywhere in play (Block, 2026-12-23).
func _open_bug_report() -> void:
	if hud.bug_report_open() or hud.options_open() or benchmark.running:
		return
	_close_panels()
	if not _menu_open:
		_set_paused(true)
	hud.open_bug_report()


## What a bug report says about where the player is (BugReport.build).
## Nothing private: no address, no world name (the player named it), and
## players' names are passed only to be taken out of the log lines.
func bug_context() -> Dictionary:
	var role := "alone"
	if net.is_client():
		role = "co-op, joined a host"
	elif net.online():
		role = "co-op, hosting (%d joined)" % net.client_count()
	var names := []
	for pid in authority.players:
		names.append(str(authority.players[pid].get("name", "")))
	var held = Inventory.held(authority.inventory(local_pid))
	var pos := player.position
	return {"where": "playing", "role": role, "seed": world.world_seed, "game_time": clock.label(),
		"pos": "%d, %d, %d" % [floori(pos.x), floori(pos.y), floori(pos.z)],
		"held": str(held["item"]) if held != null else "nothing", "quality": quality_name(),
		"one_life": "yes" if OneLife.is_on(authority) else "no",
		"fps": "%d" % Engine.get_frames_per_second(), "names": names}


## Debug and game actions shared by the hotkeys and the debug menu.
func _debug_action(what: String) -> void:
	if (what == "fly" or what.begins_with("to_")) and not Cheats.is_on(authority):
		hud.message(Cheats.OFF)
		return
	if what.begins_with("to_"):
		net.long_step_ahead()   # an F6 jump can make far land in one frame: co-op waits for it (NetSession)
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
				hud.message("Benchmark running (about 3 to 5 minutes; each step shows here)...", 8.0)
				benchmark.run(self)
		"fly":
			player.flying = not player.flying
			player.velocity = Vector3.ZERO
			hud.message("Flying: %s" % ("on (Space up, Ctrl down)" if player.flying else "off"))
		"to_moor":
			# For testing the moor (pull request 535): above the middle of the
			# nearest granite dome, flying, since its land may not be made yet.
			var here := Vector2(player.position.x, player.position.z)
			var best := Geology.nearest_dome(world.world_seed, here)
			if best == Vector2.INF:
				hud.message("This world has no granite moor.")
			else:
				player.flying = true
				_jump_far(Vector3(best.x, 110.0 + Basins.LIFT, best.y), "Crossing to the granite moor")
				hud.message("Above the granite moor, flying (V to land once the ground shows). Its streams carry tin.", 8.0)
		"to_floodplain":
			# For testing the floodplain (pull request 582): the nearest plain
			# beside a basin river (Floodplains.nearest makes the land it tries).
			var fp := Floodplains.nearest(world, Vector2(player.position.x, player.position.z))
			if fp.x == INF:
				hud.message("No floodplain along the big rivers near here.")
			else:
				var at := Vector3(fp.x, 0.0, fp.y)
				at.y = world.ground_height_at(at.x, at.z, VoxelWorld.ceiling_y()) + 0.1
				player.position = at
				player.velocity = Vector3.ZERO
				authority.update_player_position(local_pid, at)
				hud.message("On the nearest river floodplain.")
		"to_taiga":
			# For testing the taiga (asked for by Kyle, 2026-12-24, pull request
			# 743): the nearest dry taiga north of here, flying, above the ground.
			var tp := WorldGenerator.nearest_taiga(world, Vector2(player.position.x, player.position.z))
			if tp.x == INF:
				hud.message("No taiga found north of here.")
			else:
				player.flying = true
				# Its land isn't made until the jump, so the height is read after it.
				_jump_far(Vector3(tp.x, 200.0 + Basins.LIFT, tp.y), "Crossing to the taiga")
				var at := Vector3(tp.x, world.ground_height_at(tp.x, tp.y, VoxelWorld.ceiling_y()) + 3.0, tp.y)
				player.position = at
				player.velocity = Vector3.ZERO
				authority.update_player_position(local_pid, at)
				hud.message("In the taiga, flying (V to land). Elk, lynx and capercaillie live here.", 8.0)
		"to_bandit_camp":
			_to_bandit_camp()   # F6 (Kyle, 2026-12-28)
		"to_spawn":
			player.position = _spawn_point
			player.velocity = Vector3.ZERO
			authority.update_player_position(local_pid, _spawn_point)
			hud.message("Back at the spawn point.")
		"to_sea", "to_island":
			# The beach nearest the player (testing the sea, question 2450),
			# or an island's (Kyle, 2026-12-23).
			var isle := what == "to_island"
			var from := Vector2(player.position.x, player.position.z)
			var shore := Sea.nearest_island(world, from) if isle else Sea.nearest_shore(world, from)
			if shore.x == INF:
				hud.message("No island within reach of here." if isle else "No sea within reach of here.")
			else:
				# The land there is made inside _jump_far, behind its loading
				# screen: made here first, the window stood still with nothing
				# on it for as long as that took (Kyle, 2026-12-24: "my game is
				# frozen again when i tp to the beach"; 25 s here, 77 s on his PC).
				_jump_far(Vector3(shore.x, 0.0, shore.y), "Crossing to the island" if isle else "Crossing to the sea", true)
				hud.message("On the nearest island." if isle else "On the nearest sea shore.")
		"to_bank", "to_boulders", "to_lagoon":
			# The nearest of Kyle's three sea places (2026-12-28; SeaPlaces):
			# on a lagoon's pebble bar, or flying over the sea.
			var sea_at := SeaPlaces.nearest_named(world, what.trim_prefix("to_"), Vector2(player.position.x, player.position.z))
			if sea_at.x == INF:
				hud.message("None within reach of here.")
			else:
				var ashore := what == "to_lagoon"
				player.flying = not ashore
				_jump_far(Vector3(sea_at.x, Basins.SEA_LEVEL + 4.0, sea_at.y), "Crossing the sea", ashore)
				hud.message({"to_bank": "Over a fishing bank, flying (V to drop in).", "to_boulders": "Over a boulder reef, flying (V to drop in).",
					"to_lagoon": "On a lagoon's pebble bar."}[what], 8.0)
		"to_north_mid", "to_north_far", "to_south_mid", "to_south_far":
			# For testing the far world (pull request 910): into a climate
			# band, flying, since it may be open water there.
			player.flying = true
			_jump_far(DebugMenu.band_spot(what, player.position.x), "Crossing to %s" % DebugMenu.BAND_JUMPS[what][1], true)
			hud.message("In %s, %s from the start, flying (V to land)." % [DebugMenu.BAND_JUMPS[what][1], Units.length(absf(player.position.z - WorldGenerator.TILT_SOUTH * 0.5), 0)], 8.0)
		"fog_on", "fog_off":
			lighting.fog_wanted = what == "fog_on"   # F6 Fog switch (Kyle, 2026-12-26)
		"coop":
			_open_coop()


## Put the local player at `at`, far from here (the F6 jumps): the land
## there is made and drawn behind the loading screen, as a load does it.
## Without that the first frames after the jump made it all at once (Kyle,
## 2026-12-23: the game froze on the jump to the moor; 8 s in the chunk
## meshes and 42 s in the region check here).
## `on_ground`: stand on the ground at `at`, read once its land is made,
## whatever height was passed in.
func _jump_far(at: Vector3, title: String, on_ground := false) -> void:
	if is_instance_valid(loading):
		loading.drop()   # still fading out from the last load
	loading = LoadingScreen.open(self, title)
	loading.follow(["around", "ground", "views"])
	LoadProgress.stage("around")
	_ready_regions(at)
	if on_ground:
		at.y = world.ground_height_at(at.x, at.z, VoxelWorld.ceiling_y()) + 0.1
	player.position = at
	player.velocity = Vector3.ZERO
	authority.update_player_position(local_pid, at)
	LoadProgress.stage("ground")
	renderer.build_all_now()
	LoadProgress.stage("views")
	views.build_near_now()
	loading.finish()


## F6: jump to the nearest camp of the ash-marked, landing outside its
## guards' watch (asked for by Kyle, 2026-12-28; BanditCamps). Host only.
func _to_bandit_camp() -> void:
	if authority is ReplicaAuthority:
		hud.message("Only the host can jump to a bandit camp.")
		return
	var tried := {}
	for i in 4:   # a camp whose spots all turn out wet is passed over
		var tg := BanditCamps.nearest_target(authority, player.position, 8, tried)
		if tg.is_empty():
			hud.message("No camp of the ash-marked within a few kilometres of here.")
			return
		var at: Vector3 = tg["pos"]
		var near := Vector2(at.x - player.position.x, at.z - player.position.z).length() < 150.0
		if not near:
			_jump_far(Vector3(at.x, 0.0, at.z), "Crossing to a camp of the ash-marked", true)
		var rec := BanditCamps.lay_now(authority, tg, player.position)
		if rec.is_empty():
			tried[str(tg["key"])] = true
			continue
		var look := BanditCamps.lookout(authority, rec) + Vector3(0, 0.1, 0)
		player.position = look
		player.velocity = Vector3.ZERO
		authority.update_player_position(local_pid, look)
		hud.message("A camp of the ash-marked is %s off, %d of them keeping it. Come within %s and they come at you." % [
			Units.length(look.distance_to(rec["pos"]), 0), int(rec["guards"]), Units.length(float(BanditCamps.cfg().get("guard_m", 22.0)), 0)], 8.0)
		return
	hud.message("The camps near here had no room on land. Try again from somewhere else.")


## M: read the map in hand (or in the map slot) full-screen (Maps).
func _toggle_map() -> void:
	if _menu_open:
		return   # closing panels would hand the player their legs back behind the menu
	if map_panel.visible:
		_close_panels()
		return
	_close_panels()
	if not map_panel.open():
		hud.message("Hold a map in your hand, or put one in your map slot, to read it (M).")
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
	for panel in [inv_panel, debug_menu, woodpile_panel, trade_panel, guide_panel, map_panel, coop_panel, craft_picker]:
		if panel.visible:
			panel.call("close")
	if chat_box != null:
		chat_box.close()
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
	craft_picker.open_on(id)
	player.input_enabled = false
	if craft_picker.visible:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)   # the tiles are clickable (Block, 2026-12-26)


## A recipe taken from the short list: say how to go on in the world.
func _on_pick_chosen(id: int, rid: String) -> void:
	var res := authority.request_craft_choose(local_pid, id, rid)
	if not res.get("ok", false) or res.get("pending", false):
		return   # a joined player's choice waits for the host, who may refuse it (Block, 2026-12-28)
	var r := GameData.recipe(rid)
	if Weaving.is_weave(r):
		hud.tip("Weave one row at a time. At each crossing, left-click passes the weft (the strand you weave in) over, and right-click passes it under. In the marked row, gold bars mean over and blue marks mean under.", 10.0)
	elif Coiling.is_coil(r):
		hud.tip("Build the pot from the base up. Aim beside it, at the next coil's height and as far out as the gold outline. Left-click to lay the coil, then right-click to smooth it into the one below.", 10.0)
	elif ClayForm.forms(rid):
		hud.tip(ClayForm.how_to(rid), 10.0)
	elif r["kind"] == "pattern":
		hud.tip("Left-click to strike away the material outside the gold outline, working in from the edge. Before your first strike, press R to turn the outline or right-click to move it.", 10.0)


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


## E on one of a band's people: the trade window (Settlements).
func _open_trade(id: int) -> void:
	if _menu_open:
		return
	_close_panels()
	trade_panel.open_on(id)
	if trade_panel.visible:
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
	hud.show_cheats(Cheats.is_on(authority), net.is_client())
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED)


func _player_view() -> Dictionary:
	return {"pos": player.position, "yaw": player.yaw, "pitch": player.pitch,
		"flying": player.flying}


## `final`: the one save made as a one-life world ends (question 1391).
## `before_swap`: SaveSystem.save_game's.
func _save(path: String, label: String, quick := false, final := false, before_swap := Callable()) -> bool:
	if net.is_client():
		hud.message("Only the host saves the game.")
		return false
	if OneLife.is_over(authority) and not final:   # an ended one-life world keeps the save it ended with (question 1062)
		return _save_the_end()
	var r := SaveSystem.save_game(path, world, entities, authority, clock, _player_view(), quick, before_swap)
	if r["ok"]:
		hud.message("%s: %d edited chunks, %.1f KB, %.0f ms" % [label, r["chunks"], r["bytes"] / 1024.0, r["ms"]])
		SaveSlots.note_saved(world_id, clock.hours, _played_s)
		_played_s = 0.0
	else:
		hud.message(r["error"], 4.0, true)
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
		hud.message(refusal, 4.0, true)
		return false
	var path := SaveSlots.newest_save(world_id)
	var err := "No save yet: Esc → Save (F5) makes one."
	if path != "":
		if is_instance_valid(loading):
			loading.drop()   # still fading out from the last load
		var words := StartMenu.loading_words({"world": world_id, "load": path})
		loading = LoadingScreen.open(self, words[0], words[1])
		loading.follow(["save"])
		err = _load_save(path)
		loading.finish()
	if err != "":
		hud.message(err, 4.0, true)
		return false
	if _menu_open:
		_set_paused(false)
	return true


## Load the save at `path` into the running world and put the player where it
## was saved. Returns "" or why it couldn't load.
func _load_save(path: String) -> String:
	LoadProgress.stage("save")
	var r := SaveSystem.load_game(path, world, entities, authority, clock)
	if not r["ok"]:
		return str(r["error"])
	hud.reset_gains()   # what the save carries was not picked up just now
	NetSync.park_absent(authority, [1])   # the save's other players wait aside until they join, playing alone too: standing in the world they got hungry, were hunted and kept land round them (2026-12-28)
	unlock_notes.start(world_id)   # what the save hasn't unlocked yet is news again (the same object: the guide shares its dots)
	player.forget()   # a beam half laid, a job half begun: they were the world before's
	goals.forget()
	hints.forget()
	var pv: Dictionary = r["player_view"]
	_ready_regions(pv["pos"])
	player.position = pv["pos"]
	player.yaw = float(pv.get("yaw", 0.0))
	player.pitch = float(pv.get("pitch", 0.0))
	player.flying = bool(pv.get("flying", false))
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
	if str(r.get("mods_note", "")) != "":
		hud.message(str(r["mods_note"]), 20.0)
	return ""


var _structure_t := 0.0   # seconds until the HUD's structure class is checked again
var _cave_t := 0.0        # seconds until the eye's daylight underground is checked again
var _cave_sky := 1.0      # the eye's daylight share underground (Caves.eye_sky)
var _structure := {}      # the last structure class where the local player stands
var hints := ProgressHints.new()   # next-step hints for the local player (H hides one)
var unlock_notes := UnlockNotes.new()   # one tips line and unread dots for what a find opens (Block, question 4122)
var goals := ProgressGoals.new()   # the local player's early goals (listed in the journal)
var start_tips := StartTips.new()   # the start steps, each shown until done or skipped (H)
var step_guide: StepGuide   # outlines and the stuck line for the step shown


## I at a thing (or at nothing, for the held item): the character's remark,
## if one fits what they carry (Thoughts; Block, question 141), or a line
## saying nothing comes to mind.
func _on_inspected(target: Dictionary) -> void:
	if Mushrooms.wants_study(authority, local_pid, target):
		authority.request_study_mushroom(local_pid)   # I on a mushroom in hand studies it (question 2022)
		return
	var stones := Ruins.stones_of_target(authority.world, target)
	if not stones.is_empty():
		# A standing stone: the line it marks to the solstice sunrise (Ruins).
		var m: Vector3i = target["micro"]
		authority.request_study_ruin(local_pid, Vector3i(m.x >> 1, m.y >> 1, m.z >> 1))
		hud.thought("\u201c%s\u201d" % Ruins.stones_thought(stones))
		return
	var meeting := GatheringSite.stone_words(authority.world, target)   # I on the gathering's standing stone
	if meeting != "":
		hud.thought("\u201c%s\u201d" % meeting)
		return
	var kept := StoreCheck.thought(authority, target)   # I on a store: how long its food has left
	if kept != "":
		hud.thought("\u201c%s\u201d" % kept)
		return
	if str(target.get("kind", "")) == "":
		# Aimed at the open sky: what it says of the way (SkyReading; Kyle, 2026-12-24).
		var sky := SkyReading.line(player.look_dir(), authority.clock.hours, WorldOrigin.world_of(player).z, float(lighting.last.get("stars", 0.0)), lighting.overcast,
			lighting.declination, Ruins.reads_sunrise(authority, local_pid))
		var storm := Blizzards.sky_line(world, player.position, authority.clock.hours) if player.look_dir().y > 0.2 else ""
		if storm != "":
			sky = storm
		if sky != "":
			hud.thought(sky)
			return
	if ProspectFinds.wants_study(authority, target):
		authority.request_study_outcrop(local_pid, target["micro"])   # ore rock marks itself on your maps (Block, 2026-12-27)
	var th := Thoughts.remark(authority, local_pid, target)
	if not th.is_empty():
		hud.thought(Thoughts.quoted(th))
	elif not Thoughts.subjects(authority, local_pid, target).is_empty():
		hud.thought(Thoughts.nothing_text())


var _hint_id := ""
var _playtest := PlaytestWatch.new()   # slow frames, stuck points, first items, hints for the playtest log
## What the hint helpers read while they work out the crosshair box (it also
## keeps CraftChoices.likely's answers, which cost about a millisecond a stick).
var _hint_ctx: HintCtx


func _process(delta: float) -> void:
	if not _ready_done:
		return
	if close_waiting and not LoadProgress.active():
		close_waiting = false
		_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		return
	var t := Time.get_ticks_usec()   # FrameTimes laps: the F10 report's breakdown
	# Item names on this screen follow what this player knows of mushrooms.
	Mushrooms.set_viewer(authority.players.get(local_pid, {}).get("fungi", {}))
	if not get_tree().paused:
		authority.tick(delta)
		t = FrameTimes.lap("game tick (GameAuthority.tick)", t)
		_played_s += delta
		_autosave_timer += delta
		var every := GameSettings.autosave_s()
		if every > 0.0 and _autosave_timer >= every and not net.is_client():
			_autosave_timer = 0.0
			# The last few are kept (Block, question 753), moved along once the new one is written.
			_save(SaveSlots.autosave_path(world_id), "Autosaved", true, false, SaveSlots.rotate_autosaves.bind(world_id))
			t = FrameTimes.lap("autosave", t)
	elif CharacterCreator.is_open(self) and not net.online():
		authority.step_background_land()
	_keep_cheats_off()
	# The floating origin (docs/design/world-origin.md): the drawn world stays
	# centred on the camera; game state keeps world coordinates.
	WorldOrigin.follow(self, player.camera)
	var cam_at := WorldOrigin.world_of(player.camera)
	_update_lighting(delta)
	LightViews.pick_shadows(get_tree(), player.camera.global_position, views.light_shadows)
	t = FrameTimes.lap("sky and lighting", t)
	weather_view.update(clock.hours, cam_at, delta, renderer.view_distance + 20.0)   # the cloud deck sits just inside the view, not FarSea's far plane
	weather_view.set_light(lighting.last)
	weather_view.set_veil(lighting.blizzard, lighting.env.fog_light_color * lighting.env.fog_light_energy)
	lighting.flash = weather_view.flash
	lighting.rain_haze = weather_view.haze
	weather_view.far_rain.open_sky = lighting.cave_sky
	Ice.refresh(world, clock.hours)
	world.ice_holes = authority.ice_holes
	snow_view.ground_wet = weather_view.wet
	snow_view.update(clock.hours, cam_at)
	StormSurge.show(world, local_pid, player.position, clock.hours, renderer.water_material, net.is_client())
	fall_mist.update(cam_at, delta)
	fall_mist.set_light(lighting.last)
	t = FrameTimes.lap("weather, snow and ice", t)
	_hud_slow_t -= delta
	if not get_tree().paused:
		var hv := authority.vitals(local_pid)
		hurt_fx.step(Survival.health(hv), bool(hv.get("asleep", false)), delta)
		hit_marks.step(delta, player.yaw)
	_check_one_life_end()
	var slow := _hud_slow_t <= 0.0
	var hinting := _hints_due
	_hints_due = slow
	_update_hud(slow, hinting)
	t = FrameTimes.lap("HUD text (main._update_hud)", t)
	if PlaytestLog.active():
		_playtest_step(delta)
	ambience.pid = local_pid
	hud.set_captions(ambience.captions_text if GameSettings.get_value("accessibility", "captions") else "")
	_structure_t -= delta
	if _structure_t <= 0.0:
		_structure_t = 0.5
		_structure = Shelters.evaluate(world, authority.players[local_pid]["pos"])
		hud.set_structure(_structure)
		leak_markers.show_for(_structure)
	var held_now = Inventory.held(authority.inventory(local_pid))
	load_markers.update(authority, str(held_now["item"]) if held_now != null else "", player.target, player.position, delta)
	FrameTimes.lap("shelter check and the rest of main", t)


## Feed the playtest log: what the local player is doing this frame.
func _playtest_step(delta: float) -> void:
	var walking := not _menu_open and not get_tree().paused and player.input_enabled and not player.flying and not player.boating \
		and not player.climbing and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED \
		and not bool(authority.vitals(local_pid).get("asleep", false)) \
		and (KeyBinds.held("forward") or KeyBinds.held("left") or KeyBinds.held("back") or KeyBinds.held("right"))
	var held = Inventory.held(authority.inventory(local_pid))
	_playtest.step(delta, player.position, walking, str(held["item"]) if held != null else "", clock.hours)


func _update_lighting(delta: float) -> void:
	var lit := not Lights.held_glow(authority, local_pid).is_empty() or Fires.burning_light_near(entities, player.position)
	# Seasons and weather drive the sky: cloud cover and the sun's path
	# through the year (a fixed climate keeps the lighting data's values).
	if not Climate.is_fixed():
		lighting.overcast = float(Weather.at(clock.hours, Weather.place(world, player.position))["cloud"])
		lighting.dreary = DrearyDays.strength(lighting.overcast, Climate.season_hours(clock.hours))
		lighting.declination = MAX_DECLINATION * Calendar.light_phase(Climate.season_hours(clock.hours))
		lighting.follow_sea_fog(world, player.position, clock.hours, delta)   # sea fog (question 4954)
		lighting.follow_blizzard(world, WorldOrigin.world_of(player.camera), clock.hours, delta)
	# Underground (caves, question 661): the eye's daylight share.
	_cave_t -= delta
	if _cave_t <= 0.0:
		_cave_t = 0.25
		_cave_sky = Caves.eye_sky(world, WorldOrigin.world_of(player.camera))
		ambience.cave_sky = _cave_sky   # cave sounds hear by the same share
	lighting.cave_sky = lerpf(lighting.cave_sky, _cave_sky, clampf(delta * 3.0, 0.0, 1.0))
	lighting.update(clock.hours, WorldOrigin.world_of(player.camera), delta, String(_structure.get("class", "none")), lit)


## How often the meters and status badges are worked out again (seconds):
## they change slowly, and their warmth sums and text cost about a fifth of
## the game's own frame time when redone every frame (the frame hitches
## pass, 2026-12-19). The rest of the HUD follows every frame.
const HUD_SLOW_S := 0.2
var _hud_slow_t := 0.0
var milk_cue := MilkCue.new()
var spin_cue := SpinCue.new()
var fish_cue := FishCue.new()
## The hints and the step card are worked out on the frame after the meters,
## so the two don't add up on one frame.
var _hints_due := false
var _badges: Array = []   # the HUD badges showing, by name
var _losing_heat := false   # the Losing heat badge, for the warm clothes hint (ProgressHints.cold_hint)


## `slow`: also the meters and the status badges (`_process` passes true
## every HUD_SLOW_S; a direct call refreshes everything). `hinting` works out
## the hints and the step card, just as often (speed on weaker PCs).
func _update_hud(slow := true, hinting := true) -> void:
	var inv := authority.inventory(local_pid)
	hud.set_clock(clock.label(), clock.hour_of_day())
	var v := authority.vitals(local_pid)
	var worn := Inventory.worn_stacks(inv)
	if slow:
		_hud_slow_t = HUD_SLOW_S
		var felt := authority.felt_c(local_pid)
		var warmth := authority.warmth_breakdown(local_pid)
		var lat := Climate.latitude_at(world, player.position)
		hud.set_sky(Weather.report(clock.hours, lat, Weather.place(world, player.position)), clock.hours, lat)
		_losing_heat = felt < Survival.comfort_c(v, worn) - 0.05
		hud.set_vitals(v, authority.air_c(local_pid), felt, warmth, worn)
		one_life_hud.set_state(OneLife.is_on(authority), OneLife.is_over(authority), spectator.status_text())
		var badges := HudStatus.badges(v, felt, warmth, authority.load_speed_factor(local_pid), authority.can_sprint_load(local_pid), worn, bool(authority.players.get(local_pid, {}).get("smoky", false)),
			PlayerSurvival.cold_causes(authority, local_pid))
		var friend := CoopSleep.badge(authority, local_pid)
		if not friend.is_empty():
			badges.append(friend)
		_badges = badges.map(func(b): return str(b[0]))
		if FoodPoisoning.is_ill(v):
			_badges.append("ill")   # one name for every poisoning badge
		if not friend.is_empty():
			_badges.append(CoopSleep.STATUS)
		hud.set_status(badges)
	hud.set_sleeping(bool(v.get("asleep", false)), CoopSleep.sleep_text(authority, local_pid, clock, v))
	hud.set_inventory(inv)
	hud.set_load(authority.carry_kg(local_pid), authority.load_speed_factor(local_pid), authority.can_sprint_load(local_pid), authority.heavy_kg())
	var info := _target_info()
	var awp := _aimed_workpiece()
	hud.target_low = awp >= 0 and str(Crafting.recipe_of(entities.get_entity(awp)).get("kind", "")) in ["pattern", "weave", "coil"]
	if not hud.target_low and player.target.get("kind", "") == "entity":
		hud.target_low = Fighters.box_low(entities.get_entity(int(player.target["id"])), WorldOrigin.world_of(player))
	hud.target_bottom = player.target.has("spot") or player.target.has("clay") or player.hand_join.working() or (awp >= 0 and Smithing.on_show(entities.get_entity(awp)))
	hud.craft_box = awp >= 0 or player.hand_join.working()
	if player.hand_join.working():
		info = HandMoveHints.hands(player.hand_join.piece)
	var spinning := _spinning()
	fish_cue.step(authority, local_pid, player.fishing.power(), get_process_delta_time())
	milk_cue.step(authority, local_pid, player.target, player.farm.squeezed, get_process_delta_time())
	hud.target_bottom = hud.target_bottom or fish_cue.on() or milk_cue.on() or player.target.has(FarmHands.TUFT) or player.target.has(FarmHands.PATCH)   # the marks lie where the box would be
	if craft_picker.visible:
		info = ["", "", []]   # the pick list stands in for the crosshair box
	elif bool(v.get("asleep", false)):
		info = ["", "", []]   # asleep: the box would cover the sleeping text (Stone Age playtest, 2026-12-24)
	elif spinning:
		info = spin_cue.box()
	elif fish_cue.on():
		info = fish_cue.box()
	elif milk_cue.on():
		info = milk_cue.box()
	hud.set_target(info[0], info[1], info[2])
	hud.set_heat(Smithing.gauge_for(authority, local_pid, awp) if str(info[0]) != "" else {})
	if hinting:
		_update_hints(inv, v)
	if spin_cue.progress >= 0.0:
		hud.set_progress(spin_cue.progress, spin_cue.mark, spin_cue.ready)
	elif milk_cue.on():
		hud.set_progress(milk_cue.progress, milk_cue.mark, milk_cue.ready)
	elif fish_cue.progress >= 0.0:
		hud.set_progress(fish_cue.progress, fish_cue.mark, false, fish_cue.danger)
	else:
		var hands := HandAssembly.progress(authority, local_pid)
		var work := authority.work_progress(local_pid, player.target) if not player.target.is_empty() else 0.0
		# Work on a piece fills the bar under its own key in the strip.
		if hud.set_craft_progress(hands, "Hold R"):
			hands = 0.0
		if hud.set_craft_progress(work if awp >= 0 else 0.0, "Hold LMB") and awp >= 0:
			work = 0.0
		hud.set_progress(maxf(maxf(Maps.work_progress(authority, local_pid), player.take_up_progress()), maxf(hands, work)))
	hud.set_minimap(Maps.minimap_view(authority, local_pid))
	hud.set_coords(authority.players[local_pid]["pos"], bool(GameSettings.get_value("gameplay", "coordinates")))
	if hud.perf_visible():
		hud.set_perf(_perf_text())


## A thread is being spun (SpinCue): the crosshair box is about it.
func _spinning() -> bool:
	var playing := player.input_enabled and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	spin_cue.step(authority, local_pid, player.target if playing else {}, playing and player._rmb_down(), get_process_delta_time())
	player.feedback.sink_spindle(spin_cue)
	if playing and spin_cue.progress >= 0.0:
		player.feedback.keep_motion()   # the spindle hangs in view and turns while the twist runs in
	return playing and spin_cue.progress >= 0.0


## The next-step hint, the start step's card, goals and unlock lines. They
## read the whole inventory and change rarely, so not every frame.
func _update_hints(inv: Dictionary, v: Dictionary) -> void:
	var hf := ProgressHints.facts(authority, local_pid, player.target, _structure)
	hf["cold"] = _losing_heat
	hf["status"] = _badges   # the HUD badges' names, for the first-time tips
	hf["now"] = Time.get_ticks_msec() / 1000.0   # they run only on the live HUD's clock
	goals.observe(hf)
	hf["asleep"] = bool(v.get("asleep", false))
	var step := start_tips.update(hf, inv)
	var step_id := start_tips.step_id()
	hud.set_step(step, step_guide.card(step_id, hf, inv), start_tips.step + 1, StartTips.STEPS.size(), step_guide.update(step_id, hf, inv))
	var hint := start_tips.hint_now(hints, hf, step)
	_hint_id = str(hint.get("id", ""))
	hud.set_hint(str(hint.get("text", "")))
	var uline := unlock_notes.poll(authority, local_pid, ProgressHints.on())
	if uline != "":
		hud.tip(uline)
	_playtest.hint(_hint_id, str(hint.get("text", "")))


func _target_text() -> String:
	return TargetHints.text(_target_info())


## [title, detail, actions] for the target box under the crosshair, from the
## per-system hint helpers in scripts/ui/target_hints/ (see TargetHints).
func _target_info() -> Array:
	if _hint_ctx == null:
		_hint_ctx = HintCtx.new()
	_hint_ctx.bind(authority, entities, world, clock, local_pid)
	_hint_ctx.look(player.target, player.position, player.fitted(), player.place_ghost(), player.c_settings(), player.marking())
	return InteractionHints.with_context(_hint_ctx, TargetHints.info(_hint_ctx), player.look_dir())


func _perf_text() -> String:
	var r := renderer
	var avg := 0.0
	for s in r.mesh_ms_samples:
		avg += s
	if not r.mesh_ms_samples.is_empty():
		avg /= r.mesh_ms_samples.size()
	var p := player.position
	var lines := PackedStringArray([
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
	var tide := Sea.debug_line(world, clock.hours, Vector2(p.x, p.z))   # "" away from the sea
	if tide != "":
		lines.append(tide)
	return "\n".join(lines)
