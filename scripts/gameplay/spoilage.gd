class_name Spoilage
extends RefCounted
## M4 spoilage (decided by Block). Food spoils over game time. Progress is
## stored on the stack as "spoil", a fraction of the food's life:
##   0 .. 1   fresh: 1 means it starts to spoil now (item "spoil.keeps_h")
##   1 .. 2   spoiling: 1.4 shows as "Spoiled ..., 40%" (item "spoil.rots_h")
##   2        completely spoiled: the stack becomes rotten food
## A fraction (not hours) so it carries over when food is roasted, and so
## merging stacks averages it like curing progress.
## Warmth speeds it up and cold slows it; food lying in the world spoils
## faster in direct sunlight, which warms it more in summer than in winter
## (summer heat, SummerHeat.sun_c; Block, question 3533). Numbers live in
## data/survival.json "spoilage" and data/climate.json "summer_heat".
## Deterministic: the authority advances it from game time only.

const STEP_H := 0.25   # longest slice of game time with one temperature


static func cfg() -> Dictionary:
	return GameData.survival_cfg("spoilage")


static func def_of(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("spoil", {})


static func perishable(item_id: String) -> bool:
	return not def_of(item_id).is_empty()


static func frac(st: Dictionary) -> float:
	return float(st.get("spoil", 0.0))


## How far it has spoiled, 0-1 (0 while still fresh).
static func spoiled(st: Dictionary) -> float:
	if not perishable(st.get("item", "")):
		return 0.0
	return clampf(frac(st) - 1.0, 0.0, 1.0)


static func is_spoiling(st: Dictionary) -> bool:
	return perishable(st.get("item", "")) and frac(st) >= 1.0


## Should two stacks of the same kind merge on their own? Only when their
## freshness is close; by hand they always merge (decided by Block).
static func close(a: Dictionary, b: Dictionary) -> bool:
	if not perishable(a.get("item", "")):
		return true
	return absf(frac(a) - frac(b)) <= float(cfg()["auto_stack_within"])


## Rate multiplier at a temperature (°C): doubles every double_per_c above
## the reference, almost stops at freezing.
static func temp_mult(c: float) -> float:
	var s := cfg()
	if c <= float(s["freeze_c"]):
		return float(s["frozen_mult"])
	return clampf(pow(2.0, (c - float(s["ref_c"])) / float(s["double_per_c"])), float(s["min_mult"]), float(s["max_mult"]))


## Is the sun out on things left in the open? With seasons, between sunrise
## and sunset (Calendar) under a sky that isn't overcast (Weather), at a
## place (`sky_place` or `Weather.place`; none = the start band); a fixed
## climate (tests) keeps the hours from before seasons.
static func daylight(hours: float, where: Dictionary = {}) -> bool:
	if not Climate.is_fixed():
		return Calendar.is_day(hours, float(where.get("lat", 0.0))) and float(Weather.at(hours, where)["cloud"]) < 0.6
	var s := cfg()
	var h := fposmod(hours, 24.0)
	return h >= float(s["sun_from_hour"]) and h < float(s["sun_to_hour"])


## A cheap place for `daylight` (no ground lookups): where the fronts and
## shower bands are, and the latitude (day length, wetness). Hills are left out.
static func sky_place(pos: Vector3, lat: float) -> Dictionary:
	return {"x": pos.x, "z": pos.z, "lat": lat}


## Advance one stack (and anything inside it) by `hours` at rate `mult`.
## Returns true if anything in it became rotten.
static func advance(st: Dictionary, hours: float, mult: float) -> bool:
	var rotted := false
	for c in st.get("contents", []) + st.get("hangs", []):   # a belt put away keeps food in its pouches
		if c != null and advance(c, hours, mult):
			rotted = true
	var d := def_of(st.get("item", ""))
	if d.is_empty() or hours <= 0.0:
		return rotted
	var f := frac(st)
	var left := hours * mult * Pickling.stack_mult(st) * Salting.stack_mult(st)   # pickled (question 612) or salted (question 2012) keeps longer
	if f < 1.0:
		var keeps := float(d["keeps_h"])
		var need := (1.0 - f) * keeps
		if left < need:
			f += left / keeps
			left = 0.0
		else:
			left -= need
			f = 1.0
	if f >= 1.0 and d.has("ripens_into"):
		ripen(st)   # flour and water sour into a starter, dough rises (Oven, question 2213)
		return rotted
	if left > 0.0:
		f += left / float(d["rots_h"])
	st["spoil"] = f
	if f >= 2.0:
		rot(st)
		return true
	return rotted


## What can have been done to food or a hide, apart from work under way
## (StackState.PROGRESS): none of it matters once it has rotted.
const DONE_TO_FOOD := ["pickled", "salted", "meal", "fish", "species", "split", "smoke_q", "mix", "parts", "oak_tanned", "cut"]


## Completely spoiled: the stack becomes rotten food (decided by Block), or
## the item's own spoil.rots_into (a hide rots into a rotten hide).
static func rot(st: Dictionary) -> void:
	if Stews.tip_out(st):
		return   # stew rotted in its bowl: tipped out, the empty bowl stays (question 2004)
	st["item"] = str(def_of(st["item"]).get("rots_into", cfg()["rotten_item"]))
	st["q"] = Quality.NONE
	st["state"] = {}
	# What was done to it as food (salted, pickled, half dried, smoked, split) went with it, so
	# all rotten food piles together. By name: `st` can be a thing on the ground or over a
	# fire, whose place is kept in the same dictionary.
	for k: String in StackState.PROGRESS + DONE_TO_FOOD:
		st.erase(k)


## A stack whose time is up and that ripens (spoil.ripens_into) rather than
## spoils: it becomes the next thing, fresh, keeping its quality. Flour and
## water sour into a sourdough starter, and dough rises (Oven, question 2213).
static func ripen(st: Dictionary) -> void:
	st["item"] = str(def_of(st["item"])["ripens_into"])
	st.erase("spoil")


## Does this item ripen into something (rather than spoil)?
static func ripens(item_id: String) -> bool:
	return def_of(item_id).has("ripens_into")


## Step carried food by `hours` of game time ending at `now_h`. It feels
## the air plus the fire the player stands by.
static func step_players(a: GameAuthority, hours: float, now_h: float) -> void:
	if hours <= 0.0:
		return
	var slices := maxi(1, ceili(hours / STEP_H))
	var dt := hours / slices
	for pid in a.players:
		# [stack, the rate of what it is in]: everywhere on the player, and in
		# the basket, box or jar carried in both hands (a sealed one still seals).
		var rows := CarriedStacks.food(a.inventory(pid))
		rows.append_array(Lifting.held_food(a, pid))
		if rows.is_empty():
			continue
		var food := rows.map(func(r: Array) -> Dictionary: return r[0])
		var before := _tags(food)
		var warm := PlayerSurvival.warmth_c(a, pid)
		var lat := Climate.latitude_at(a.world, a.players[pid]["pos"])   # the air where the carrier is
		var cool := Climate.cool_at(a.world, a.players[pid]["pos"])
		var rotted := false
		for i in slices:
			var m := temp_mult(Survival.air_c(now_h - hours + (i + 0.5) * dt, lat, cool) + warm)
			for r in rows:
				if advance(r[0], dt, m * float(r[1])):
					rotted = true
		if rotted:
			a.feedback.emit(pid, "Some of the food you carry has rotted.")
		if rotted or _tags(food) != before:
			a.inventory_changed.emit(pid)


## Step a dropped item lying in the world: the air plus nearby fires, and
## under open sky the sun's heat (SummerHeat.sun_c, highest at midsummer noon). Returns true if what shows of it on
## the ground changed (it started spoiling or rotted).
static func step_item(a: GameAuthority, e: Dictionary, hours: float, now_h: float) -> bool:
	if hours <= 0.0 or not _has_food(e):
		return false
	var slices := maxi(1, ceili(hours / STEP_H))
	var dt := hours / slices
	var pos: Vector3 = e["pos"]
	var warm := Fires.warmth_near(a.entities, pos)
	var open_sky := a.world == null or a.world.ground_height_at(pos.x, pos.z, VoxelWorld.ceiling_y()) <= pos.y + 0.3
	var sun := float(cfg()["sun_mult"])
	var lat := Climate.latitude_at(a.world, pos)   # the air and sun where it lies
	var cool := Climate.cool_at(a.world, pos)
	var where := sky_place(pos, lat) if open_sky else {}
	var before := is_spoiling(e)
	var rotted := false
	var seasons := not Climate.is_fixed()
	for i in slices:
		var t := now_h - hours + (i + 0.5) * dt
		var m: float
		if open_sky and seasons:
			# Summer heat (Block, question 3533): the sun warms food lying out
			# in it by the season and the time of day (SummerHeat.sun_c).
			m = temp_mult(Survival.air_c(t, lat, cool) + warm + SummerHeat.sun_c(t, where))
		else:
			m = temp_mult(Survival.air_c(t, lat, cool) + warm)
			if open_sky and daylight(t, where):
				m *= sun   # a fixed climate (tests) keeps the flat sun_mult
		if advance(e, dt, m):
			rotted = true
	# Only what shows on the ground counts (spoiling or not, rotten), so the
	# world scatter isn't rebuilt every time the hours text changes.
	return rotted or is_spoiling(e) != before


## What the player can see of these stacks' freshness (to skip UI updates
## when nothing visible changed).
static func _tags(stacks: Array) -> String:
	var out := ""
	for st in stacks:
		out += "%s%s|" % [st["item"], tag(st)]
		for c in st.get("contents", []) + st.get("hangs", []):
			if c != null:
				out += "%s%s|" % [c["item"], tag(c)]
	return out


static func _has_food(st: Dictionary) -> bool:
	if perishable(st.get("item", "")):
		return true
	for c in st.get("contents", []) + st.get("hangs", []):
		if c != null and _has_food(c):
			return true
	return false


# --- cooking ---------------------------------------------------------------------

## A portion handed to a fire, pot or tub keeps its freshness in the entry.
static func cook_entry(item_id: String, st: Dictionary) -> Dictionary:
	var e := {"item": item_id, "done_h": 0.0}
	if frac(st) > 0.0:
		e["spoil"] = frac(st)
	Salting.carry(st, e)   # salted stays salted when cooked (question 4022)
	SeaBlooms.carry(st, e)   # and a bloom's poison stays through cooking
	return e


## When a portion on a fire, in a pot or in a tub turns into its cooked
## version. Fresh food comes out fresh. Roasting doesn't save spoiled food:
## it stays as spoiled. Boiling makes partly spoiled food safe, at lower
## quality (decided by Block).
static func on_cooked(entry: Dictionary, boiled: bool) -> void:
	var f := float(entry.get("spoil", 0.0))
	if f < 1.0:
		entry.erase("spoil")
	elif boiled:
		entry.erase("spoil")
		entry["q"] = maxf(1.0, 100.0 - float(cfg()["boiled_q_loss"]) * clampf(f - 1.0, 0.0, 1.0))


## The stack for a portion taken off a fire or out of a pot or tub, cooked
## or not: it keeps the entry's freshness and quality.
static func entry_stack(entry: Dictionary) -> Dictionary:
	var st := Quality.make_stack(entry["item"])
	if float(entry.get("spoil", 0.0)) > 0.0:
		st["spoil"] = float(entry["spoil"])
	if entry.has("q"):
		st["q"] = float(entry["q"])
	Salting.carry(entry, st)   # question 4022
	SeaBlooms.carry(entry, st)
	Stews.carry(entry, st)   # a stew portion keeps what it is made of
	return st


## Food waiting on a fire or in a pot or tub keeps spoiling, at the air plus
## the fire's warmth. A portion that rots is marked done, so it can only be
## taken out (as rotten food).
static func step_entries(a: GameAuthority, entries: Array, pos: Vector3, hours: float, now_h: float, own_fire: Dictionary = {}) -> void:
	if hours <= 0.0 or entries.is_empty():
		return
	var warm := 0.0
	if not own_fire.is_empty():
		warm = Fires.warmth_at(own_fire, pos)
	warm = maxf(warm, Fires.warmth_near(a.entities, pos))
	var lat := Climate.latitude_at(a.world, pos)
	var cool := Climate.cool_at(a.world, pos)
	var slices := maxi(1, ceili(hours / STEP_H))
	var dt := hours / slices
	for en in entries:
		if not perishable(en["item"]):
			continue
		var st := {"item": en["item"], "spoil": float(en.get("spoil", 0.0))}
		Salting.carry(en, st)   # a salted portion keeps longer on the fire too
		var rotted := false
		var hot := Stews.keep_mult(own_fire, en)   # stew kept hot under a lid keeps longer (question 2003)
		for i in slices:
			if advance(st, dt, hot if hot >= 0.0 else temp_mult(Survival.air_c(now_h - hours + (i + 0.5) * dt, lat, cool) + warm)):
				rotted = true
				break
		if rotted:
			en["item"] = st["item"]
			en.erase("spoil")
			en.erase("q")
			en["cooked"] = true
			en["boiled"] = true
		else:
			en["spoil"] = st["spoil"]


# --- eating ----------------------------------------------------------------------

## How much of a portion's food value you get: quality (boiled spoiled food)
## and how far it has spoiled both lower it.
static func worth(st: Dictionary) -> float:
	var w := 1.0
	if float(st.get("q", -1.0)) >= 0.0:
		w = float(st["q"]) / 100.0
	return w * (1.0 - spoiled(st))


# --- display ----------------------------------------------------------------------

## "Spoiled cattail root" while it spoils, otherwise the plain name.
static func display_name(st: Dictionary, base: String) -> String:
	if is_spoiling(st):
		# "Spoiled boar hide (fresh)" read as a contradiction: the "(fresh)" marks an untanned hide.
		return "Spoiled " + base.replace(" (fresh)", "").to_lower()
	return base


## " 40%" while spoiling, " (fresh, 3 d)" while fresh, "" otherwise.
static func tag(st: Dictionary) -> String:
	var d := def_of(st.get("item", ""))
	if d.is_empty():
		return ""
	if is_spoiling(st):
		return ", %d%%" % roundi(100.0 * spoiled(st))
	if d.has("ripens_into"):
		return " (ready in %s)" % hours_text((1.0 - frac(st)) * float(d["keeps_h"]))
	return " (fresh, %s)" % hours_text((1.0 - frac(st)) * float(d["keeps_h"]))


## Inspect line: how long it keeps, or how far it has spoiled.
static func describe_line(st: Dictionary) -> String:
	var d := def_of(st.get("item", ""))
	if d.is_empty():
		return ""
	if d.has("ripens_into"):
		return "Becomes %s in about %s at %s (sooner when warm, later in the cold)" % [
			ItemDefs.item_name(str(d["ripens_into"])).to_lower(), hours_text((1.0 - frac(st)) * float(d["keeps_h"])), Units.temp(float(cfg()["ref_c"]), 0)]
	if is_spoiling(st):
		return "Spoiling: %d%% (completely spoiled in about %s at %s). Eaten unboiled it makes you ill; boiling makes it safe at lower quality" % [
			roundi(100.0 * spoiled(st)), hours_text((2.0 - frac(st)) * float(d["rots_h"])), Units.temp(float(cfg()["ref_c"]), 0)]
	return "Fresh: starts to spoil in about %s at %s (sooner when warm or in sunlight, later in the cold)" % [
		hours_text((1.0 - frac(st)) * float(d["keeps_h"])), Units.temp(float(cfg()["ref_c"]), 0)]


static func hours_text(h: float) -> String:
	if h >= 48.0:
		return "%d d" % roundi(h / 24.0)
	return "%d h" % maxi(1, ceili(h))
