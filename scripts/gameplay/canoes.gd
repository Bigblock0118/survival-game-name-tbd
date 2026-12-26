class_name Canoes
extends RefCounted
## Dugout canoes (Block, question 3531: paddled in deep water, carrying one
## player and a small load; first draft). Numbers live on the canoe item's
## `container.boat` block in data/items.json.
##
## - A felled log longer than a trough's longest (3 m) and up to 5 m long is
##   hollowed where it lies into a canoe (Hollowing), the same way as a trough.
## - The canoe is placed storage (entity type "storage", the `dugout_canoe`
##   item): its small grid holds the load, and on land it is a hauler
##   (Haulers), so "Hitch up" in its panel drags it to the water. It is far
##   too big to pick up.
## - Where the water under it is at least `float_m` deep it floats
##   (`rest_y`). "Get in" in its open panel seats the player in it
##   (request_board): W paddles forward, S back, A and D turn, the mouse looks
##   round, and Space gets out onto the bank (or over the side into the water
##   when there's no bank). A paddle in the selected hotbar slot paddles at
##   full speed; bare hands at `hands_mult`.
## - Like walking, swimming and climbing, paddling only moves the player:
##   their own client steps the canoe (`step`) and sends where they are; the
##   authority moves the canoe with them (`follow`, from
##   update_player_position) and keeps its heading (request_steer). Other
##   players see the rider sitting in it (PlayerRig "sit").
##
## Entity keys: "rider" (player id while someone sits in it), "yaw" (the bow's
## heading, radians about +Y, the bow along (sin yaw, 0, cos yaw)),
## "length" and "radius" (from the log), "moved_m" and "sent_yaw" (what views
## and co-op clients were last sent). On the player: "boat" (the canoe's id).

const ITEM := "dugout_canoe"
const SEND_EVERY_M := 1.0
const YAW_SEND := 0.15


static func cfg() -> Dictionary:
	return Storage.cdef(ITEM).get("boat", {})


## The most a canoe carries besides its paddler (Block, question 3566 (b): it
## scales with the log). A new canoe keeps its own ("max_load_kg", set when it
## is hollowed); one saved before that carries the item's load_kg, as before.
static func max_load_kg(e: Dictionary) -> float:
	if not e.has("max_load_kg"):
		return float(cfg().get("load_kg", 40.0))
	return float(e["max_load_kg"])


## How many slots its load grid has: its own "load_slots", or the item's for a
## canoe saved before loads scaled with the log.
static func load_slots(e: Dictionary) -> int:
	if not e.has("load_slots"):
		return int(Storage.cdef(ITEM).get("slots", 6))
	return maxi(1, int(e["load_slots"]))


static func load_slots_for_length(length: float) -> int:
	var lo := float(cfg().get("length_min_m", 3.0))
	var hi := float(cfg().get("length_max_m", 5.0))
	var share := clampf((length - lo) / maxf(0.001, hi - lo), 0.0, 1.0)
	var min_slots := int(cfg().get("load_slots_min", 6))
	var max_slots := int(cfg().get("load_slots_max", 10))
	return roundi(lerpf(float(min_slots), float(max_slots), share))


static func load_kg_for_length(length: float) -> float:
	var lo := float(cfg().get("length_min_m", 3.0))
	var hi := float(cfg().get("length_max_m", 5.0))
	var share := clampf((length - lo) / maxf(0.001, hi - lo), 0.0, 1.0)
	return lerpf(float(cfg().get("load_kg", 40.0)), float(cfg().get("length_load_kg", 60.0)), share)


static func is_canoe_item(item_id: String) -> bool:
	return Storage.cdef(item_id).has("boat")


static func is_canoe(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "storage" and e.has("item") and is_canoe_item(str((e["item"] as Dictionary).get("item", "")))


## How fast `item` (the selected hotbar item) paddles, as a share of
## paddle_mps: a paddle's own `paddle.mult`, else bare hands.
static func paddle_mult(item: String) -> float:
	var p: Dictionary = GameData.item(item).get("paddle", {}) if item != "" else {}
	if p.is_empty():
		return float(cfg().get("hands_mult", 0.35))
	return float(p.get("mult", 1.0))


static func is_paddle(item: String) -> bool:
	return item != "" and GameData.item(item).has("paddle")


## The item in the selected hotbar slot ("" for an empty hand).
static func held_item(a: GameAuthority, pid: int) -> String:
	var st = Inventory.held(a.inventory(pid))
	return str(st["item"]) if st != null else ""


## The load in it (kg), without the canoe itself.
static func load_kg(e: Dictionary) -> float:
	var kg := 0.0
	for st in Storage.contents(e):
		kg += Inventory.stack_weight(st)
	return kg


## The speed left with this load: full empty, down to loaded_mult at load_kg.
static func load_mult(e: Dictionary) -> float:
	var c := cfg()
	var share := clampf(load_kg(e) / maxf(1.0, max_load_kg(e)), 0.0, 1.0)
	return lerpf(1.0, float(c.get("loaded_mult", 0.8)), share)


## The water surface in the column at x, z, near height y (the top of the
## water found within a couple of metres of y), or -INF when there's none.
## The sea's surface stands below its blocks' top while the tide is out.
## With `waves` it is the surface as the sea's waves stand right now
## (SeaWaves; Kyle, 2026-12-23), what a paddled canoe rides; without, the
## still surface a canoe left alone is kept at (its view adds the waves).
static func surface(world: VoxelWorld, x: float, z: float, y: float, waves := false) -> float:
	var mx := floori(x * 2.0)
	var mz := floori(z * 2.0)
	var my := floori(y * 2.0)
	var found := -1000000
	for d in range(4, -9, -1):
		if world.get_micro(mx, my + d, mz) == VoxelDefs.WATER:
			found = my + d
			break
	if found == -1000000:
		return -INF
	var top := found
	while top - found < 64 and world.get_micro(mx, top + 1, mz) == VoxelDefs.WATER:
		top += 1
	var s := (top + 1) * 0.5 + Sea.surface_shift(world, x, z)
	return s + SeaWaves.height(world, x, z) if waves else s


## A canoe kept further than this below the sea's top isn't on the sea
## (metres; the biggest tide and a hull's draft fit in it).
const SEA_KEPT_M := 3.0


## How far (metres) the sea has lifted or dropped canoe `e` from where it is
## kept, with nobody in it: up and down with the tide and the waves (Kyle's
## bigger tide and waves, 2026-12-26), and down on the bed where the ebb
## leaves too little water. 0 for one that is paddled (its place already
## rides them), hitched up, on land, on a deck or in fresh water the tide
## doesn't reach. The place it is kept never changes until someone gets in
## or out (settle), so what draws, aims at or reaches for it adds this.
static func sea_lift(world: VoxelWorld, e: Dictionary) -> float:
	if world == null or e.has("rider") or e.has("hitched"):
		return 0.0
	var p: Vector3 = e["pos"]
	var top := Basins.SEA_LEVEL + 1.0
	if p.y > top + 0.25 or p.y < top - SEA_KEPT_M:
		return 0.0
	var mx := floori(p.x * 2.0)
	var mz := floori(p.z * 2.0)
	var my := floori(top * 2.0) - 1
	if world.get_micro(mx, my, mz) != VoxelDefs.WATER:
		return 0.0
	var y := top + Sea.surface_shift(world, p.x, p.z) + SeaWaves.height(world, p.x, p.z) - float(cfg().get("draft_m", 0.15))
	while (my + 1) * 0.5 > y:
		if VoxelDefs.is_solid(world.get_micro(mx, my, mz)):
			return (my + 1) * 0.5 - p.y   # aground
		my -= 1
	return y - p.y


## Where canoe `e` is right now, moved by the sea (`sea_lift`): what a hand
## reaches for. The world comes from Sea.refresh, for callers with none.
static func place_now(e: Dictionary) -> Vector3:
	var world: VoxelWorld = null
	if Engine.has_meta(SeaWaves.WORLD_META):
		world = (Engine.get_meta(SeaWaves.WORLD_META) as WeakRef).get_ref()
	return (e["pos"] as Vector3) + Vector3(0, sea_lift(world, e), 0)


## How the sea's waves move canoe `e` right now (Kyle, 2026-12-23: "make
## them rise with the waves"): `lift` metres over where it is kept
## (`sea_lift`: the tide and the waves), `pitch` and `roll` in
## radians (bow up, and the right-hand side up, looking along the bow), and
## `beam` the slope across it, which is what rolls it. All 0 away from the
## deep sea, on land or hitched up.
static func ride(world: VoxelWorld, e: Dictionary) -> Dictionary:
	var out := {"lift": 0.0, "pitch": 0.0, "roll": 0.0, "beam": 0.0}
	if e.has("hitched"):
		return out
	out["lift"] = sea_lift(world, e)
	var p: Vector3 = e["pos"]
	if SeaWaves.roughness(world, p.x, p.z) <= 0.0:
		return out
	var h := SeaWaves.height(world, p.x, p.z)
	var draft := float(cfg().get("draft_m", 0.15))
	var still := float(Basins.SEA_LEVEL + 1) + Sea.surface_shift(world, p.x, p.z)
	var off := p.y + float(out["lift"]) + draft - still - h
	if absf(off) > (1.5 if e.has("rider") else 0.01):
		return out   # not on the sea's surface (on a deck, a pile, the bed)
	var sl := SeaWaves.slope(world, p.x, p.z)
	var yaw := float(e.get("yaw", 0.0))
	var beam := sl.x * cos(yaw) - sl.y * sin(yaw)
	out["pitch"] = atan(sl.x * sin(yaw) + sl.y * cos(yaw))
	out["roll"] = atan(beam)
	out["beam"] = beam
	return out


## How hard the waves roll canoe `e` right now: "" (riding easily), "warn"
## (past roll_warn of tip_slope across it) or "tip" (past tip_slope).
static func roll_state(world: VoxelWorld, e: Dictionary) -> String:
	var c := cfg()
	var tip := float(c.get("tip_slope", 0.0))
	if tip <= 0.0:
		return ""
	var beam := absf(float(ride(world, e)["beam"]))
	if beam >= tip:
		return "tip"
	return "warn" if beam >= tip * float(c.get("roll_warn", 0.7)) else ""


## A wave from the side rolls a paddled canoe (Kyle, 2026-12-23: "if the
## waves are too big and they are sideways to them they can flip off the
## canoe"): past roll_warn of tip_slope the paddler is warned, past
## tip_slope they are thrown into the water and the canoe is left afloat.
## Bow or stern on to the waves it only pitches. True when it threw them.
static func roll_check(a: GameAuthority, pid: int, e: Dictionary) -> bool:
	var how := roll_state(a.world, e)
	if how == "":
		return false
	var hours: float = a.clock.hours if a.clock != null else 0.0
	if how == "warn":
		if hours - float(e.get("roll_warned", -1000.0)) >= float(cfg().get("warn_every_h", 0.05)):
			e["roll_warned"] = hours
			a.feedback.emit(pid, "A wave rolls the canoe hard. Turn its bow or stern into the waves, or one from the side will throw you out.")
		return false
	get_out(a, pid)
	e.erase("roll_warned")
	a.feedback.emit(pid, "A wave takes the canoe from the side and rolls you out into the sea.")
	return true


## True when a canoe floats at p: water at least float_m deep and nothing
## solid where its hull rides (a bridge deck, a dam, a bank).
static func floats_at(world: VoxelWorld, p: Vector3, y_hint: float) -> bool:
	var s := surface(world, p.x, p.z, y_hint)
	if s == -INF:
		return false
	var bed := world.ground_height_at(p.x, p.z, s)
	if s - bed < float(cfg().get("float_m", 0.3)):
		return false
	var hull := world.get_micro(floori(p.x * 2.0), floori((s + 0.1) * 2.0), floori(p.z * 2.0))
	return not VoxelDefs.is_solid(hull)


## Where a canoe at p rests: its hull bottom draft_m under the surface when
## the water is deep enough to float it, else on the ground.
static func rest_y(world: VoxelWorld, p: Vector3) -> float:
	var g := world.ground_height_at(p.x, p.z, p.y + 2.5)
	var s := surface(world, p.x, p.z, g + 0.25)
	if s != -INF and s - g >= float(cfg().get("float_m", 0.3)):
		return s - float(cfg().get("draft_m", 0.15))
	return g


## True when the canoe floats where it is.
static func afloat(world: VoxelWorld, e: Dictionary) -> bool:
	var p: Vector3 = e["pos"]
	return floats_at(world, p, p.y + 0.3)


## Lift a canoe onto the water (or set it on the ground) where it is now.
static func settle(a: GameAuthority, e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	var y := rest_y(a.world, p)
	if absf(y - p.y) > 0.001:
		e["pos"] = Vector3(p.x, y, p.z)
		a.entities.changed(int(e["id"]))


## The rider's feet over the hull bottom (just above the surface, so the
## seated player stays dry).
static func seat_m() -> float:
	return float(cfg().get("seat_m", 0.17))


## The seated player's eye height over their feet.
static func eye_m() -> float:
	return float(cfg().get("eye_m", 0.9))


## The canoe `pid` sits in, or {} (a stale "boat" on the player is cleared).
static func riding(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {}
	var id := int((a.players[pid] as Dictionary).get("boat", -1))
	if id < 0:
		return {}
	var e := a.entities.get_entity(id)
	if e.is_empty() or int(e.get("rider", -1)) != pid:
		a.players[pid].erase("boat")
		return {}
	return e


## True when someone else sits in canoe `e` (a rider who has left the game
## doesn't count).
static func taken(a: GameAuthority, e: Dictionary, pid: int) -> bool:
	if not e.has("rider") or int(e["rider"]) == pid:
		return false
	var other := int(e["rider"])
	if riding(a, other).is_empty():
		e.erase("rider")
		e.erase("moved_m")
		a.entities.changed(int(e["id"]))   # tell clients the seat is free
		return false
	return true


## Why `pid` can't sit in canoe `e` now ("" when they can).
static func board_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	if e.is_empty() or not is_canoe(e):
		return "Open a dugout canoe first (E on it), then get in."
	if taken(a, e, pid):
		return "Someone is already sitting in it: it carries one."
	if e.has("hitched"):
		return "Unhitch it first."
	if a.players[pid].has("hauling"):
		return "Unhitch the hauler before you get in."
	if Climbing.is_climbing(a, pid):
		return "Let go of the ladder first."
	if not a._in_reach(pid, place_now(e)):
		return "Too far away."
	if not afloat(a.world, e):
		return "Drag it into the water first: it floats where the water is at least %s deep (Hitch up in its panel)." % Units.length(float(cfg().get("float_m", 0.3)))
	if load_kg(e) > max_load_kg(e) + 0.001:
		return "It sits too low with all that in it: it carries one person and %s. Take some out first." % Units.mass(max_load_kg(e))
	return ""


## "Get in" in the open canoe's panel, or "Get out" while sitting in one.
static func board(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	if not on:
		return get_out(a, pid)
	var e := Storage.open_entity(a, pid)
	if not riding(a, pid).is_empty():
		return get_out(a, pid)
	var why := board_refusal(a, pid, e)
	if why != "":
		return a._fail(pid, why)
	var id := int(e["id"])
	e["rider"] = pid
	e["moved_m"] = 0.0
	settle(a, e)
	a.players[pid]["boat"] = id
	Storage.close(a, pid)
	a.entities.changed(id)
	var how := "W and S paddle, A and D turn, Space gets out."
	if not is_paddle(held_item(a, pid)):
		how += " With bare hands it's slow going: carve a paddle from raw timber and hold it."
	a.feedback.emit(pid, "You settle into the canoe. " + how)
	return {"ok": true, "action": "board", "id": id, "position": (e["pos"] as Vector3) + Vector3(0, seat_m(), 0)}


## Leave the canoe where it is (the player's own client has already moved
## them out onto the bank or into the water).
static func get_out(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	var e := riding(a, pid)
	a.players[pid].erase("boat")
	if e.is_empty():
		return {"ok": true, "action": "get_out"}
	e.erase("rider")
	e.erase("moved_m")
	settle(a, e)
	a.entities.changed(int(e["id"]))
	return {"ok": true, "action": "get_out", "id": int(e["id"])}


## The rider turned the canoe (sent by their own client, a few times a
## second at most while turning): its heading follows.
static func steer(a: GameAuthority, pid: int, yaw: float) -> Dictionary:
	var e := riding(a, pid)
	if e.is_empty():
		return {"ok": false}
	e["yaw"] = wrapf(yaw, -PI, PI)
	if absf(angle_difference(float(e.get("sent_yaw", 0.0)), float(e["yaw"]))) >= YAW_SEND:
		e["sent_yaw"] = e["yaw"]
		a.entities.changed(int(e["id"]))
	return {"ok": true, "action": "steer"}


## The rider moved from `from` to `to` (update_player_position): the canoe
## comes along under them. A jump of 3 m or more (a respawn, a load) leaves
## it behind. True while the player sits in a canoe (no trail is worn).
static func follow(a: GameAuthority, pid: int, from: Vector3, to: Vector3) -> bool:
	var e := riding(a, pid)
	if e.is_empty():
		return false
	if from.distance_to(to) >= 3.0:
		get_out(a, pid)
		return false
	var p: Vector3 = e["pos"]
	if Vector2(to.x - p.x, to.z - p.z).length() > 1.5:
		return true   # already stepping out (the get-out is on its way): leave it
	var np := Vector3(to.x, to.y - seat_m(), to.z)
	e["pos"] = np
	e["moved_m"] = float(e.get("moved_m", 0.0)) + p.distance_to(np)
	if float(e["moved_m"]) >= SEND_EVERY_M:
		e["moved_m"] = 0.0
		a.entities.changed(int(e["id"]))
	if roll_check(a, pid, e):
		return false
	return true


## One movement step of a seated player. `fwd` is +1 for W, -1 for S; `turn`
## +1 turns left (A), -1 right (D); `mult` the paddle and load share.
## The bow leads: where it would leave deep enough water (a bank, a shallow,
## a bridge deck) the canoe stops, and can still turn and back off. A
## current carries it. Returns {pos, heading, speed, grounded}.
static func step(world: VoxelWorld, e: Dictionary, pos: Vector3, heading: float, speed: float,
		fwd: float, turn: float, mult: float, delta: float) -> Dictionary:
	var c := cfg()
	heading = wrapf(heading + turn * deg_to_rad(float(c.get("turn_dps", 70.0))) * delta, -PI, PI)
	var target := fwd * float(c.get("paddle_mps", 1.6)) * mult
	if fwd < 0.0:
		target *= float(c.get("back_mult", 0.5))
	var rate := float(c.get("accel_mps2", 0.9)) if absf(target) > absf(speed) else float(c.get("glide_mps2", 0.5))
	speed = move_toward(speed, target, rate * delta)
	var dir := Vector3(sin(heading), 0.0, cos(heading))
	var cur := Swimming.current_at(world, pos) * float(c.get("drift", 0.8))
	var move := dir * speed + Vector3(cur.x, 0.0, cur.y)
	var np := pos + move * delta
	var grounded := false
	var hull_y := pos.y - seat_m() + float(c.get("draft_m", 0.15))
	if move.length() > 0.001:
		var half := float(e.get("length", 4.0)) * 0.5
		var lead := np + move.normalized() * half
		if not floats_at(world, lead, hull_y) or not floats_at(world, np, hull_y):
			np = pos
			speed = 0.0
			grounded = true
	var s := surface(world, np.x, np.z, hull_y, true)   # riding the waves at sea
	if s != -INF:
		np.y = s - float(c.get("draft_m", 0.15)) + seat_m()
	return {"pos": np, "heading": heading, "speed": speed, "grounded": grounded}


## Where a seated player at `pos` gets out, looking along `look`: the first
## dry ground beside the canoe they could stand on, tried ahead of where they
## look first, then round both sides; with no bank near, over the side into
## the water. Returns {pos, bank}.
static func exit_spot(world: VoxelWorld, mover: VoxelMover, pos: Vector3, look: Vector3) -> Dictionary:
	var fl := Vector3(look.x, 0.0, look.z)
	fl = fl.normalized() if fl.length() > 0.01 else Vector3(0, 0, -1)
	var s := surface(world, pos.x, pos.z, pos.y - 0.3)
	var water_y := s if s != -INF else pos.y
	for ang in [0.0, 0.8, -0.8, 1.57, -1.57, 2.4, -2.4, PI]:
		for d in [1.0, 1.5, 2.0]:
			var dir := fl.rotated(Vector3.UP, float(ang))
			var p := pos + dir * float(d)
			var g := world.ground_height_at(p.x, p.z, pos.y + 1.2)
			if g < water_y - 0.01 or g > pos.y + 1.1:
				continue
			var feet := Vector3(p.x, g + 0.01, p.z)
			if surface(world, feet.x, feet.z, feet.y + 0.2) > feet.y + 0.3:
				continue   # still water there, not a bank
			if not mover.collides(feet):
				return {"pos": feet, "bank": true}
	var side := Vector3(fl.z, 0.0, -fl.x) * 0.9
	var over := surface(world, pos.x + side.x, pos.z + side.z, pos.y - 0.3, true)   # beside the canoe on its wave, not metres under a crest
	return {"pos": Vector3(pos.x + side.x, (over if over != -INF else water_y) - 1.0, pos.z + side.z), "bank": false}


## The box round canoe `e` along its heading (aiming at it, its outline).
static func aabb(e: Dictionary) -> AABB:
	var p := place_now(e)
	var r := float(e.get("radius", 0.3))
	var half := float(e.get("length", 4.0)) * 0.5
	var yaw := float(e.get("yaw", 0.0))
	var ex := absf(cos(yaw)) * r + absf(sin(yaw)) * half
	var ez := absf(sin(yaw)) * r + absf(cos(yaw)) * half
	return AABB(p - Vector3(ex, 0, ez), Vector3(2.0 * ex, r * 1.3, 2.0 * ez))


## Canoes can't be picked up: they're dragged or paddled.
static func take_up_refusal(e: Dictionary) -> String:
	if not is_canoe(e):
		return ""
	return "A dugout canoe is far too big to carry: hitch it up to drag it, or paddle it."


## Why the canoe can't be hitched up ("" when it can).
static func hitch_refusal(a: GameAuthority, e: Dictionary, pid: int) -> String:
	if is_canoe(e) and taken(a, e, pid):
		return "Someone is sitting in it."
	if is_canoe(e) and int(e.get("rider", -1)) == pid:
		return "Get out of it first."
	return ""


## The target box's line for a canoe.
static func describe(a: GameAuthority, e: Dictionary) -> String:
	var t := "%s long, load %s of %s" % [Units.length(float(e.get("length", 4.0)), 1), Units.mass(load_kg(e)), Units.mass(max_load_kg(e))]
	if e.has("rider"):
		t += ", someone sits in it"
	elif e.has("hitched"):
		t += ", hitched"
	elif afloat(a.world, e):
		t += ", afloat"
	else:
		t += ", on dry land"
	return t
