class_name GameAuthority
extends Node
## The single gateway for world changes. Input/UI code calls request_*; this
## node validates (reach, tool, swing rate, inventory room) and applies the
## change. The rules live in static helpers that it forwards to, each given
## this node so every change still goes through it: Digging (cells, spade
## cuts, placing), Felling (trees), Gathering (bark, timber, plants), Settling
## (slumping, items settling), Workpieces (crafting), Fires (fire), Firewood
## (splitting and kindling), Woodpiles (drying wood), WaterContainers, Storage
## (placed baskets and boxes), Hands (the off-hand), Maps and PlayerSurvival (the M3 meters, death, eating, drinking and sleeping).
## The tool used is always the item in the player's selected hotbar slot,
## read here, never claimed by the caller. Tools wear with use.
## In solo it runs in-process; for co-op these calls become client->server
## messages and this node runs on the host.

signal feedback(player_id: int, text: String)
signal inventory_changed(player_id: int)
signal player_died(player_id: int, cause: String, at: Vector3)
signal player_respawned(player_id: int, pos: Vector3)
## Getting hurt throws the player a little away from what hurt them (Knockback; Kyle).
signal player_pushed(player_id: int, push: Vector3)
## The Block prank struck a player (BlockPrank): the host's and a solo game's weather view draws the bolt and flash there.
# PRANK: remove before release (Kyle, 2026-12-24)
signal prank_struck(player_id: int, at: Vector3)
## A chat line said (Chat; co-op text chat): pid 0 with no name is a system
## line (a join, a leave). The host's NetSession passes it to every client.
signal chat_said(player_id: int, player_name: String, text: String)

## Local UI only. Never saved or used to authorize requests.
var ui_pid := 1

const EYE_HEIGHT := 1.62

var world: VoxelWorld
var entities: EntityManager
var clock: GameClock
var players := {}          # id -> {"pos": Vector3, "inv": Inventory dict, "last_swing": int}
## Co-op (NetSession): players who left, kept aside by id so nothing steps
## them, and given back when the same name joins again.
var away := {}
var work := {}             # persistent world workpieces, e.g. "cut:x,y,z" -> swings done
var grass := TallGrass.new_state()   # pulled tall grass stands (see TallGrass)
var trails := Trails.new_state()   # ground worn by walkers (see Trails)
var beams := {}   # beam id -> placed beam or rafter run (see Beams)
var drive_nets := {}   # the drive networks of shafts, gears and belts, worked out again when entities come or go (DriveTrain; not saved)
## Granular slumping (Settling): cells to check in the next wave.
var _settle_next := {}     # Vector3i -> true
var flow := {}             # Vector3i block -> game hour water flows into it (WaterFlow)
var dams := {}         # dam id -> pool record (Dams)
var dam_checks := {}   # block column Vector2i -> game hour its water is looked at for a new dam (Dams)
var dam_next := 1
var floated_until := -1.0  # game hour floating items were last stepped (FloatingItems)
var ice_holes := {}   # where ice broke under someone, column -> game hour (ThinIce)
var surge := {}   # storm surge walks per player and where its water lies (StormSurge; not saved)
var _settle_accum := 0.0
var _cure_accum := 0.0
var _unload_accum := 0.0
var _region_accum := 0.0
var _region_was := {}            # pid -> where the player was at the last region look
var _region_ahead := {}          # pid -> where they will be REGION_LOOK_S on at that speed (region_ahead)
const UNLOAD_INTERVAL := 5.0   # seconds between drops of far untouched terrain
const CURE_CELLS_PER_FRAME := 3   # active-area cells the spread curing pass steps a frame
const TRAIL_CELLS_PER_FRAME := 1  # new active-area cells game trails are laid on a frame
const ENSURE_AHEAD_M := 128.0    # a region still being made within keep_m + this (+ URGENT_AHEAD_M) of a player makes the frame budget urgent; a world's start makes at once only the view's regions (WorldStart.start_reach)
const ENSURE_NOW_M := 96.0       # while playing, only a region within this of a player is made at once (VoxelWorld.ensure_regions_near); further out a late one is waited for
const REGION_AHEAD_M := 512.0    # regions within keep_m + this are made in the background (VoxelWorld.queue_regions_near; Block, question 3450)
var region_ahead_m := REGION_AHEAD_M   # narrowed while F10 measures (Benchmark.hold_far_land)
const SURVIVE_BUDGET_US := 2000   # frame time the tick spends catching the meters up after a time skip (PlayerSurvival.step_all)
const REGION_BUDGET_MS := 6.0    # frame time each frame may spend making them (VoxelWorld.step_regions), from the shared FrameBudget
const REGION_CHECK_S := 1.0      # seconds between looks at which regions to make in the background
const REGION_LOOK_S := 30.0      # a moving player's regions are begun this many seconds ahead of them (region_ahead)
const REGION_LOOK_MAX_M := 768.0 # at most this far ahead
const REGION_JUMP_MPS := 60.0    # faster than this between two looks is a jump (a respawn, F6), not travel
const PRESSING_AHEAD_M := 224.0  # a region still being made within ENSURE_NOW_M + this of a player gets the builder its pressing share (FrameBudget)
const URGENT_AHEAD_M := 160.0    # a region still being made within keep_m + ENSURE_AHEAD_M + this makes the frame budget urgent
var cured_until := -1.0    # game hour that curing has been applied up to
## ActiveArea: 64 m cell (Vector2i) -> `cure_total` when the curing pass last
## stepped it; `cure_total` is the game hours all curing passes have covered.
var cell_cured := {}
var cure_total := 0.0
## One life only (OneLife; Block, question 1062): {"on", "ended"}, empty for an ordinary world.
var one_life := {}
var stocks := {}   # game and fish stocks by land square (WildStocks, question 2210)
var settlements := {}   # Stone Age bands' records: people, goods, goodwill (Settlements, first test version)
var survived_until := -1.0  # game hour that survival meters have been stepped to
var survive_base := -1.0    # where a meter catch-up cut short by its budget started (PlayerSurvival.step_all)
var survive_k := 0          # and how many game-minute steps of it are done
## Warmth hooks: name -> Callable(pid: int) -> float, degrees C added to the
## air the player feels. Fire (M4) and shelter (M5) register here.
var warmth_sources := {}
var debug_warmth_c := 0.0   # F6 stand-in for fire and shelter
var survival_frozen := false   # F6 / tests: meters don't change
## Animals (M4.1): spawn and move them each frame (tests turn this off).
var wildlife := true
var people := true   # the bands' people come out near players (Settlements); tests switch it off
## Untouched generated entities of regions far from every player are let go
## and taken back on return (FarEntities, question 1602). Main turns it on
## for a game alone or a host; tests leave it off unless they ask.
var far_entities := false
## Fire spread (FireSpread; tests turn it off except where a test asks).
var fire_spread := true
var _animal_accum := 0.0
## Milliseconds source for swing-rate validation (tests replace it).
var now_ms: Callable = func() -> int: return Time.get_ticks_msec()


func setup(w: VoxelWorld, e: EntityManager, c: GameClock) -> void:
	world = w
	entities = e
	entities.clock = c
	entities.world = w
	clock = c
	world.log_edits = true
	warmth_sources["fire"] = func(pid: int) -> float: return Fires.warmth_for(self, pid) * Classes.mult(self, pid, "fire_warmth")
	warmth_sources["shelter"] = func(pid: int) -> float: return Shelters.warmth_for(self, pid)
	world.on_filled = _on_column_filled   # not a lambda: one reads as valid after its authority is freed
	warmth_sources["wind"] = func(pid: int) -> float: return Weather.wind_chill_for(self, pid)
	warmth_sources["cave"] = func(pid: int) -> float: return Caves.warmth_for(self, pid)
	inventory_changed.connect(func(pid: int) -> void: Maps.fill_found(self, pid))   # old maps found at camps


func _on_column_filled(cc: Vector2i) -> void:
	Trails.restamp(self, cc)


func add_player(id: int, pos: Vector3) -> void:
	if not players.has(id):
		players[id] = {"pos": pos, "inv": Inventory.create(), "last_swing": -100000, "spawn": pos,
			"vitals": Survival.new_vitals(), "active_until": -1.0, "deaths": 0}
	else:
		players[id]["pos"] = pos
	players[id]["move_m"] = 0.0
	players[id]["last_sip"] = -100000


## Host supplies the sea current for the same collision move as river flow.
func swim_drift(pos: Vector3) -> Vector2:
	var share := Swimming.rough_share(world, pos)
	if share <= 0.0:
		return Vector2.ZERO
	var dir: Vector2 = SeaWaves.state(world, pos.x, pos.z, world.wave_hours)["dir"]
	return dir * share * float(Swimming.cfg()["gale_drift_mps"])


func update_player_position(id: int, pos: Vector3) -> void:
	if (players[id] as Dictionary).has("out"):
		players[id]["pos"] = pos   # one life: an out player's view, with no body to wear trails (OneLife)
		return
	var d := (players[id]["pos"] as Vector3).distance_to(pos)
	var boating := Canoes.follow(self, id, players[id]["pos"], pos)   # a canoe comes along under its rider
	if d < 3.0:   # larger jumps are teleports (respawn, load), not walking
		players[id]["move_m"] = float(players[id].get("move_m", 0.0)) + d
		if not boating:
			Trails.step(self, "player", players[id]["pos"], pos, true, id)
	Haulers.follow(self, id, players[id]["pos"], pos)
	Lifting.follow(self, id, players[id]["pos"], pos)   # deep water or a jump sets down what's carried in both hands
	players[id]["pos"] = pos


## Which way the player faces (radians about +Y, the camera yaw), for the
## position arrow on maps; pitch is how far up they look, for their body on
## other screens (LookPitch).
func update_player_facing(id: int, yaw: float, pitch := 0.0) -> void:
	if players.has(id):
		players[id]["yaw"] = yaw
		LookPitch.keep(self, id, pitch)


func vitals(id: int) -> Dictionary:
	return players[id]["vitals"]


func inventory(id: int) -> Dictionary:
	return players[id]["inv"]


func count_item(id: int, item: String) -> int:
	return Inventory.count_item(inventory(id), item)


## Crafting skill 0-100 for a kind of work ("knap", "carve", "" = assembly).
func skill_level(id: int, kind: String) -> float:
	return Skills.level(players[id], kind) if players.has(id) else 0.0


# --------------------------------------------------------------------------
# Carrying
# --------------------------------------------------------------------------

func carry_kg(pid: int) -> float:
	return Inventory.weight(inventory(pid)) + Lifting.kg(self, pid)   # and a basket or box carried in both hands (Lifting)


## Weight at which the player is as slow as they get. Not a limit: slots and
## stack sizes decide how much fits.
func heavy_kg() -> float:
	return float(GameData.carry_cfg()["heavy_kg"])


## Movement speed multiplier from carried weight (1 = unhindered).
func load_speed_factor(pid: int) -> float:
	var c := GameData.carry_cfg()
	var w := carry_kg(pid) / (Classes.mult(self, pid, "carry") * BodyBuild.carry_mult(self, pid))   # the class (Classes) and build (BodyBuild)
	var lo := float(c["comfortable_kg"])
	var hi := float(c["heavy_kg"])
	if w <= lo:
		return 1.0
	return lerpf(1.0, float(c["slowest_speed"]), clampf((w - lo) / maxf(hi - lo, 0.001), 0.0, 1.0))


## Movement speed multiplier: carried weight times the body's state times
## worn clothing (Clothing.mobility) times the ground underfoot (trails and
## tall grass, Trails.ground_speed; soft bog ground, SoftGround).
func speed_factor(pid: int) -> float:
	return load_speed_factor(pid) * Survival.speed_mult(vitals(pid)) * Clothing.mobility(Inventory.worn_stacks(inventory(pid))) \
		* Trails.ground_speed(self, players[pid]["pos"]) * Haulers.speed_mult(self, pid) * Draft.leader_mult(self, pid) * Lifting.speed_mult(self, pid) \
		* (Snow.walk_mult(world, players[pid]["pos"], clock.hours) if clock != null else 1.0) * Jimbo.walk_mult(self, pid) * Blizzards.walk_mult(self, pid) \
		* SoftGround.walk_mult(world, players[pid]["pos"]) * Guard.walk_mult(self, pid)


## The player took hold of a rope ladder or let go (Climbing; Block,
## questions 1744 and 1745): the meters and other players' view follow it.
func request_climb(pid: int, on: bool) -> Dictionary:
	return Climbing.set_climbing(self, pid, on)


## The player landed at `at` after a drop of `drop_m` metres: the fall's harm
## and any sprain (FallDamage; Block, questions 330 and 3290).
func request_land(pid: int, drop_m: float, at: Vector3) -> Dictionary:
	return FallDamage.land(self, pid, drop_m, at)


## The player's body ("male" or "female", PlayerModel.BODIES; Block, Q62).
func body_of(pid: int) -> String:
	return str(players[pid].get("body", "male")) if players.has(pid) else "male"


## The sneak key held or let go (Block, question 216): prey count a sneaking
## player as nearly still (AnimalSenses), and others see them crouch.
func request_sneak(pid: int, on: bool) -> Dictionary:
	if not players.has(pid):
		return {"ok": false}
	players[pid]["sneak"] = on
	return {"ok": true, "action": "sneak", "sneak": on}


## The shield in the off-hand raised or lowered (right click held; Guard,
## Kyle, 2026-12-28).
func request_guard(pid: int, on: bool) -> Dictionary:
	return Guard.set_up(self, pid, on)


## PvP on or off for this world (Kyle, 2026-12-28; Pvp): the host's switch in
## the Co-op menu, saved with the world. Not a request_*: like the F6 Jimbo
## switch it is the host's alone, never forwarded from a client
## (ReplicaAuthority refuses it), and it changes no world or inventory state.
func set_pvp(pid: int, on: bool) -> Dictionary:
	if not players.has(pid):
		return {"ok": false}
	return Pvp.switch(self, pid, on)


## A gesture other players see (co-op emotes, Emotes; asked for by Block):
## wave, come here, yes, no... Changes nothing in the world, but your own
## dogs answer "Come here" and "Stop" (Dogs).
func request_emote(pid: int, emote: String) -> Dictionary:
	var res := Emotes.request(self, pid, emote)
	if bool(res.get("ok", false)):
		Dogs.on_emote(self, pid, emote)   # "Come here" calls your dogs, "Stop" makes them stay (question 95508)
	return res


## A line of text chat everyone sees (Chat; asked for by Block, 2026-12-23).
## Changes nothing in the world and nothing is saved.
func request_chat(pid: int, text: String) -> Dictionary:
	return Chat.request(self, pid, text)


## Choose the body shown on the equipment screen (and to others in co-op).
func request_set_body(pid: int, body: String) -> Dictionary:
	if not players.has(pid) or not body in PlayerModel.BODIES:
		return _fail(pid, "Unknown body.")
	if PlayerLook.locked(players[pid]):   # chosen once per world with the look (question 3201)
		return _fail(pid, "Your look was chosen when you came into this world.")
	players[pid]["body"] = body
	inventory_changed.emit(pid)
	return {"ok": true, "action": "body"}


## The player's look: skin, hair, beard, eyes and the body (PlayerLook.of;
## character customization, Block 2026-12-23).
func look_of(pid: int) -> Dictionary:
	return PlayerLook.of(players.get(pid, {}))


## Choose body, height, build, skin tone, hair, beard and eyes (PlayerLook),
## once per world (question 3201): seen on the equipment screen, in your
## first-person hands and by others in co-op.
func request_set_look(pid: int, look: Dictionary) -> Dictionary:
	var r := PlayerLook.request(self, pid, look)
	return r if bool(r["ok"]) else _fail(pid, str(r["reason"]))


func can_sprint_load(pid: int) -> bool:
	return carry_kg(pid) <= float(GameData.carry_cfg()["no_sprint_above_kg"])


func can_sprint(pid: int) -> bool:
	return can_sprint_load(pid) and Survival.can_sprint(vitals(pid)) and not Lifting.is_lifting(self, pid)


## Add a stack (as much as fits in free slots and stacks).
## Returns how many units were taken.
func give_stack(pid: int, st: Dictionary) -> int:
	var n := Inventory.add(inventory(pid), st)
	if n > 0:
		TechTree.learn(self, pid, str(st["item"]), st)   # opens its branches in the guide's tech tree (Kyle)
		inventory_changed.emit(pid)
	return n


## Convenience: give n of an item made from its default materials.
func give(pid: int, item: String, n: int) -> int:
	if n <= 0 or not GameData.has_item(item):
		return 0
	return give_stack(pid, Quality.make_stack(item, n))


## Remove n of an item from anywhere in the inventory (none with something in
## it). False if not enough.
func take(pid: int, item: String, n: int) -> bool:
	if Inventory.count_free(inventory(pid), item) < n:
		return false
	Inventory.take_item(inventory(pid), item, n)
	inventory_changed.emit(pid)
	return true


## Would one more unit of `item` fit in a slot? Returns "" or why not.
func _room_for(pid: int, item: String) -> String:
	var test: Dictionary = inventory(pid).duplicate(true)
	if Inventory.add(test, Quality.make_stack(item, 1)) == 1:
		return ""
	return "No room for %s: hotbar and basket are full." % ItemDefs.item_name(item).to_lower()


## [tool_id, quality, cut speed] of what the player works with: the selected
## hotbar item if it is a tool, otherwise bare hands. The third entry is how
## much faster its edge's stone cuts (ToolDefs.cut_speed: obsidian).
func held_tool(pid: int) -> Array:
	var st = Inventory.held(inventory(pid))
	if st != null and ToolDefs.is_tool_item(st["item"]):
		return [st["item"], float(st["q"]), ToolDefs.cut_speed(st)]
	return [ToolDefs.HAND, -1.0, 1.0]


## Debug (F6): the test kit from data/items.json, added to what the player
## has (nothing is overwritten). Items marked "ground" are dropped beside `at`.
func give_test_kit(pid: int, at: Vector3) -> void:
	var kit := GameData.test_kit()
	var inv := inventory(pid)
	if kit.get("back", "") != "" and inv["back"][0] == null:
		inv["back"][0] = Quality.make_stack(kit["back"])
	var bar: Array = kit.get("hotbar", [])
	for i in bar.size():
		var st := Quality.make_stack(bar[i])
		if i < Inventory.hotbar_size(inv) and inv["hotbar"][i] == null:
			inv["hotbar"][i] = st
		elif Inventory.add(inv, st) == 0:
			_spawn_item(st, at)
	var k := 0
	for iid in kit.get("ground", []):
		var p := at + Vector3(1.0 + k * 0.6, 0.0, 0.8)
		p.y = world.ground_height_at(p.x, p.z, at.y + 2.0)
		_spawn_item(Quality.make_stack(iid), p)
		k += 1
	inventory_changed.emit(pid)


func _spawn_item(st: Dictionary, pos: Vector3) -> int:
	var e := st.duplicate(true)
	e["type"] = "item"
	e["pos"] = FireClear.off_fire(self, pos)   # never on a lit fire (finding 26)
	return entities.add(e, true)


## The stack data of a dropped-item entity.
static func entity_stack(e: Dictionary) -> Dictionary:
	var st := {}
	for k in e:
		if not k in GroundSpots.ENTITY_KEYS:
			st[k] = e[k]
	st["count"] = int(st.get("count", 1))
	st["q"] = float(st.get("q", -1.0))
	if not st.has("state"):
		st["state"] = {}
	return st


## True while `feedback` carries a refusal, so it can be shown as a warning.
var refusing := false
## In front of a refusal a co-op host sends a client (NetSession.host_feedback);
## `HUD.message` takes it off.
const WARN_MARK := "\u2063"


func _fail(pid: int, text: String) -> Dictionary:
	if text != "":
		refusing = true
		feedback.emit(pid, text)
		refusing = false
	return {"ok": false, "reason": text}


## A refusal that holding the key won't change (the fire is already burning,
## nothing to do with that here, no room): the result says "stop", so a held
## left click or E ends there and starts again only on a new press
## (`HeldStop`; Block's playtest, vault task T-0137). A refusal that can
## change while held (too far away, still working) stays a plain `_fail`.
func _fail_stop(pid: int, text: String) -> Dictionary:
	var r := _fail(pid, text)
	r["stop"] = true
	return r


func _eye(pid: int) -> Vector3:
	return (players[pid]["pos"] as Vector3) + Vector3(0, EYE_HEIGHT * BodyBuild.reach_mult(self, pid), 0)   # taller, higher (BodyBuild)


func _in_reach(pid: int, point: Vector3) -> bool:
	return _eye(pid).distance_to(point) <= BodyBuild.reach_m(self, pid) + 0.75


## Swing-rate check: the client paces swings, the authority refuses ones
## that arrive faster than the tool allows.
func _rate_ok(pid: int, swing_seconds: float) -> bool:
	var now: int = now_ms.call()
	var last: int = players[pid]["last_swing"]
	# Co-op clients get more slack ("rate_slack"): their swings arrive with network jitter.
	if now - last < int(swing_seconds * Jimbo.work_mult(self, pid) * Frostbite.work_mult(vitals(pid)) * 1000.0 * float(players[pid].get("rate_slack", 0.9))):
		return false
	players[pid]["last_swing"] = now
	# A swing is work: it counts as full exertion for a couple of game minutes.
	players[pid]["active_until"] = clock.hours + float(Survival.cfg("activity")["work_minutes"]) / 60.0
	return true


func _asleep(pid: int) -> bool:
	return bool(vitals(pid).get("asleep", false))


func _closest_on(pid: int, box: AABB) -> Vector3:
	var eye := _eye(pid)
	return Vector3(clampf(eye.x, box.position.x, box.end.x), clampf(eye.y, box.position.y, box.end.y),
		clampf(eye.z, box.position.z, box.end.z))


static func micro_center(m: Vector3i) -> Vector3:
	return (Vector3(m) + Vector3(0.5, 0.5, 0.5)) * VoxelDefs.MICRO_SIZE


static func work_key(kind: String, b: Vector3i) -> String:
	return "%s:%d,%d,%d" % [kind, b.x, b.y, b.z]


static func block_of(mc: Vector3i) -> Vector3i:
	return Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1)


## Seconds the client should wait between swings at this target, with the
## held tool (or bare hands when `hand` is true: the E scoop).
func swing_seconds(pid: int, target: Dictionary, hand := false) -> float:
	return _swing_seconds_base(pid, target, hand) * Jimbo.work_mult(self, pid) * Frostbite.work_mult(vitals(pid))   # the F6 Jimbo debuff (Block, 2026-12-23); cold hands (Kyle, 2026-12-28)


func _swing_seconds_base(pid: int, target: Dictionary, hand: bool) -> float:
	var ht := [ToolDefs.HAND, -1.0] if hand else held_tool(pid)
	var tool_id: String = ht[0]
	if not hand and StoneStriking.wants(self, pid, target):
		return StoneStriking.seconds()
	if target.get("kind", "") == "entity":
		var e := entities.get_entity(target["id"])
		match e.get("type", ""):
			"tree", "log":
				if Gathering.can_strip(tool_id) and (Gathering.strips(e) or Resin.scrapes(e)):
					return Gathering.strip_seconds(tool_id, ht[1])
				if ToolDefs.can_chop(tool_id):
					return ToolDefs.chop_time(tool_id, ht[1])
			"workpiece":
				return Workpieces.swing_seconds(self, pid, e)
			"fire":
				if Fires.can_clear(tool_id):
					return Fires.clear_seconds(tool_id, ht[1])
				if HotStones.can_tong(tool_id):
					return HotStones.tong_seconds(tool_id, ht[1])
				return Fires.stroke_seconds(tool_id, ht[1]) if Fires.can_ignite(tool_id) else 0.0
			"vessel":
				return HotStones.tong_seconds(tool_id, ht[1]) if HotStones.can_tong(tool_id) else 0.0
			"plant":
				if Uprooting.wants(e, tool_id):
					return Uprooting.pull_seconds(e, tool_id, ht[1])
				return Gathering.dig_plant_seconds(tool_id, ht[1], e) if Gathering.plant_dug(e) and Gathering.can_dig_plant(tool_id, e) else 0.0
			"mortar":
				return Mortars.swing_s() if Mortars.is_pestle(tool_id) and Mortars.loaded(e) > 0 else 0.0
			Lights.PLACED:
				return Fires.stroke_seconds(tool_id, ht[1]) if Fires.can_ignite(tool_id) else 0.0
			"animal":
				return Hunting.swing_seconds(tool_id, ht[1])
			"carcass":
				return Butchery.place_seconds(e, tool_id, ht[1], float(ht[2]) if ht.size() > 2 else 1.0) if Butchery.can_butcher(tool_id) else 0.0
			"item":
				var act := Firewood.action_for(tool_id, e.get("item", ""))
				return Firewood.swing_seconds(tool_id, act, ht[1]) if act != "" else 0.0
			_:
				var ws := Systems.work_seconds(self, pid, e)   # a registered system's left-click work (the press's crank)
				if ws >= 0.0:
					return ws
		return 0.0
	if target.get("kind", "") == "voxel":
		var mc: Vector3i = target["micro"]
		if not hand and Salt.wants_scrape(world, tool_id, mc):
			return Salt.scrape_seconds(ht[1])
		if not hand and Tamping.wants(self, pid, mc):
			return Tamping.seconds(self, pid)
		var b := block_of(mc)
		var bm := world.get_block(b.x, b.y, b.z)
		var cutting := ToolDefs.can_cut(tool_id, bm)
		return ToolDefs.swing_time(tool_id, bm if cutting else world.get_micro(mc.x, mc.y, mc.z), cutting, ht[1])
	return 0.0


## Progress (0..1) of the work stored on a target: cell damage, spade cut,
## or chopping. Used by the HUD and the highlight.
func work_progress(pid: int, target: Dictionary) -> float:
	var tool_id: String = held_tool(pid)[0]
	match target.get("kind", ""):
		"voxel":
			var mc: Vector3i = target["micro"]
			if Salt.wants_scrape(world, tool_id, mc):
				return 0.0
			if Tamping.wants(self, pid, mc):
				return Tamping.progress(self, mc)
			if StoneStriking.wants(self, pid, target):
				return StoneStriking.progress(self, pid)
			var b := block_of(mc)
			if ToolDefs.can_cut(tool_id, world.get_block(b.x, b.y, b.z)):
				return float(work.get(work_key("cut", b), 0)) / ToolDefs.cut_swings(tool_id, world.get_block(b.x, b.y, b.z))
			var m := world.get_micro(mc.x, mc.y, mc.z)
			return float(work.get(work_key("cell", mc), 0.0)) / Mining.toughness(self, mc, m) if VoxelDefs.solid(m) else 0.0
		"entity":
			var e := entities.get_entity(int(target["id"]))
			match e.get("type", ""):
				"tree":
					return float(e["chops"]) / float(e["required"])
				"log":
					return float(e.get("buck", 0)) / float(Gathering.buck_needed(e))
				"workpiece":
					return Crafting.progress(e)
				"fire":
					var ht := held_tool(pid)
					var need := Fires.strokes_needed(e, ht[0], ht[1], Survival.craft_mult(vitals(pid)))
					return float(e.get("drill", 0)) / need if need > 0 else 0.0
				Lights.PLACED:
					return TorchLighting.progress(self, pid, e, tool_id)
				"plant":
					if Uprooting.wants(e, tool_id):
						return Uprooting.progress(e)
					return float(e.get("dig_work", 0)) / Gathering.dig_plant_swings(e, tool_id) if Gathering.plant_dug(e) and Gathering.can_dig_plant(tool_id, e) else 0.0
				"item":
					var act := Firewood.action_for(tool_id, e.get("item", ""))
					return float(e.get("split_work", 0)) / Firewood.swings_needed(tool_id, act) if act != "" else 0.0
				"carcass":
					return ButcheryCuts.done(e).size() / maxf(1.0, ButcheryCuts.total(e)) if Butchery.can_butcher(tool_id) else 0.0
	return 0.0


# --------------------------------------------------------------------------
# Swing (primary action)
# --------------------------------------------------------------------------

func request_swing(pid: int, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var ht := held_tool(pid)
	match target.get("kind", ""):
		"entity":
			var busy := Hands.swing_reason(self, pid, ht[0], entities.get_entity(int(target["id"])))
			if busy != "":
				return _fail(pid, busy)
			var work := WorkPose.ask(self, int(target["id"]))
			return WorkPose.tag(_swing_entity(pid, ht[0], ht[1], int(target["id"]), HandMoves.spot_of(target), HandMoves.over_of(target)), work)
		"voxel":
			var busy_v := Hands.busy_reason(self, pid, ht[0])
			if busy_v != "":
				return _fail(pid, busy_v)
			var mc: Vector3i = target["micro"]
			if world.is_shape_state(world.get_micro(mc.x, mc.y, mc.z)):
				var took := Shapes.take_down(self, pid, mc)
				if bool(took.get("ok", false)):
					Settlements.took_piece(self, pid, took.get("block", Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1)), took)   # a band's lean-to: theft (question 3422)
				return took
			if StoneStriking.wants(self, pid, target):
				return StoneStriking.strike(self, pid, target)   # a cobble in hand struck on rock (Block, 2026-12-28)
			if Salt.wants_scrape(world, ht[0], mc):
				return Salt.scrape(self, pid, ht[0], ht[1], mc)
			if Tamping.wants(self, pid, mc):
				return Tamping.tamp(self, pid, mc, target)   # loose earth rammed into packed earth (Block, 2026-12-20)
			return Digging.swing_voxel(self, pid, ht[0], ht[1], mc)
	return _fail(pid, "")


## Thrust the held spear, leister or harpoon along `dir` (left click; Thrust).
func request_thrust(pid: int, dir: Vector3) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Thrust.thrust(self, pid, dir)


## The throwing arm drawn back (on) or lowered again, for others to see
## (ThrowWindup). Changes nothing in the world.
func request_throw_ready(pid: int, on: bool) -> Dictionary:
	return ThrowWindup.ready(self, pid, on)


## Throw the held throwing stick or spear along `dir` (right click with
## nothing in reach; Hunting).
func request_throw(pid: int, dir: Vector3) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Hunting.throw(self, pid, dir)


## Hold right click with a harpoon's line out: haul the animal on it in a
## beat (HarpoonLines; Kyle, 2026-12-24).
func request_haul_line(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return HarpoonLines.haul(self, pid)


## Fish with a line: "throw" along `dir` drawn back `power`, "strike", "pull",
## "give" or "in" (LineFishing; Block, 2026-12-29).
func request_fish(pid: int, what: String, dir: Vector3, power: float) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var full := _hands_full(pid) if what == "throw" else {}
	return full if not full.is_empty() else LineFishing.act(self, pid, what, dir, power)


## At a camp or with its visitor (Block, 2026-12-29; CampLife): "stand" up
## from its fire, "send_away" person `id`.
func request_camp(pid: int, what: String, id: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return CampLife.ask(self, pid, what, id)


## Farm and herd work by hand (Block, 2026-12-29): "sow" the patch aimed at,
## "squeeze" and "let_go" at the milking ("stop": broken off), "pluck" a tuft of wool.
func request_farm_work(pid: int, what: String, target: Dictionary) -> Dictionary:
	if what == "stop" and players.has(pid):
		return HandMilking.stop(self, pid)   # asleep or not
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	match what:
		"sow":
			return SeedCast.stroke(self, pid, target)
		"squeeze":
			return HandMilking.squeeze(self, pid, target)
		"let_go":
			return HandMilking.let_go(self, pid, target)
		"pluck":
			return WoolPluck.stroke(self, pid, target)
	return _fail(pid, "")


## Collect a loose cell by hand, whatever is selected (hold E).
func request_scoop(pid: int, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or target.get("kind", "") != "voxel" or _asleep(pid):
		return _fail(pid, "")
	var mc: Vector3i = target["micro"]
	if not VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
		return _fail(pid, "")
	return Digging.swing_voxel(self, pid, ToolDefs.HAND, -1.0, mc)

## The tool in the selected slot loses durability for a swing that did work;
## at 0 it breaks and the slot empties.
## `mult` scales the stroke's wear (a bronze hoe's "wear", HoeEdge).
func _wear_held(pid: int, tool_id: String, m: int, res: Dictionary, mult := 1.0) -> void:
	if tool_id == ToolDefs.HAND or not res.get("ok", false):
		return
	var inv := inventory(pid)
	var st = Inventory.held(inv)
	if st == null or st["item"] != tool_id:
		return
	if Durability.wear(st, Durability.wear_cost(tool_id, m) * Classes.mult(self, pid, "tool_wear") * mult):
		var left := Salvage.broken_tool(self, st)
		inv["hotbar"][Inventory.selected(inv)] = null if left.is_empty() else left
		res["broke"] = tool_id
		if left.is_empty():
			feedback.emit(pid, "Your %s broke." % ToolDefs.label(tool_id).to_lower())
		else:
			res["left"] = left["item"]
			feedback.emit(pid, "Your %s broke, but the %s survived." % [ToolDefs.label(tool_id).to_lower(), ItemDefs.item_name(left["item"]).to_lower()])
	inventory_changed.emit(pid)


# --------------------------------------------------------------------------
# Granular slumping (angle of repose)
# --------------------------------------------------------------------------

## Something changed at cell p: queue every cell whose stability could depend
## on it (Settling.disturb).
func disturb(p: Vector3i) -> void:
	Settling.disturb(self, p)


func settling() -> bool:
	return not _settle_next.is_empty()


## Advance slumping by game time (called every frame by main).
## Apply curing (seasoning, retting) up to the clock's current time.
func cure_now() -> void:
	_cure_pass(false)


## The curing pass. Spread (from tick): the active area's cells only take
## the hours they are owed, and `Gathering.cure_some` steps a few of them
## each frame, so the pass never lands in one frame (it took about 20 ms).
func _cure_pass(spread: bool) -> void:
	if cured_until < 0.0:
		cured_until = clock.hours
	Gathering.cure_all(self, clock.hours - cured_until, spread)
	Embers.burn_out_carried(self)
	Lights.burn_out(self)
	Sealing.leak_carried(self, clock.hours - cured_until)
	var started := Time.get_ticks_usec()
	var hours := clock.hours - cured_until
	Souring.step_all(self, hours, false)
	Dairy.step_all(self, hours, false)
	Husbandry.step_carried(self)
	SapTaps.ferment_all(self, false)
	Juicing.ferment_all(self, false)
	BeeNests.drain_all(self, false)
	Liquids.step_placed(self, hours)
	FrameTimes.lap("tick: curing, fire spread, trails: container liquids", started)   # under the tick part it is part of
	Weirs.step(self)
	TideWatch.step(self)   # the tide turning, told to players by the sea (question 4953)
	Flotsam.step(self)   # a gale's driftwood and wrack on the beach (question 4950)
	SaltPans.step(self, cured_until, clock.hours)   # the sun drying brine in salt pans (question 4951)
	PlantSpread.step(self)
	Trails.fade(self, Trails.FADE_SEED_CELLS if spread else -1)
	cured_until = clock.hours


## Where player `pid` will be REGION_LOOK_S from now at the speed they have
## moved over the last `dt` seconds (level ground only), for beginning the
## regions ahead of them: a sprint leaves the background builder about 28 s
## for a region, flying 14 s or under 6 s with Shift, and less the 5 s
## between checks, so flying reached land not begun and it was made in one
## frame (Kyle, 2026-12-23: "what is making me stutter when I fly"). Their
## own place when standing, or after a jump across the map.
func region_ahead(pid: int, dt: float) -> Vector3:
	var pos: Vector3 = players[pid]["pos"]
	var was: Vector3 = _region_was.get(pid, pos)
	_region_was[pid] = pos
	var step := Vector3(pos.x - was.x, 0.0, pos.z - was.z)
	var at := pos
	if dt > 0.0 and step.length() <= REGION_JUMP_MPS * dt:
		at = pos + (step / dt * REGION_LOOK_S).limit_length(REGION_LOOK_MAX_M)
	_region_ahead[pid] = at
	return at


func tick(delta: float) -> void:
	var t := Time.get_ticks_usec()   # FrameTimes laps: the F10 report's breakdown
	if clock != null:
		Ice.refresh(world, clock.hours)
		world.ice_holes = ice_holes
	if wildlife:
		var ta := Time.get_ticks_usec()
		_animal_accum += delta
		if _animal_accum >= float(Animals.cfg("spawn")["check_s"]):
			_animal_accum = 0.0
			Animals.queue_population(self)
		Animals.spawn_queued(self)   # one species for one player a frame
		FrameTimes.add(Animals.FT_SPAWN, ta)   # the F10 animals line in parts (Block, question 1920)
		Animals.step_all(self, delta)
		Strandings.step(self)   # now and then a dead whale on a beach (sea animals)
		WildFliers.finds(self)   # and a half-eaten deer with ravens over it
		HarpoonLines.tick(self)   # lines whose animal died or was let go
	t = FrameTimes.lap("tick: animals", t)
	if people:
		Settlements.step(self, delta)   # the bands' people near players (settlements, first test version)
		Fighters.step(self, delta)   # people in a fight, and the ash-marked bandits (Kyle, 2026-12-28)
		t = FrameTimes.lap("tick: people", t)   # their own F10 line, not the curing one's
	_cure_accum += delta
	if _cure_accum >= Gathering.CURE_INTERVAL:
		_cure_accum = 0.0
		_cure_pass(true)
	Gathering.cure_some(self, CURE_CELLS_PER_FRAME)
	BlockPrank.step(self, delta)   # PRANK: remove before release (Kyle, 2026-12-24)
	FireSpread.work(self)   # a big grass fire's spread rolls, a few each frame (question 732)
	Trails.seed_some(self, TRAIL_CELLS_PER_FRAME, true)
	t = FrameTimes.lap("tick: curing, fire spread, trails", t)
	survive_now(SURVIVE_BUDGET_US)
	t = FrameTimes.lap("tick: survival (every game minute)", t)
	LineFishing.step_all(self, delta)   # lines thrown from the bank or let down from a canoe
	for pid in players:
		if players[pid].has("news"):
			Ownership.deliver(self, pid)   # co-op: what others did to their things while away (Q530)
	_unload_accum += delta
	if _unload_accum >= UNLOAD_INTERVAL:
		_unload_accum = 0.0
		var pts: Array = []
		for pid in players:
			pts.append(players[pid]["pos"])
		world.unload_far(pts + Arrivals.points(self))   # nor round where a joined player is held (Arrivals)
		# Regions on demand (world generation phase 2): make the regions
		# players are heading into before they get there.
		world.ensure_regions_near(pts, ENSURE_NOW_M)
		if far_entities:
			FarEntities.check(world, entities, pts)
			FarLand.check(world, pts)   # far regions stowed whole, taken back before a player comes near (question 91008)
	# Faster region building (Block): further out, regions are made a
	# little each frame in the background, well before that. Looked at
	# every second, and ahead of a player who is moving (region_ahead).
	_region_accum += delta
	if _region_accum >= REGION_CHECK_S:
		var rpts: Array = []
		var rahead: Array = []
		for pid in players:
			rpts.append(players[pid]["pos"])
			rahead.append(region_ahead(pid, _region_accum))
		for at in Arrivals.points(self):   # where a joined player is held is made first (Arrivals)
			rpts.append(at)
			rahead.append(at)
		_region_accum = 0.0
		world.queue_regions_near(rpts, world.keep_m + region_ahead_m, rahead)
	t = FrameTimes.lap("tick: unloading, region checks", t)
	var pts_now := step_background_land()
	Arrivals.step(self)   # a held joined player taken where they went once the land there is made
	t = FrameTimes.lap("tick: new land (regions, entities joining)", t)
	var tb := Time.get_ticks_usec()
	world.pack_far(pts_now, FrameBudget.take(VoxelWorld.PACK_BUDGET_US))   # column data far from every player, packed (question 1602)
	FrameBudget.spend(tb)
	t = FrameTimes.lap("tick: far column data packed", t)
	if far_entities:
		tb = Time.get_ticks_usec()
		FarEntities.step(world, entities, FrameBudget.take(FarEntities.BUDGET_US))   # a far region's untouched entities let go (question 1602)
		FrameBudget.spend(tb)
		tb = Time.get_ticks_usec()
		FarLand.step(world, FrameBudget.take(FarLand.BUDGET_US))   # and then stowed whole (question 91008)
		FrameBudget.spend(tb)
		t = FrameTimes.lap("tick: far entities let go", t)
	WaterFlow.step(self)
	Dams.step(self)
	Mining.step(self)   # roofs that were warned come down (Block, question 600)
	t = FrameTimes.lap("tick: water flow, dams, mining", t)
	FloatingItems.step_all(self)
	Smithing.step(self)   # metal heating in fires, and its glow (Block, 2026-12-28)
	Maps.step_live(self)
	ProspectFinds.step(self)   # finds shown to companions beside you (Block, question 95504)
	Seines.step_all(self)   # held seine ends follow their haulers (Kyle, 2026-12-24)
	t = FrameTimes.lap("tick: floating items, live map", t)
	StormSurge.step(self)   # storm surges over low shores (Kyle, questions 4804 to 4806)
	ThinIce.step(self, delta)   # ice cracking under players (Kyle, 2026-12-28)
	t = FrameTimes.lap("tick: storm surge", t)
	if _settle_next.is_empty():
		_settle_accum = 0.0
		return
	_settle_accum += delta
	var waves := 0
	while _settle_accum >= Settling.WAVE_SECONDS and waves < 3:
		_settle_accum -= Settling.WAVE_SECONDS
		settle_wave()
		waves += 1


## Run waves until everything is at rest (tests, saving).
func settle_all(max_waves := 2000) -> int:
	var waves := 0
	while not _settle_next.is_empty() and waves < max_waves:
		settle_wave()
		waves += 1
	return waves


## Check every cell queued by the previous wave. Returns cells moved.
func settle_wave() -> int:
	return Settling.wave(self)


func _swing_entity(pid: int, tool_id: String, q: float, id: int, spot := -1, over := false) -> Dictionary:
	var e := entities.get_entity(id)
	if e.is_empty():
		return _fail(pid, "")
	var near_pt := TreeLogic.log_closest(e, _eye(pid)) if e["type"] == "log" else _closest_on(pid, EntityManager.aabb_of(e))
	if not _in_reach(pid, near_pt):
		return _fail(pid, "Too far away.")
	if e["type"] == "workpiece":
		return Workpieces.swing(self, pid, id, spot, over)
	if e["type"] == "fire":
		return Fires.drill(self, pid, id, e, tool_id, q)
	if e["type"] == "vessel":
		if HotStones.can_tong(tool_id):
			return HotStones.tongs_vessel(self, pid, id, e, tool_id, q)
		return _fail(pid, "Move hot stones into the tub with tongs.")
	if e["type"] == "mortar":
		return Mortars.grind(self, pid, id, e, tool_id, q, spot)
	if TorchLighting.can_try(e, tool_id):
		return TorchLighting.drill(self, pid, id, e, tool_id, q)   # a torch set in the ground, lit with a fire starter
	if e["type"] == Pounding.TYPE:
		return Pounding.swing(self, pid, id, e, tool_id, q, spot)
	if Systems.hook(e["type"], "work").is_valid():
		return Systems.work(self, pid, id, e, tool_id, q)   # a registered system's left-click work (the press's crank)
	if e["type"] == "animal":
		return Hunting.strike(self, pid, id, e, tool_id, q)
	if e["type"] == "carcass":
		return Butchery.swing(self, pid, id, e, tool_id, q, float(held_tool(pid)[2]), spot, over)
	if e["type"] == "plant" and Uprooting.wants(e, tool_id):
		return Uprooting.pull(self, pid, id, e, tool_id, q)
	if e["type"] == "plant" and Gathering.plant_dug(e) and Gathering.plant_picked(e) and not e.has("left") and Uprooting.can_uproot(e):
		return _fail(pid, Uprooting.hint(e))
	if e["type"] == "plant" and Gathering.plant_dug(e):
		if Gathering.can_dig_plant(tool_id, e):
			return Gathering.dig_plant(self, pid, id, e, tool_id, q)
		return _fail(pid, Gathering.dig_hint(e))
	if e["type"] == "item" and tool_id != ToolDefs.HAND:
		return Firewood.swing(self, pid, id, e, tool_id, q)
	if Resin.scrapes(e) and Gathering.can_strip(tool_id):
		return Resin.scrape(self, pid, id, e, tool_id, q)
	if (e["type"] == "tree" or e["type"] == "log") and Gathering.can_strip(tool_id):
		return Gathering.strip(self, pid, id, e, tool_id, q)
	if e["type"] == "log" and ToolDefs.can_chop(tool_id):
		return Gathering.buck(self, pid, id, e, tool_id, q)
	if e["type"] == "log":
		return _fail(pid, "Cut raw timber from a log with an axe; peel birch bark with a sharp flake.")
	if e["type"] != "tree":
		return _fail(pid, "Nothing to do here with %s (press E)." % ToolDefs.label(tool_id).to_lower())
	return Felling.chop(self, pid, id, e, tool_id, q)


# --------------------------------------------------------------------------
# Interact / place / drop
# --------------------------------------------------------------------------

func request_interact(pid: int, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Interactions.route(self, pid, target)


## Hold E on a placed thing: pick it up whole, with what is in it (TakeUp).
func request_take_up(pid: int, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return TakeUp.route(self, pid, target)


## The woodpile list: take `count` pieces (-1: all that fit) of the chosen
## wood off pile `id` (Woodpiles).
func request_woodpile_take(pid: int, id: int, index: int, selection: String, count: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Woodpiles.take_chosen(self, pid, id, index, selection, count)


## Trade with one of a band's people (the trade window; Settlements): give
## [[inventory address, count, snapshot key], ...], take [[their store index, count, snapshot key], ...].
func request_trade(pid: int, id: int, give: Array, take: Array) -> Dictionary:
	return Settlements.trade(self, pid, id, give, take)


## Leave an order with a band's smith (Smithies): `kind` "cast" an item id or
## "mend" the tool at an inventory address (`key` its snapshot), paid for with
## `give` as in request_trade.
func request_smith_order(pid: int, id: int, kind: String, what: String, key: String, give: Array) -> Dictionary:
	return Smithies.order(self, pid, id, kind, what, key, give)


## Place one unit from inventory slot `addr` ("" = the selected hotbar slot)
## at the aimed face.
func request_place(pid: int, addr: String, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if addr == "":
		addr = Inventory.selected_addr(inventory(pid))
	if target.get("kind", "") == "entity":
		var keep := Smithies.hands_off(self, pid, entities.get_entity(int(target["id"])))
		if not keep.is_empty():
			return keep
	var st = Inventory.get_slot(inventory(pid), addr)
	if addr != "back:0" and ColdStores.wants(self, pid, st, target):
		return ColdStores.pack(self, pid, int(target["id"]))   # snow into a pit or cellar (question 4303)
	if st == null and RightClick.target_type(self, target) == "fire":
		return Bloomery.set_air(self, pid, int(target["id"]), entities.get_entity(int(target["id"])))   # empty hand: the bloomery's tuyere (question 98702)
	if st == null:
		return _fail(pid, "Nothing selected to place.")
	# Explicit back-slot action: only set a worn container down as storage.
	# An aimed entity must not silently receive, eat or otherwise use it.
	if addr == "back:0":
		return Storage.set_down(self, pid, addr, target)
	return PlaceUses.route(self, pid, addr, st, target)


## Set `count` units (-1 = the stack, GroundSpots.ALL_CARRIED = all like it
## you carry, or like the aimed pile) from a slot down on the ground at `at`,
## the spot the player aimed at (GroundSpots). A dropped basket keeps its contents.
func request_drop(pid: int, addr: String, count: int, at: Vector3) -> Dictionary:
	var st = Inventory.get_slot(inventory(pid), addr)
	if st == null and count != GroundSpots.ALL_CARRIED:
		return _fail(pid, "Nothing to drop.")
	if (players[pid]["pos"] as Vector3).distance_to(at) > BodyBuild.reach_m(self, pid) + 0.5:
		return _fail(pid, "Too far away.")
	return GroundSpots.set_down(self, pid, addr, count, at)   # onto a tidy spot or pile (Block, 2026-12-20)


## Pick up a dropped item or pile: `most` of it (-1: all that fits; a tap
## of E takes 1, hold E the whole pile: Block, 2026-12-20). The rest stays.
func _pickup(pid: int, id: int, e: Dictionary, most := -1) -> Dictionary:
	var st := entity_stack(e)
	var have := int(st["count"])
	var want := have if most < 0 else mini(most, have)
	var n := give_stack(pid, Inventory.piece_of(st, want))
	if n <= 0:
		var why := _room_for(pid, st["item"])
		return _fail(pid, why if why != "" else "Can't pick that up.")
	Journal.found(self, pid, str(st["item"]))
	if n >= have:
		entities.remove(id)
		return {"ok": true, "action": "pickup", "count": n, "left": 0}
	Inventory.drop_front(e, n)   # a pile of sticks keeps its tally (Bundles)
	entities.changed(id)
	if n < want:
		feedback.emit(pid, "Picked up %d; the rest doesn't fit." % n)
	return {"ok": true, "action": "pickup", "count": n, "left": have - n, "partial": n < want}


# --------------------------------------------------------------------------
# Inventory requests
# --------------------------------------------------------------------------

## Move units between slots (merge, move into an empty slot, or swap).
func request_move(pid: int, from: String, to: String, count := -1, selection := {}) -> Dictionary:
	var refusal := Storage.move_refusal(self, pid, from, to, selection)
	if not refusal.is_empty():
		return _fail(pid, refusal)
	var took := Storage.peek_take(self, pid, from, to)
	var why := Inventory.move(Storage.view(self, pid), from, to, count)
	if why != "":
		return _fail(pid, why)
	Storage.touched(self, pid, from, to, took)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "move"}


## One part dragged onto another in the inventory: one to each hand.
func request_join_parts(pid: int, from: String, to: String) -> Dictionary:
	return JoinPartner.join(self, pid, from, to)


## Keys 1-8 / mouse wheel: choose the hotbar slot you hold.
func request_select(pid: int, index: int) -> Dictionary:
	var inv := inventory(pid)
	inv["sel"] = posmod(index, Inventory.hotbar_size(inv))
	inventory_changed.emit(pid)
	return {"ok": true, "action": "select", "sel": inv["sel"]}


## C with a lit torch or lamp in hand (or the off-hand): snuff it, keeping
## what is left (Lights; Block, question 15).
func request_snuff(pid: int) -> Dictionary:
	if not players.has(pid):
		return _fail(pid, "")
	return Lights.snuff(self, pid)


## F: swap the held hotbar item with the off-hand (Hands).
func request_offhand_swap(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Hands.swap(self, pid)


## X: draw the next tool hanging on the belt into your hand (Belt; Block, Q42).
func request_quick_draw(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var why := Belt.quick_draw(inventory(pid))
	if why != "":
		return _fail(pid, why)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "draw"}


## Hold R: one stroke of marking the map in hand (Maps).
func request_map_stroke(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Maps.stroke(self, pid)


## Hold right click with a drop spindle: one turn of spinning thread (Spinning).
func request_spin(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Spinning.stroke(self, pid)


## Hold right click at a great wheel with an empty hand: one turn of it
## (SpinningWheels; Block, question 1490).
func request_wheel_spin(pid: int, id: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return SpinningWheels.turn(self, pid, id)


## One beat of holding E on a placed thing that holding works again and
## again (Systems "hold_e": pot bellows pumped; Block, question 3971).
func request_hold_e(pid: int, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid) or target.get("kind", "") != "entity":
		return _fail(pid, "")
	var id := int(target.get("id", -1))
	var e := entities.get_entity(id)
	if e.is_empty() or not Systems.holds_e(e):
		return _fail(pid, "")
	return Systems.hold_e(self, pid, id, e)


## One stroke of touching up the worn map in hand (hold Shift+R; Maps).
func request_map_touch(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Maps.touch_stroke(self, pid)


## Turn the map in slot `addr` forward (+1) or back (-1) a page.
func request_map_page(pid: int, addr: String, delta: int) -> Dictionary:
	return Maps.turn_page(self, pid, addr, delta)


## Name the page the map in slot `addr` is open at ("" clears it).
func request_map_name(pid: int, addr: String, text: String) -> Dictionary:
	return Maps.name_page(self, pid, addr, text)


## Mark a named sign on the map in slot `addr` at world (x, z); idx >= 0
## changes that sign (Maps.add_sign; asked for by Block, 2026-12-20).
func request_map_sign(pid: int, addr: String, idx: int, x: float, z: float, icon: String, label: String, show := false) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Maps.add_sign(self, pid, addr, idx, x, z, icon, label, show)


## Scrape sign idx off the map in slot `addr` (Maps.remove_sign).
func request_map_unsign(pid: int, addr: String, idx: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Maps.remove_sign(self, pid, addr, idx)


## Shift-click: send a stack between the hotbar and the basket.
func request_quick_move(pid: int, addr: String, selection := {}) -> Dictionary:
	var refusal := Storage.move_refusal(self, pid, addr, "", selection)
	if not refusal.is_empty():
		return _fail(pid, refusal)
	var v := Storage.view(self, pid)
	var took := Storage.peek_take(self, pid, addr, "")
	var why := Inventory.quick_move(v, addr)
	if why != "":
		return _fail(pid, why)
	Storage.touched(self, pid, addr, "store:0" if v.has("store") else addr, took)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "move"}


## The switch that fills a worn basket before the hotbar (BagRules).
func request_bag_first(pid: int, on: bool) -> Dictionary:
	if not players.has(pid):
		return _fail(pid, "")
	BagRules.set_first(inventory(pid), on)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "bag"}


## Keep a kind of item for the basket once its stacks are full, or stop.
func request_bag_item(pid: int, item_id: String, on: bool) -> Dictionary:
	if not players.has(pid):
		return _fail(pid, "")
	var why := BagRules.set_item(inventory(pid), item_id, on)
	if why != "":
		return _fail(pid, why)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "bag"}


## The inventory as the inventory panel sees it: with the open storage's
## slots as "store:N" (see Storage.view). Read-only for callers.
func inventory_view(pid: int) -> Dictionary:
	return Storage.view(self, pid)


## Close the open storage (the panel was closed).
func request_store_close(pid: int) -> Dictionary:
	Storage.close(self, pid)
	return {"ok": true, "action": "close_storage"}


## Hitch up the open travois or sledge, or unhitch the one being pulled
## (Haulers).
func request_hitch(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Haulers.toggle(self, pid)


## Shift+E at a hauler or boat hitches it up with no panel, Shift+E again
## lets go (Haulers.toggle_at; Kyle, 2026-12-26).
func request_drag(pid: int, id: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Haulers.toggle_at(self, pid, id)


## Shift+E at a full storage basket, plank box or storage jar lifts it whole
## into both hands; Shift+E while carrying (`id` -1) sets it down just ahead
## (Lifting; Block, question 95505 (a)).
func request_lift(pid: int, id: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Lifting.request(self, pid, id)


## Right click while carrying something in both hands: set it down where
## aimed, or onto the hauler or boat aimed at (Lifting).
func request_lift_down(pid: int, target: Dictionary) -> Dictionary:
	if not players.has(pid):
		return _fail(pid, "")
	return Lifting.set_down(self, pid, target)


## The open hauler's or boat's "Lift it off": its last cargo into both hands.
func request_lift_cargo(pid: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Lifting.lift_cargo(self, pid)


## {} when both hands are free, else the refusal: a basket or box carried
## in both hands leaves none for tools, E, eating or drinking (Lifting).
func _hands_full(pid: int) -> Dictionary:
	var why := Lifting.hands_full(self, pid)
	return {} if why.is_empty() else _fail(pid, why)


## "Get in" the open dugout canoe (on = true), or get out of the one the
## player sits in (Canoes; Block, question 3531).
func request_board(pid: int, on: bool) -> Dictionary:
	return Canoes.board(self, pid, on)


## Step out of a treadwheel (Space; Treadwheels.tread). E steps in.
func request_tread(pid: int, on: bool) -> Dictionary:
	return Treadwheels.tread(self, pid, on)


## Hold right click on grindstone `id` with a worn tool selected: one stroke
## of grinding its edge (Grindstones; Block, question 101917).
func request_grind(pid: int, id: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Grindstones.grind(self, pid, id)


## The seated player turned their canoe to `yaw` (Canoes.steer).
## A crew member in a boat started or stopped paddling (Canoes.paddle; Kyle, 2026-12-24).
func request_paddle(pid: int, on: bool) -> Dictionary:
	return Canoes.paddle(self, pid, on)


func request_steer(pid: int, yaw: float) -> Dictionary:
	return Canoes.steer(self, pid, yaw)


## Cut the log lashed onto the open travois or sledge loose beside it
## (Haulers; Kyle, question 402).
func request_cut_loose(pid: int) -> Dictionary:
	return Haulers.cut_loose(self, pid)


## Pick the open storage back up (with its contents if it is small enough).
func request_store_take_up(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	var r := Storage.take_up(self, pid)
	if r.get("ok", false):
		inventory_changed.emit(pid)
	return r


# --------------------------------------------------------------------------
# Crafting requests (Workpieces does the work)
# --------------------------------------------------------------------------

## Choose what to make from a workpiece (only before work starts).
func request_craft_choose(pid: int, id: int, recipe_id: String) -> Dictionary:
	return Workpieces.choose(self, pid, id, recipe_id)


## Pattern workpiece, before the first strike: move ("left", "right", "up",
## "down"), turn or flip ("flip", "flip_v") the outline on the stock.
func request_craft_orient(pid: int, id: int, op: String) -> Dictionary:
	return Workpieces.orient(self, pid, id, op)


## R where a piece was just finished: the same stock and recipe again (CraftAgain).
func request_craft_again(pid: int, target: Dictionary) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty() or _asleep(pid):
		return full if not full.is_empty() else _fail(pid, "")
	return CraftAgain.start(self, pid, target)


## Pattern workpiece: strike/carve away grid cell `cell` with the held tool.
func request_craft_strike(pid: int, id: int, cell: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	var work := WorkPose.ask(self, id)
	return WorkPose.tag(Workpieces.strike(self, pid, id, cell), work)


## Weaving: pass the weft over (true) or under (false) one crossing.
func request_craft_weave(pid: int, id: int, cell: int, over: bool) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	var work := WorkPose.ask(self, id)
	return WorkPose.tag(Workpieces.weave(self, pid, id, cell, over), work)


## Take an untouched workpiece back, or abandon a started one.
func request_craft_take_back(pid: int, id: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Workpieces.take_back(self, pid, id)


## Hold R with one part in each hand (a head and a haft): one swing of the
## recipe that joins them, worked in the hands (HandAssembly). `spot`: the
## place on the joint it was aimed at (HandMoves), -1 for the next one.
func request_hand_work(pid: int, spot := -1) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return HandAssembly.work(self, pid, spot)


func request_hand_take_apart(pid: int) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return HandAssembly.take_apart(self, pid)


## Mend a worn or carried garment with an awl, thread and matching patch (Mending).
## Empty `addr` picks the most worn mendable garment.
func request_mend(pid: int, addr := "") -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return Mending.mend(self, pid, addr)


## Debug only (F6 spawn panel): add a ready-made stack; whatever doesn't fit
## is dropped at the player's feet.
func debug_give_stack(pid: int, st: Dictionary) -> int:
	var n := Inventory.add(inventory(pid), st)
	if n < int(st["count"]):
		var rest := st.duplicate(true)
		rest["count"] = int(st["count"]) - n
		_spawn_item(rest, _debug_drop_spot(pid))
	inventory_changed.emit(pid)
	return n


## Where debug items that don't fit are dropped: on the ground in front of the
## player, beside any pile already lying there and away from fires, not all at
## their feet (the F6 building kit stacked 137 pieces into a tower on a lit
## fire and round the camera; Stone Age playtest finding 27, 2026-12-24).
func _debug_drop_spot(pid: int) -> Vector3:
	var p: Vector3 = players[pid]["pos"]
	var yaw := float(players[pid].get("yaw", 0.0))
	var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	var spot := p + ahead * 1.5
	spot.y = world.ground_height_at(spot.x, spot.z, p.y + 1.0)
	for k in 24:
		var row := floori(k / 6.0)
		var col := floori((k % 6 + 1) / 2.0) * (1 if k % 2 == 0 else -1)   # 0, -1, 1, -2, 2, -3
		var at := p + ahead * (1.5 + 0.7 * row) + side * (0.7 * col)
		at.y = world.ground_height_at(at.x, at.z, p.y + 1.0)
		if entities.near(at, 0.45, "item").is_empty() and entities.near(at, 1.5, "fire").is_empty():
			spot = at
			break
	return spot


## Debug: move the clock forward (never back), then cure everything for the
## skipped time at once, so the inventory shows it straight away.
func debug_skip_hours(pid: int, h: float) -> void:
	if h <= 0.0:
		return
	clock.hours += h
	cure_now()
	inventory_changed.emit(pid)


## Debug (F6, asked for by Block): hold the weather at a preset from
## data/climate.json "debug_weather", or "" for the natural weather again.
## Shared with co-op clients through NetSync's shared state; not saved.
func debug_set_weather(pid: int, kind: String) -> void:
	Climate.set_weather_override(kind)
	var o := Climate.weather_override()
	if o == "":
		feedback.emit(pid, "Weather: natural again.")
	else:
		feedback.emit(pid, "Weather held at %s." % str(Climate.cfg("debug_weather")["presets"][o]["name"]))


## Debug (F6, asked for by Kyle, 2026-12-24): god mode for one player: nothing
## hurts them and their meters stay full. Not saved.
func debug_set_god(pid: int, on: bool) -> void:
	GodMode.switch(self, pid, on)


## Debug (F6, asked for by Kyle, 2026-12-24): wash a whale up on the beach
## nearest the player, as a storm would (Strandings).
func debug_strand_whale(pid: int) -> void:
	Strandings.debug_strand(self, pid)


## Debug (F6, asked for by Kyle, 2026-12-28): bring a group of the
## ash-marked to the player now (Bandits).
func debug_bandits(pid: int) -> void:
	Bandits.debug_come(self, pid)


## Debug (F6, asked for by Kyle, 2026-12-28): lay out a camp of the
## ash-marked near the player now (BanditCamps).
func debug_bandit_camp(pid: int) -> void:
	BanditCamps.debug_make(self, pid)


## Debug (F6, asked for by Kyle, 2026-12-28, testing crabs): an edible crab
## on the sea bed near the player, where one could live.
func debug_spawn_crab(pid: int) -> void:
	Animals.debug_spawn_near(self, pid, "edible_crab")


## Debug (F6, asked for by Block, 2026-12-23, a playtest joke): switch the
## Jimbo debuff on or off for every player with "jimbo" in their name. Host
## only; shared with co-op clients through NetSync's shared state; saved with
## the world (Block, question 2901).
func debug_set_jimbo(pid: int, on: bool) -> void:
	Jimbo.switch(self, pid, on)


## Debug (F6, asked for by Kyle, 2026-12-24, a joke on Block): switch the
## Block prank on or off. Host only; not saved.
# PRANK: remove before release (Kyle, 2026-12-24)
func debug_set_block_prank(pid: int, on: bool) -> void:
	BlockPrank.switch(self, pid, on)


func to_save() -> Dictionary:
	settle_all()
	var saved_players := GodMode.without(players.duplicate(true))   # god mode is never saved
	return {"players": saved_players, "work": work.duplicate(), "cured_until": cured_until,
		"survived_until": survived_until, "grass": TallGrass.to_save(grass), "trails": Trails.to_save(trails), "flow": WaterFlow.to_save(flow), "dams": Dams.to_save(dams), "dam_next": dam_next,
		"flow_pending": WaterFlow.pending_to_save(self), "dam_checks": Dams.checks_to_save(self), "races": RaceCopies.to_save(self), "race_checks": RaceCopies.checks_to_save(self), "lightning": Lightning.to_save(self),
		"floated_until": floated_until, "away": GodMode.without(away.duplicate(true)), "beams": beams.duplicate(true),
		"cell_cured": cell_cured.duplicate(), "cure_total": cure_total, "one_life": OneLife.to_save(self),
		"stocks": WildStocks.to_save(self), "settlements": Settlements.to_save(self), "jimbo": Jimbo.to_save(self), "pvp": Pvp.to_save(self), "ice_holes": ice_holes.duplicate()}


func from_save(d: Dictionary) -> void:
	LoadReset.forget(self)
	players = (d["players"] as Dictionary).duplicate(true)
	work = (d["work"] as Dictionary).duplicate()
	cured_until = float(d.get("cured_until", -1.0))
	survived_until = float(d.get("survived_until", -1.0))
	grass = TallGrass.from_save(d.get("grass"))
	trails = Trails.from_save(d.get("trails"))
	flow = WaterFlow.from_save(d.get("flow"))
	WaterFlow.pending_from_save(self, d.get("flow_pending"))
	Dams.from_save(self, d.get("dams"))
	Dams.checks_from_save(self, d.get("dam_checks"))
	RaceCopies.from_save(self, d.get("races"), d.get("race_checks"))
	Lightning.from_save(self, d.get("lightning"))
	dam_next = maxi(dam_next, int(d.get("dam_next", 1)))
	floated_until = float(d.get("floated_until", -1.0))
	away = (d.get("away", {}) as Dictionary).duplicate(true)
	beams = (d.get("beams", {}) as Dictionary).duplicate(true)
	cell_cured = (d.get("cell_cured", {}) as Dictionary).duplicate()
	cure_total = float(d.get("cure_total", 0.0))
	OneLife.from_save(self, d.get("one_life"))
	WildStocks.from_save(self, d.get("stocks"))
	Settlements.from_save(self, d.get("settlements"))
	Jimbo.from_save(self, d.get("jimbo"))   # saves from before question 2901 load with it off (no save version bump)
	Pvp.from_save(self, d.get("pvp"))   # saves from before PvP load with it off (no save version bump)
	ice_holes = ThinIce.from_save(d.get("ice_holes"))   # saves from before thin ice have none (no save version bump)
	world.take_edits()
	_settle_next = {}
	for p in players.values() + away.values():
		if p is Dictionary and (p as Dictionary).get("inv") is Dictionary:
			Inventory.ensure_areas(p["inv"])   # the map slot, in saves from before it (no save version bump)
	for pid in players:
		LoadReset.restart_clocks(players[pid])
		players[pid]["move_m"] = 0.0
		players[pid].erase("open_store")
		inventory_changed.emit(pid)
	_update_time_scale()


# --------------------------------------------------------------------------
# Survival meters (M3). Survival does the maths; this applies it per player.
# --------------------------------------------------------------------------

## Degrees C added to the air this player feels, by source (fire, shelter...).
func warmth_breakdown(pid: int) -> Dictionary:
	return PlayerSurvival.warmth_breakdown(self, pid)


func warmth_c(pid: int) -> float:
	return PlayerSurvival.warmth_c(self, pid)


## Air temperature now; with a player id, at that player's latitude.
func air_c(pid := 0) -> float:
	var lat := 0.0
	var cool := 0.0
	if players.has(pid):
		lat = Climate.latitude_at(world, players[pid]["pos"])
		cool = Climate.cool_at(world, players[pid]["pos"])   # colder up high (question 3225)
	return Survival.air_c(clock.hours, lat, cool)


## Air plus warmth sources: what the player's body feels now.
func felt_c(pid: int) -> float:
	return air_c(pid) + warmth_c(pid)


## How deep the water is where the player stands, in metres (0 = dry).
func water_depth(pid: int) -> float:
	return PlayerSurvival.water_depth(self, pid)


## Step every player's meters, and every fire, up to the clock's time, in
## fixed game-minute steps (deterministic). Called every frame by tick().
func survive_now(budget_us := -1) -> void:
	PlayerSurvival.step_all(self, budget_us)


## While every player sleeps, time runs faster.
func _update_time_scale() -> void:
	PlayerSurvival.update_time_scale(self)


## Death: everything carried stays where the player fell; they start again
## at their spawn point with fresh meters.
func _die(pid: int, cause: String) -> void:
	PlayerSurvival.die(self, pid, cause)


## Drink a sip from the water cell `mc` (aimed at with E).
func request_drink(pid: int, mc: Vector3i) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return PlayerSurvival.drink(self, pid, mc)


## Eat one portion of the food in slot `addr` ("" = the selected hotbar slot).
func request_eat(pid: int, addr: String) -> Dictionary:
	var full := _hands_full(pid)
	if not full.is_empty():
		return full
	return PlayerSurvival.eat(self, pid, addr)


## Study the raw mushroom in hand (I) and know its kind from then on (Mushrooms).
func request_study_mushroom(pid: int) -> Dictionary:
	return Mushrooms.study(self, pid)


## H on a warning or a first-time tip hides it in this world (HiddenHints; Block, question 136).
func request_hide_hint(pid: int, id: String) -> Dictionary:
	return HiddenHints.hide(self, pid, id)


## Warnings and tips turned on again in Options: the hidden ones show again.
func request_show_hints(pid: int) -> Dictionary:
	return HiddenHints.show_all(self, pid)


## I on a standing stone at block b: read the line it marks to the solstice
## sunrise (Ruins; Block, question 95506).
func request_study_ruin(pid: int, b: Vector3i) -> Dictionary:
	return Ruins.study(self, pid, b)

## I at copper ore rock: the maps you carry mark it (ProspectFinds; Block, 2026-12-27).
func request_study_outcrop(pid: int, mc: Vector3i) -> Dictionary:
	return ProspectFinds.study(self, pid, mc)


## Lie down and sleep where you are (Z). Time runs faster once every player
## is asleep. Rested, you stay asleep until too cold, parched or starving, or request_wake.
func request_sleep(pid: int) -> Dictionary:
	return PlayerSurvival.sleep(self, pid)


func request_wake(pid: int) -> Dictionary:
	return PlayerSurvival.wake(self, pid)


## Hold E on bedding at block b: make camp there, where you wake after dying
## (HomeCamp; asked for by Block, 2026-12-20).
func request_make_camp(pid: int, b: Vector3i) -> Dictionary:
	return HomeCamp.make(self, pid, b)


## Process modifiers the player's state adds to what they craft now
## (fatigue, cold hands, thirst, hunger). Empty when they are fine.
func craft_mods(pid: int) -> Array:
	var m := Survival.craft_mult(vitals(pid))
	return [] if m >= 0.999 else [m]


## "Exhausted, mild hypothermia": the states that hold the player back now.
func body_summary(pid: int) -> String:
	return PlayerSurvival.body_summary(self, pid)


## Debug (F6): fill every meter and warm the player up.
func debug_refill(pid: int) -> void:
	PlayerSurvival.debug_refill(self, pid)


## Only the queued land and its entities advance during solo character creation.
func step_background_land() -> Array:
	# New land shares the frame's background budget (FrameBudget); land a
	# player is about to reach gets more, so it is done before they get there.
	var pts_now: Array = []
	for pid in players:
		pts_now.append(players[pid]["pos"])
		if _region_ahead.has(pid):
			pts_now.append(_region_ahead[pid])   # land a fast player is heading for is urgent sooner
	var here: Array = []
	for pid in players:
		here.append(players[pid]["pos"])
	for at in Arrivals.points(self):   # a held joined player's land is pressing too (Arrivals)
		pts_now.append(at)
		here.append(at)
	FrameBudget.set_urgent(world.pending_region_m(pts_now) <= world.keep_m + ENSURE_AHEAD_M + URGENT_AHEAD_M,
		world.pending_region_m(here) <= ENSURE_NOW_M + PRESSING_AHEAD_M)
	var tb := Time.get_ticks_usec()
	world.step_regions(float(FrameBudget.take_region(int(REGION_BUDGET_MS * 1000.0))) / 1000.0)
	FrameBudget.spend(tb)
	tb = Time.get_ticks_usec()
	GeneratedEntities.join_some(world, entities, FrameBudget.take(GeneratedEntities.JOIN_BUDGET_US))   # a background region's entities, a few each frame
	FrameBudget.spend(tb)
	return pts_now
