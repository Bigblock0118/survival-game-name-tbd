class_name CropRaiders
extends RefCounted
## Deer and wild boar in open fields at night (asked for by Block, 2026-12-28;
## "Build it as planned", Block, 2026-12-29; docs/design/crop-raiders.md).
##
## A field is the crops standing within field_link_m of each other. Once a night
## its luck is rolled from its place and the night: which animal comes, if any,
## and at what hour. Woods near by, the wild stock, a lit fire and a brush
## fence change the odds; a closed fence, a dog on duty or someone awake stops
## it. Deer bite one or two plots back a step, and they grow again; boar root the
## crop up and leave turned earth, which keeps the plot's strengths
## until it is tilled again. Nights nobody was there for are caught up when the
## land steps again, away_max raids at the most. What they leave is CropDamage.
##
## With a player awake not far off nothing is eaten unseen: the animal comes
## out of the trees and walks in (WalkIns "crop"), to be scared off or hunted.
## Host only, from the curing pass. Numbers in data/animals.json "crop_raiders".

const SALT := 7309


static func cfg() -> Dictionary:
	return GameData.animals_cfg("crop_raiders")


static func raids(sp: String) -> bool:
	return (cfg()["species"] as Dictionary).has(sp)


## The night number a game hour belongs to (it starts at from_h).
static func night_of(h: float) -> int:
	return floori((h - float(cfg()["from_h"])) / 24.0)


static func dark(h: float) -> bool:
	return h - night_of(h) * 24.0 - float(cfg()["from_h"]) < float(cfg()["hours"])


## Would this species eat the crop as it stands now?
static func eats(sp: String, e: Dictionary) -> bool:
	if not bool(e.get("crop", false)) or not raids(sp):
		return false
	var c := cfg()
	var from: Dictionary = c[str((c["species"][sp] as Dictionary)["does"])]
	return from.has(e["species"]) and float(e.get("g", 0.0)) >= float(from[e["species"]])


# --- a field's nights ----------------------------------------------------------

## Called for each crop as it steps; the first of a field answers for all of it.
static func step(a: GameAuthority, e: Dictionary) -> void:
	var now := a.clock.hours
	if not e.has("raid_h"):
		e["raid_h"] = now
		return
	if now - float(e["raid_h"]) < 1.0:
		return
	var plots := field(a, e, now)
	var from := now
	var since := {}   # from when each stands there for them: not before it was sown
	for p: Dictionary in plots:
		Farming.step(a, int(p["id"]), p)   # grown up to now before anything bites it
		since[int(p["id"])] = float(p.get("raid_h", now))
		from = minf(from, since[int(p["id"])])
		p["raid_h"] = now
	plots = plots.filter(func(p: Dictionary) -> bool: return not a.entities.get_entity(int(p["id"])).is_empty())
	if plots.is_empty():
		return
	for hour: float in nights(plots, from, now):
		_night(a, plots.filter(func(p: Dictionary) -> bool: return float(since[int(p["id"])]) < hour), hour)


## The crops standing with this one, each within field_link_m of the next, at
## most field_max: more than that is another field. `now`: without those another
## part of a big field has answered for this hour.
static func field(a: GameAuthority, e: Dictionary, now := INF) -> Array:
	var link := float(cfg()["field_link_m"])
	var most := int(cfg()["field_max"])
	var seen := {int(e["id"]): true}
	var out := [e]
	var i := 0
	while i < out.size() and out.size() < most:
		for o: Dictionary in a.entities.near(out[i]["pos"], link, "plant"):
			if bool(o.get("crop", false)) and not seen.has(int(o["id"])) and float(o.get("raid_h", 0.0)) != now:
				seen[int(o["id"])] = true
				out.append(o)
		i += 1
	return out


## The game hours in (from, now] at which this field's luck ran out: the last
## away_max of them, so a long journey costs no more than that.
static func nights(plots: Array, from: float, now: float) -> Array[float]:
	var c := cfg()
	var out: Array[float] = []
	var first := maxi(night_of(from), night_of(now) - 60)
	for n in range(first, night_of(now) + 1):
		var h := n * 24.0 + float(c["from_h"]) + _roll(plots, n, 1) * float(c["hours"])
		if h > from and h <= now and _roll(plots, n, 2) < float(c["night_chance"]):
			out.append(h)
	return out.slice(maxi(0, out.size() - int(c["away_max"])))


static func _roll(plots: Array, n: int, k: int) -> float:
	var at := INF
	var p := Vector3.ZERO
	for e: Dictionary in plots:   # the field's oldest crop names it
		if int(e["id"]) < at:
			at = int(e["id"])
			p = e["pos"]
	return WorldGenerator.hash3(floori(p.x) + n * 131, k, floori(p.z), SALT)


## Something is about at `hour`: who, where, and does anything stop it?
static func _night(a: GameAuthority, plots: Array, hour: float) -> void:
	var c := cfg()
	var n := night_of(hour)
	if visits(plots, n) > 0:
		return
	var luck := _roll(plots, n, 2) / float(c["night_chance"])
	plots = plots.filter(func(p: Dictionary) -> bool: return not a.entities.get_entity(int(p["id"])).is_empty())   # not what an earlier night rooted up
	var sum := 0.0
	var sp := ""
	for s: String in c["species"]:
		var food := plots.any(func(p: Dictionary) -> bool: return eats(s, p))
		sum += float((c["species"][s] as Dictionary)["share"]) if food else 0.0
		if food and luck < sum:
			sp = s
			luck = (sum - luck) / float((c["species"][s] as Dictionary)["share"])   # its own luck, 0 to 1
			break
	if sp == "":
		return
	var at := edge(plots, sp, n)
	var pos: Vector3 = at["pos"]
	var woods := cover(a, pos)
	var odds := float(woods["mult"]) * stock(a, sp, pos)
	if odds <= 0.0 or guarded(a, pos, hour):
		return
	if Fires.light_within(a.entities, pos, float(c["fire_m"])):
		odds *= float(c["fire_mult"])
	if luck >= odds or fenced(a, pos, false):
		return
	if luck >= odds * float(c["brush_mult"]) and fenced(a, pos, true):
		return
	if near_awake(a, pos, float(c["seen_m"]), hour):
		_come_out(a, sp, at, woods["from"])   # seen, not told
		return
	var want := 1 + int(_roll(plots, n, 4) < float(c["second_plot"]))
	var from: Vector3 = CropDamage.tracks(a, sp, pos, woods["from"], hour)
	CropDamage.eat(a, at, sp, hour)
	if want > 1:   # the next one along, on the same side of any fence
		var pen := shut_in(a, pos, true)
		var left := plots.filter(func(p: Dictionary) -> bool: return p != at and eats(sp, p) and (p["pos"] as Vector3).distance_to(pos) <= float(c["field_link_m"]) \
			and (shut_in(a, p["pos"], true).is_empty() if pen.is_empty() else pen.has(_column(p))) and not guarded(a, p["pos"], hour))
		if not left.is_empty():
			CropDamage.eat(a, edge(left, sp, n), sp, hour)
	count(plots, n, want)
	CropDamage.tracks(a, sp, pos, from, hour, true)


## How often this field has been eaten in night n.
static func visits(plots: Array, n: int) -> int:
	var most := 0
	for p: Dictionary in plots:
		if int(p.get("raid_n", -1)) == n:
			most = maxi(most, int(p.get("raid_c", 0)))
	return most


static func count(plots: Array, n: int, add: int) -> void:
	var had := visits(plots, n)
	for p: Dictionary in plots:
		p["raid_n"] = n
		p["raid_c"] = had + add


## The plot it comes to: one it eats with the fewest others round it.
static func edge(plots: Array, sp: String, n: int) -> Dictionary:
	var best := {}
	var least := INF
	for p: Dictionary in plots:
		if not eats(sp, p):
			continue
		var pos: Vector3 = p["pos"]
		var score := WorldGenerator.hash3(floori(pos.x), n, floori(pos.z), SALT + 1) * 0.9
		for o: Dictionary in plots:
			score += float((o["pos"] as Vector3).distance_to(pos) < 1.6)
		if score < least:
			least = score
			best = p
	return best


# --- what helps and what stops them ---------------------------------------------

## Trees near the field: {"mult": 1 within cover_m of cover_trees of them, down to
## 0 at cover_none_m, "from": where the nearest stands}.
static func cover(a: GameAuthority, pos: Vector3) -> Dictionary:
	var c := cfg()
	var need := int(c["cover_trees"])
	for r: float in [float(c["cover_m"]), float(c["cover_none_m"])]:
		var d: Array[float] = []
		var from := pos
		var close := INF
		for t: Dictionary in a.entities.within_xz(pos, r, ["tree"]):
			var m := (t["pos"] as Vector3).distance_to(pos)
			d.append(m)
			if m < close:
				close = m
				from = t["pos"]
		if d.size() >= need:
			d.sort()
			return {"mult": clampf(inverse_lerp(float(c["cover_none_m"]), float(c["cover_m"]), d[need - 1]), 0.0, 1.0), "from": from}
	return {"mult": 0.0, "from": pos}


## The wild stock round here (0 to 1), none once they are hunted out.
static func stock(a: GameAuthority, sp: String, pos: Vector3) -> float:
	var lv := WildStocks.level_for(a, sp, pos)
	return lv if lv >= float(WildStocks.cfg().get("empty_below", 0.08)) else 0.0


## Someone awake close by, or a dog on duty.
static func guarded(a: GameAuthority, pos: Vector3, hour: float) -> bool:
	return near_awake(a, pos, float(cfg()["player_m"]), hour) or Husbandry.dog_near(a, pos)


## Was a player awake within m of here at `hour`? Hours that went by in one
## go (slept through, or away) nobody was awake for.
static func near_awake(a: GameAuthority, pos: Vector3, m: float, hour: float) -> bool:
	if a.clock.hours - hour > float(cfg()["awake_h"]):
		return false
	for pid: int in a.players:
		if not OneLife.is_out(a, pid) and not bool(a.vitals(pid).get("asleep", false)) and (a.players[pid]["pos"] as Vector3).distance_to(pos) < m:
			return true
	return false


## Is the ground round here shut in: by hurdles, walls, shut gates and steep
## edges, or (brush) with drive fences counted too? Looks along the four compass
## lines first, so an open field answers at once. Land not filled yet counts as
## open: looking at it would fill it on this frame.
static func fenced(a: GameAuthority, pos: Vector3, brush: bool) -> bool:
	return not shut_in(a, pos, brush).is_empty()


## The ground columns inside the fence round here, or {} where it isn't closed.
static func shut_in(a: GameAuthority, pos: Vector3, brush: bool) -> Dictionary:
	var c := cfg()
	var reach := int(c["fence_m"])
	for d: Vector2i in PlantSpread.SIDES:
		var at := pos
		var open := true
		for i in reach:
			if not _made(a, at, d):
				return {}
			var q: Variant = _next(a, at, d, brush)
			if q == null:
				open = false
				break
			at = q
		if open:
			return {}
	var start := Vector2i(floori(pos.x), floori(pos.z))
	var seen := {start: true}
	var todo: Array = [pos]
	while not todo.is_empty():
		var at: Vector3 = todo.pop_back()
		for d: Vector2i in PlantSpread.SIDES:
			var k := Vector2i(floori(at.x), floori(at.z)) + d
			if seen.has(k):
				continue
			if not _made(a, at, d):
				return {}
			var q: Variant = _next(a, at, d, brush)
			if q == null:
				continue
			seen[k] = true
			if seen.size() > int(c["fence_cells"]) or maxi(absi(k.x - start.x), absi(k.y - start.y)) >= reach:
				return {}
			todo.append(q)
	return seen


static func _column(p: Dictionary) -> Vector2i:
	return Vector2i(floori((p["pos"] as Vector3).x), floori((p["pos"] as Vector3).z))


static func _made(a: GameAuthority, at: Vector3, d: Vector2i) -> bool:
	return FloatingItems.filled_at(a.world, at + Vector3(d.x, 0, d.y))


## The ground a step that way, or null where a raider can't go.
static func _next(a: GameAuthority, at: Vector3, d: Vector2i, brush: bool) -> Variant:
	var q: Variant = Animals.land_spot(a, floorf(at.x) + 0.5 + d.x, floorf(at.z) + 0.5 + d.y, at.y)
	if q == null or (Husbandry.barrier(a, q) and (brush or not Animals.fence_at(a, q))):
		return null
	return q


# --- seen coming ------------------------------------------------------------------

## Does this animal push through a brush fence now?
static func pushing(a: GameAuthority, e: Dictionary) -> bool:
	return e.has("pushes") and a.clock.hours < float(e["pushes"])


## The animal steps out some way toward the trees and walks to the plot. This one
## came in spite of any brush fence, so it pushes through it, in and out again,
## for pushes_h; after that a brush fence turns it like any other.
static func _come_out(a: GameAuthority, sp: String, plot: Dictionary, trees: Vector3) -> void:
	if not a.wildlife:
		return
	var pos: Vector3 = plot["pos"]
	var way := Vector3(trees.x - pos.x, 0, trees.z - pos.z).normalized()
	var at := pos
	var d := Vector2i(roundi(way.x), roundi(way.z))
	for i in int(cfg()["comes_m"]):
		var q: Variant = _next(a, at, d, false) if _made(a, at, d) else null
		if q == null or (q as Vector3).distance_to(pos) > float(cfg()["comes_m"]):
			break   # no further, also at a slant: it gives up after a while (WalkIns)
		at = q
	if at.distance_to(pos) < 8.0:
		return
	var e := Animals.make(sp, at)
	e["pushes"] = a.clock.hours + float(cfg()["pushes_h"])
	Animals.add_wild(a, e, way)
	e["goal"] = WalkIns.go(a, e, plot, "crop")
	e["state"] = "walk"


## A crop for a live deer or boar near by to walk to, or {}: the nearest it can
## get to, so one at the field's edge. Far from the trees
## and by a lit fire it dares as seldom as one nobody sees (_night).
static func pick(a: GameAuthority, e: Dictionary, roll: float) -> Dictionary:
	var c := cfg()
	var sp := str(e["species"])
	if not raids(sp) or not dark(a.clock.hours) or roll >= float(c["walk_chance"]):
		return {}
	var shut := {}   # columns behind a fence already walked round: a big field costs one look
	var from: Vector3 = e["pos"]
	var crops: Array = a.entities.near(from, float(c["look_m"]), "plant").filter(func(p: Dictionary) -> bool: return eats(sp, p))
	crops.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return from.distance_squared_to(p["pos"]) < from.distance_squared_to(q["pos"]))
	for p: Dictionary in crops:
		var pos: Vector3 = p["pos"]
		if shut.has(_column(p)) or not _may(a, p):
			continue
		var pen := shut_in(a, pos, true)
		if pen.is_empty():
			var odds := float(c["walk_chance"]) * float(cover(a, pos)["mult"])
			if Fires.light_within(a.entities, pos, float(c["fire_m"])):
				odds *= float(c["fire_mult"])
			return p if roll < odds else {}
		shut.merge(pen)
	return {}


static func _may(a: GameAuthority, p: Dictionary) -> bool:
	return not guarded(a, p["pos"], a.clock.hours) and visits([p], night_of(a.clock.hours)) < int(cfg()["most_plots"])


## How near its middle comes to the crop: its mouth over the plant.
static func reach(e: Dictionary) -> float:
	return Animals.size_of(e).z * 0.5 + 0.4


## Standing with its head down: the crop is eaten when it has had eat_s seconds
## at it. True while it still eats.
static func eating(a: GameAuthority, e: Dictionary, p: Dictionary) -> bool:
	if (e["pos"] as Vector3).distance_to(p["pos"]) > reach(e) + 1.0:
		e.erase("walk_in")   # it was driven off its meal
		return false
	var s := (a.clock.hours - float(e["walk_in"]["eat_h"])) * GameClock.REAL_SECONDS_PER_DAY / 24.0
	if s < float(cfg()["eat_s"]):
		return true
	e.erase("walk_in")
	e["goal"] = e["pos"]
	reached(a, e, p)
	a.entities.changed(int(e["id"]))
	return false


## It has eaten, unless someone came close meanwhile.
static func reached(a: GameAuthority, e: Dictionary, p: Dictionary) -> void:
	var sp := str(e["species"])
	if not eats(sp, p) or not _may(a, p):
		return
	var plots := field(a, p)
	CropDamage.eat(a, p, sp, a.clock.hours)
	count(plots, night_of(a.clock.hours), 1)
