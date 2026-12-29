extends RefCounted
## A scripted run from nothing to night 3 (chosen by Block on a card,
## 2026-12-25): a new player with an empty inventory plays the opening of
## docs/roadmap/spawn-to-bronze-path.md through the game's own requests, with
## only what the world gives, and reaches M6's success criterion: stone tools,
## a hafted tool, a fire kept through a night and a closed shelter with a door
## (Block, question 88002), before the third night. A merge that breaks that
## road fails this step.
##
## What it is and isn't:
## - Everything the player gets comes from a request a client could send
##   (pick up, lay down, strike, swing, weave, place). Nothing is given, and
##   nothing made is taken from an old camp: only sticks and stones are
##   picked up.
## - The test moves the player (travel isn't what is checked) and counts the
##   game time the work and the walking would take: each swing its own
##   seconds where the game names them, the walking at Player.WALK slowed by
##   the load. The clock is moved by that, so fires burn and stalks ret as
##   they would.
## - Hunger, thirst and cold are frozen and the weather is the tests' fixed
##   clear sky: this is the road, not the meters or the rain. The same road
##   with them on is tests/smoke_night3_survive.gd (Block, question 88001),
##   which calls `play(t, true)` here: that player also drinks at a stream,
##   eats what it forages, warms up by the fire, sleeps in the hut and has to
##   be alive and well when the third night falls.
## - The road with the meters on and a morning of rain on day 2 is
##   tests/smoke_night3_rain.gd (chosen by Block on a card, 2026-12-26),
##   which calls `play(t, true, true)`: the rain puts the fire out, the
##   player gets wet, shelters in the hut, makes new tinder, lights the fire
##   again and dries off by it (`_rain_spell`).
## - It shows the road works, not that a person finds it: that is the
##   uncoached playtest's job.
## Found by tests/step_finder.gd; it finds its own site.

const PID := 7411                # the run's own player, new and empty-handed
const WALK_MPS := 4.3            # Player.WALK
const SWING_S := 1.2             # counted seconds for a swing the test doesn't read the time of
const HAND_S := 1.0              # a pick-up, a set-down, a right-click
const FLAKING := ["chert", "flint", "quartzite", "quartz", "basalt", "obsidian"]
const HARD := ["granite", "quartzite", "basalt"]
const BLADES := ["chert_flake", "stone_hand_axe", "hafted_stone_axe"]
const AXES := ["hafted_stone_axe", "stone_hand_axe"]
const RAW_FOODS := ["bird_egg", "cattail_root"]   # what the run with the meters on eats raw
const RAIN_FROM_H := 10.0        # the run in the rain: the hour of day 2 the rain sets in
const RAIN_ROOF_H := 0.5         # ...and how long it is waited out under the roof at the end
const RAIN_KIND := "rain"        # the F6 weather held meanwhile (data/climate.json debug_weather)
const AFTER_RAIN_KIND := "cloudy"   # ...and while the fire is lit again and the player dries
const ASH_CLEAR_SHARE := 0.5     # with the meters on: a pit this full of ash in the morning is burned out and cleared
const ASH_FROM_H := 6.0          # ...when that is decided: from this hour
const ASH_TO_H := 11.0           # ...to this one, so the fire is back before dark
const UP := Vector3i(0, 1, 0)
const NO_SITE := Vector3i(-1, -1, -1)


static func run(t) -> void:
	print("-- a scripted run from nothing to night 3")
	play(t, false)


## The road. With `meters` the survival meters and the weather run too, and
## the player looks after itself between the jobs (`_tend`, `_live_until`).
## With `rain` as well, it rains on the camp on the morning of day 2
## (`_rain_spell`).
static func play(t, meters: bool, rain := false) -> void:
	var c := _begin(t, meters, rain)
	if c.is_empty():
		return
	var ok := _sticks_and_digging_stick(c) and _tend(c) and _nettles(c) and _tend(c) and _hammerstone(c) and _stone_tools(c) \
		and _tend(c) and _haft(c) and _fire_makings(c) and _tend(c) and _fuel(c) and _tend(c) and _poles_and_boughs(c) \
		and _tend(c) and _light_fire(c)
	if meters:
		# Nobody cold waits for the dark: the hut goes up the same day, the
		# nights are slept in it, and the days after are for water, food and wood.
		ok = ok and _tend(c) and _hafted_axe(c) and _wattle(c) and _tend(c) and _door(c) and _hut(c) and _tend(c) \
			and _first_night_asleep(c) and (not rain or _rain_spell(c)) and _to_the_third_night(c)
	else:
		ok = ok and _night(c) and _hafted_axe(c) and _wattle(c) and _door(c) and _hut(c)
	_wrap_up(c, ok)
	_end(c)


# --- setting up and putting back ----------------------------------------------------


## The run's own player at a flat site beside solid rock, with nothing, at
## 08:00 on day 1. {} when the test world has no such place. The run with the
## meters on takes the next such place and the run in the rain the one after,
## so no two share a camp.
static func _begin(t, meters := false, rain := false) -> Dictionary:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	var rock := NO_SITE
	var site := NO_SITE
	var pass_by := 2 if rain else (1 if meters else 0)
	# An outcrop away from the one the other steps knap on, with flat grass near.
	for o in w.outcrops:
		if o.distance_to(WorldGenerator.OUTCROP_CENTER) < 150.0:
			continue
		var r := _rock_near(w, t, o)
		if r == NO_SITE:
			continue
		var s: Vector3i = t._find_flat_site_near(Vector3(r) + Vector3(0.5, 1.0, 0.5), 48.0)
		if s == NO_SITE:
			continue
		rock = r
		site = s
		pass_by -= 1
		if pass_by < 0:
			break
	if pass_by >= 0:
		site = NO_SITE   # fewer such places than runs: never share another run's camp
	t.check(site != NO_SITE and rock != NO_SITE, "found flat ground beside solid rock to play the opening on (site %s, rock %s)" % [site, rock])
	if site == NO_SITE or rock == NO_SITE:
		return {}
	var at := Vector3(site.x + 3.5, site.y + 1, site.z + 1.5)
	a.add_player(PID, at)
	var c := {"t": t, "a": a, "site": site, "rock": rock, "walk_s": 0.0, "work_s": 0.0, "wait_h": 0.0,
		"goals": ProgressGoals.new(), "blocks": [], "lopped": [], "fire": -1, "fed": 0, "meters": meters, "rain": rain,
		"saved_hours": a.clock.hours, "saved_frozen": a.survival_frozen, "saved_scale": a.clock.time_scale,
		"saved_climate": Climate.is_fixed(), "saved_weather": Climate.weather_override(), "others": {}}
	var before := {}
	for e in a.entities.within_xz(at, 14.0, ["item", "fire", "workpiece"]):
		before[int(e["id"])] = true
	c["before"] = before
	a.survival_frozen = not meters
	Climate.set_fixed(not meters)
	Climate.set_weather_override("")   # the natural weather, until the run in the rain holds its own
	if meters:
		_meters_on(c)
	a.clock.time_scale = 1.0
	a.clock.hours = GameClock.START_HOUR   # a new game's first morning
	a.survived_until = a.clock.hours
	a.cured_until = a.clock.hours
	a.players[PID]["last_swing"] = int(a.now_ms.call()) - 60000
	var inv := a.inventory(PID)
	var empty := not Inventory.has_pack(inv)
	for addr in Inventory.addresses(inv):
		empty = empty and Inventory.get_slot(inv, addr) == null
	t.check(empty and Inventory.hotbar_size(inv) == 8, "the run's player starts with nothing: 8 empty hotbar slots and no basket")
	_note(c, "starts at the site")
	return c


## A whole block of rock at the surface near outcrop o, with air above it
## and level ground to stand on beside it, or NO_SITE.
static func _rock_near(w: VoxelWorld, t, o: Vector2) -> Vector3i:
	var best := NO_SITE
	var best_d := 1e9
	for dz in range(-14, 15):
		for dx in range(-14, 15):
			var x := int(o.x) + dx
			var z := int(o.y) + dz
			var y := w.surface_block_y(x, z)
			var m := w.get_block(x, y, z)
			if m == VoxelDefs.SUBDIV or VoxelDefs.harvest_class(m) != VoxelDefs.CLASS_STONE:
				continue
			if w.get_block(x, y + 1, z) != VoxelDefs.AIR or w.surface_block_y(x, z + 1) != y:
				continue
			var p := Vector3(x + 0.5, y + 1, z + 0.5)
			var clear := true
			for box in t.entities.colliders_near(p):
				if (box as AABB).grow(1.5).has_point(p):
					clear = false
			var d := Vector2(dx, dz).length()
			if clear and d < best_d:
				best_d = d
				best = Vector3i(x, y, z)
	return best


## Take the run's player, what it left lying and what it built out again, and
## put the clock back.
static func _end(c: Dictionary) -> void:
	var a: GameAuthority = c["a"]
	var w: VoxelWorld = a.world
	for b: Vector3i in c["blocks"]:
		if w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
			w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	var site: Vector3i = c["site"]
	var before: Dictionary = c["before"]
	var mid := Vector3(site.x + 3.5, site.y + 1, site.z + 1.5)
	for e in a.entities.within_xz(mid, 14.0, ["item", "fire", "workpiece"]):
		if not before.has(int(e["id"])):
			a.entities.remove(int(e["id"]))
	var rock: Vector3i = c["rock"]
	for e in a.entities.within_xz(Vector3(rock) + Vector3(0.5, 1.0, 0.5), 4.0, ["item", "workpiece"]):
		if str(e.get("type", "")) == "workpiece":
			a.entities.remove(int(e["id"]))
	for id: int in c["lopped"]:
		var tr := a.entities.get_entity(id)
		tr.erase("boughs")
		tr.erase("boughs_h")
	a.players.erase(PID)
	_meters_off(c)
	a.survival_frozen = bool(c["saved_frozen"])
	Climate.set_fixed(bool(c["saved_climate"]))
	Climate.set_weather_override(str(c["saved_weather"]))
	a.clock.time_scale = float(c["saved_scale"])
	a.clock.hours = float(c["saved_hours"])
	a.survived_until = a.clock.hours
	a.cured_until = a.clock.hours


# --- the run's hands and feet ---------------------------------------------------------


static func _note(c: Dictionary, what: String) -> void:
	var a: GameAuthority = c["a"]
	print("     . %s  %s   [%s]%s" % [a.clock.label(), what, _carried(c), "   " + _body(c) if c["meters"] else ""])


## What the player carries, for the log.
static func _carried(c: Dictionary) -> String:
	var a: GameAuthority = c["a"]
	var inv := a.inventory(PID)
	var out := PackedStringArray()
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null:
			out.append("%d %s" % [int(st.get("count", 1)), str(st["item"])])
	return ", ".join(out)


static func _pos(c: Dictionary) -> Vector3:
	return (c["a"] as GameAuthority).players[PID]["pos"]


## Count `real_s` seconds of play: the clock moves as it would.
static func _spend(c: Dictionary, real_s: float, key := "work_s") -> void:
	var a: GameAuthority = c["a"]
	c[key] = float(c[key]) + real_s
	a.clock.hours += real_s * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	if c["meters"]:
		a.survive_now()
		_track(c)


## Let the world catch up with the clock: curing, fires, the journal.
static func _sync(c: Dictionary) -> void:
	var a: GameAuthority = c["a"]
	a.cure_now()
	a.survive_now()
	if c["meters"]:
		_track(c)


## Wait `h` game hours (resting by the fire, or the night).
static func _wait(c: Dictionary, h: float) -> void:
	var a: GameAuthority = c["a"]
	a.clock.hours += h
	c["wait_h"] = float(c["wait_h"]) + h
	_sync(c)
	_observe(c)


## Walk to `p` (the time counted at the walking speed, slowed by the load).
static func _walk(c: Dictionary, p: Vector3) -> void:
	var a: GameAuthority = c["a"]
	var from := _pos(c)
	var d := Vector2(p.x - from.x, p.z - from.z).length()
	if d < 0.05:
		return
	if c["meters"] and d >= 3.0:
		# The test moves the player in one go, which the game takes for a
		# teleport: tell the meters how far it walked.
		a.players[PID]["move_m"] = float(a.players[PID].get("move_m", 0.0)) + d
	_spend(c, d / (WALK_MPS * clampf(a.speed_factor(PID), 0.3, 1.0)), "walk_s")
	if not a.players.has(PID) or not _alive(c):
		return
	a.update_player_position(PID, p)


## Walk up to an entity: a step from it, on the ground it is on.
static func _walk_to(c: Dictionary, e: Dictionary, off := Vector3(1.0, 0, 0)) -> void:
	if str(e.get("type", "")) == "log":
		_walk(c, TreeLogic.log_aabb(e).get_center() + Vector3(0, 0, 0.8))
	else:
		_walk(c, (e["pos"] as Vector3) + off)


## Stand beside block b (one step south of it), to work on its top.
static func _walk_by(c: Dictionary, b: Vector3i) -> void:
	var a: GameAuthority = c["a"]
	_walk(c, Vector3(b.x + 0.5, a.world.surface_block_y(b.x, b.z + 1) + 1, b.z + 1.5))


static func _top(b: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": UP}


static func _ent(id: int) -> Dictionary:
	return {"kind": "entity", "id": id}


static func _mat(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return "" if parts.is_empty() else str((parts[0] as Dictionary).get("material", ""))


static func _cond(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return "" if parts.is_empty() else str((parts[0] as Dictionary).get("condition", ""))


## The hotbar address of a carried `item` (of one of `mats`, when given), or "".
static func _addr(c: Dictionary, item: String, mats: Array = []) -> String:
	var a: GameAuthority = c["a"]
	var inv := a.inventory(PID)
	for i in Inventory.hotbar_size(inv):
		var st = inv["hotbar"][i]
		if st != null and str(st["item"]) == item and (mats.is_empty() or mats.has(_mat(st))):
			return "hotbar:%d" % i
	return ""


static func _count(c: Dictionary, item: String) -> int:
	return (c["a"] as GameAuthority).count_item(PID, item)


static func _free_slots(c: Dictionary) -> int:
	var inv := (c["a"] as GameAuthority).inventory(PID)
	var n := 0
	for i in Inventory.hotbar_size(inv):
		if inv["hotbar"][i] == null:
			n += 1
	return n


## Hold a carried `item` (number keys). False when none is carried.
static func _hold(c: Dictionary, item: String, mats: Array = []) -> bool:
	var a: GameAuthority = c["a"]
	var addr := _addr(c, item, mats)
	if addr == "":
		return false
	a.request_select(PID, Inventory.index_of(addr))
	return true


## Hold the first of `items` that is carried; "" when none is.
static func _hold_any(c: Dictionary, items: Array) -> String:
	for it: String in items:
		if _hold(c, it):
			return it
	return ""


## One left click on an entity: {"ok", ...} as the authority answers.
static func _swing(c: Dictionary, id: int, secs := SWING_S) -> Dictionary:
	var a: GameAuthority = c["a"]
	c["t"].tick(5000)
	_spend(c, secs)
	return a.request_swing(PID, _ent(id))


## E on an entity.
static func _use(c: Dictionary, id: int) -> Dictionary:
	var a: GameAuthority = c["a"]
	c["t"].tick(5000)
	_spend(c, HAND_S)
	return a.request_interact(PID, _ent(id))


## E on a lying item: the one thing, or the whole pile as far as it fits.
static func _take(c: Dictionary, e: Dictionary) -> int:
	var a: GameAuthority = c["a"]
	_walk_to(c, e, Vector3(0.6, 0, 0))
	c["t"].tick(1000)
	_spend(c, HAND_S)
	# A tap of E takes one thing lying alone; holding E takes a whole pile.
	var r := {}
	if TakeUp.holds(e):
		r = a.request_take_up(PID, _ent(int(e["id"])))
	else:
		r = a.request_interact(PID, _ent(int(e["id"])))
	if not r.get("ok", false):
		print("     ! %s wasn't picked up: %s" % [str(e.get("item", "")), str(r.get("reason", r))])
	return int(r.get("count", 0)) if r.get("ok", false) else 0


## The nearest entity of `type` to `from` that `want` accepts, or {}.
static func _nearest(c: Dictionary, type: String, from: Vector3, want: Callable, skip: Dictionary = {}) -> Dictionary:
	var a: GameAuthority = c["a"]
	var best := {}
	var best_d := 1e12
	for e: Dictionary in a.entities.of_type(type):
		if skip.has(int(e["id"])):
			continue
		var p: Vector3 = e["pos"]
		var d := Vector2(p.x - from.x, p.z - from.z).length_squared()
		if d < best_d and want.call(e):
			best_d = d
			best = e
	return best


## Pick up lying `item`s (of `mats` and `conds`, when given) nearest first,
## until `n` are carried. Only what lies loose in the world: sticks and stones.
static func _gather(c: Dictionary, item: String, n: int, mats: Array = [], conds: Array = [], from := Vector3.INF) -> int:
	var skip := {}
	var have := func() -> int:
		var total := 0
		var inv := (c["a"] as GameAuthority).inventory(PID)
		for i in Inventory.hotbar_size(inv):
			var st = inv["hotbar"][i]
			if st != null and str(st["item"]) == item and (mats.is_empty() or mats.has(_mat(st))):
				total += int(st.get("count", 1))
		return total
	var site: Vector3i = c["site"]
	var camp := Vector3(site.x + 3.5, site.y + 1, site.z + 1.5)
	for guard in 40:
		if have.call() >= n:
			break
		var near := _pos(c) if from == Vector3.INF else from
		var e := _nearest(c, "item", near, func(x: Dictionary) -> bool:
			return str(x["item"]) == item and (mats.is_empty() or mats.has(_mat(x))) and (conds.is_empty() or conds.has(_cond(x))) \
				and Vector2(x["pos"].x - camp.x, x["pos"].z - camp.z).length() > 14.0, skip)
		if e.is_empty():
			break
		skip[int(e["id"])] = true
		if _take(c, e) <= 0 and _free_slots(c) == 0:
			break   # hands full
	return have.call()


## Where the camp's things lie: level, open blocks round the work place,
## clear of the hut, the doorway and the fire (found once, nearest first).
static func _stash_blocks(c: Dictionary) -> Array:
	if c.has("stash"):
		return c["stash"]
	var a: GameAuthority = c["a"]
	var s: Vector3i = c["site"]
	var bench := _bench(c)
	var fire := _fire_block(c)
	var out: Array = []
	for dz in range(-3, 6):
		for dx in range(3, 10):
			var b := Vector3i(s.x + dx, s.y, s.z + dz)
			if b == bench or (absi(b.x - fire.x) <= 1 and absi(b.z - fire.z) <= 1):
				continue
			if a.world.surface_block_y(b.x, b.z) != s.y or a.world.get_block(b.x, b.y, b.z) == VoxelDefs.SUBDIV \
					or a.world.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
				continue
			out.append(b)
	out.sort_custom(func(u: Vector3i, v: Vector3i) -> bool:
		return (u - bench).length_squared() < (v - bench).length_squared())
	c["stash"] = out
	return out


## How many of `item` the run has: carried, and lying at the camp.
static func _owned(c: Dictionary, item: String) -> int:
	var a: GameAuthority = c["a"]
	var s: Vector3i = c["site"]
	var before: Dictionary = c["before"]
	var n := _count(c, item)
	for e in a.entities.within_xz(Vector3(s.x + 3.5, s.y + 1, s.z + 1.5), 12.0, ["item"]):
		if str(e.get("item", "")) == item and not before.has(int(e["id"])):
			n += int(e.get("count", 1))
	return n


## Set every carried stack down at the camp but the items in `keep`.
static func _stash(c: Dictionary, keep: Array) -> void:
	var a: GameAuthority = c["a"]
	var inv := a.inventory(PID)
	for i in Inventory.hotbar_size(inv):
		var st = inv["hotbar"][i]
		if st == null or keep.has(str(st["item"])):
			continue
		var done := false
		for b: Vector3i in _stash_blocks(c):
			var at := Vector3(b.x + 0.5, b.y + 1, b.z + 0.5)
			_walk(c, at + Vector3(0, 0, -1.0))
			_spend(c, HAND_S)
			var r := a.request_drop(PID, "hotbar:%d" % i, -1, at)
			if r.get("ok", false) and inv["hotbar"][i] == null:
				done = true
				break
		if not done:
			print("     ! could not set down %s at the camp" % str(st["item"]))


## Pick `item` back up from the camp until `n` are carried (all of it with -1).
static func _fetch(c: Dictionary, item: String, n := -1) -> int:
	var a: GameAuthority = c["a"]
	var s: Vector3i = c["site"]
	var mid := Vector3(s.x + 3.5, s.y + 1, s.z + 1.5)
	var before: Dictionary = c["before"]
	for e in a.entities.within_xz(mid, 12.0, ["item"]):
		if before.has(int(e["id"])):
			continue   # it lay there before the run: not ours
		if n >= 0 and _count(c, item) >= n:
			break
		if str(e.get("item", "")) == item:
			if _take(c, a.entities.get_entity(int(e["id"]))) <= 0 and _free_slots(c) == 0:
				break   # hands full
	return _count(c, item)


## Lay the carried `item` on top of block b as a workpiece: its id, or -1.
static func _lay(c: Dictionary, item: String, b: Vector3i, mats: Array = []) -> int:
	var a: GameAuthority = c["a"]
	if not _hold(c, item, mats):
		print("     ! no %s carried to lay down" % item)
		return -1
	_walk_by(c, b)
	var tgt := _top(b)
	tgt["lay"] = true
	_spend(c, HAND_S)
	var r := a.request_place(PID, "", tgt)
	if not r.get("ok", false) or not r.has("id"):
		print("     ! laying %s down was refused: %s" % [item, str(r.get("reason", r))])
		return -1
	return int(r["id"])


## Choose what a laid workpiece becomes (E, the pick list).
static func _choose(c: Dictionary, wid: int, recipe: String) -> bool:
	var a: GameAuthority = c["a"]
	var e := a.entities.get_entity(wid)
	if e.is_empty():
		return false
	if str(e.get("recipe", "")) == recipe:
		return true
	_spend(c, HAND_S)
	var r := a.request_craft_choose(PID, wid, recipe)
	if not r.get("ok", false):
		print("     ! %s can't be chosen: %s" % [recipe, str(r.get("reason", ""))])
	return r.get("ok", false)


## Work a steps workpiece to its end, holding for each stage the first
## carried tool that does it. The last answer.
static func _work(c: Dictionary, wid: int, n := 80) -> Dictionary:
	var a: GameAuthority = c["a"]
	var r := {}
	for i in n:
		var e := a.entities.get_entity(wid)
		if e.is_empty():
			return r
		if Workpieces.asks(a, PID, e):   # an optional step: done when it can be, else left out by the same held click
			_spend(c, HAND_S)
			if not a.request_craft_orient(PID, wid, Workpieces.APPLY).get("ok", false):
				r = _swing(c, wid, Workpieces.SKIP_S)
				if r.get("completed", false) or not r.get("ok", false):
					return r
				continue
			e = a.entities.get_entity(wid)
		var need := str(Crafting.current_stage(e).get("tool", ""))
		if need != "":
			var held := ""
			var inv := a.inventory(PID)
			for k in Inventory.hotbar_size(inv):
				var st = inv["hotbar"][k]
				if held == "" and st != null and ToolDefs.tool_data(str(st["item"])).has(need):
					held = str(st["item"])
					a.request_select(PID, k)
			if held == "":
				return {"ok": false, "reason": "no tool carried that can %s" % need}
		var secs := maxf(0.3, Workpieces.swing_seconds(a, PID, e))
		r = _swing(c, wid, secs)
		if r.get("completed", false):
			return r
		if not r.get("ok", false):
			return r
	return r


## Strike a pattern to its outline, edge first, the cell least likely to cost
## the outline each time, as a careful player would. The last answer.
static func _pattern(c: Dictionary, wid: int) -> Dictionary:
	var a: GameAuthority = c["a"]
	var last := {}
	for guard in 400:
		var e := a.entities.get_entity(wid)
		if e.is_empty():
			break
		var hit := -1
		var best := 2.0
		var tq: float = a.held_tool(PID)[1]
		for y in int(e["h"]):
			for x in int(e["w"]):
				if Crafting.cell(e, x, y) == "#" and Crafting.outline(e, x, y) == "." and Crafting.on_edge(e, x, y):
					var risk := float(Crafting.strike_risk(e, y * int(e["w"]) + x, tq)["outline"])
					if risk < best:
						best = risk
						hit = y * int(e["w"]) + x
		if hit < 0:
			break
		c["t"].tick(5000)
		_spend(c, maxf(0.3, Workpieces.swing_seconds(a, PID, e)))
		last = a.request_craft_strike(PID, wid, hit)
		if not last.get("ok", false) and not last.get("ruined", false):
			break
	return last


## Weave or twist a workpiece cell by cell, each the way the recipe wants.
static func _weave(c: Dictionary, wid: int) -> Dictionary:
	var a: GameAuthority = c["a"]
	var r := {}
	for i in 400:
		var e := a.entities.get_entity(wid)
		if e.is_empty() or not e.has("woven") or Weaving.current_row(e) < 0:
			return r
		var cell := str(e["woven"]).find(" ")
		var over := Weaving.target(Crafting.recipe_of(e), e, cell) == "X"
		c["t"].tick(2000)
		_spend(c, maxf(0.3, Workpieces.swing_seconds(a, PID, e)))
		r = a.request_craft_weave(PID, wid, cell, over)
		if r.get("completed", false) or r.get("ruined", false) or not r.get("ok", false):
			return r
	return r


## What the game would see this frame: the goals take it in as main does.
static func _observe(c: Dictionary) -> void:
	var a: GameAuthority = c["a"]
	var structure := Shelters.evaluate(a.world, _pos(c))
	(c["goals"] as ProgressGoals).observe(ProgressHints.facts(a, PID, {}, structure))


static func _goal(c: Dictionary, id: String) -> bool:
	return (c["goals"] as ProgressGoals).done.has(id)


static func _bench(c: Dictionary) -> Vector3i:
	var s: Vector3i = c["site"]
	return Vector3i(s.x + 5, s.y, s.z + 1)


# --- the meters: only in the run that has them on (tests/smoke_night3_survive.gd) -------


## Hunger, thirst, cold and the weather run for this player alone: the other
## tests' players step out for the run, and a death's cause is kept.
static func _meters_on(c: Dictionary) -> void:
	var a: GameAuthority = c["a"]
	var others: Dictionary = c["others"]
	for pid: int in a.players.keys():
		if pid != PID:
			others[pid] = a.players[pid]
			a.players.erase(pid)
	c["died"] = ""
	c["low"] = {"core": 99.0, "water": 999.0, "kcal": 99999.0, "health": 999.0, "awake": 0.0, "wet": 0.0}
	c["did"] = {"sips": 0, "trips": 0, "eggs": 0, "roots": 0, "warm_h": 0.0, "sleeps": 0, "slept_h": 0.0, "cold_wakes": 0, "wood": 0,
		"ash_clears": 0, "relights": 0}
	var on_died := func(pid: int, cause: String, at: Vector3) -> void:
		if pid == PID:
			c["died"] = "%s at %s, by (%d, %d)" % [cause, a.clock.label(), roundi(at.x), roundi(at.z)]
	c["on_died"] = on_died
	a.player_died.connect(on_died)


static func _meters_off(c: Dictionary) -> void:
	var a: GameAuthority = c["a"]
	var others: Dictionary = c["others"]
	for pid: int in others:
		a.players[pid] = others[pid]
	if c.has("on_died"):
		a.player_died.disconnect(c["on_died"])


## False once the player has died (only the run with the meters on can).
static func _alive(c: Dictionary) -> bool:
	return not c["meters"] or str(c["died"]) == ""


## The worst each meter has been, for the end's checks.
static func _track(c: Dictionary) -> void:
	if not _alive(c):
		return
	var v := (c["a"] as GameAuthority).vitals(PID)
	var low: Dictionary = c["low"]
	for k: String in ["core", "water", "kcal", "health"]:
		low[k] = minf(float(low[k]), float(v[k]))
	for k: String in ["awake", "wet"]:
		low[k] = maxf(float(low[k]), float(v[k]))


## The meters in a line, for the log.
static func _body(c: Dictionary) -> String:
	if not _alive(c):
		return "dead: " + str(c["died"])
	var v := (c["a"] as GameAuthority).vitals(PID)
	return "body %.1f, water %d, %d kcal, %.0f h awake, health %d" % [float(v["core"]), roundi(float(v["water"])), roundi(float(v["kcal"])),
		float(v["awake"]), roundi(float(v["health"]))]


static func _fire_lit(c: Dictionary) -> bool:
	var f := (c["a"] as GameAuthority).entities.get_entity(int(c["fire"]))
	return not f.is_empty() and str(f["stage"]) in Fires.LIT


## Stand a step from the fire.
static func _by_fire(c: Dictionary) -> void:
	var fb := _fire_block(c)
	var a: GameAuthority = c["a"]
	var at := Vector3(fb.x + 0.5, a.world.surface_block_y(fb.x, fb.z + 1) + 1, fb.z + 1.5)
	if _pos(c).distance_to(at) > 0.5:
		_walk(c, at)


## Feed the fire when it burns low, while the camp has raw timber.
static func _mind_fire(c: Dictionary, below_h := 2.5, n := 3) -> void:
	var a: GameAuthority = c["a"]
	if _feedable(c) and Fires.hours_left(a.entities.get_entity(int(c["fire"]))) < below_h:
		_feed(c, n)


## Whether wood put on the fire now would do any good: it is lit, the camp
## has raw timber, the pit isn't choked with ash (nothing new catches then)
## and it isn't being left to burn out for its ash to be cleared.
static func _feedable(c: Dictionary) -> bool:
	var f := (c["a"] as GameAuthority).entities.get_entity(int(c["fire"]))
	return _fire_lit(c) and not Fires.choked(f) and not bool(c.get("burn_out", false)) and _owned(c, "billet") > 0


## The fire is cold: it never caught, burned out, or the rain put it out.
static func _fire_cold(c: Dictionary) -> bool:
	var f := (c["a"] as GameAuthority).entities.get_entity(int(c["fire"]))
	return not f.is_empty() and str(f["stage"]) in ["laid", "out"]


## How full of ash the fire pit is: 1 chokes it (the target box shows both
## weights).
static func _ash_share(c: Dictionary) -> float:
	var f := (c["a"] as GameAuthority).entities.get_entity(int(c["fire"]))
	return 0.0 if f.is_empty() else Fires.ash_kg(f) / float(Fires.cfg()["ash_max_kg"])


## What a player does between two jobs once a meter warns: warm up by the
## fire, drink at the stream, eat. Nothing in the run without meters. False
## when the player has died.
static func _tend(c: Dictionary) -> bool:
	if not c["meters"]:
		return true
	var a: GameAuthority = c["a"]
	for guard in 6:
		if not _alive(c):
			return false
		var v := a.vitals(PID)
		if not Survival.temp_stage(v).is_empty() and _fire_lit(c):
			_warm_up(c)
		elif not Survival.water_stage(v).is_empty() and float(c.get("dry_until", -1.0)) < a.clock.hours:
			if not _drink(c):
				c["dry_until"] = a.clock.hours + 2.0
		elif not Survival.food_stage(v).is_empty() and float(v["stomach"]) < 50.0 and float(c.get("no_food_until", -1.0)) < a.clock.hours:
			if not _forage_and_eat(c):
				c["no_food_until"] = a.clock.hours + 4.0
		else:
			break
	return _alive(c)


## By the fire until the cold warning is well gone, feeding it when it burns low.
static func _warm_up(c: Dictionary) -> void:
	var a: GameAuthority = c["a"]
	var warm := float(Survival.cfg("body")["normal_c"]) - 0.3
	for guard in 24:
		if not _alive(c) or not _fire_lit(c) or float(a.vitals(PID)["core"]) >= warm:
			break
		_mind_fire(c)
		_by_fire(c)
		_wait(c, 0.25)
		c["did"]["warm_h"] = float(c["did"]["warm_h"]) + 0.25


## The nearest safe water to the camp: flowing (a stream or the river, which
## never make you ill), with ground beside it to stand on. {"stand", "cell"},
## or {} when there is none within 260 m (looked for once).
static func _water(c: Dictionary) -> Dictionary:
	if c.has("water"):
		return c["water"]
	var w: VoxelWorld = (c["a"] as GameAuthority).world
	var s: Vector3i = c["site"]
	var found := {}
	for r in range(6, 262, 2):
		var best := 1e9
		for i in range(-r, r + 1, 2):
			for q: Vector2i in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				var x := s.x + q.x
				var z := s.z + q.y
				var ws := w.water_surface(x, z)
				if ws < 0 or Vector2(q).length() >= best or w.flow_at(x, z).length() <= 0.05 or UnsafeWater.is_unsafe(w, x, z) \
						or Salt.is_brine_water(w, x, z):
					continue
				var spot := _bank(w, x, z, ws)
				if not spot.is_empty():
					best = Vector2(q).length()
					found = spot
		if not found.is_empty():
			break
	c["water"] = found
	return found


## A dry place to stand beside water column (x, z) and the water cell to
## drink from, or {}.
static func _bank(w: VoxelWorld, x: int, z: int, ws: int) -> Dictionary:
	var cell := NO_SITE
	for my: int in [ws * 2 + 1, ws * 2]:
		if cell == NO_SITE and w.get_micro(x * 2, my, z * 2) == VoxelDefs.WATER:
			cell = Vector3i(x * 2, my, z * 2)
	if cell == NO_SITE:
		return {}
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx := x + d.x
		var nz := z + d.y
		if w.water_surface(nx, nz) >= 0:
			continue
		var gy := w.surface_block_y(nx, nz)
		if absi(gy - ws) > 1 or w.get_block(nx, gy + 1, nz) != VoxelDefs.AIR or w.get_block(nx, gy + 2, nz) != VoxelDefs.AIR:
			continue
		return {"stand": Vector3(nx + 0.5, gy + 1, nz + 0.5), "cell": cell}
	return {}


## Walk to the stream, drink until full and walk back. False when there was
## no water to drink.
static func _drink(c: Dictionary) -> bool:
	var a: GameAuthority = c["a"]
	var spot := _water(c)
	if spot.is_empty():
		print("     ! no flowing water within 260 m of the camp")
		return false
	var back := _pos(c)
	_walk(c, spot["stand"])
	var sips := 0
	var secs := float(Survival.cfg("hydration")["sip_seconds"])
	for i in 12:
		if not _alive(c) or float(a.vitals(PID)["water"]) >= 95.0:
			break
		c["t"].tick(3000)
		_spend(c, secs)
		var r := a.request_drink(PID, spot["cell"])
		if not r.get("ok", false):
			print("     ! a sip was refused: %s" % str(r.get("reason", r)))
			break
		sips += 1
	c["did"]["sips"] = int(c["did"]["sips"]) + sips
	c["did"]["trips"] = int(c["did"]["trips"]) + 1
	if _alive(c):
		_walk(c, back)
	return sips > 0


## Eat the carried foods the run trusts raw until `enough` kcal: how many portions.
static func _eat(c: Dictionary, enough: float) -> int:
	var a: GameAuthority = c["a"]
	var n := 0
	for item: String in RAW_FOODS:
		for i in 24:
			if not _alive(c) or float(a.vitals(PID)["kcal"]) >= enough or not _hold(c, item):
				break
			_spend(c, HAND_S)
			if not a.request_eat(PID, _addr(c, item)).get("ok", false):
				break   # full for now
			n += 1
			var key := "eggs" if item == "bird_egg" else "roots"
			c["did"][key] = int(c["did"][key]) + 1
	return n


## Eggs from the nearest nests (a tap of E on each), eaten raw until hunger
## is well behind or the stomach is full; cattail roots dug with the digging
## stick when no nest is left. False when nothing was eaten.
static func _forage_and_eat(c: Dictionary) -> bool:
	var a: GameAuthority = c["a"]
	var v := a.vitals(PID)
	var enough := float(Survival.cfg("nutrition")["stages"][0]["below"]) + 900.0
	var back := _pos(c)
	var s: Vector3i = c["site"]
	var camp := Vector3(s.x + 3.5, s.y + 1, s.z + 1.5)
	if not c.has("picked"):
		c["picked"] = {}
	var skip: Dictionary = c["picked"]
	for item: String in RAW_FOODS:
		if _owned(c, item) > _count(c, item):
			_fetch(c, item)
	var ate := _eat(c, enough)
	for guard in 10:
		v = a.vitals(PID)
		if not _alive(c) or float(v["kcal"]) >= enough or float(v["stomach"]) > 85.0:
			break
		if _free_slots(c) < 1:
			_stash(c, BLADES + ["digging_stick_improvised"])
		var want := func(x: Dictionary) -> bool:
			var sp := str(x["species"])
			return (sp.ends_with("_nest") or (sp == "cattail" and _owned(c, "digging_stick_improvised") > 0)) \
				and PlantGrowth.ready(x, a.clock.hours) and not Gathering.plant_picked(x) \
				and Vector2(x["pos"].x - camp.x, x["pos"].z - camp.z).length() < 300.0
		# Nests first: they are dry ground, and cattails mean wading.
		var nest := _nearest(c, "plant", _pos(c), func(x: Dictionary) -> bool: return str(x["species"]).ends_with("_nest") and want.call(x), skip)
		if nest.is_empty():
			nest = _nearest(c, "plant", _pos(c), want, skip)
		if nest.is_empty():
			break
		skip[int(nest["id"])] = true
		_walk_to(c, nest, Vector3.ZERO)
		if str(nest["species"]) == "cattail":
			if _count(c, "digging_stick_improvised") < 1:
				_fetch(c, "digging_stick_improvised", 1)
			if _hold(c, "digging_stick_improvised"):
				for i in Gathering.dig_plant_swings(nest, "digging_stick_improvised") + 1:
					var rd := _swing(c, int(nest["id"]))
					if rd.get("completed", false) or not rd.get("ok", false):
						break
		else:
			var r := _use(c, int(nest["id"]))
			if not r.get("ok", false):
				print("     ! a nest gave nothing: %s" % str(r.get("reason", r)))
		ate += _eat(c, enough)
	if _alive(c):
		_walk(c, back)
	return ate > 0


## Lie down for the night: in the hut once it stands, by the fire before.
static func _lie_down(c: Dictionary) -> bool:
	var a: GameAuthority = c["a"]
	_mind_fire(c, 9.0, 4)   # wood for the hours asleep
	if c.has("hut"):
		_walk(c, c["hut"])
	else:
		_by_fire(c)
	var r := a.request_sleep(PID)
	if r.get("ok", false):
		c["did"]["sleeps"] = int(c["did"]["sleeps"]) + 1
	else:
		print("     ! couldn't lie down to sleep: %s" % str(r.get("reason", r)))
	return r.get("ok", false)


## Live at the camp until game hour `until_h`: the fire fed, warming up when
## cold, a walk to the stream when thirsty, eggs when hungry, more wood cut by
## day, asleep by night, and otherwise resting by the fire.
static func _live_until(c: Dictionary, until_h: float) -> void:
	var a: GameAuthority = c["a"]
	var fa := Survival.cfg("fatigue")
	for guard in 4000:
		if a.clock.hours >= until_h or not _alive(c):
			break
		var v := a.vitals(PID)
		var h := a.clock.hour_of_day()
		var night := h >= ProgressGoals.NIGHT_FROM or h < ProgressGoals.NIGHT_TO
		var slice := minf(0.25, until_h - a.clock.hours)
		if bool(v.get("asleep", false)):
			if _feedable(c) and Fires.hours_left(a.entities.get_entity(int(c["fire"]))) < 0.75:
				a.request_wake(PID)   # the fire is burning low
				continue
			if float(v["awake"]) <= 0.0:
				a.request_wake(PID)   # rested: sleep goes on past 0 h now, so the player gets up
				continue
			_wait(c, slice)
			c["did"]["slept_h"] = float(c["did"]["slept_h"]) + slice
			var woke := a.vitals(PID)
			if not bool(woke.get("asleep", false)) and float(woke["core"]) < float(fa["wake_below_core_c"]) + 0.05:
				c["did"]["cold_wakes"] = int(c["did"]["cold_wakes"]) + 1
			continue
		# The pit's ash (`_restart_fire`): a cold fire is cleared and lit again
		# once no rain falls on it, and a pit half full in the morning is left
		# to burn out for that, since ash can't be cleared from under a fire.
		if _fire_cold(c) and float(c.get("no_fire_until", -1.0)) < a.clock.hours and not Weather.falls_on_fire(a, a.entities.get_entity(int(c["fire"]))):
			if _restart_fire(c):
				continue
			c["no_fire_until"] = a.clock.hours + 2.0
		elif not night and h >= ASH_FROM_H and h < ASH_TO_H and _fire_lit(c) and not bool(c.get("burn_out", false)) \
				and _ash_share(c) >= ASH_CLEAR_SHARE and float(c.get("keep_fire_until", -1.0)) < a.clock.hours:
			c["burn_out"] = true
			_note(c, "the pit is %d%% full of ash: the fire is left to burn out, to clear it" % roundi(_ash_share(c) * 100.0))
		_mind_fire(c)
		if not Survival.temp_stage(v).is_empty() and _fire_lit(c):
			_by_fire(c)
			_wait(c, slice)
			c["did"]["warm_h"] = float(c["did"]["warm_h"]) + slice
			continue
		if not Survival.water_stage(v).is_empty() and float(c.get("dry_until", -1.0)) < a.clock.hours:
			if _drink(c):
				continue
			c["dry_until"] = a.clock.hours + 2.0
		if not night:
			if not Survival.food_stage(v).is_empty() and float(v["stomach"]) < 50.0 and float(c.get("no_food_until", -1.0)) < a.clock.hours:
				if _forage_and_eat(c):
					continue
				c["no_food_until"] = a.clock.hours + 4.0
			if _owned(c, "billet") < 8 and float(c.get("no_wood_until", -1.0)) < a.clock.hours:
				var had := _owned(c, "billet")
				_stash(c, BLADES)
				if _hold_any(c, AXES) == "":
					_fetch(c, "hafted_stone_axe", 1)
				var got := _cut_timber(c, 14)
				c["did"]["wood"] = int(c["did"]["wood"]) + maxi(0, got - had)
				if got > had:
					continue
				c["no_wood_until"] = a.clock.hours + 6.0
		elif float(v["awake"]) >= float(fa["min_to_sleep"]) + 2.0 and float(v["core"]) >= float(fa["sleep_min_core_c"]) + 0.5:
			if _lie_down(c):
				continue
		_by_fire(c)
		_wait(c, slice)


## The first night with the meters on: asleep in the hut, the fire fed before
## lying down, and still burning in the morning.
static func _first_night_asleep(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	_live_until(c, 24.0 + ProgressGoals.NIGHT_TO + 0.5)
	if not _alive(c):
		return false
	_observe(c)
	t.check(_fire_lit(c), "the fire still burns in the morning (%s; fed %d lengths in all)" % [a.clock.label(), int(c["fed"])])
	t.check(_goal(c, "night_fire"), "goal: Keep a fire going through the night")
	_note(c, "the morning after the first night (%.1f h asleep)" % float(c["did"]["slept_h"]))
	return _fire_lit(c)


## Day 2, the second night and day 3, to nightfall.
static func _to_the_third_night(c: Dictionary) -> bool:
	var a: GameAuthority = c["a"]
	for day_end: float in [24.0 + ProgressGoals.NIGHT_FROM, 48.0 + ProgressGoals.NIGHT_TO + 0.5, 48.0 + ProgressGoals.NIGHT_FROM]:
		_live_until(c, day_end)
		if not _alive(c):
			return false
		_note(c, "still at the camp")
	if bool(a.vitals(PID).get("asleep", false)):
		a.request_wake(PID)
	return true


## The run in the rain's morning of day 2 (chosen by Block on a card,
## 2026-12-26): the weather is held at rain over the camp. The fire stands in
## the open, so it soaks and goes out however much wood is on it, and the
## player beside it gets wet. It has no tinder left, so still in the rain it
## scoops the cold pit's ash out (`_clear_ash`), peels new bark and shreds
## it, then waits under the hut's roof, where the rain no longer wets it.
## When the rain stops it lays the tinder on the fire place with dry sticks
## and raw timber, drills the fire alight again and dries off beside it.
static func _rain_spell(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	c["keep_fire_until"] = 24.0 + RAIN_FROM_H + 3.0   # this morning the rain sees to the fire
	_live_until(c, 24.0 + RAIN_FROM_H)
	if not _alive(c):
		return false
	if bool(a.vitals(PID).get("asleep", false)):
		a.request_wake(PID)
	_mind_fire(c, 4.0, 4)   # nobody can say it went out for want of wood
	var f := a.entities.get_entity(int(c["fire"]))
	Climate.set_weather_override(RAIN_KIND)
	var wx := Weather.report(a.clock.hours, 0.0, Weather.place(a.world, f["pos"]))
	var falling := float(wx["precip"]) > 0.0 and str(wx["kind"]) == "rain"
	t.check(_fire_lit(c) and falling and Weather.falls_on_fire(a, f), "rain sets in over the camp at %s and falls on the burning fire, which stands in the open (%s, %s, %.1f h of wood on it)" % [
		a.clock.label(), str(wx["name"]), Fires.stage_name(f), Fires.hours_left(f)])
	if not _fire_lit(c) or not falling:
		return false
	# Beside the fire in the rain until it is out.
	var out_h := float(Weather.fx()["fire_out_h"]) / float(wx["precip"])
	var wet_before := float(a.vitals(PID)["wet"])
	var wood_h := Fires.hours_left(f)
	var from := a.clock.hours
	_by_fire(c)
	for guard in ceili((out_h + 1.0) / 0.25):
		if not _alive(c) or str(f["stage"]) == "out":
			break
		wood_h = Fires.hours_left(f)
		_wait(c, 0.25)
	if not _alive(c):
		return false
	var took := a.clock.hours - from
	var wet_rain := float(a.vitals(PID)["wet"])
	t.check(str(f["stage"]) == "out" and wood_h > 0.5 and took >= out_h - 0.01 and took <= out_h + 0.5,
		"the rain puts the fire out after %.2f h (%.2f h at this rain by data/climate.json), with %.1f h of wood still on it" % [took, out_h, wood_h])
	_observe(c)
	t.check(wet_rain >= wet_before + 10.0 and not Survival.wet_stage(a.vitals(PID)).is_empty(), "the player beside it is %s: wetness %d, from %d" % [
		Survival.wet_name(a.vitals(PID)).to_lower(), roundi(wet_rain), roundi(wet_before)])
	_note(c, "the rain has put the fire out")
	# Still in the rain, what can be done for the fire is done: the cold pit's
	# ash cleared and new tinder made.
	_clear_ash(c)
	var tinder := _alive(c) and _new_tinder(c)
	if not _alive(c):
		return false
	var wet_work := float(a.vitals(PID)["wet"])
	t.check(tinder and wet_work > wet_rain, "that work in the rain leaves it %s (wetness %d)" % [Survival.wet_name(a.vitals(PID)).to_lower(), roundi(wet_work)])
	# Under the roof while it rains on.
	_walk(c, c["hut"])
	var wet_in := float(a.vitals(PID)["wet"])
	_wait(c, RAIN_ROOF_H)
	if not _alive(c):
		return false
	var wet_roof := float(a.vitals(PID)["wet"])
	var roof_rate := (wet_in - wet_roof) / RAIN_ROOF_H
	var still := Weather.precip(a.clock.hours, Weather.place(a.world, _pos(c))) > 0.0
	t.check(still and wet_roof <= wet_in, "under the hut's roof the rain no longer wets it: wetness %d to %d in %.1f h while it rains on" % [
		roundi(wet_in), roundi(wet_roof), RAIN_ROOF_H])
	# The rain stops: an overcast, dry afternoon.
	Climate.set_weather_override(AFTER_RAIN_KIND)
	t.check(not Weather.falls_on_fire(a, f) and Weather.precip(a.clock.hours, Weather.place(a.world, f["pos"])) <= 0.0, "the rain stops at %s" % a.clock.label())
	var relit := _relight(c)
	if not _alive(c):
		return false
	var wet_lit := float(a.vitals(PID)["wet"])
	var dry_h := _dry_off(c) if relit else -1.0
	var v := a.vitals(PID)
	var fire_rate := float(c["did"].get("dry_rate", 0.0))
	t.check(relit and dry_h > 0.0 and Survival.wet_stage(v).is_empty() and fire_rate > roof_rate, "by the fire again it is dry after %.2f h (wetness %d to %d), and dries faster there than under the roof with no fire (%.0f against %.0f an hour); body %s" % [
		dry_h, roundi(wet_lit), roundi(float(v["wet"])), fire_rate, roof_rate, Units.temp(float(v["core"]))])
	Climate.set_weather_override("")   # the natural weather again
	_note(c, "dry again by the fire lit after the rain")
	return relit and _alive(c)


## A cold fire made good again: the pit's ash scooped out when there is
## enough to matter, then new tinder and the drill.
static func _restart_fire(c: Dictionary) -> bool:
	if _ash_share(c) >= 0.25:
		_clear_ash(c)
	return _alive(c) and _relight(c)


## The cold pit's ash scooped out with a wooden spade, carved first from a
## length of raw timber when the camp has none. What lay unburnt on the fire
## comes off before it (E), as the game asks; the last scoop is the one that
## empties the pit, since a swing at an empty pit fills it in.
static func _clear_ash(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var fid := int(c["fire"])
	var f := a.entities.get_entity(fid)
	var ash := Fires.ash_kg(f)
	if _owned(c, "wooden_spade") < 1:
		_stash(c, ["chert_flake"])
		if _count(c, "chert_flake") < 1:
			_fetch(c, "chert_flake", 1)
		var tries := 0
		for attempt in 4:
			if _count(c, "wooden_spade") > 0:
				break
			tries += 1
			_fetch(c, "billet", 1)
			var wid := _lay(c, "billet", _bench(c))
			if wid < 0 or not _choose(c, wid, "wooden_spade") or not _hold(c, "chert_flake"):
				break
			var r := _pattern(c, wid)
			if not r.get("completed", false) and not a.entities.get_entity(wid).is_empty():
				a.request_craft_take_back(PID, wid)
		t.check(_count(c, "wooden_spade") == 1, "a wooden spade carved from a length of raw timber with a flake, for the fire's ash (%d tries)" % tries)
	_stash(c, ["wooden_spade"])
	_fetch(c, "wooden_spade", 1)
	_walk_by(c, _fire_block(c))
	var off := 0
	for i in 24:
		if (f["lay"] as Array).is_empty() and (f["tinder"] as Dictionary).is_empty():
			break
		var r := _use(c, fid)
		if str(r.get("action", "")) != "take_back":
			break
		off += 1
	var scoops := 0
	var r2 := {}
	if _hold(c, "wooden_spade"):
		for i in 40:
			if Fires.ash_kg(f) <= 0.0001:
				break
			r2 = _swing(c, fid, 0.6)
			if not r2.get("ok", false):
				break
			scoops += 1
	var kept := _count(c, "wood_ash")
	var still := not a.entities.get_entity(fid).is_empty()
	t.check(still and scoops > 0 and Fires.ash_kg(f) <= 0.0001, "the cold pit's ash is scooped out with the spade: %s in %d scoops, %d wood ash kept, %d unburnt pieces taken off first (%s)" % [
		Units.mass(ash), scoops, kept, off, str(r2.get("reason", ""))])
	_stash(c, [])
	_note(c, "the fire pit cleared of ash")
	if still and Fires.ash_kg(f) <= 0.0001:
		c["did"]["ash_clears"] = int(c["did"]["ash_clears"]) + 1
		return true
	return false


## New tinder for a fire to be lit again (the one bundle went into the first
## fire): a sheet of birch bark peeled with a flake and shredded by hand.
static func _new_tinder(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	_stash(c, ["chert_flake"])
	if _count(c, "chert_flake") < 1:
		_fetch(c, "chert_flake", 1)
	var r := _peel_bark(c)
	t.check(_count(c, "birch_bark") >= 1, "a flake peels a new sheet of birch bark for tinder (%s)" % str(r.get("reason", "")))
	r = _shred_tinder(c)
	var dryness := 0.0
	if _hold(c, "tinder_bundle"):
		var st = Inventory.get_slot(a.inventory(PID), _addr(c, "tinder_bundle"))
		dryness = Fires.tinder_dryness(_mat(st), _cond(st))
	t.check(r.get("completed", false) and _count(c, "tinder_bundle") == 1 and dryness > 0.0, "and it shreds into a tinder bundle that will take an ember (%d%% dry; %s)" % [roundi(dryness), str(r.get("reason", ""))])
	_stash(c, [])
	return _owned(c, "tinder_bundle") >= 1


## Light the cold fire: new tinder unless the camp has a bundle ready, dry
## sticks and raw timber on the fire place, and the drill, a new one if the
## first has worn out.
static func _relight(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var fid := int(c["fire"])
	var f := a.entities.get_entity(fid)
	var r := {}
	if _owned(c, "tinder_bundle") < 1:
		_new_tinder(c)
	if _owned(c, "fire_drill") < 1:
		_fetch(c, "stick")
		r = _carve_drill(c)
		t.check(r.get("completed", false) and _count(c, "fire_drill") == 1, "the first fire drill has worn out, so two dry sticks and a flake make another (%s)" % str(r.get("reason", "")))
	_stash(c, ["tinder_bundle", "fire_drill"])
	_fetch(c, "tinder_bundle", 1)
	_fetch(c, "fire_drill", 1)
	_fetch(c, "stick", 4)
	if _count(c, "stick") < 3:
		_gather(c, "stick", 4, [], ["deadwood"])
	_fetch(c, "billet", 3)
	_walk_by(c, _fire_block(c))
	r = {}
	if _hold(c, "tinder_bundle"):
		_spend(c, HAND_S)
		r = a.request_place(PID, "", _ent(fid))
	t.check(r.get("ok", false) and str(f["stage"]) == "laid", "the new tinder goes onto the cold fire place (%s%s)" % [Fires.stage_name(f), "; " + str(r["reason"]) if r.has("reason") else ""])
	var laid := 0
	for item: String in ["stick", "billet"]:
		if _hold(c, item):
			for i in 3:
				_spend(c, HAND_S)
				laid += int(a.request_place(PID, "", _ent(fid)).get("ok", false))
	var strokes := 0
	var r2 := {}
	if _hold(c, "fire_drill"):
		for i in 200:
			strokes += 1
			r2 = _swing(c, fid, 0.6)
			if r2.get("lit", false) or not r2.get("ok", false):
				break
	_sync(c)
	_observe(c)
	t.check(r2.get("lit", false) and _fire_lit(c), "the fire drill lights it again (%d strokes, %d pieces laid on, %s)" % [strokes, laid, str(r2.get("reason", ""))])
	if _fire_lit(c):
		c["did"]["relights"] = int(c["did"]["relights"]) + 1
		c["burn_out"] = false
		_mind_fire(c, 4.0, 3)
	_note(c, "the fire lit again, with %.1f h of wood on it" % Fires.hours_left(f))
	return _fire_lit(c)


## By the fire until the clothes are dry, feeding it when it burns low: the
## game hours it took, or -1 when they never dried.
static func _dry_off(c: Dictionary) -> float:
	var a: GameAuthority = c["a"]
	var from := a.clock.hours
	_by_fire(c)
	for guard in 32:
		if not _alive(c) or not _fire_lit(c):
			return -1.0
		if Survival.wet_stage(a.vitals(PID)).is_empty():
			return a.clock.hours - from
		_mind_fire(c)
		_by_fire(c)
		var wet := float(a.vitals(PID)["wet"])
		_wait(c, 0.25)
		if not c["did"].has("dry_rate"):
			c["did"]["dry_rate"] = (wet - float(a.vitals(PID)["wet"])) / 0.25   # the first quarter hour by the fire
		c["did"]["warm_h"] = float(c["did"]["warm_h"]) + 0.25
	return -1.0


## What the run with the meters on has to show at nightfall on day 3.
static func _wrap_up_meters(c: Dictionary, ok: bool) -> void:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var did: Dictionary = c["did"]
	var low: Dictionary = c["low"]
	var died := str(c["died"])
	t.check(ok and died == "", "with hunger, thirst, cold and the weather on, the player is alive when the third night falls (%s)" % (
		"it never died" if died == "" else "it died of " + died))
	if died != "":
		return
	var v := a.vitals(PID)
	var past := PackedStringArray()
	for pair: Array in [[Survival.temp_stage(v), "body"], [Survival.water_stage(v), "hydration"], [Survival.food_stage(v), "nutrition"],
			[Survival.rest_stage(v), "fatigue"], [Survival.health_stage(v), "health"]]:
		var st: Dictionary = pair[0]
		if not st.is_empty() and st != (Survival.cfg(str(pair[1]))["stages"] as Array)[0]:
			past.append(str(st["name"]))
	t.check(ok and past.is_empty(), "and well: %s, %s, %s, %s, %s; no meter is past its first warning (%s)" % [
		Survival.temp_name(v), Survival.water_name(v), Survival.food_name(v), Survival.rest_name(v), Survival.health_name(v), _body(c)])
	t.check(int(did["sips"]) > 0 and int(did["sleeps"]) >= 2, "it drank at the stream (%d sips on %d walks there), ate %d raw eggs and %d cattail roots, cut %d more lengths of wood, warmed up by the fire for %.1f h and slept %d times (%.1f h, woken by the cold %d times)" % [
		int(did["sips"]), int(did["trips"]), int(did["eggs"]), int(did["roots"]), int(did["wood"]), float(did["warm_h"]), int(did["sleeps"]), float(did["slept_h"]), int(did["cold_wakes"])])
	var f := a.entities.get_entity(int(c["fire"]))
	t.check(not f.is_empty() and str(f["stage"]) in Fires.BURNING and (not c["rain"] or int(did["relights"]) > 0), "and its fire burns at nightfall on day 3 (%s, %.1f h of wood on it, %s of ash): the pit was cleared of ash %d times and the fire lit again %d times" % [
		Fires.stage_name(f), Fires.hours_left(f), Units.mass(Fires.ash_kg(f)), int(did["ash_clears"]), int(did["relights"])])
	print("     . the worst of the three days: body %.1f, water %d, %d kcal, %.0f h awake, health %d, wetness %d" % [
		float(low["core"]), roundi(float(low["water"])), roundi(float(low["kcal"])), float(low["awake"]), roundi(float(low["health"])), roundi(float(low["wet"]))])
	print("     . %.1f game hours of work, %.1f of walking, %.1f resting or asleep" % [float(c["work_s"]) / 120.0, float(c["walk_s"]) / 120.0, float(c["wait_h"])])


# --- the road ---------------------------------------------------------------------------


## Step 1 of "Your first day": sticks under the trees, and one snapped into a
## rough digging stick with bare hands.
static func _sticks_and_digging_stick(c: Dictionary) -> bool:
	var t = c["t"]
	var n := _gather(c, "stick", 8, [], ["deadwood"])
	t.check(n >= 8, "dry fallen sticks picked up under the trees (%d)" % n)
	if n < 8:
		return false
	var wid := _lay(c, "stick", _bench(c))
	var r := {}
	if wid >= 0 and _choose(c, wid, "improvised_digging_stick"):
		r = _work(c, wid)
	t.check(r.get("completed", false) and _count(c, "digging_stick_improvised") == 1,
		"a stick snapped by hand into a rough digging stick (%s)" % str(r.get("reason", "")))
	_note(c, "sticks and a rough digging stick")
	return r.get("completed", false)


## Nettle stalks, picked early and left on the ground at the camp for the
## cordage: one length binds the axe, two hang the door.
static func _nettles(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var skip := {}
	for guard in 12:
		if _count(c, "nettle_stalks") >= 12:
			break
		var p := _nearest(c, "plant", _pos(c), func(x: Dictionary) -> bool:
			return str(x["species"]) == "nettle" and PlantGrowth.ready(x, a.clock.hours) and not Gathering.plant_picked(x), skip)
		if p.is_empty():
			break
		skip[int(p["id"])] = true
		_walk_to(c, p, Vector3.ZERO)
		_use(c, int(p["id"]))
	var n := _count(c, "nettle_stalks")
	t.check(n >= 12, "nettle stalks gathered with E for three lengths of cordage (%d)" % n)
	_stash(c, ["stick"])
	_sync(c)
	_note(c, "nettle stalks left at the camp")
	return n >= 12


## A hard cobble from the bank, held and struck against solid rock into a
## hammerstone (Block, 2026-12-28: "Just hit it").
static func _hammerstone(c: Dictionary) -> bool:
	var t = c["t"]
	var rock: Vector3i = c["rock"]
	var n := _gather(c, "chert_nodule", 1, HARD, ["sound"], Vector3(rock) + Vector3(0.5, 1, 0.5))
	var r := {}
	if n >= 1 and _hold(c, "chert_nodule", HARD):
		_walk_by(c, rock)
		for i in StoneStriking.blows_needed():
			t.tick(5000)
			_spend(c, SWING_S)
			r = (c["a"] as GameAuthority).request_swing(PID, _top(rock))
	t.check(r.get("completed", false) and _count(c, "hammerstone") == 1,
		"a hard cobble struck on solid rock becomes a hammerstone (%d cobble, %s)" % [n, str(r.get("reason", ""))])
	_note(c, "a hammerstone")
	return r.get("completed", false)


## Sharp flakes, a hand axe and an axe head knapped from stones that flake.
## A knap that breaks is tried again on the next stone, as a player would.
static func _stone_tools(c: Dictionary) -> bool:
	var t = c["t"]
	var rock: Vector3i = c["rock"]
	var by_rock := Vector3(rock) + Vector3(0.5, 1, 0.5)
	_gather(c, "chert_nodule", 4, FLAKING, ["sound"], by_rock)
	# Flakes: four blows of the hammerstone.
	var r := {}
	var wid := _lay(c, "chert_nodule", rock, FLAKING)
	if wid >= 0 and _choose(c, wid, "sharp_flakes"):
		r = _work(c, wid)
	t.check(r.get("completed", false) and _count(c, "chert_flake") == 3, "a stone laid on the rock gives 3 sharp flakes under the hammerstone (%s)" % str(r.get("reason", "")))
	if _count(c, "chert_flake") < 1:
		return false
	var tries := {}
	for out: Array in [["hand_axe", "stone_hand_axe"], ["axe_head", "stone_axe_head"]]:
		tries[out[0]] = 0
		for attempt in 5:
			if _count(c, str(out[1])) > 0:
				break
			tries[out[0]] = int(tries[out[0]]) + 1
			if _free_slots(c) < 3:
				_stash(c, ["hammerstone", "chert_nodule", "stone_hand_axe", "stone_axe_head"])   # a broken knap's core and flakes
			if _addr(c, "chert_nodule", FLAKING) == "":
				_gather(c, "chert_nodule", 3, FLAKING, ["sound"], by_rock)
			wid = _lay(c, "chert_nodule", rock, FLAKING)
			if wid < 0 or not _choose(c, wid, str(out[0])) or not _hold(c, "hammerstone"):
				break
			r = _pattern(c, wid)
			if not r.get("completed", false) and not (c["a"] as GameAuthority).entities.get_entity(wid).is_empty():
				(c["a"] as GameAuthority).request_craft_take_back(PID, wid)   # stuck: abandon it
	t.check(_count(c, "stone_hand_axe") == 1, "a stone hand axe knapped to its outline (%d tries)" % int(tries["hand_axe"]))
	t.check(_count(c, "stone_axe_head") == 1, "a stone axe head knapped to its outline (%d tries)" % int(tries["axe_head"]))
	_observe(c)
	t.check(_goal(c, "stone_tool"), "goal: Make a stone tool")
	_stash(c, ["chert_flake", "stone_hand_axe"])
	_fetch(c, "stick", 8)
	_note(c, "flakes, a hand axe and an axe head")
	return _count(c, "stone_hand_axe") == 1 and (_count(c, "stone_axe_head") == 1 or _fetch(c, "stone_axe_head") == 1)


## An axe haft carved from a stick with a flake.
static func _haft(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	_stash(c, ["chert_flake", "stone_hand_axe", "stick"])
	_fetch(c, "chert_flake", 2)   # set down at the camp while the hands were full of stones
	var tries := 0
	for attempt in 5:
		if _count(c, "haft") > 0:
			break
		tries += 1
		if _count(c, "stick") < 3:
			_gather(c, "stick", 8, [], ["deadwood"])
		var wid := _lay(c, "stick", _bench(c))
		if wid < 0 or not _choose(c, wid, "haft") or not _hold(c, "chert_flake"):
			break
		var r := _pattern(c, wid)
		if not r.get("completed", false) and not a.entities.get_entity(wid).is_empty():
			a.request_craft_take_back(PID, wid)
	t.check(_count(c, "haft") == 1, "an axe haft carved from a stick with a flake (%d tries)" % tries)
	_note(c, "an axe haft")
	return _count(c, "haft") == 1


## Birch bark shredded into tinder, and a fire drill carved from two dry sticks.
static func _fire_makings(c: Dictionary) -> bool:
	var t = c["t"]
	var r := _peel_bark(c)
	t.check(_count(c, "birch_bark") >= 1, "a flake peels a sheet of birch bark off a standing birch (%s)" % str(r.get("reason", "")))
	r = _shred_tinder(c)
	t.check(r.get("completed", false) and _count(c, "tinder_bundle") == 1, "the bark shredded by hand into a tinder bundle (%s)" % str(r.get("reason", "")))
	r = _carve_drill(c)
	t.check(r.get("completed", false) and _count(c, "fire_drill") == 1, "two dry sticks and a flake make a fire drill (%s)" % str(r.get("reason", "")))
	_stash(c, ["chert_flake", "stone_hand_axe"])
	_note(c, "tinder and a fire drill")
	return _owned(c, "tinder_bundle") >= 1 and _owned(c, "fire_drill") >= 1


## A sheet of bark peeled off the nearest birch that has some, with a flake:
## the last swing's result.
static func _peel_bark(c: Dictionary) -> Dictionary:
	var birch := _nearest(c, "tree", _pos(c), func(x: Dictionary) -> bool:
		return str(x["species"]) == "birch" and Gathering.bark_left(x) > 0)
	var r := {}
	if not birch.is_empty() and _hold(c, "chert_flake"):
		_walk_to(c, birch, Vector3(1.0, 0, 0))
		for i in 8:
			r = _swing(c, int(birch["id"]), 0.6)
			if r.get("completed", false) or not r.get("ok", false):
				break
	return r


## The carried bark shredded by hand on the work place into a tinder bundle:
## the work's result.
static func _shred_tinder(c: Dictionary) -> Dictionary:
	var wid := _lay(c, "birch_bark", _bench(c))
	if wid >= 0 and _choose(c, wid, "tinder_from_bark"):
		return _work(c, wid)
	return {}


## Two dry sticks and a flake worked into a fire drill: the work's result.
static func _carve_drill(c: Dictionary) -> Dictionary:
	if _count(c, "stick") < 6:
		_gather(c, "stick", 8, [], ["deadwood"])
	var wid := _lay(c, "stick", _bench(c))
	if wid >= 0 and _choose(c, wid, "fire_drill_sticks"):
		return _work(c, wid)
	return {}


## Dry raw timber cut off dead fallen logs with the hand axe, for the night.
static func _fuel(c: Dictionary) -> bool:
	var t = c["t"]
	var want := 12
	var got := _cut_timber(c, want)
	var per := Fires.piece_hours({"item": "billet", "material": "oak", "condition": "deadwood"})
	t.check(got >= want, "dry raw timber cut off dead fallen logs with the hand axe (%d lengths, an oak one burns %.1f h)" % [got, per])
	_note(c, "raw timber at the camp")
	return got >= 6


## Buck dead fallen logs until the camp has `want` lengths of raw timber: how
## many it has.
static func _cut_timber(c: Dictionary, want: int) -> int:
	var a: GameAuthority = c["a"]
	if not c.has("logs_done"):
		c["logs_done"] = {}
	var skip: Dictionary = c["logs_done"]
	var got := _owned(c, "billet")
	for guard in 12:
		if got >= want:
			break
		var lg := _nearest(c, "log", _pos(c), func(x: Dictionary) -> bool:
			return str(x["condition"]) == "deadwood" and float(x["length"]) >= 1.0, skip)
		if lg.is_empty() or _hold_any(c, AXES) == "":
			break
		_walk_to(c, lg)
		var r := {}
		for cut in 4:
			if _count(c, "billet") >= 8 or float(a.entities.get_entity(int(lg["id"])).get("length", 0.0)) < 0.6:
				break
			for i in Gathering.buck_needed(lg) + 2:
				r = _swing(c, int(lg["id"]))
				if r.get("completed", false) or not r.get("ok", false):
					break
			if not r.get("completed", false):
				print("     ! bucking stopped: %s" % str(r.get("reason", r)))
				break
		skip[int(lg["id"])] = true
		if _count(c, "billet") > 0:
			_stash(c, BLADES)
		got = _owned(c, "billet")
	return got


## Hazel poles and rods for the wattle and the door, and boughs for the roof.
static func _poles_and_boughs(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var skip := {}
	var cut := 0
	var poles := 0
	var rods := 0
	for guard in 40:
		poles = _owned(c, "pole")
		rods = _owned(c, "withies")
		if poles >= 16 and rods >= 70:
			break
		if _free_slots(c) < 2:
			_stash(c, ["chert_flake", "stone_hand_axe"])
			if _free_slots(c) < 2:
				break   # nowhere left to set things down
		var p := _nearest(c, "plant", _pos(c), func(x: Dictionary) -> bool:
			return str(x["species"]) in ["hazel_coppice", "willow"] and PlantGrowth.ready(x, a.clock.hours) and not Gathering.plant_picked(x), skip)
		if p.is_empty() or _hold_any(c, AXES) == "":
			break
		skip[int(p["id"])] = true
		_walk_to(c, p, Vector3.ZERO)
		var r := {}
		for i in 12:
			r = _swing(c, int(p["id"]))
			if r.get("completed", false) or not r.get("ok", false):
				break
		if r.get("completed", false):
			cut += 1
		else:
			print("     ! cutting %s stopped: %s" % [str(p["species"]), str(r.get("reason", r))])
	_stash(c, ["chert_flake", "stone_hand_axe"])
	poles = _owned(c, "pole")
	rods = _owned(c, "withies")
	t.check(poles >= 16 and rods >= 70, "poles and rods cut from hazel and willow shoots with the hand axe (%d poles, %d rods, %d thickets)" % [poles, rods, cut])
	# Boughs: E on a standing tree with a blade in hand.
	var trees := {}
	for guard in 6:
		if _count(c, "boughs") >= 9:
			break
		var tr := _nearest(c, "tree", _pos(c), func(_x: Dictionary) -> bool: return true, trees)
		if tr.is_empty() or _hold_any(c, AXES) == "":
			break
		trees[int(tr["id"])] = true
		(c["lopped"] as Array).append(int(tr["id"]))
		_walk_to(c, tr, Vector3(1.2, 0, 0))
		for i in 8:
			if _count(c, "boughs") >= 9:
				break
			var r := _use(c, int(tr["id"]))
			if r.get("ok", false) and str(r.get("action", "")) == "gather_fungus":
				continue   # a bracket fungus on the trunk comes off first
			if not r.get("ok", false) or str(r.get("action", "")) != "lop":
				if str(r.get("reason", "")).find("No boughs left") < 0:
					print("     ! lopping stopped: %s" % str(r.get("reason", r)))
				break
	var boughs := _owned(c, "boughs")
	t.check(boughs >= 9, "boughs lopped off standing trees with E, a blade in hand (%d)" % boughs)
	_note(c, "poles, rods and boughs for the hut")
	return poles >= 16 and rods >= 70 and boughs >= 9


static func _fire_block(c: Dictionary) -> Vector3i:
	var s: Vector3i = c["site"]
	return Vector3i(s.x + 4, s.y, s.z - 1)


## Tinder on the ground, dry sticks and raw timber on it, and the drill.
static func _light_fire(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	# Before dark: the afternoon's rest is waited out by the fire's place.
	_walk_by(c, _fire_block(c))
	var h := a.clock.hour_of_day()
	if a.clock.day() == 1 and h < 17.0 and not c["meters"]:
		_wait(c, 17.0 - h)
	_stash(c, BLADES)   # hands free for the tinder, the drill and the wood
	_fetch(c, "tinder_bundle")
	_fetch(c, "fire_drill")
	_fetch(c, "stick", 6)
	if _count(c, "stick") < 4:
		_gather(c, "stick", 6, [], ["deadwood"])
	_fetch(c, "billet", 4)
	var fb := _fire_block(c)
	_walk_by(c, fb)
	var fid := -1
	if _hold(c, "tinder_bundle"):
		_spend(c, HAND_S)
		var r := a.request_place(PID, "", _top(fb))
		fid = int(r.get("id", -1))
		if fid < 0:
			print("     ! the fire lay was refused: %s" % str(r.get("reason", r)))
	var f := a.entities.get_entity(fid)
	t.check(not f.is_empty() and str(f.get("type", "")) == "fire", "tinder right-clicked onto the ground lays a fire")
	if f.is_empty():
		return false
	c["fire"] = fid
	var laid := 0
	if _hold(c, "stick"):
		for i in 3:
			_spend(c, HAND_S)
			laid += int(a.request_place(PID, "", _ent(fid)).get("ok", false))
	if _hold(c, "billet"):
		for i in 4:
			_spend(c, HAND_S)
			laid += int(a.request_place(PID, "", _ent(fid)).get("ok", false))
	var strokes := 0
	var r2 := {}
	if _hold(c, "fire_drill"):
		for i in 200:
			strokes += 1
			r2 = _swing(c, fid, 0.6)
			if r2.get("lit", false) or not r2.get("ok", false):
				break
	_sync(c)
	_observe(c)
	t.check(r2.get("lit", false) and str(f["stage"]) in Fires.LIT, "the fire drill lights it (%d strokes, %d pieces laid on, %s)" % [strokes, laid, str(r2.get("reason", ""))])
	t.check(_goal(c, "fire"), "goal: Light a fire")
	_note(c, "a fire lit, with %.1f h of wood on it" % Fires.hours_left(f))
	return r2.get("lit", false)


## Feed the fire from the camp's raw timber: up to n lengths.
static func _feed(c: Dictionary, n: int) -> int:
	var a: GameAuthority = c["a"]
	var fid := int(c["fire"])
	if _count(c, "billet") < n:
		_fetch(c, "billet", n)
	_walk_by(c, _fire_block(c))
	var put := 0
	if _hold(c, "billet"):
		for i in n:
			_spend(c, HAND_S)
			var r := a.request_place(PID, "", _ent(fid))
			if not r.get("ok", false):
				break
			put += 1
	c["fed"] = int(c["fed"]) + put
	return put


## The first night by the fire: it is fed when it burns low, and still burns
## in the morning.
static func _night(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var fid := int(c["fire"])
	var low := 99.0
	var out_at := ""
	for guard in 60:
		var h := a.clock.hour_of_day()
		if a.clock.day() >= 2 and h >= ProgressGoals.NIGHT_TO + 0.5:
			break
		var f := a.entities.get_entity(fid)
		if f.is_empty() or not str(f["stage"]) in Fires.LIT:
			out_at = a.clock.label()
			break
		low = minf(low, Fires.hours_left(f))
		if Fires.hours_left(f) < 2.0:
			_feed(c, 3)
		_wait(c, 0.5)
	var f2 := a.entities.get_entity(fid)
	var lit := not f2.is_empty() and str(f2["stage"]) in Fires.LIT
	_observe(c)
	t.check(lit and out_at == "", "the fire still burns in the morning (%s; fed %d lengths in all; lowest %.1f h of wood; %s)" % [
		a.clock.label(), int(c["fed"]), low, "never out" if out_at == "" else "out at " + out_at])
	t.check(_goal(c, "night_fire"), "goal: Keep a fire going through the night")
	_note(c, "the morning after the first night")
	return lit and _goal(c, "night_fire")


## Cordage twisted from the nettle stalks, then head, haft and cordage bound
## into a hafted stone axe.
static func _hafted_axe(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	_stash(c, ["chert_flake", "stone_hand_axe"])
	_fetch(c, "nettle_stalks")
	var cond := ""
	var addr := _addr(c, "nettle_stalks")
	if addr != "":
		cond = _cond(Inventory.get_slot(a.inventory(PID), addr))
	var r := {}
	var wid := _lay(c, "nettle_stalks", _bench(c))
	if wid >= 0 and _choose(c, wid, "cordage"):
		r = _weave(c, wid)
	t.check(r.get("completed", false) and _count(c, "cordage") >= 1, "nettle stalks twist turn by turn into cordage (%s stalks; %s)" % [cond, str(r.get("reason", ""))])
	_fetch(c, "stone_axe_head")
	_fetch(c, "haft")
	r = _hands_axe(c)
	_observe(c)
	t.check(r.get("completed", false) and _count(c, "hafted_stone_axe") == 1, "head, haft and cordage bound into a hafted stone axe (%s)" % str(r.get("reason", "")))
	t.check(_goal(c, "hafted"), "goal: Make a hafted tool")
	_note(c, "a hafted stone axe")
	return _count(c, "hafted_stone_axe") == 1


## The axe put together part by part in the hands (Block, 2026-12-26): the
## head to the off-hand (F), the haft in the hand, hold R; then cordage in the
## off-hand and hold R again.
static func _hands_axe(c: Dictionary) -> Dictionary:
	var a: GameAuthority = c["a"]
	var inv := a.inventory(PID)
	if inv["offhand"][0] != null:
		for k in Inventory.hotbar_size(inv):
			if inv["hotbar"][k] == null:
				a.request_move(PID, Hands.OFFHAND, "hotbar:%d" % k)
				break
	if not _hold(c, "stone_axe_head"):
		return {"reason": "no axe head"}
	a.request_offhand_swap(PID)
	if not _hold(c, "haft"):
		return {"reason": "no haft"}
	var r := _hold_r(c)
	if not r.has("piece"):
		return r
	for pair in Inventory.stacks(inv):
		if str(pair[1]["item"]) == "cordage":
			a.request_move(PID, str(pair[0]), Hands.OFFHAND, 1)
			break
	return _hold_r(c)


## Hold R until the job in the hands finishes a part (or stops).
static func _hold_r(c: Dictionary) -> Dictionary:
	var a: GameAuthority = c["a"]
	var r := {}
	for i in 40:
		c["t"].tick(5000)
		_spend(c, maxf(HandAssembly.swing_seconds(a, PID), 0.5))
		r = a.request_hand_work(PID)
		if r.get("completed", false) or r.has("piece") or (not r.get("ok", false) and str(r.get("reason", "")) != "rate"):
			break
	return r


## One long weave of rods on poles, cut into four wattle panels.
static func _wattle(c: Dictionary) -> bool:
	var t = c["t"]
	_stash(c, ["withies", "pole"])   # the weave fills both hands: 32 rods and 8 poles
	_fetch(c, "withies", 32)
	_fetch(c, "pole", 8)
	var r := {}
	var wid := _lay(c, "withies", _bench(c))
	if wid >= 0 and _choose(c, wid, "wattle_panel"):
		r = _weave(c, wid)
	t.check(r.get("completed", false) and _count(c, "wattle_panel") == 4, "rods woven in and out of 8 poles make 4 wattle panels (%s)" % str(r.get("reason", "")))
	_note(c, "four wattle panels")
	return _count(c, "wattle_panel") == 4


## A hurdle door for the hut's doorway (Block, question 88002): two more
## lengths of cordage for its hinge loops, then rods woven tight on four poles.
static func _door(c: Dictionary) -> bool:
	var t = c["t"]
	_stash(c, [])
	_fetch(c, "nettle_stalks")
	for i in 2:
		var tw := _lay(c, "nettle_stalks", _bench(c))
		if tw < 0 or not _choose(c, tw, "cordage") or not _weave(c, tw).get("completed", false):
			break
	t.check(_count(c, "cordage") >= 2, "two more lengths of cordage twisted for the door's hinge loops (%d)" % _count(c, "cordage"))
	_stash(c, ["cordage"])
	_fetch(c, "withies", 22)
	_fetch(c, "pole", 4)
	var r := {}
	var wid := _lay(c, "withies", _bench(c))
	if wid >= 0 and _choose(c, wid, "hurdle_door"):
		r = _weave(c, wid)
	t.check(r.get("completed", false) and _count(c, "hurdle_door") == 1, "22 rods woven tight on four poles and lashed with cordage make a hurdle door (%s)" % str(r.get("reason", "")))
	_note(c, "a hurdle door")
	return _count(c, "hurdle_door") == 1


## A narrow hut: wattle on three sides, a bough roof laid straight onto the
## walls, and the door hung in the fourth side.
static func _hut(c: Dictionary) -> bool:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var w: VoxelWorld = a.world
	var s: Vector3i = c["site"]
	var inside := Vector3i(s.x + 1, s.y + 1, s.z + 1)
	var mid := Vector3(inside.x + 0.5, inside.y, inside.z + 0.5)
	var west := inside + Vector3i(-1, 0, 0)
	var east := inside + Vector3i(1, 0, 0)
	var north := inside + Vector3i(0, 0, -1)
	var south := inside + Vector3i(0, 0, 1)
	_stash(c, ["wattle_panel"])
	_fetch(c, "wattle_panel")
	_walk(c, mid)
	var stood := 0
	for b: Vector3i in [west, east, north]:
		_spend(c, HAND_S)
		var r := a.request_place(PID, _addr(c, "wattle_panel"), _top(b + Vector3i(0, -1, 0)))
		if r.get("ok", false) and VoxelDefs.seals(w.get_block(b.x, b.y, b.z)):
			stood += 1
			(c["blocks"] as Array).append(b)
		else:
			print("     ! a panel wasn't stood at %s: %s" % [b, str(r.get("reason", r))])
	# The fourth panel closes the gable over the north wall, if it stands there.
	var gable := north + UP
	_spend(c, HAND_S)
	var rg := a.request_place(PID, _addr(c, "wattle_panel"), _top(north))
	var gabled: bool = rg.get("ok", false) and VoxelDefs.seals(w.get_block(gable.x, gable.y, gable.z))
	if gabled:
		(c["blocks"] as Array).append(gable)
	t.check(stood == 3, "three wattle panels stand as the hut's walls (the fourth %s)" % ("closes the gable" if gabled else "doesn't stand on a panel: " + str(rg.get("reason", ""))))
	_fetch(c, "boughs")
	# West wall's top, from outside, rising east; then the piece above it over the room; then the east wall's.
	var roofed := 0
	_walk(c, Vector3(west.x - 1.0, west.y, west.z + 0.5))
	for b: Vector3i in [west, west + UP]:
		_spend(c, HAND_S)
		var r := a.request_place(PID, _addr(c, "boughs"), _top(b))
		if r.get("ok", false) and r.has("block"):
			roofed += 1
			(c["blocks"] as Array).append(r["block"])
		else:
			print("     ! boughs weren't laid from %s: %s" % [b, str(r.get("reason", r))])
	_walk(c, Vector3(east.x + 2.0, east.y, east.z + 0.5))
	_spend(c, HAND_S)
	var re := a.request_place(PID, _addr(c, "boughs"), _top(east))
	if re.get("ok", false) and re.has("block"):
		roofed += 1
		(c["blocks"] as Array).append(re["block"])
	else:
		print("     ! boughs weren't laid on the east wall: %s" % str(re.get("reason", re)))
	t.check(roofed == 3, "boughs laid straight onto the walls roof the hut, with no rafters (%d pieces)" % roofed)
	_walk(c, mid)
	_sync(c)
	_observe(c)
	var open_st := Shelters.evaluate(w, mid)
	var open_room: Dictionary = open_st.get("room", {})
	t.check(str(open_st["class"]) in ["shelter", "solid_shelter"], "standing inside, the game calls it a %s before it has a door (%d walls, roof %s m up, %s openings)" % [
		str(open_st["name"]), int(open_st["walls"]), str(open_st["roof_m"]), str(open_room.get("openings", "?"))])
	t.check(_goal(c, "shelter"), "goal: Build an enclosed shelter")
	# The door, hung from inside in the open south side: both its halves stand.
	_fetch(c, "hurdle_door")
	_walk(c, mid)
	_spend(c, HAND_S)
	var rd := a.request_place(PID, _addr(c, "hurdle_door"), _top(south + Vector3i(0, -1, 0)))
	var hung := true
	for b: Vector3i in [south, south + UP]:
		if VoxelDefs.drops(w.get_block(b.x, b.y, b.z)) == "hurdle_door":
			(c["blocks"] as Array).append(b)
		else:
			hung = false
	t.check(rd.get("ok", false) and hung and _count(c, "hurdle_door") == 0, "the door hangs in the doorway, two blocks tall (%s)" % str(rd.get("reason", "")))
	if not hung:
		return false
	c["hut"] = mid
	# E swings it open and shut again.
	var door := {"kind": "voxel", "micro": south * 2, "normal": Vector3i(0, 0, -1)}
	_spend(c, HAND_S)
	var ro := a.request_interact(PID, door)
	var opened := Doors.is_open(w.get_block(south.x, south.y, south.z))
	_spend(c, HAND_S)
	var rs := a.request_interact(PID, door)
	var shut := not Doors.is_open(w.get_block(south.x, south.y, south.z))
	t.check(ro.get("ok", false) and opened and rs.get("ok", false) and shut, "E swings the door open and shut again (%s%s)" % [str(ro.get("reason", "")), str(rs.get("reason", ""))])
	_sync(c)
	_observe(c)
	var st := Shelters.evaluate(w, mid)
	var room: Dictionary = st.get("room", {})
	t.check(str(st["class"]) in ["shelter", "solid_shelter"] and int(room.get("openings", 9)) < int(open_room.get("openings", 0)),
		"with the door shut it is a %s with %s openings" % [str(st["name"]), str(room.get("openings", "?"))])
	_note(c, "a roofed hut with a door")
	return str(st["class"]) in ["shelter", "solid_shelter"]


## The road as a whole: the first five goals, and the time it took.
static func _wrap_up(c: Dictionary, ok: bool) -> void:
	var t = c["t"]
	var a: GameAuthority = c["a"]
	var g: ProgressGoals = c["goals"]
	var want := ["stone_tool", "hafted", "fire", "night_fire", "shelter"]
	var missing := want.filter(func(id: String) -> bool: return not g.done.has(id))
	t.check(ok and missing.is_empty(), "the whole road from nothing was played: stone tools, a hafted tool, a fire kept through a night, a closed shelter with a door (missing %s)" % str(missing))
	var third_night := 2.0 * 24.0 + ProgressGoals.NIGHT_FROM
	if c["meters"]:
		_wrap_up_meters(c, ok)
		return
	t.check(ok and a.clock.hours < third_night, "and it is done by %s, before the third night (%.1f game hours of work, %.1f of walking, %.1f waited by the fire)" % [
		a.clock.label(), float(c["work_s"]) / 120.0, float(c["walk_s"]) / 120.0, float(c["wait_h"])])
