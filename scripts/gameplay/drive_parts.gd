class_name DriveParts
extends RefCounted
## Automation step 2's drive parts (asked for by Block, 2026-12-27: "we need
## more machines and mechanical components to add automation"; Block chose
## them on cards, questions 100805 (a) and 100806 (a), 2026-12-28;
## docs/roadmap/automation.md). Each is a DriveTrain piece ("drive" entity)
## of its own kind; this helper holds what is new about them, and DriveTrain
## asks it where its rules differ:
## - an upright shaft ("upright") stands in its block and passes power only
##   straight up and down, to the upright shaft or crown gear above or below;
## - a crown gear ("crown"), a pegged crown wheel lying flat over a lantern
##   pinion, joins a level run on any of its four sides to an upright run
##   above or below, so power goes up through a floor without a belt;
## - a flywheel ("flywheel") lies in a shaft run like a shaft: a network with
##   one turns on what its sources gave over the last smooth_h hours (each
##   more adds as much again, up to max_flywheels), so a short wind lull no
##   longer stalls its machines, and they run on a little after the wind
##   drops (`smoothed_w`);
## - a full-bin trip ("trip") is a clutch worked by a weighted lever instead
##   of a hand lever: its weighing board lies under the store on the block to
##   one side ("board"), and it throws itself out when that store is full and
##   back in when it has room again (`step`), so a line stops itself instead
##   of overflowing;
## - a leather drive belt (an item strung between pulleys like rope) loses
##   less than a rope one (Block, question 1525 (c)).
## Numbers in data/survival.json "power" "parts". Host only for changes.

const UPRIGHT_ITEM := "upright_shaft"
const CROWN_ITEM := "crown_gear"
const FLYWHEEL_ITEM := "flywheel"
const TRIP_ITEM := "bin_trip"
const ITEMS := {UPRIGHT_ITEM: "upright", CROWN_ITEM: "crown", FLYWHEEL_ITEM: "flywheel", TRIP_ITEM: "trip"}
## Kinds that stand up and so have no level axis.
const UPRIGHT_KINDS := ["upright", "crown"]


static func cfg() -> Dictionary:
	return DriveTrain.cfg().get("parts", {})


static func is_part_item(item_id: String) -> bool:
	return ITEMS.has(item_id)


## Vertical steps (1 up, -1 down) piece `e` passes power through.
static func vports(e: Dictionary) -> Array:
	if not DriveTrain.is_drive(e):
		return []
	if str(e.get("kind", "")) in UPRIGHT_KINDS:
		return [1, -1]
	return []


## The level sides of an upright-standing piece: a crown gear all four, an
## upright shaft none.
static func level_ports(e: Dictionary) -> Array:
	return DriveTrain.DIRS if str(e.get("kind", "")) == "crown" else []


## True when the item goes on top of piece `te` (an upright shaft or crown
## gear on an upright shaft or crown gear), carrying the run up a block.
static func goes_on_top(item_id: String, te: Dictionary) -> bool:
	return ITEMS.get(item_id, "") in UPRIGHT_KINDS and str(te.get("kind", "")) in UPRIGHT_KINDS


# --- belts ---------------------------------------------------------------

## The share of the power a belt between pulleys `e` and `o` passes on: its
## item's own loss (a leather belt's), or the rope's.
static func belt_keep(e: Dictionary, o: Dictionary) -> float:
	var bc: Dictionary = DriveTrain.cfg().get("belt", {})
	var holder: Dictionary = e if e.has("belt_stack") else o
	var it := str((holder.get("belt_stack", {}) as Dictionary).get("item", ""))
	var by: Dictionary = bc.get("loss_by_item", {})
	return 1.0 - float(by.get(it, bc.get("loss", 0.05)))


# --- flywheel ------------------------------------------------------------

## How many game hours a network with `n` flywheels averages its power over.
static func smooth_h(n: int) -> float:
	var c := cfg()
	return float(c.get("smooth_h", 0.15)) * float(mini(n, int(c.get("max_flywheels", 3))))


## The power sources `feeding` give a network with `n` flywheels at game hour
## `t`: their mean over the smooth_h(n) hours before it, read at
## smooth_samples points (each source's power is a function of the time, so
## nothing needs keeping between steps and a save loads the same).
static func smoothed_w(a: GameAuthority, feeding: Array, n: int, t: float) -> float:
	var win := smooth_h(n)
	var k := maxi(1, int(cfg().get("smooth_samples", 4)))
	var w := 0.0
	for i in k:
		var at := t - win * (float(i) + 0.5) / float(k)
		for sid in feeding:
			w += source_power_at(a, a.entities.get_entity(sid), at)
	return w / float(k)


## Note a flywheel network's smoothed power on its first flywheel ("w"), so
## the target box and the views (DriveTrain.power_now) show what the
## machines get; marked changed when it moved enough to show.
static func note_flywheel(a: GameAuthority, net: Dictionary, w: float) -> void:
	var flys: Array = net.get("flys", [])
	if flys.is_empty():
		return
	var f := a.entities.get_entity(int(flys[0]))
	if f.is_empty():
		return
	var old := float(f.get("w", 0.0))
	f["w"] = w
	if absf(w - old) > float(Mills.cfg().get("redraw_share", 0.2)) * maxf(old, 1.0) or (old > 0.0) != (w > 0.0):
		a.entities.changed(int(flys[0]))


# --- sources -------------------------------------------------------------

## The power a source (a mill or a treadwheel) gives at game hour `hours`.
static func source_power_at(a: GameAuthority, s: Dictionary, hours: float) -> float:
	if s.is_empty():
		return 0.0
	if Treadwheels.is_tread(s):
		return Treadwheels.power_at(a, s, hours)
	return Mills.power_at(a, s, hours)


## Take a reading `w` of source `s` at game hour `now`; true when it changed
## enough to show.
static func note_source(a: GameAuthority, s: Dictionary, w: float, now: float) -> bool:
	if Treadwheels.is_tread(s):
		return Treadwheels.note_power(s, w, now)
	return Mills.note_power(a, s, w, now)


# --- the full-bin trip -----------------------------------------------------

## The block the trip's weighing board lies under: beside it, to the side
## of its axis that "board" names.
static func board_cell(e: Dictionary) -> Vector3i:
	var b: Array = e.get("board", [0, 1])
	return DriveTrain.cell_of(e) + Vector3i(int(b[0]), 0, int(b[1]))


## Which side of a new trip its board goes: the side of its axis away from
## the player setting it down.
static func board_side(axis: String, look: Vector3) -> Array:
	if axis == "x":
		return [0, 1 if look.z >= 0.0 else -1]
	return [1 if look.x >= 0.0 else -1, 0]


## The store standing on trip `e`'s board, or {}.
static func store_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	var c := board_cell(e)
	for s in a.entities.near(Vector3(c.x + 0.5, c.y + 0.3, c.z + 0.5), 1.0, "storage"):
		var p: Vector3 = s["pos"]
		if floori(p.x) == c.x and floori(p.z) == c.z and absf(p.y - c.y) < 0.75:
			return s
	return {}


## How full a store is, 0 to 1: every slot's stack against its stack limit
## (an empty slot counts nothing).
static func fill(st: Dictionary) -> float:
	var arr := Storage.contents(st)
	if arr.is_empty():
		return 0.0
	var f := 0.0
	for s in arr:
		if s != null:
			f += minf(1.0, float(s["count"]) / float(maxi(1, Inventory.stack_limit(str(s["item"])))))
	return f / float(arr.size())


## Throw the trip out when its store is full, back in when it has room again
## (full_share and resume_share give the two marks, so it doesn't chatter at
## one). True when it threw (the networks part or join).
static func step(a: GameAuthority, id: int, e: Dictionary, _hours: float) -> bool:
	DriveTrain.dry(a, id, e)
	if str(e.get("kind", "")) == "flywheel":
		_step_flywheel(a, id)
		return false
	if str(e.get("kind", "")) != "trip":
		return false
	var st := store_of(a, e)
	var want := true
	if not st.is_empty():
		var f := fill(st)
		var c := cfg()
		if DriveTrain.engaged(e):
			want = f < float(c.get("full_share", 0.95))
		else:
			want = f <= float(c.get("resume_share", 0.75))
	if want == DriveTrain.engaged(e):
		return false
	e["engaged"] = want
	a.entities.changed(id)
	a.entities.bump_type(DriveTrain.TYPE)   # the networks join or part: work them out again
	return true


## Keep a flywheel network's noted power current while no machine on it
## works (the machines note it as they take their share): its first
## flywheel reads it.
static func _step_flywheel(a: GameAuthority, id: int) -> void:
	var net := DriveTrain.net_for(a, id)
	var flys: Array = net.get("flys", [])
	if flys.is_empty() or int(flys[0]) != id:
		return
	var feeding := []
	for sid in net["sources"]:
		if DriveTrain.feeds(a.entities, net, sid):
			feeding.append(sid)
	note_flywheel(a, net, smoothed_w(a, feeding, flys.size(), a.clock.hours))


## Player-facing lines for a trip: its store and which way it is thrown.
static func describe_trip(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var st := store_of(a, e)
	if st.is_empty():
		out.append("no store on its board: set a basket, chest or pit on the block beside it")
	else:
		out.append("store %d%% full" % roundi(fill(st) * 100.0))
	out.append("thrown in: the run turns through it" if DriveTrain.engaged(e) else "thrown out: the store is full, the run beyond stands")
	return out
