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
## Granular slumping (Settling): cells to check in the next wave.
var _settle_next := {}     # Vector3i -> true
var flow := {}             # Vector3i block -> game hour water flows into it (WaterFlow)
var dams := {}         # dam id -> pool record (Dams)
var dam_checks := {}   # block column Vector2i -> game hour its water is looked at for a new dam (Dams)
var dam_next := 1
var floated_until := -1.0  # game hour floating items were last stepped (FloatingItems)
var _settle_accum := 0.0
var _cure_accum := 0.0
var _unload_accum := 0.0
const UNLOAD_INTERVAL := 5.0   # seconds between drops of far untouched terrain
const CURE_CELLS_PER_FRAME := 3   # active-area cells the spread curing pass steps a frame
const TRAIL_CELLS_PER_FRAME := 1  # new active-area cells game trails are laid on a frame
const ENSURE_AHEAD_M := 128.0    # regions within keep_m + this are made at once (VoxelWorld.ensure_regions_near)
const REGION_AHEAD_M := 320.0    # regions within keep_m + this are made in the background (VoxelWorld.queue_regions_near)
const REGION_BUDGET_MS := 3.0    # frame time each frame spends making them (VoxelWorld.step_regions)
var cured_until := -1.0    # game hour that curing has been applied up to
## ActiveArea: 64 m cell (Vector2i) -> `cure_total` when the curing pass last
## stepped it; `cure_total` is the game hours all curing passes have covered.
var cell_cured := {}
var cure_total := 0.0
var survived_until := -1.0  # game hour that survival meters have been stepped to
## Warmth hooks: name -> Callable(pid: int) -> float, degrees C added to the
## air the player feels. Fire (M4) and shelter (M5) register here.
var warmth_sources := {}
var debug_warmth_c := 0.0   # F6 stand-in for fire and shelter
var survival_frozen := false   # F6 / tests: meters don't change
## Animals (M4.1): spawn and move them each frame (tests turn this off).
var wildlife := true
## Fire spread (FireSpread; tests turn it off except where a test asks).
var fire_spread := true
var _animal_accum := 0.0
## Milliseconds source for swing-rate validation (tests replace it).
var now_ms: Callable = func() -> int: return Time.get_ticks_msec()


func setup(w: VoxelWorld, e: EntityManager, c: GameClock) -> void:
	world = w
	entities = e
	clock = c
	world.log_edits = true
	warmth_sources["fire"] = func(pid: int) -> float: return Fires.warmth_for(self, pid)
	warmth_sources["shelter"] = func(pid: int) -> float: return Shelters.warmth_for(self, pid)
	world.on_filled = func(cc: Vector2i) -> void: Trails.restamp(self, cc)
	warmth_sources["wind"] = func(pid: int) -> float: return Weather.wind_chill_for(self, pid)


func add_player(id: int, pos: Vector3) -> void:
	if not players.has(id):
		players[id] = {"pos": pos, "inv": Inventory.create(), "last_swing": -100000, "spawn": pos,
			"vitals": Survival.new_vitals(), "active_until": -1.0, "deaths": 0}
	else:
		players[id]["pos"] = pos
	players[id]["move_m"] = 0.0
	players[id]["last_sip"] = -100000


func update_player_position(id: int, pos: Vector3) -> void:
	var d := (players[id]["pos"] as Vector3).distance_to(pos)
	if d < 3.0:   # larger jumps are teleports (respawn, load), not walking
		players[id]["move_m"] = float(players[id].get("move_m", 0.0)) + d
		Trails.step(self, "player", players[id]["pos"], pos)
	Haulers.follow(self, id, players[id]["pos"], pos)
	players[id]["pos"] = pos


## Which way the player faces (radians about +Y, the camera yaw), for the
## position arrow on maps.
func update_player_facing(id: int, yaw: float) -> void:
	if players.has(id):
		players[id]["yaw"] = yaw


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
	return Inventory.weight(inventory(pid))


## Weight at which the player is as slow as they get. Not a limit: slots and
## stack sizes decide how much fits.
func heavy_kg() -> float:
	return float(GameData.carry_cfg()["heavy_kg"])


## Movement speed multiplier from carried weight (1 = unhindered).
func load_speed_factor(pid: int) -> float:
	var c := GameData.carry_cfg()
	var w := carry_kg(pid)
	var lo := float(c["comfortable_kg"])
	var hi := float(c["heavy_kg"])
	if w <= lo:
		return 1.0
	return lerpf(1.0, float(c["slowest_speed"]), clampf((w - lo) / maxf(hi - lo, 0.001), 0.0, 1.0))


## Movement speed multiplier: carried weight times the body's state times
## worn clothing (Clothing.mobility) times the ground underfoot (trails and
## tall grass, Trails.ground_speed).
func speed_factor(pid: int) -> float:
	return load_speed_factor(pid) * Survival.speed_mult(vitals(pid)) * Clothing.mobility(Inventory.worn_stacks(inventory(pid))) \
		* Trails.ground_speed(self, players[pid]["pos"]) * Haulers.speed_mult(self, pid) \
		* (Snow.walk_mult(world, players[pid]["pos"], clock.hours) if clock != null else 1.0)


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


## A gesture other players see (co-op emotes, Emotes; asked for by Block):
## wave, come here, yes, no... Changes nothing in the world.
func request_emote(pid: int, emote: String) -> Dictionary:
	return Emotes.request(self, pid, emote)


## Choose the body shown on the equipment screen (and to others in co-op).
func request_set_body(pid: int, body: String) -> Dictionary:
	if not players.has(pid) or not body in PlayerModel.BODIES:
		return _fail(pid, "Unknown body.")
	players[pid]["body"] = body
	inventory_changed.emit(pid)
	return {"ok": true, "action": "body"}


func can_sprint_load(pid: int) -> bool:
	return carry_kg(pid) <= float(GameData.carry_cfg()["no_sprint_above_kg"])


func can_sprint(pid: int) -> bool:
	return can_sprint_load(pid) and Survival.can_sprint(vitals(pid))


## Add a stack (as much as fits in free slots and stacks).
## Returns how many units were taken.
func give_stack(pid: int, st: Dictionary) -> int:
	var n := Inventory.add(inventory(pid), st)
	if n > 0:
		inventory_changed.emit(pid)
	return n


## Convenience: give n of an item made from its default materials.
func give(pid: int, item: String, n: int) -> int:
	if n <= 0 or not GameData.has_item(item):
		return 0
	return give_stack(pid, Quality.make_stack(item, n))


## Remove n of an item from anywhere in the inventory. False if not enough.
func take(pid: int, item: String, n: int) -> bool:
	if count_item(pid, item) < n:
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


## [tool_id, quality] of what the player works with: the selected hotbar item
## if it is a tool, otherwise bare hands.
func held_tool(pid: int) -> Array:
	var st = Inventory.held(inventory(pid))
	if st != null and ToolDefs.is_tool_item(st["item"]):
		return [st["item"], float(st["q"])]
	return [ToolDefs.HAND, -1.0]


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
	e["pos"] = pos
	return entities.add(e, true)


## The stack data of a dropped-item entity.
static func entity_stack(e: Dictionary) -> Dictionary:
	var st := {}
	for k in e:
		if not k in ["type", "pos", "id"]:
			st[k] = e[k]
	st["count"] = int(st.get("count", 1))
	st["q"] = float(st.get("q", -1.0))
	if not st.has("state"):
		st["state"] = {}
	return st


func _fail(pid: int, text: String) -> Dictionary:
	if text != "":
		feedback.emit(pid, text)
	return {"ok": false, "reason": text}


func _eye(pid: int) -> Vector3:
	return (players[pid]["pos"] as Vector3) + Vector3(0, EYE_HEIGHT, 0)


func _in_reach(pid: int, point: Vector3) -> bool:
	return _eye(pid).distance_to(point) <= ToolDefs.REACH + 0.75


## Swing-rate check: the client paces swings, the authority refuses ones
## that arrive faster than the tool allows.
func _rate_ok(pid: int, swing_seconds: float) -> bool:
	var now: int = now_ms.call()
	var last: int = players[pid]["last_swing"]
	# Co-op clients get more slack ("rate_slack"): their swings arrive with network jitter.
	if now - last < int(swing_seconds * 1000.0 * float(players[pid].get("rate_slack", 0.9))):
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
	var ht := [ToolDefs.HAND, -1.0] if hand else held_tool(pid)
	var tool_id: String = ht[0]
	if target.get("kind", "") == "entity":
		var e := entities.get_entity(target["id"])
		match e.get("type", ""):
			"tree", "log":
				if Gathering.can_strip(tool_id) and (e["species"] == "birch" or Resin.scrapes(e)):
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
				return Gathering.dig_plant_seconds(tool_id, ht[1], e) if Gathering.plant_dug(e) and Gathering.can_dig_plant(tool_id, e) else 0.0
			"mortar":
				return Mortars.SWING_S if Mortars.is_pestle(tool_id) and Mortars.loaded(e) > 0 else 0.0
			"animal":
				return Hunting.swing_seconds(tool_id, ht[1])
			"carcass":
				return Butchery.swing_seconds(tool_id, ht[1]) if Butchery.can_butcher(tool_id) else 0.0
			"item":
				var act := Firewood.action_for(tool_id, e.get("item", ""))
				return Firewood.swing_seconds(tool_id, act, ht[1]) if act != "" else 0.0
		return 0.0
	if target.get("kind", "") == "voxel":
		var mc: Vector3i = target["micro"]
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
			var b := block_of(mc)
			if ToolDefs.can_cut(tool_id, world.get_block(b.x, b.y, b.z)):
				return float(work.get(work_key("cut", b), 0)) / ToolDefs.cut_swings(tool_id, world.get_block(b.x, b.y, b.z))
			var m := world.get_micro(mc.x, mc.y, mc.z)
			return float(work.get(work_key("cell", mc), 0.0)) / VoxelDefs.toughness(m) if VoxelDefs.solid(m) else 0.0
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
				"plant":
					return float(e.get("dig_work", 0)) / Gathering.dig_plant_swings(e, tool_id) if Gathering.plant_dug(e) and Gathering.can_dig_plant(tool_id, e) else 0.0
				"item":
					var act := Firewood.action_for(tool_id, e.get("item", ""))
					return float(e.get("split_work", 0)) / Firewood.swings_needed(tool_id, act) if act != "" else 0.0
				"carcass":
					return float(e["work"]) / Butchery.swings_needed(e, tool_id) if Butchery.can_butcher(tool_id) else 0.0
	return 0.0


# --------------------------------------------------------------------------
# Swing (primary action)
# --------------------------------------------------------------------------

func request_swing(pid: int, target: Dictionary) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var ht := held_tool(pid)
	match target.get("kind", ""):
		"entity":
			var busy := Hands.swing_reason(self, pid, ht[0], entities.get_entity(int(target["id"])))
			if busy != "":
				return _fail(pid, busy)
			return _swing_entity(pid, ht[0], ht[1], int(target["id"]))
		"voxel":
			var busy_v := Hands.busy_reason(self, pid, ht[0])
			if busy_v != "":
				return _fail(pid, busy_v)
			var mc: Vector3i = target["micro"]
			if world.is_shape_state(world.get_micro(mc.x, mc.y, mc.z)):
				return Shapes.take_down(self, pid, mc)
			return Digging.swing_voxel(self, pid, ht[0], ht[1], mc)
	return _fail(pid, "")


## Throw the held throwing stick or spear along `dir` (right click with
## nothing in reach; Hunting).
func request_throw(pid: int, dir: Vector3) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Hunting.throw(self, pid, dir)


## Collect a loose cell by hand, whatever is selected (hold E).
func request_scoop(pid: int, target: Dictionary) -> Dictionary:
	if not players.has(pid) or target.get("kind", "") != "voxel" or _asleep(pid):
		return _fail(pid, "")
	var mc: Vector3i = target["micro"]
	if not VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
		return _fail(pid, "")
	return Digging.swing_voxel(self, pid, ToolDefs.HAND, -1.0, mc)

## The tool in the selected slot loses durability for a swing that did work;
## at 0 it breaks and the slot empties.
func _wear_held(pid: int, tool_id: String, m: int, res: Dictionary) -> void:
	if tool_id == ToolDefs.HAND or not res.get("ok", false):
		return
	var inv := inventory(pid)
	var st = Inventory.held(inv)
	if st == null or st["item"] != tool_id:
		return
	if Durability.wear(st, Durability.wear_cost(tool_id, m)):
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
	Husbandry.step_carried(self)
	SapTaps.ferment_all(self)
	Weirs.step(self)
	PlantSpread.step(self)
	Trails.fade(self, Trails.FADE_SEED_CELLS if spread else -1)
	cured_until = clock.hours


func tick(delta: float) -> void:
	if clock != null:
		Ice.refresh(world, clock.hours)
	if wildlife:
		_animal_accum += delta
		if _animal_accum >= float(Animals.cfg("spawn")["check_s"]):
			_animal_accum = 0.0
			Animals.keep_population(self)
		Animals.step_all(self, delta)
	_cure_accum += delta
	if _cure_accum >= Gathering.CURE_INTERVAL:
		_cure_accum = 0.0
		_cure_pass(true)
	Gathering.cure_some(self, CURE_CELLS_PER_FRAME)
	Trails.seed_some(self, TRAIL_CELLS_PER_FRAME, true)
	survive_now()
	_unload_accum += delta
	if _unload_accum >= UNLOAD_INTERVAL:
		_unload_accum = 0.0
		var pts: Array = []
		for pid in players:
			pts.append(players[pid]["pos"])
		world.unload_far(pts)
		# Regions on demand (world generation phase 2): make the regions
		# players are heading into before they get there.
		world.ensure_regions_near(pts, world.keep_m + ENSURE_AHEAD_M)
		# Faster region building (Block): further out, regions are made a
		# little each frame in the background, well before that.
		world.queue_regions_near(pts, world.keep_m + REGION_AHEAD_M)
	world.step_regions(REGION_BUDGET_MS)
	WaterFlow.step(self)
	Dams.step(self)
	Mining.step(self)   # roofs that were warned come down (Block, question 600)
	FloatingItems.step_all(self)
	Maps.step_live(self)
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


func _swing_entity(pid: int, tool_id: String, q: float, id: int) -> Dictionary:
	var e := entities.get_entity(id)
	if e.is_empty():
		return _fail(pid, "")
	var near_pt := TreeLogic.log_closest(e, _eye(pid)) if e["type"] == "log" else _closest_on(pid, EntityManager.aabb_of(e))
	if not _in_reach(pid, near_pt):
		return _fail(pid, "Too far away.")
	if e["type"] == "workpiece":
		return Workpieces.swing(self, pid, id)
	if e["type"] == "fire":
		return Fires.drill(self, pid, id, e, tool_id, q)
	if e["type"] == "vessel":
		if HotStones.can_tong(tool_id):
			return HotStones.tongs_vessel(self, pid, id, e, tool_id, q)
		return _fail(pid, "Move hot stones into the tub with tongs.")
	if e["type"] == "mortar":
		return Mortars.grind(self, pid, id, e, tool_id, q)
	if e["type"] == "animal":
		return Hunting.strike(self, pid, id, e, tool_id, q)
	if e["type"] == "carcass":
		return Butchery.swing(self, pid, id, e, tool_id, q)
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
	match target.get("kind", ""):
		"entity":
			var e := entities.get_entity(int(target["id"]))
			if e.is_empty():
				return _fail(pid, "")
			if not _in_reach(pid, _closest_on(pid, EntityManager.aabb_of(e))):
				return _fail(pid, "Too far away.")
			match e["type"]:
				"item":
					return _pickup(pid, int(target["id"]), e)
				"plant":
					return Gathering.gather_plant(self, pid, int(target["id"]), e)
				"workpiece":
					return {"ok": true, "action": "workpiece", "id": int(target["id"])}
				"fire":
					return Fires.interact(self, pid, int(target["id"]), e)
				Sluices.TYPE:
					return Sluices.interact(self, pid, int(target["id"]), e)
				"woodpile":
					var clamp := Charcoal.interact(self, pid, int(target["id"]), e)
					if not clamp.is_empty():
						return clamp
					return Woodpiles.interact(self, pid, int(target["id"]), e)
				"vessel":
					return HotStones.interact(self, pid, int(target["id"]), e)
				"rack":
					return DryingRacks.interact(self, pid, int(target["id"]), e)
				"storage":
					return Storage.open(self, pid, int(target["id"]), e)
				"mortar":
					return Mortars.interact(self, pid, int(target["id"]), e)
				Compost.TYPE:
					return Compost.interact(self, pid, int(target["id"]), e)
				"trap":
					return Traps.interact(self, pid, int(target["id"]), e)
				"animal":
					return Husbandry.interact(self, pid, int(target["id"]), e)
				"beehive":
					return Bees.interact(self, pid, int(target["id"]), e)
				Lights.PLACED:
					return Lights.take(self, pid, int(target["id"]), e)
			var tapped := SapTaps.interact(self, pid, int(target["id"]), e)
			if not tapped.is_empty():
				return tapped
			if Bees.has_hive(e):
				return Bees.gather(self, pid, int(target["id"]), e)
			if Embers.fungus_left(e) > 0:
				return Embers.gather(self, pid, int(target["id"]), e)
			if WildFoods.grubs_left(e) > 0:
				return WildFoods.gather_grubs(self, pid, int(target["id"]), e)
			feedback.emit(pid, (TreeLogic.describe(e) + "  " + SapTaps.describe(self, e)).strip_edges())
			return {"ok": true, "action": "inspect"}
		"voxel":
			var mc: Vector3i = target["micro"]
			var b := block_of(mc)
			if Doors.is_openable(world.get_block(b.x, b.y, b.z)):
				return Doors.toggle(self, pid, b)
			if Farming.is_tilled(world.get_block(b.x, b.y, b.z)):
				feedback.emit(pid, "Tilled soil. %s" % Farming.reading(self, b))
				return {"ok": true, "action": "inspect"}
			var grass := TallGrass.at_block(self, b)
			var litter := LeafLitter.under_trees(self, b) and _in_reach(pid, micro_center(mc))
			if grass >= 0.0 and _in_reach(pid, micro_center(mc)) and (TallGrass.yield_at(grass) > 0 or not litter):
				return TallGrass.gather(self, pid, b)
			if litter:
				return LeafLitter.gather(self, pid, b)
			var m := world.get_micro(mc.x, mc.y, mc.z)
			var left := 0
			for v in world.get_cells(b.x, b.y, b.z):
				if VoxelDefs.solid(v):
					left += 1
			var extra := ""
			if work.has(work_key("cell", mc)):
				extra += "  Cell %.0f%% worked." % (100.0 * float(work[work_key("cell", mc)]) / Mining.toughness(self, mc, m))
			extra += Mining.note(self, mc)
			if work.has(work_key("cut", b)):
				extra += "  Spade cut in progress."
			feedback.emit(pid, "%s. Block has %d/8 cells.%s" % [VoxelDefs.material_name(m), left, extra])
			return {"ok": true, "action": "inspect"}
	return _fail(pid, "")


## Place one unit from inventory slot `addr` ("" = the selected hotbar slot)
## at the aimed face.
func request_place(pid: int, addr: String, target: Dictionary) -> Dictionary:
	if addr == "":
		addr = Inventory.selected_addr(inventory(pid))
	var st = Inventory.get_slot(inventory(pid), addr)
	if st == null:
		return _fail(pid, "Nothing selected to place.")
	var item: String = st["item"]
	if item == "honeycomb" and Bees.wants_mead(self, pid, target):
		return Bees.start_mead(self, pid, addr)
	if Clothing.wants_treat(inventory(pid), item, target):
		return Clothing.treat(self, pid, addr)
	if Sealing.is_pitch(item) and Sealing.wants(self, pid, target):
		return Sealing.seal(self, pid, addr, target)
	if Roofs.wants(self, pid, item, target):
		return Roofs.lay(self, pid, addr, item, target)
	if Hollowing.wants(self, item, target):
		return Hollowing.use(self, pid, addr, target)
	if Haulers.wants_lash(self, pid, item, target):
		return Haulers.lash(self, pid, addr, target)
	if Smokehouses.wants_hang(self, item, target):
		return Smokehouses.hang(self, pid, addr, target)
	if FireSpread.wants_torch(self, st, target):
		return FireSpread.torch(self, pid, addr, target)   # a lit torch sets it alight (Kyle, question 521)
	if Lights.wants(self, item, target):
		return Lights.use(self, pid, addr, target)
	if Farming.wants(self, item, target):
		return Farming.use(self, pid, addr, target)
	if Paint.wants(self, item, target):
		return Paint.apply(self, pid, addr, target)
	if Paint.wants_tint(self, item, target):
		return Paint.tint(self, pid, addr, target)
	if Paint.wants_mix(self, pid, item, target):
		return Paint.mix(self, pid, addr, target)
	if Paint.wants_scrape(self, item, target):
		return Paint.scrape(self, pid, target)
	if Weirs.wants_mend(self, item, target):
		return Weirs.mend(self, pid, addr, target)
	if SapTaps.wants(self, item, target):
		return SapTaps.use(self, pid, addr, target)
	if Pottery.wants_burnish(self, item, target):
		return Pottery.burnish(self, pid, int(target["id"]), entities.get_entity(int(target["id"])))
	if Pottery.wants_close(self, pid, item, target):
		return Pottery.close_jar(self, pid, addr, target)
	if FoodLiquids.wants_lamp(self, st, target):
		return FoodLiquids.fill_lamp(self, pid, int(target["id"]), entities.get_entity(int(target["id"])), addr)
	if target.get("kind", "") == "entity":
		var fe := entities.get_entity(int(target["id"]))
		if Husbandry.wants_milk(self, item, target):
			return Husbandry.milk(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == Compost.TYPE:
			return Compost.add(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "fire":
			if FireSpread.wants_douse(fe, st):
				return FireSpread.douse(self, pid, fe, addr)
			if Embers.is_amadou(item):
				return Embers.catch_ember(self, pid, int(target["id"]), fe, addr)
			if Embers.is_ember(item):
				return Embers.light(self, pid, int(target["id"]), fe, addr)
			if SapTaps.wants_pour(fe, st):
				return SapTaps.pour_into_pot(self, pid, int(target["id"]), fe, addr)
			if FoodLiquids.wants_melt(self, pid, item, fe):
				return FoodLiquids.melt(self, pid, int(target["id"]), fe, addr)
			return Fires.add(self, pid, int(target["id"]), fe, addr)
		if Embers.is_ember(item) and Bees.is_home(fe):
			return Bees.smoke(self, pid, int(target["id"]), fe)
		if fe.get("type", "") == Sluices.TYPE:
			return Sluices.add(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "woodpile":
			if Charcoal.wants(item, fe):
				return Charcoal.use(self, pid, int(target["id"]), fe, addr)
			return Woodpiles.add(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "vessel":
			if WaterContainers.holds_water(item):
				return Liquids.use_on_vessel(self, pid, int(target["id"]), fe, addr, bool(target.get("lay", false)))
			return HotStones.add_food(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "rack":
			return DryingRacks.add(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "storage":
			return Storage.put(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "mortar":
			return Mortars.add(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "trap" and Traps.is_lure(item):
			return Traps.lure(self, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "beehive" and item == "beeswax":
			return Bees.bait(self, pid, int(target["id"]), fe, addr)
		if Husbandry.wants_feed(self, item, target):
			return Husbandry.feed(self, pid, int(target["id"]), fe, addr)
	if Husbandry.is_live_item(item):
		return Husbandry.let_out(self, pid, addr, target)
	if Traps.is_trap_item(item):
		return Traps.set_trap(self, pid, addr, target)
	if Storage.wants_pit(self, pid, item, target):
		return Storage.line_pit(self, pid, addr, target)
	if Mortars.is_mortar_item(item):
		return Mortars.set_down(self, pid, addr, target)
	if Compost.is_bin_item(item):
		return Compost.set_down(self, pid, addr, target)
	if Bees.is_hive_item(item):
		return Bees.set_down(self, pid, addr, target)
	if Embers.is_ember(item):
		return Embers.not_here(self, pid, addr)
	if DryingRacks.is_rack_item(item):
		return DryingRacks.set_up(self, pid, addr, target)
	if Storage.is_placeable(item):
		return Storage.set_down(self, pid, addr, target)
	if HotStones.is_pit_liner(item):
		return HotStones.set_down(self, pid, addr, target)
	if Panning.wants(item, target):
		return Panning.use(self, pid, addr, target)
	if Sluices.is_sluice_item(item):
		return Sluices.set_in_stream(self, pid, addr, target)
	if Mining.wants_quench(self, st, target):
		return Mining.quench(self, pid, addr, target)   # water on fire-set rock (Block, question 602)
	if WaterContainers.holds_water(item):
		if bool(target.get("lay", false)) and target.get("kind", "") != "water":
			return Liquids.pour_out(self, pid, addr)   # Shift+right-click: pour it out
		if target.get("kind", "") == "water":
			if HotStones.is_vessel_item(item) and WaterContainers.water_l(st) >= WaterContainers.capacity(item) - 0.001:
				return HotStones.set_in_stream(self, pid, addr, target)
			return WaterContainers.fill(self, pid, addr, target)
		if HotStones.is_vessel_item(item) and target.get("kind", "") == "voxel":
			return HotStones.set_down(self, pid, addr, target)
		return WaterContainers.drink(self, pid, addr)
	if Woodpiles.starts_pile(item):
		return Woodpiles.lay_new(self, pid, addr, target)
	if Fires.is_tinder(item):
		return Fires.lay_new(self, pid, addr, target)
	if Survival.is_food(item) or (Remedies.is_remedy(item) and Remedies.wants(vitals(pid), item)):
		return request_eat(pid, addr)
	if Workpieces.wants(item, target):
		return Workpieces.place(self, pid, addr, target)
	if Shapes.is_shape_item(item):
		return Shapes.place(self, pid, addr, item, target)
	if target.get("kind", "") != "voxel":
		return _fail(pid, "Aim at the ground or a block face.")
	if ItemDefs.places_block(item) >= 0:
		return Digging.place_block(self, pid, addr, item, target)
	if ItemDefs.places_cell(item) >= 0:
		return Digging.place_cell(self, pid, addr, item, target)
	return _fail(pid, "%s can't be placed." % ItemDefs.item_name(item))


## Drop `count` units (-1 = all) from a slot onto the ground at `at`.
## A dropped basket keeps its contents.
func request_drop(pid: int, addr: String, count: int, at: Vector3) -> Dictionary:
	var st = Inventory.get_slot(inventory(pid), addr)
	if st == null:
		return _fail(pid, "Nothing to drop.")
	if (players[pid]["pos"] as Vector3).distance_to(at) > 3.0:
		return _fail(pid, "Too far away.")
	var piece := Inventory.remove(inventory(pid), addr, int(st["count"]) if count < 0 else count)
	inventory_changed.emit(pid)
	var y := world.ground_height_at(at.x, at.z, at.y + 1.0)
	var id := _spawn_item(piece, Vector3(at.x, y, at.z))
	return {"ok": true, "action": "drop", "id": id, "count": int(piece["count"])}


## Pick up a dropped item: as much as fits; the rest stays on the ground.
func _pickup(pid: int, id: int, e: Dictionary) -> Dictionary:
	var st := entity_stack(e)
	var n := give_stack(pid, st)
	if n <= 0:
		var why := _room_for(pid, st["item"])
		return _fail(pid, why if why != "" else "Can't pick that up.")
	Journal.found(self, pid, str(st["item"]))
	if n >= int(st["count"]):
		entities.remove(id)
		return {"ok": true, "action": "pickup", "count": n}
	e["count"] = int(st["count"]) - n
	entities.changed(id)
	feedback.emit(pid, "Picked up %d; the rest doesn't fit." % n)
	return {"ok": true, "action": "pickup", "count": n, "partial": true}


# --------------------------------------------------------------------------
# Inventory requests
# --------------------------------------------------------------------------

## Move units between slots (merge, move into an empty slot, or swap).
func request_move(pid: int, from: String, to: String, count := -1) -> Dictionary:
	var why := Inventory.move(Storage.view(self, pid), from, to, count)
	if why != "":
		return _fail(pid, why)
	Storage.touched(self, pid, from, to)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "move"}


## Keys 1-6 / mouse wheel: choose the hotbar slot you hold.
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
	return Hands.swap(self, pid)


## X: draw the next tool hanging on the belt into your hand (Belt; Block, Q42).
func request_quick_draw(pid: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var why := Belt.quick_draw(inventory(pid))
	if why != "":
		return _fail(pid, why)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "draw"}


## Hold R: one stroke of marking the map in hand (Maps).
func request_map_stroke(pid: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Maps.stroke(self, pid)


## One stroke of touching up the worn map in hand (hold Shift+R; Maps).
func request_map_touch(pid: int) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	return Maps.touch_stroke(self, pid)


## Turn the map in slot `addr` forward (+1) or back (-1) a page.
func request_map_page(pid: int, addr: String, delta: int) -> Dictionary:
	return Maps.turn_page(self, pid, addr, delta)


## Name the page the map in slot `addr` is open at ("" clears it).
func request_map_name(pid: int, addr: String, text: String) -> Dictionary:
	return Maps.name_page(self, pid, addr, text)


## Shift-click: send a stack between the hotbar and the basket.
func request_quick_move(pid: int, addr: String) -> Dictionary:
	var v := Storage.view(self, pid)
	var why := Inventory.quick_move(v, addr)
	if why != "":
		return _fail(pid, why)
	Storage.touched(self, pid, addr, "store:0" if v.has("store") else addr)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "move"}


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
	return Haulers.toggle(self, pid)


## Cut the log lashed onto the open travois or sledge loose beside it
## (Haulers; Kyle, question 402).
func request_cut_loose(pid: int) -> Dictionary:
	return Haulers.cut_loose(self, pid)


## Pick the open storage back up (with its contents if it is small enough).
func request_store_take_up(pid: int) -> Dictionary:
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


## Pattern workpiece: strike/carve away grid cell `cell` with the held tool.
func request_craft_strike(pid: int, id: int, cell: int) -> Dictionary:
	return Workpieces.strike(self, pid, id, cell)


## Weaving: pass the weft over (true) or under (false) one crossing.
func request_craft_weave(pid: int, id: int, cell: int, over: bool) -> Dictionary:
	return Workpieces.weave(self, pid, id, cell, over)


## Take an untouched workpiece back, or abandon a started one.
func request_craft_take_back(pid: int, id: int) -> Dictionary:
	return Workpieces.take_back(self, pid, id)


## Debug only (F6 spawn panel): add a ready-made stack; whatever doesn't fit
## is dropped at the player's feet.
func debug_give_stack(pid: int, st: Dictionary) -> int:
	var n := Inventory.add(inventory(pid), st)
	if n < int(st["count"]):
		var rest := st.duplicate(true)
		rest["count"] = int(st["count"]) - n
		var p: Vector3 = players[pid]["pos"]
		_spawn_item(rest, Vector3(p.x, world.ground_height_at(p.x, p.z, p.y + 1.0), p.z))
	inventory_changed.emit(pid)
	return n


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


func to_save() -> Dictionary:
	settle_all()
	return {"players": players.duplicate(true), "work": work.duplicate(), "cured_until": cured_until,
		"survived_until": survived_until, "grass": TallGrass.to_save(grass), "trails": Trails.to_save(trails), "flow": WaterFlow.to_save(flow), "dams": Dams.to_save(dams), "dam_next": dam_next,
		"floated_until": floated_until, "away": away.duplicate(true), "beams": beams.duplicate(true),
		"cell_cured": cell_cured.duplicate(), "cure_total": cure_total}


func from_save(d: Dictionary) -> void:
	players = (d["players"] as Dictionary).duplicate(true)
	work = (d["work"] as Dictionary).duplicate()
	cured_until = float(d.get("cured_until", -1.0))
	survived_until = float(d.get("survived_until", -1.0))
	grass = TallGrass.from_save(d.get("grass"))
	trails = Trails.from_save(d.get("trails"))
	flow = WaterFlow.from_save(d.get("flow"))
	Dams.from_save(self, d.get("dams"))
	dam_next = maxi(dam_next, int(d.get("dam_next", 1)))
	floated_until = float(d.get("floated_until", -1.0))
	away = (d.get("away", {}) as Dictionary).duplicate(true)
	beams = (d.get("beams", {}) as Dictionary).duplicate(true)
	cell_cured = (d.get("cell_cured", {}) as Dictionary).duplicate()
	cure_total = float(d.get("cure_total", 0.0))
	world.take_edits()
	_settle_next = {}
	for pid in players:
		players[pid]["last_swing"] = -100000
		players[pid]["last_sip"] = -100000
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
	if players.has(pid):
		lat = Climate.latitude_at(world, players[pid]["pos"])
	return Survival.air_c(clock.hours, lat)


## Air plus warmth sources: what the player's body feels now.
func felt_c(pid: int) -> float:
	return air_c(pid) + warmth_c(pid)


## How deep the water is where the player stands, in metres (0 = dry).
func water_depth(pid: int) -> float:
	return PlayerSurvival.water_depth(self, pid)


## Step every player's meters, and every fire, up to the clock's time, in
## fixed game-minute steps (deterministic). Called every frame by tick().
func survive_now() -> void:
	PlayerSurvival.step_all(self)


## While every player sleeps, time runs faster.
func _update_time_scale() -> void:
	PlayerSurvival.update_time_scale(self)


## Death: everything carried stays where the player fell; they start again
## at their spawn point with fresh meters.
func _die(pid: int, cause: String) -> void:
	PlayerSurvival.die(self, pid, cause)


## Drink a sip from the water cell `mc` (aimed at with E).
func request_drink(pid: int, mc: Vector3i) -> Dictionary:
	return PlayerSurvival.drink(self, pid, mc)


## Eat one portion of the food in slot `addr` ("" = the selected hotbar slot).
func request_eat(pid: int, addr: String) -> Dictionary:
	return PlayerSurvival.eat(self, pid, addr)


## Lie down and sleep where you are (Z). Time runs faster once every player
## is asleep. You wake when rested, when too cold, or on request_wake.
func request_sleep(pid: int) -> Dictionary:
	return PlayerSurvival.sleep(self, pid)


func request_wake(pid: int) -> Dictionary:
	return PlayerSurvival.wake(self, pid)


## Process modifiers the player's state adds to what they craft now
## (fatigue, cold hands, thirst, hunger). Empty when they are fine.
func craft_mods(pid: int) -> Array:
	var m := Survival.craft_mult(vitals(pid))
	return [] if m >= 0.999 else [m]


## "Tired, mild hypothermia": the states that hold the player back now.
func body_summary(pid: int) -> String:
	return PlayerSurvival.body_summary(self, pid)


## Debug (F6): fill every meter and warm the player up.
func debug_refill(pid: int) -> void:
	PlayerSurvival.debug_refill(self, pid)
