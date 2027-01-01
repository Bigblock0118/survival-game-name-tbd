class_name WorldStart
## What `main._start_world` builds, moved out of main.gd so that file stays
## the game's wiring and global keys (Block, question 2202, 2026-12-22).
## Three steps in the order main runs them: the world and the player in it
## (`world`), the nodes that draw or sound the world around the player
## (`surroundings`), and the HUD's panels with their signals (`panels`).
##
## `m` is the main node. Everything made here is kept in main's own variables
## (`m.world`, `m.player`, `m.inv_panel`...), where the rest of the game and
## the tests read it, and the nodes are added in the same order as before the
## move, since that is the order they are processed in.
## A lambda here reads main's variables when it is called (`m.local_pid`
## changes on joining a co-op game), as it did inside main.
##
## A new world view (a node that draws something round the player) is added in
## `surroundings`; a new HUD panel in `panels`.

## Where the spawn search starts (also where the first regions are made).
const SPAWN_HINT := Vector3(108, 0, 128)


## A child of main that stops with the game's pause.
static func pausable(m: Node, n: Node) -> Node:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	m.add_child(n)
	return n


## The clock, the land around the start, its entities and their views, the
## authority, the local player at the spawn, and the first meshes and models.
static func world(m: Node, launch: Dictionary) -> void:
	WorldOrigin.reset(m as Node3D)   # the floating origin starts at the world's origin
	m.clock = pausable(m, GameClock.new())
	var w: VoxelWorld = pausable(m, VoxelWorld.new())
	m.world = w
	w.tide_eases = true   # a time skip moves the sea to its new tide bit by bit (Sea.refresh)
	# The map past the first 1024 m (world generation phase 2): regions open
	# on every side of the start (WorldGenerator.SPAN_REGIONS).
	var span := WorldGenerator.SPAN_REGIONS
	w.set_span(span, span, span, span)
	# Only the regions around the start are made now; the rest are made as
	# players come near (world generation phase 2, regions on demand).
	m.world_id = str(SaveSlots.launch().get("world", ""))
	SeasonLength.apply(SeasonLength.of_world(m.world_id))   # before anything reads the date
	LoadProgress.stage("land")
	# A game that joins a host throws this world away when the host's arrives
	# (`SaveSystem.apply_snapshot` makes it again from the host's seed): it
	# makes only the start's own region, and none of the land, ground or
	# views round it (Kyle, 2026-12-23: joining froze for 74 s after a start
	# that had already made a whole world nobody saw).
	var joining: bool = launch["mode"] == "join"
	# Only the regions the first view draws are made here, behind the
	# loading screen (`start_reach`); `ready_regions` queues the rest of the
	# land kept round a player for the background.
	w.keep_m = start_reach()
	if joining:
		w.keep_m = 1.0
	# A world that is about to load a save makes the land where the save's
	# player stands (`SaveSystem.peek_player_pos`), not round the start,
	# which the load would leave behind (Kyle, 2026-12-24: "work on the
	# world loading faster"; a save 2 km out took twice a new world's time).
	var load_at = null
	var load_path := str(SaveSlots.launch().get("load", ""))
	if not joining and m.world_id != "" and load_path != "":
		load_at = SaveSystem.peek_player_pos(load_path)
	w.generate(int(SaveSlots.launch().get("seed", m.WORLD_SEED)), true, [SPAWN_HINT if load_at == null else load_at])
	# How far land is kept follows the view distance: set it before the first
	# regions are made (`ready_regions`), or a larger view (High) made the
	# first region check, a few seconds in, build the rest in one frame
	# (2 to 3 s; Block's F10 runs, 2026-12-20).
	w.keep_m = m.keep_m_for(float(GameSettings.get_value("graphics", "view_m")))
	var ents: EntityManager = pausable(m, EntityManager.new())
	m.entities = ents
	var views: EntityViews = pausable(m, EntityViews.new(ents))
	m.views = views
	views.clock = m.clock
	views.world = w   # the water over seaweed (Sea.plant_reach)
	LoadProgress.stage("things")
	GeneratedEntities.spawn_all(w, ents)
	w.region_built.connect(func(_r: Vector2i, list: Array) -> void:
		GeneratedEntities.add_region(m.world, m.entities, list, m.world.region_in_background))
	var renderer: ChunkRenderer = pausable(m, ChunkRenderer.new(w))
	m.renderer = renderer
	var authority: GameAuthority = pausable(m, ReplicaAuthority.new() if launch["mode"] == "join" else GameAuthority.new())
	m.authority = authority
	authority.setup(w, ents, m.clock)
	authority.ui_pid = m.local_pid
	authority.far_entities = launch["mode"] != "join"   # a client keeps its own copy of everything (FarEntities)
	authority.feedback.connect(func(pid, text):
		if pid == m.local_pid:
			m.hud.message(text, 6.0, authority.refusing))
	authority.player_respawned.connect(m._on_respawned)
	authority.player_died.connect(m._on_died)
	# Loading: the save brings every player's own spawn point with it
	# (`main._load_save`), so none is looked for at the start.
	# A new world from the start screen begins close to what the first day
	# needs (StartSpot); the world run without it keeps its old start.
	var spawn: Vector3 = load_at if load_at != null else (StartSpot.choose(w, ents) if m.world_id != "" else find_spawn(w, ents))
	m._spawn_point = spawn
	authority.add_player(1, spawn)
	LoadProgress.stage("around")
	if not joining:
		ready_regions(w, spawn)
		GatheringSite.of(w)   # where the autumn gathering meets, found behind the loading screen
		if load_path == "":   # a new world: hard cobbles by rock near the start (Block, 2026-12-28)
			StartCobbles.lay(authority, spawn)
	GreatCavern.of(w)   # the one great cavern's place, found behind the loading screen (joiners too)
	var player := Player.new()
	m.player = player
	player.setup(authority, w, ents)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	m.add_child(player)
	player.position = spawn
	player.yaw = PI * 0.5
	player._apply_look()   # gdlint:ignore = private-method-call
	# Chunk streaming (world generation phase 2): only the chunks around the
	# player are meshed, nearest first.
	renderer.focus_node = player
	LoadProgress.stage("ground")
	if joining:
		renderer.set_process(false)   # nothing of this world is drawn; main turns it on when the host's is in
	else:
		m.startup_mesh_stats = renderer.build_all_now()
	views.focus_node = player
	player.feedback.stance.find_piece = views.node_of   # a struck piece jolts
	# A finished craft is lifted in the hands (MotionFlow; Block, 2026-12-28).
	player.acted.connect(func(_m: String, res: Dictionary, _t: Dictionary) -> void: player.feedback.finish_beat(res))
	player.acted.connect(func(_m: String, res: Dictionary, t: Dictionary) -> void:   # the sound of a hand job
		ProcessSounds.acted(player.feedback, res, ProcessSounds.place_of(res, t, player.eye_position() + player.look_dir() * 0.5)))
	player.swing_result.connect(func(res: Dictionary, _t: Dictionary) -> void: player.feedback.finish_beat(res))
	LoadProgress.stage("models")
	EntityViews.prewarm_models()
	CraftOrder.warm()   # the pick list's order, worked out once from the data (~30 ms)
	LoadProgress.stage("views")
	if not joining:
		views.build_near_now()


## Sound, weather, snow, mist and the small views of things in the world
## (clues, paint, sap spouts, blazes, bee nests, tall grass), then the F10
## benchmark.
static func surroundings(m: Node) -> void:
	var w: VoxelWorld = m.world
	var ents: EntityManager = m.entities
	var authority: GameAuthority = m.authority
	var player: Player = m.player
	var renderer: ChunkRenderer = m.renderer
	var ambience := Ambience.new()
	m.ambience = ambience
	m.add_child(ambience)
	var weather_view := WeatherView.new()
	m.weather_view = weather_view
	weather_view.world = w
	weather_view.entities = ents
	m.add_child(weather_view)
	var warmup := ShaderWarmup.new()   # first rain and first fire drawn once behind the loading screen
	warmup.weather = weather_view
	warmup.views = m.views
	player.camera.add_child(warmup)
	m.snow_view = SnowView.new(w, renderer.opaque_material, renderer.water_material)
	m.add_child(m.snow_view)
	m.fall_mist = FallMist.new(w)
	m.add_child(m.fall_mist)
	m.leak_markers = LeakMarkers.new()   # where the room you stand in leaks, outlined in red
	m.add_child(m.leak_markers)
	m.load_markers = LoadMarkers.new()   # how loaded the beam you aim at, or every beam near you while you hold one, is
	m.add_child(m.load_markers)
	var preview := BuildPreview.new()   # the big thing chosen, see-through where it would be started
	preview.setup(m.views, player)
	m.add_child(preview)
	m.step_guide = StepGuide.new()   # outlines what the start step needs near the player, and says where when stuck
	m.step_guide.setup(authority, m.views, player)
	pausable(m, m.step_guide)
	m.add_child(FarSea.new(w, renderer))   # the open sea out past the drawn chunks (Kyle's picture tour, 2026-12-26)
	ambience.setup(authority, m.local_pid)
	weather_view.lightning_struck.connect(ambience.thunder)
	var clues := WorldClues.new()   # rock carvings and chert glints (Block's progression aids)
	clues.setup(w, ents, player)
	pausable(m, clues)
	var paint_views := PaintViews.new()
	paint_views.setup(w, authority.clock)
	pausable(m, paint_views)
	var sap_views := SapViews.new()   # spouts and hung containers on tapped birches
	sap_views.setup(authority, player)
	pausable(m, sap_views)
	var blaze_views := BlazeViews.new()   # blazes cut into trees to mark a trail (TrailMarkers)
	blaze_views.setup(authority, player)
	pausable(m, blaze_views)
	var band_smoke := BandSmoke.new()   # smoke over the bands' camps, seen from far off (Settlements)
	band_smoke.setup(authority, player)
	band_smoke.lighting = m.lighting
	pausable(m, band_smoke)
	var gates := VillageGateViews.new()   # a stone village's barred gate on its way down or up (StoneVillages)
	gates.setup(authority, player, renderer.opaque_material)
	pausable(m, gates)
	var steam := SteamViews.new()   # steam over hot springs and their vents, seen from far off (HotSprings)
	steam.setup(authority, player)
	pausable(m, steam)
	var whales := WhaleSightings.new()   # whales surfacing out at sea, seen from the shore (sea animals)
	whales.setup(authority, player)
	pausable(m, whales)
	var bank_life := BankLife.new()   # gannets and a shoal over a fishing bank, seen from far off (Kyle, 2026-12-28)
	bank_life.setup(authority, player, ambience.animals)
	pausable(m, bank_life)
	var geese := GeeseView.new()   # geese flying south in late autumn (WinterSigns)
	geese.setup(authority, player, ambience.animals)
	pausable(m, geese)
	var bee_nests := BeeNestViews.new()   # bee nests, opened hollows and combs (Kyle's honeycomb plan)
	bee_nests.setup(authority, player)
	pausable(m, bee_nests)
	var thrown := ThrownViews.new()   # a spear or throwing stick on its way (ThrowWindup)
	thrown.setup(authority, player, m.views)
	pausable(m, thrown)
	m.thrown_views = thrown
	player.acted.connect(func(method: String, res: Dictionary, _t: Dictionary) -> void:
		if method == "request_throw":
			thrown.show_throw(player.player_id, res))   # a client's own comes with the host's answer (main)
	player.acted.connect(func(method: String, res: Dictionary, _t: Dictionary) -> void:
		WoundLook.on_acted(authority.entities, player.tool_id(), method, res))   # the flinch waits for your blow
	player.swing_result.connect(func(res: Dictionary, _t: Dictionary) -> void:
		WoundLook.on_acted(authority.entities, player.tool_id(), "request_swing", res))
	var harpoon_lines := HarpoonLineViews.new()   # a harpoon's line out to the animal fast on it (HarpoonLines)
	harpoon_lines.setup(authority, player)
	pausable(m, harpoon_lines)
	var fishing_lines := FishingLineViews.new()   # fishing lines, floats and bending poles (LineFishing)
	fishing_lines.setup(authority, player, m.remote_players, ambience.animals)
	pausable(m, fishing_lines)
	var seeds := SeedViews.new()   # seed lying on plots just sown (SeedCast)
	seeds.setup(authority, player)
	pausable(m, seeds)
	var milking := MilkViews.new()   # the vessel under an animal being milked, and the squirts (HandMilking)
	milking.setup(authority, player)
	pausable(m, milking)
	var footprints := FootprintViews.new()   # footprints and animal tracks in snow, mud and sand (Footprints)
	footprints.setup(authority, player, m.local_pid)
	pausable(m, footprints)
	var snow_trails := SnowTrailViews.new()   # the paths walkers press into deep snow (SnowTrails; Kyle)
	snow_trails.setup(authority, player, m.snow_view)
	pausable(m, snow_trails)
	var underwater := UnderwaterView.new()   # the murk, the surface from below and light on the bed (Kyle)
	underwater.setup(w, player, m.lighting, weather_view, renderer.water_material)
	m.add_child(underwater)
	var ink := InkClouds.new()   # ink a squid or octopus leaves when it bolts (Kyle)
	ink.setup(authority, player)
	pausable(m, ink)
	var grass_view := TallGrassView.new()
	grass_view.setup(w, authority, player)
	pausable(m, grass_view)
	m.snow_view.bury_grass(grass_view.materials())   # deep snow hides the grass (Kyle)
	var dizzy := DizzyView.new()   # fly agaric sways and blurs the view (question 2027)
	dizzy.setup(authority, player, m.local_pid)
	pausable(m, dizzy)
	var benchmark := Benchmark.new()
	m.benchmark = benchmark
	m.add_child(benchmark)
	benchmark.finished.connect(func(path, summary):
		m.hud.message("Benchmark done: %s" % summary, 10.0)
		m.hud.message("Report: %s" % path, 15.0))


## The HUD's panels (inventory, F6 debug menu, woodpile, map, field guide,
## craft picker, emote wheel, chat), what getting hurt and the player's signals do,
## and the one-life watcher and badge.
static func panels(m: Node) -> void:
	var hud: HUD = m.hud
	var authority: GameAuthority = m.authority
	var player: Player = m.player
	var aim_cue := AimCue.new()   # the crosshair drawing in as a throw or bow is drawn
	aim_cue.player = player
	hud.add_child(aim_cue)
	var inv_panel := InventoryPanel.new()
	m.inv_panel = inv_panel
	hud.add_child(inv_panel)
	inv_panel.setup(authority, player)
	inv_panel.guide_requested.connect(m._guide_from_inventory)
	inv_panel.play_requested.connect(m._close_panels)
	var hold_note := HoldNote.new()   # what "Toggle hold actions" has latched
	hold_note.player = player
	hud.add_child(hold_note)
	var join_cue := JoinCue.new()   # R joins what is held with a carried part
	hud.add_child(join_cue)
	join_cue.setup(hud, authority, player)
	var debug_menu := DebugMenu.new()
	m.debug_menu = debug_menu
	hud.add_child(debug_menu)
	debug_menu.setup(authority, m.clock)
	debug_menu.action.connect(m._debug_action)
	var woodpile_panel := WoodpilePanel.new()
	m.woodpile_panel = woodpile_panel
	hud.add_child(woodpile_panel)
	woodpile_panel.setup(authority)
	woodpile_panel.finished.connect(m._close_panels)
	var trade_panel := TradePanel.new()   # E on one of a band's people (Settlements)
	m.trade_panel = trade_panel
	hud.add_child(trade_panel)
	trade_panel.setup(authority)
	trade_panel.finished.connect(m._close_panels)
	var map_panel := MapPanel.new()
	m.map_panel = map_panel
	hud.add_child(map_panel)
	map_panel.setup(authority)
	LoadProgress.stage("guide")
	var guide_panel := GuidePanel.new()
	m.guide_panel = guide_panel
	hud.add_child(guide_panel)
	guide_panel.setup()
	guide_panel.close_requested.connect(m._close_guide)   # Esc from its search box
	MaterialAdvice.warm()   # the crosshair's best-material lines, built now and not on the first look (the Low walk check's 340 ms frame)
	guide_panel.unread = m.unlock_notes.unread
	guide_panel.on_seen = m.unlock_notes.seen
	guide_panel.journal_text = func() -> String: return Journal.page_text(m.authority, m.local_pid, m.hints.reached, m.goals.text())
	guide_panel.tech_text = func() -> String: return TechTree.page_text(m.authority, m.local_pid)
	guide_panel.list_own_pages()
	guide_panel.tech_state = func() -> Dictionary: return {"known": TechTree.known(m.authority, m.local_pid), "made": TechTree.made_set(m.authority, m.local_pid), "seed": m.world.world_seed}
	hud.pin_box.source = func() -> Dictionary: return TechPin.view(TechTree.known(m.authority, m.local_pid), m.world.world_seed)
	# E on a workpiece: the short list by the crosshair (Block, question 780).
	var craft_picker := CraftPicker.new()
	m.craft_picker = craft_picker
	hud.add_child(craft_picker)
	craft_picker.setup(authority)
	craft_picker.chosen.connect(m._on_pick_chosen)
	craft_picker.take_back.connect(func(id): m.authority.request_craft_take_back(m.local_pid, id))
	var open_guide: Callable = m._open_guide
	craft_picker.guide_requested.connect(func(page): open_guide.call(page, m.craft_picker.wp_id))
	craft_picker.closed.connect(func():
		if not m._menu_open:
			m.player.input_enabled = true
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED))
	craft_picker.preview_changed.connect(func(): m.player.set_outline_preview(m.craft_picker.preview()))
	# Hold B: the emote wheel (co-op emotes, Emotes; Block).
	var emote_wheel := EmoteWheel.new()
	m.emote_wheel = emote_wheel
	hud.add_child(emote_wheel)
	emote_wheel.can_open = m._can_emote
	emote_wheel.picked.connect(func(id): m.player.emote(id))
	HotbarWheel.add(m, hud)   # hold LB or RB on a pad (Block, 2026-12-28)
	# T: the co-op text chat at the bottom left (Chat, ChatBox; Block).
	var chat_box := ChatBox.new()
	m.chat_box = chat_box
	hud.add_child(chat_box)
	chat_box.setup(authority, hud)
	chat_box.closed.connect(func():
		if not m._menu_open:
			m.player.input_enabled = true)
	authority.player_pushed.connect(func(pid, push):
		if pid == m.player.player_id:
			m.player.knockback(push)
			m.hit_marks.add_push(push))
	authority.prank_struck.connect(func(_pid, at): m.weather_view.show_prank_strike(at))   # PRANK: remove before release (Kyle, 2026-12-24)
	var hurt_fx: HurtEffects = m.hurt_fx
	hurt_fx.hurt.connect(func(lost): m.player.flinch(HurtEffects.kick_deg(lost), float(HurtEffects.cfg()["kick_s"])))
	hurt_fx.heartbeat.connect(func(share): m.player.feedback.play("heartbeat", m.player.eye_position(), lerpf(-14.0, -3.0, share)))
	player.workpiece_opened.connect(m._open_workpiece)
	player.inspected.connect(m._on_inspected)
	player.storage_opened.connect(m._open_storage)
	player.woodpile_opened.connect(m._open_woodpile)
	player.trade_opened.connect(m._open_trade)
	var spectator: Spectator = pausable(m, Spectator.new())
	m.spectator = spectator
	spectator.setup(authority, player)
	var one_life_hud := OneLifeHud.new()
	m.one_life_hud = one_life_hud
	hud.add_child(one_life_hud)
	one_life_hud.setup(hud)


## A clear grass block near SPAWN_HINT to start on.
static func find_spawn(w: VoxelWorld, ents: EntityManager) -> Vector3:
	var c := Vector2i(int(SPAWN_HINT.x), int(SPAWN_HINT.z))
	for r in range(0, 60):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var p: Variant = clear_grass(w, ents, c.x + dx, c.y + dz)
				if p != null:
					return p
	return Vector3(c.x + 0.5, 40 + Basins.LIFT, c.y + 0.5)


## Where a player stands on column (x, z) when it is grass with nothing in the
## way, or null.
static func clear_grass(w: VoxelWorld, ents: EntityManager, x: int, z: int) -> Variant:
	var y := w.surface_block_y(x, z)
	if w.ground_block(x, y, z) != VoxelDefs.GRASS:
		return null
	var p := Vector3(x + 0.5, y + (0.5 if w.is_half_block(x, y, z) else 1.0), z + 0.5)
	for a in ents.colliders_near(p):
		if (a as AABB).grow(1.5).has_point(p + Vector3(0, 0.5, 0)):
			return null
	return p


## Extra metres past the view distance made behind the loading screen.
const START_MARGIN_M := 48.0


## How far from the player the land is made behind the loading screen: the
## view distance and a margin (never less than the authority makes at once
## while playing). The land beyond it, out to what is kept round a player,
## is made in the background while they play, as land ahead of a walking
## player is.
static func start_reach() -> float:
	return maxf(GameAuthority.ENSURE_NOW_M, float(GameSettings.get_value("graphics", "view_m")) + START_MARGIN_M)


## Make the regions the first view draws now, behind the loading screen or
## the load (within `start_reach` of the player): building them on the spot
## froze the game for seconds just after it started. The rest of the land
## kept round a player (`keep_m`) and the ring ahead of it are begun in the
## background at once, nearest first.
## Until 2026-12-24 everything within keep_m + 128 m was made here, eight or
## nine 512 m regions for a start at a corner, though only the view's are
## drawn and a region is no longer made in one frame while playing unless a
## player is within 96 m of it (GameAuthority.ENSURE_NOW_M); most of a
## load's time went on land far out of sight (the loading pass, asked for by
## Kyle: "work on the world loading faster").
static func ready_regions(w: VoxelWorld, at: Vector3) -> void:
	w.ensure_regions_near([at], minf(start_reach(), w.keep_m + GameAuthority.ENSURE_AHEAD_M))
	# A player who set off at once reached a diagonal region before it was
	# begun, and it was made in one frame (0.6 s here; 2026-12-19 bug test).
	w.queue_regions_near([at], w.keep_m + GameAuthority.REGION_AHEAD_M)
