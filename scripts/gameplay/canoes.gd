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
##
## Bigger boats (Kyle, 2026-12-24: a log raft first, then a hide boat that
## carries more and handles rougher water): every container item with a
## `boat` block is a boat, its own numbers in that block (`cfg(e)`), and
## everything here works the same for each. A boat with more than one seat
## (`seats`) takes a crew: the first aboard sits at the stern and steers
## ("rider"), the others ("crew", in seat order) sit where `seat_z` puts
## them and add to the speed while they paddle (`crew_add`, "paddling",
## request_paddle). The rafts are lashed together where their logs lie
## (Rafts) and the hide boat is made like a sled and set down (HideBoats).

const ITEM := "dugout_canoe"
const SEND_EVERY_M := 1.0
const SEND_CREW_M := 0.25   # sent more often with a crew aboard, whose seats follow it
const YAW_SEND := 0.15


## The boat numbers of `e`'s item (a dugout canoe's when `e` is empty), or of
## the item `item` when given.
static func cfg(e: Dictionary = {}, item := "") -> Dictionary:
	if item == "":
		item = item_of(e)
	return Storage.cdef(item).get("boat", {})


## The boat item of entity `e` ("" for none; a dugout canoe for an empty one).
static func item_of(e: Dictionary) -> String:
	if e.is_empty() or not e.has("item"):
		return ITEM
	return str((e["item"] as Dictionary).get("item", ITEM))


## What to call boat `e` in a line ("canoe", "raft", "hide boat").
static func noun(e: Dictionary) -> String:
	return str(cfg(e).get("noun", "canoe"))


## The most a boat carries besides its crew; a raft by its logs. A canoe (Block, question 3566 (b): it
## scales with the log). A new canoe keeps its own ("max_load_kg", set when it
## is hollowed); one saved before that carries the item's load_kg, as before.
static func max_load_kg(e: Dictionary) -> float:
	if Rafts.is_raft(e):
		return maxf(float(cfg(e).get("load_kg", 40.0)), Rafts.load_kg(e))
	if not e.has("max_load_kg"):
		return float(cfg(e).get("load_kg", 40.0))
	return float(e["max_load_kg"])


## How many slots its load grid has: its own "load_slots", or the item's for a
## canoe saved before loads scaled with the log.
static func load_slots(e: Dictionary) -> int:
	if not e.has("load_slots"):
		return int(Storage.cdef(item_of(e)).get("slots", 6))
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


## How many sit in boat `e`: the steerer and the crew.
static func seats(e: Dictionary) -> int:
	return maxi(1, int(cfg(e).get("seats", 1)))


## Every player aboard boat `e`, the steerer first.
static func aboard(e: Dictionary) -> Array:
	var out: Array = []
	if e.has("rider"):
		out.append(int(e["rider"]))
	for c in e.get("crew", []):
		out.append(int(c))
	return out


## Where seat `i` of boat `e` is from its middle, turned with it (seat 0 the
## steerer's at the stern), at the height of the seated player's feet.
static func seat_offset(e: Dictionary, i: int) -> Vector3:
	var zs: Array = cfg(e).get("seat_z", [0.0])
	var z := float(zs[clampi(i, 0, zs.size() - 1)]) if not zs.is_empty() else 0.0
	var yaw := float(e.get("yaw", 0.0))
	return Vector3(sin(yaw) * z, seat_m(e), cos(yaw) * z)


## The seat `pid` has in boat `e`: 0 steers, -1 when not aboard.
static func seat_of(e: Dictionary, pid: int) -> int:
	if int(e.get("rider", -1)) == pid:
		return 0
	var crew: Array = e.get("crew", [])
	var i := crew.find(pid)
	return -1 if i < 0 else i + 1


## Where `pid` sits in boat `e` (their feet).
static func seat_pos(e: Dictionary, pid: int) -> Vector3:
	return (e["pos"] as Vector3) + seat_offset(e, maxi(0, seat_of(e, pid)))


## True when `pid` steers boat `e` (a canoe's only paddler steers too).
static func steers(e: Dictionary, pid: int) -> bool:
	return int(e.get("rider", -1)) == pid


## How much the crew who are paddling add to the steerer's speed.
static func crew_mult(e: Dictionary) -> float:
	var n := 0
	for c in e.get("paddling", []):
		if (e.get("crew", []) as Array).has(int(c)):
			n += 1
	return 1.0 + float(cfg(e).get("crew_add", 0.0)) * n


static func is_canoe(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "storage" and e.has("item") and is_canoe_item(str((e["item"] as Dictionary).get("item", "")))


## How fast `item` (the selected hotbar item) paddles, as a share of
## paddle_mps: a paddle's own `paddle.mult`, else bare hands.
static func paddle_mult(item: String, e: Dictionary = {}) -> float:
	var p: Dictionary = GameData.item(item).get("paddle", {}) if item != "" else {}
	if p.is_empty():
		return float(cfg(e).get("hands_mult", 0.35))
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
	return kg + Lifting.cargo_kg(e)   # baskets and boxes set aboard (Lifting)


## Its length: the log's for a canoe or raft, its own for a hide boat.
static func length_of(e: Dictionary) -> float:
	return float(e.get("length", cfg(e).get("length_m", 4.0)))


## The speed left with this load: full empty, down to loaded_mult at load_kg.
static func load_mult(e: Dictionary) -> float:
	var c := cfg(e)
	var share := clampf(load_kg(e) / maxf(1.0, max_load_kg(e)), 0.0, 1.0)
	return lerpf(1.0, float(c.get("loaded_mult", 0.8)), share)


## The water surface in the column at x, z, near height y (the top of the
## water found within a couple of metres of y), or -INF when there's none.
## The sea's surface stands below its blocks' top while the tide is out.
## With `waves` it is the surface as the sea's waves stand right now
## (SeaWaves; Kyle, 2026-12-23), what a paddled canoe rides; without, the
## still surface a canoe left alone is kept at (its view adds the waves).
## `down` is how many cells below y it looks (more on a river, to see the pool
## under a waterfall; RiverRuns).
static func surface(world: VoxelWorld, x: float, z: float, y: float, waves := false, down := 8) -> float:
	var mx := floori(x * 2.0)
	var mz := floori(z * 2.0)
	var my := floori(y * 2.0)
	var found := -1000000
	for d in range(4, -down - 1, -1):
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
	var y := top + Sea.surface_shift(world, p.x, p.z, true) + SeaWaves.height(world, p.x, p.z) - float(cfg(e).get("draft_m", 0.15))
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
	var draft := float(cfg(e).get("draft_m", 0.15))
	var still := float(Basins.SEA_LEVEL + 1) + Sea.surface_shift(world, p.x, p.z, true)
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
	var c := cfg(e)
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
		if hours - float(e.get("roll_warned", -1000.0)) >= float(cfg(e).get("warn_every_h", 0.05)):
			e["roll_warned"] = hours
			for p in aboard(e):
				a.feedback.emit(p, "A wave rolls the %s hard. Turn its bow or stern into the waves, or one from the side will throw you out." % noun(e))
		return false
	for p in aboard(e):
		get_out(a, p)
		a.feedback.emit(p, "A wave takes the %s from the side and rolls you out into the sea." % noun(e))
	e.erase("roll_warned")
	return true


## True when a canoe floats at p: water at least float_m deep and nothing
## solid where its hull rides (a bridge deck, a dam, a bank).
static func floats_at(world: VoxelWorld, p: Vector3, y_hint: float, e: Dictionary = {}, down := 8) -> bool:
	var s := surface(world, p.x, p.z, y_hint, false, down)
	if s == -INF:
		return false
	var bed := world.ground_height_at(p.x, p.z, s)
	if s - bed < float(cfg(e).get("float_m", 0.3)):
		return false
	var hull := world.get_micro(floori(p.x * 2.0), floori((s + 0.1) * 2.0), floori(p.z * 2.0))
	return not VoxelDefs.is_solid(hull)


## Where a canoe at p rests: its hull bottom draft_m under the surface when
## the water is deep enough to float it, else on the ground.
static func rest_y(world: VoxelWorld, p: Vector3, e: Dictionary = {}) -> float:
	var g := world.ground_height_at(p.x, p.z, p.y + 2.5)
	var s := surface(world, p.x, p.z, g + 0.25)
	if s != -INF and s - g >= float(cfg(e).get("float_m", 0.3)):
		return s - float(cfg(e).get("draft_m", 0.15))
	return g


## True when the canoe floats where it is.
static func afloat(world: VoxelWorld, e: Dictionary) -> bool:
	var p: Vector3 = e["pos"]
	return floats_at(world, p, p.y + 0.3, e)


## Lift a canoe onto the water (or set it on the ground) where it is now.
static func settle(a: GameAuthority, e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	var y := rest_y(a.world, p, e)
	if absf(y - p.y) > 0.001:
		e["pos"] = Vector3(p.x, y, p.z)
		a.entities.changed(int(e["id"]))


## The rider's feet over the hull bottom (just above the surface, so the
## seated player stays dry).
static func seat_m(e: Dictionary = {}) -> float:
	return float(cfg(e).get("seat_m", 0.17))


## The seated player's eye height over their feet.
static func eye_m(e: Dictionary = {}) -> float:
	return float(cfg(e).get("eye_m", 0.9))


## The canoe `pid` sits in, or {} (a stale "boat" on the player is cleared).
static func riding(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {}
	var id := int((a.players[pid] as Dictionary).get("boat", -1))
	if id < 0:
		return {}
	var e := a.entities.get_entity(id)
	if e.is_empty() or seat_of(e, pid) < 0:
		a.players[pid].erase("boat")
		return {}
	return e


## Free the seats of players who aren't in boat `e` any more (they left the
## game, or an older save): the first of the crew takes the steering.
static func _clear_stale(a: GameAuthority, e: Dictionary) -> void:
	var changed := false
	var crew: Array = e.get("crew", [])
	for c in crew.duplicate():
		if riding(a, int(c)).is_empty():
			crew.erase(c)
			changed = true
	if e.has("rider") and riding(a, int(e["rider"])).is_empty():
		e.erase("rider")
		changed = true
	if not e.has("rider") and not crew.is_empty():
		e["rider"] = int(crew.pop_front())   # the next aboard steers
		changed = true
	if crew.is_empty():
		e.erase("crew")
		e.erase("paddling")
	if not e.has("rider"):
		e.erase("moved_m")
	if changed:
		a.entities.changed(int(e["id"]))   # tell clients the seat is free


## True when someone else sits in canoe `e` and it has no seat left for
## `pid` (a rider who has left the game doesn't count).
static func taken(a: GameAuthority, e: Dictionary, pid: int) -> bool:
	if seat_of(e, pid) >= 0:
		return false
	if not e.has("rider") and not e.has("crew"):
		return false
	_clear_stale(a, e)
	return aboard(e).size() >= seats(e)


## True when anyone at all sits in boat `e` (stale seats freed first).
static func manned(a: GameAuthority, e: Dictionary) -> bool:
	if not e.has("rider") and not e.has("crew"):
		return false
	_clear_stale(a, e)
	return not aboard(e).is_empty()


## Why `pid` can't sit in canoe `e` now ("" when they can).
static func board_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	if e.is_empty() or not is_canoe(e):
		return "Open a boat first (E on it), then get in."
	var unready := Rafts.unready(e)
	if unready != "":
		return unready
	if taken(a, e, pid):
		return "Someone is already sitting in it: it carries one." if seats(e) == 1 else "Every seat is taken: it carries %d." % seats(e)
	if e.has("hitched"):
		return "Unhitch it first."
	if a.players[pid].has("hauling"):
		return "Unhitch the hauler before you get in."
	if Lifting.is_lifting(a, pid):
		return "Set the %s down first: it rides aboard if you right click it onto the boat." % Lifting.name_of(Lifting.held(a, pid))
	if Climbing.is_climbing(a, pid):
		return "Let go of the ladder first."
	if not a._in_reach(pid, place_now(e)):
		return "Too far away."
	if not afloat(a.world, e):
		return "Drag it into the water first: it floats where the water is at least %s deep (Hitch up in its panel)." % Units.length(float(cfg(e).get("float_m", 0.3)))
	if load_kg(e) > max_load_kg(e) + 0.001:
		return "It sits too low with all that in it: it carries %s and %s. Take some out first." % ["one person" if seats(e) == 1 else "%d people" % seats(e), Units.mass(max_load_kg(e))]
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
	var how := "W and S paddle, A and D turn, Space gets out."
	if not e.has("rider"):
		e["rider"] = pid
		e["moved_m"] = 0.0
		RiverRuns.forget(e)
		if seats(e) > 1:
			how = "You sit at the stern and steer: W and S paddle, A and D turn, Space gets out. Others can sit in front and paddle with you."
	else:
		var crew: Array = e.get("crew", [])
		crew.append(pid)
		e["crew"] = crew
		how = "W paddles to help whoever steers, Space gets out."
	settle(a, e)
	a.players[pid]["boat"] = id
	Storage.close(a, pid)
	a.entities.changed(id)
	if not is_paddle(held_item(a, pid)):
		how += " With bare hands it's slow going: carve a paddle from raw timber and hold it."
	a.feedback.emit(pid, "You settle into the %s. %s" % [noun(e), how])
	return {"ok": true, "action": "board", "id": id, "position": seat_pos(e, pid)}


## Leave the canoe where it is (the player's own client has already moved
## them out onto the bank or into the water).
static func get_out(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	var e := riding(a, pid)
	a.players[pid].erase("boat")
	if e.is_empty():
		return {"ok": true, "action": "get_out"}
	var crew: Array = e.get("crew", [])
	crew.erase(pid)
	(e.get("paddling", []) as Array).erase(pid)
	if int(e.get("rider", -1)) == pid:
		e.erase("rider")
		if not crew.is_empty():
			e["rider"] = int(crew.pop_front())   # the next aboard takes the steering
			if a.players.has(int(e["rider"])):
				a.feedback.emit(int(e["rider"]), "You take the steering of the %s: A and D turn it." % noun(e))
	if crew.is_empty():
		e.erase("crew")
		e.erase("paddling")
	if not e.has("rider"):
		e.erase("moved_m")
		RiverRuns.forget(e)
	settle(a, e)
	a.entities.changed(int(e["id"]))
	return {"ok": true, "action": "get_out", "id": int(e["id"])}


## The rider turned the canoe (sent by their own client, a few times a
## second at most while turning): its heading follows.
static func steer(a: GameAuthority, pid: int, yaw: float) -> Dictionary:
	var e := riding(a, pid)
	if e.is_empty() or not steers(e, pid):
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
	if not steers(e, pid):
		return true   # the crew sit where the boat puts them; it moves with its steerer
	var p: Vector3 = e["pos"]
	var off := seat_offset(e, 0)
	if Vector2(to.x - off.x - p.x, to.z - off.z - p.z).length() > 1.5:
		return true   # already stepping out (the get-out is on its way): leave it
	var np := to - off
	e["pos"] = np
	e["moved_m"] = float(e.get("moved_m", 0.0)) + p.distance_to(np)
	if float(e["moved_m"]) >= (SEND_CREW_M if e.has("crew") else SEND_EVERY_M):
		e["moved_m"] = 0.0
		a.entities.changed(int(e["id"]))
	HideBoats.afloat_tick(a, e)
	Rafts.wash(a, e)
	if roll_check(a, pid, e):
		return false
	if RiverRuns.follow(a, e):
		return false
	return true


## A crew member started or stopped paddling (W held), so the boat goes
## faster while they do (crew_add each).
static func paddle(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	var e := riding(a, pid)
	if e.is_empty() or steers(e, pid):
		return {"ok": false}
	var pads: Array = e.get("paddling", [])
	if on and not pads.has(pid):
		pads.append(pid)
	elif not on:
		pads.erase(pid)
	if pads.is_empty():
		e.erase("paddling")
	else:
		e["paddling"] = pads
	a.entities.changed(int(e["id"]))
	return {"ok": true, "action": "paddle"}


## One movement step of a seated player. `fwd` is +1 for W, -1 for S; `turn`
## +1 turns left (A), -1 right (D); `mult` the paddle and load share.
## The bow leads: where it would leave deep enough water (a bank, a shallow,
## a bridge deck) the canoe stops, and can still turn and back off. A
## current carries it. `spin` is how fast it was turning (radians a second):
## a boat with `turn_accel_dps2` swings into and out of a turn at that rate
## instead of all at once (Kyle, 2026-12-26: the hide boat's turns were
## "very snappy"); one without it turns at once, as the dugout always has.
## On a river (RiverRuns; Kyle, 2026-12-28) the bow of a boat nobody paddles or
## turns swings downstream, a drop is ridden down instead of jumped, no boat
## goes up a waterfall, and `carry` (the current's push a moment ago) dies away
## over `carry_s` where the water goes still, so a boat glides on over a small
## still pool.
## Returns {pos, heading, speed, grounded, spin, carry}.
static func step(world: VoxelWorld, e: Dictionary, pos: Vector3, heading: float, speed: float,
		fwd: float, turn: float, mult: float, delta: float, spin: float = 0.0, carry := Vector2.ZERO) -> Dictionary:
	var c := cfg(e)
	var want := turn * deg_to_rad(float(c.get("turn_dps", 70.0)))
	if c.has("turn_accel_dps2"):
		spin = move_toward(spin, want, deg_to_rad(float(c["turn_accel_dps2"])) * delta)
	else:
		spin = want
	carry = RiverRuns.push(Swimming.current_at(world, pos) * float(c.get("drift", 0.8)), carry, float(c.get("carry_s", 0.0)), delta)
	var river := carry != Vector2.ZERO
	heading = wrapf(heading + spin * delta, -PI, PI)
	if carry.length() >= RiverRuns.SLOW and fwd == 0.0 and turn == 0.0:
		heading = RiverRuns.swing(heading, carry, float(c.get("swing_dps", 0.0)), delta)
	var target := fwd * float(c.get("paddle_mps", 1.6)) * mult
	if fwd < 0.0:
		target *= float(c.get("back_mult", 0.5))
	var rate := float(c.get("accel_mps2", 0.9)) if absf(target) > absf(speed) else float(c.get("glide_mps2", 0.5))
	speed = move_toward(speed, target, rate * delta)
	var dir := Vector3(sin(heading), 0.0, cos(heading))
	var move := dir * speed + Vector3(carry.x, 0.0, carry.y)
	var np := pos + move * delta
	var grounded := false
	var hull_y := pos.y - seat_m(e) + float(c.get("draft_m", 0.15))
	# The steerer sits at the stern: the hull's middle is ahead of them.
	var z0 := float((c.get("seat_z", [0.0]) as Array)[0]) if not (c.get("seat_z", [0.0]) as Array).is_empty() else 0.0
	var mid := np - dir * z0
	if move.length() > 0.001:
		var half := length_of(e) * 0.5
		var lead := mid + move.normalized() * half
		var down := RiverRuns.LOOK_DOWN if river else 8
		if not floats_at(world, lead, hull_y, e, down) or not floats_at(world, mid, hull_y, e, down) \
				or (river and RiverRuns.too_high(world, lead, mid, hull_y)):
			np = pos
			carry = Vector2.ZERO
			speed = 0.0
			grounded = true
	var s := surface(world, np.x, np.z, hull_y, true, RiverRuns.LOOK_DOWN if river else 8)   # riding the waves at sea
	if s != -INF:
		np.y = s - float(c.get("draft_m", 0.15)) + seat_m(e)
		if river:
			np.y = RiverRuns.ease_down(pos.y, np.y, delta)
	return {"pos": np, "heading": heading, "speed": speed, "grounded": grounded, "spin": spin, "carry": carry}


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
	var hs := half_size(e)
	var r := hs.x
	var half := hs.z
	var yaw := float(e.get("yaw", 0.0))
	var ex := absf(cos(yaw)) * r + absf(sin(yaw)) * half
	var ez := absf(sin(yaw)) * r + absf(cos(yaw)) * half
	return AABB(p - Vector3(ex, 0, ez), Vector3(2.0 * ex, hs.y, 2.0 * ez))


## Half its beam, its height and half its length, metres, bow along z.
static func half_size(e: Dictionary) -> Vector3:
	var r := float(e.get("radius", cfg(e).get("half_beam_m", 0.3)))
	if e.has("logs"):
		r = float(e["radius"]) * float(e["logs"])   # a raft's logs side by side
	return Vector3(r, r * 1.3, length_of(e) * 0.5)


## Canoes can't be picked up: they're dragged or paddled.
static func take_up_refusal(e: Dictionary) -> String:
	if not is_canoe(e):
		return ""
	if bool(cfg(e).get("carry", false)):
		return "Someone is sitting in it." if e.has("rider") else ""   # a hide boat is light enough to take up
	return "A %s is far too big to carry: hitch it up to drag it, or paddle it." % ("dugout canoe" if noun(e) == "canoe" else noun(e))


## Why the canoe can't be hitched up ("" when it can).
static func hitch_refusal(a: GameAuthority, e: Dictionary, pid: int) -> String:
	if is_canoe(e) and seat_of(e, pid) >= 0:
		return "Get out of it first."
	if is_canoe(e) and manned(a, e):
		return "Someone is sitting in it."
	return ""


## The target box's line for a canoe.
static func describe(a: GameAuthority, e: Dictionary) -> String:
	var unready := Rafts.describe_unready(e)
	if unready != "":
		return unready
	var t := "%s long, load %s of %s" % [Units.length(length_of(e), 1), Units.mass(load_kg(e)), Units.mass(max_load_kg(e))]
	if seats(e) > 1:
		t += ", %d of %d aboard" % [aboard(e).size(), seats(e)]
	t += HideBoats.describe_grease(a, e)
	if e.has("rider") and seats(e) == 1:
		t += ", someone sits in it"
	elif e.has("hitched"):
		t += ", hitched"
	elif afloat(a.world, e):
		t += ", afloat"
	else:
		t += ", on dry land"
	return t
