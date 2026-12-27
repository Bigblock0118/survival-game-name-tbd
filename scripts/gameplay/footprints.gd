class_name Footprints
extends RefCounted
## Footprints and animal tracks to read and follow (Block, questions 78 and
## 2214 (a), 2026-12-22; picked to build by Kyle, 2026-12-23; first draft).
## A walker (a player or a land animal) stepping onto another block column
## leaves its print there when the ground takes one: lying snow, sand, or mud
## (soil that is wet from rain or lies at the water's edge). Prints fade over
## game hours, sooner on sand than in mud or snow; new snow buries the ones in
## snow and a thaw melts them away. The crosshair reads them ("Red deer tracks
## in the snow, a few hours old, heading north"; `reading`, from VoxelHints)
## and `FootprintViews` draws them.
##
## One print a column, the newest: GameAuthority.trails "prints", Vector2i
## column -> [walker (a species, "player" or the shoes worn), game hour, x, feet height, z, yaw, ground, snow depth
## in cm]. It is a part of the trails state, set and dropped through
## `Trails.put` and `Trails.drop`, so co-op clients get it by place with the
## rest (question 2091, NetInterest). An entry is taken out and put in again
## when trodden anew. Backdated arrivals can follow newer prints. Fade stops at the
## first young one. Numbers in data/animals.json "footprints". Runs on the
## host only (from `Trails.step` and `Animals.add_wild`); a client reads the replicated entries.

const WALKER := 0
const HOUR := 1
const X := 2
const Y := 3
const Z := 4
const YAW := 5
const GROUND := 6
const DEPTH := 7

const COMPASS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
const WET_CELL_M := 64.0   # the rain's wetness is worked out once per this square and quarter hour
const EDGE_M := 0.3        # a print's middle keeps this far inside its column
const RAIN_BAND_M := 16.0  # heavy rain is worked out per wet square and this much height (snow up high)
const RAIN_KEEP_H := 240   # a square's kept rain hours start over after this many game hours


static func cfg() -> Dictionary:
	return GameData.animals_cfg("footprints")


## How a walker's prints look: {"print", "size_m", "name"}; empty for one that
## leaves none (fish, or a land animal `missing` its print).
static func kind(walker: String) -> Dictionary:
	var c := cfg()
	return (c["walkers"] as Dictionary).get(walker, (c["shoes"] as Dictionary).get(walker, {}))


## What player `pid` leaves the prints of: the shoes they wear (an item id in
## "shoes"), or "player", the bare foot (asked for by Kyle, 2026-12-23).
static func shod(a: GameAuthority, pid: int) -> String:
	var st = (a.players[pid]["inv"]["worn"] as Array)[Inventory.WORN_SLOTS.find("shoes")]
	var id := "" if st == null else str(st["item"])
	return id if (cfg()["shoes"] as Dictionary).has(id) else "player"


## One approach per wild group (3551). Trace back over loaded, walkable
## ground, then record oldest first. No searches for a better route.
static func arrival(a: GameAuthority, species: String, pos: Vector3, outward: Vector3) -> void:
	var animal := Animals.spec(species)
	if animal.get("habitat", "") == "water" or animal.has("lays") or kind(species).is_empty():
		return
	var c := cfg()
	var count := int(c["approach_prints"])
	var step := outward.normalized() * float(c["approach_m"]) / count
	var back: Array[Vector3] = []
	var p := pos
	for i in count:
		var next := p + step
		if not a.world.filled.has(Vector2i(floori(next.x) >> 4, floori(next.z) >> 4)):
			break
		var on_land: Variant = Animals.land_spot(a, next.x, next.z, p.y)
		if on_land == null:
			break
		p = on_land
		back.append(p)
	for i in range(back.size() - 1, -1, -1):
		var age := lerpf(float(c["approach_recent_h"]), float(c["approach_oldest_h"]),
			float(i) / maxi(1, count - 1))
		var hour := a.clock.hours - age
		# Looking into last summer would reset the current snow series.
		if hour < Snow.anchor_hour(a.clock.hours):
			continue
		lay(a, species, back[i] + step, back[i], hour)


## Every print in insertion order.
static func all(a: GameAuthority) -> Dictionary:
	return a.trails.get("prints", {})


## `walker` stepped from `from` onto another column at `to` (feet positions):
## leave its print there if the ground takes one. Returns whether it did.
static func lay(a: GameAuthority, walker: String, from: Vector3, to: Vector3, hour := INF) -> bool:
	if kind(walker).is_empty():
		return false
	var w := a.world
	if absf(w.ground_height_at(to.x, to.z, to.y + 0.3) - to.y) > 0.1:
		return false   # in the air or swimming
	var ground := ground_at(a, to, hour)
	if ground == "":
		return false
	var k := Vector2i(floori(to.x), floori(to.z))
	var way := Vector2(to.x - from.x, to.z - from.z).normalized()
	var px := clampf(to.x + way.x * 0.35, k.x + EDGE_M, k.x + 1.0 - EDGE_M)
	var pz := clampf(to.z + way.y * 0.35, k.y + EDGE_M, k.y + 1.0 - EDGE_M)
	if hour == INF:
		hour = a.clock.hours
	else:
		# An old approach cannot displace a newer real step or crowd out
		# the live tracks in a full log.
		var existing: Array = all(a).get(k, [])
		if all(a).size() >= int(cfg()["max"]) or (not existing.is_empty() and float(existing[HOUR]) >= hour):
			return false
	var depth := Snow.lying_cm(w, to, hour) if ground == "snow" else 0.0
	Trails.drop(a, "prints", k)
	while all(a).size() >= int(cfg()["max"]):
		for old in all(a):
			Trails.drop(a, "prints", old)
			break
	Trails.put(a, "prints", k, [walker, hour, px, to.y, pz, atan2(way.x, way.y), ground, depth])
	return true


## What the ground under feet at `pos` takes prints as: "snow", "sand", "mud"
## or "" (dry soil, grass, rock, a floor).
static func ground_at(a: GameAuthority, pos: Vector3, hour := INF) -> String:
	var w := a.world
	if Snow.lying_cm(w, pos, a.clock.hours if hour == INF else hour) >= float(Snow.cfg()["show_cm"]):
		return "snow"
	var c := cfg()
	var m := _under(w, pos)
	if m == VoxelDefs.SAND or m == VoxelDefs.LOOSE_SAND:
		return "sand"
	var gname := BlockRegistry.type_name(m)
	if gname == "mud" or gname == "loose_mud" or gname == "mud_half":
		return "mud"   # mud always takes a print (question 98802)
	if not (c["mud_on"] as Array).has(gname):
		return ""
	if w.wdist(floori(pos.x), floori(pos.z)) <= float(c["mud_water_m"]):
		return "mud"
	var wet := _rain_wet(a, pos) if hour == INF else Weather.ground_wet(hour, Weather.place(w, pos))
	if wet >= float(c["mud_wet"]) and Snow.exposed(w, pos):
		return "mud"
	return ""


## The ground state under feet at `pos` (a half-height block as its full one).
static func _under(w: VoxelWorld, pos: Vector3) -> int:
	var y := pos.y - 0.05
	var m := w.ground_block(floori(pos.x), floori(y), floori(pos.z))
	if m == VoxelDefs.SUBDIV:
		m = w.get_micro(floori(pos.x * 2.0), floori(y * 2.0), floori(pos.z * 2.0))
	return m


## Weather.ground_wet, kept per square and quarter hour: a herd on the move
## asks at every step, and each answer reads the last six hours' weather.
static func _rain_wet(a: GameAuthority, pos: Vector3) -> float:
	var slot := floori(a.clock.hours * 4.0)
	var kept: Dictionary = a.get_meta("footprint_wet", {})
	if int(kept.get("slot", -1)) != slot or bool(kept.get("fixed", false)) != Climate.is_fixed():
		kept = {"slot": slot, "fixed": Climate.is_fixed(), "at": {}}
		a.set_meta("footprint_wet", kept)
	var cell := Vector2i(floori(pos.x / WET_CELL_M), floori(pos.z / WET_CELL_M))
	var at: Dictionary = kept["at"]
	if not at.has(cell):
		at[cell] = Weather.ground_wet(a.clock.hours, Weather.place(a.world, pos))
	return float(at[cell])


## How clear a print still is: 1 fresh, falling to 0 when it is gone (faded,
## snowed over, melted, or its ground dug away or built on). `depths` keeps
## the snow depth by height for a caller that asks for many at once.
static func clearness(a: GameAuthority, p: Array, depths := {}) -> float:
	var life := float(cfg()["life_h"][p[GROUND]])
	var left := 1.0 - age_h(a, p) / life
	if left <= 0.0:
		return 0.0
	var w := a.world
	var pos := Vector3(p[X], p[Y], p[Z])
	# Heavy rain in the open takes time off what it has left (Block, question
	# 3552 (a)): every hour of it since the print was made, for good.
	var rain := rain_hours(a, pos, float(p[HOUR]), a.clock.hours)
	if rain > 0.0 and Weather.exposed(w, pos):
		left -= rain * float(cfg()["heavy_rain_age"]) / life
		if left <= 0.0:
			return 0.0
	if not w.filled.has(Vector2i(floori(pos.x) >> 4, floori(pos.z) >> 4)):
		return 0.0
	var mx := floori(pos.x * 2.0)
	var mz := floori(pos.z * 2.0)
	if not w.is_solid_micro(mx, floori((pos.y - 0.05) * 2.0), mz) or w.is_solid_micro(mx, floori((pos.y + 0.05) * 2.0), mz):
		return 0.0
	if p[GROUND] != "snow":
		return minf(left, 1.0)
	var h := floori(pos.y / 4.0)
	if not depths.has(h):
		depths[h] = Snow.depth_cm(a.clock.hours, Climate.latitude_at(w, pos), Climate.cool_at(w, pos))
	var now := float(depths[h])
	if now < float(Snow.cfg()["show_cm"]):
		return 0.0
	var fresh := now - float(p[DEPTH])   # snow fallen on it since
	return minf(left, 1.0 - clampf(fresh / float(cfg()["bury_cm"]), 0.0, 1.0))


static func age_h(a: GameAuthority, p: Array) -> float:
	return maxf(0.0, a.clock.hours - float(p[HOUR]))


## Hours of heavy rain (Weather.report: rain at climate.json weather.names
## "heavy" or more) that fell on `pos`'s square between game hours `from_h`
## and `to_h`. Weather is worked out from the clock, so this is the same on
## the host and co-op clients and needs nothing saved; each whole hour gone
## by is read once per square and kept (`_rain_cell`), so held weather (F6)
## that was seen falling stays fallen once it is let go. The hour now is read
## again each quarter hour.
static func rain_hours(a: GameAuthority, pos: Vector3, from_h: float, to_h: float) -> float:
	if a.clock == null or to_h <= from_h or Climate.is_fixed():
		return 0.0
	var cell := _rain_cell(a, pos)
	return _rain_until(a, cell, to_h) - _rain_until(a, cell, from_h)


## Heavy rain hours in a square from its first kept hour up to game hour `t`.
static func _rain_until(a: GameAuthority, cell: Dictionary, t: float) -> float:
	var i := floori(t)
	var base: int = cell["base"]
	if i < base:
		return 0.0
	var now := floori(a.clock.hours)
	var cum: PackedFloat32Array = cell["cum"]
	var at: Vector3 = cell["pos"]
	while base + cum.size() - 1 < mini(i + 1, now):   # hours gone by, read once each
		var h := base + cum.size() - 1
		cum.append(cum[cum.size() - 1] + _heavy(a, at, float(h) + 0.5))
	cell["cum"] = cum
	if i >= now:   # the hour going on now: as it is this quarter hour
		var slot := floori(a.clock.hours * 4.0)
		if int(cell.get("slot", -1)) != slot or str(cell.get("held", "")) != Climate.weather_override():
			cell["slot"] = slot
			cell["held"] = Climate.weather_override()
			cell["now"] = _heavy(a, at, a.clock.hours)
		return cum[now - base] + (t - float(now)) * float(cell["now"])
	return cum[i - base] + (t - float(i)) * (cum[i - base + 1] - cum[i - base])


## 1 when heavy rain falls at `pos` at game hour `h`, else 0.
static func _heavy(a: GameAuthority, pos: Vector3, h: float) -> float:
	var w := Weather.report(h, Climate.latitude_at(a.world, pos), Weather.place(a.world, pos))
	return 1.0 if str(w["kind"]) == "rain" and float(w["precip"]) >= float(Climate.cfg("weather")["names"]["heavy"]) else 0.0


## The kept heavy rain hours of the WET_CELL_M square (and RAIN_BAND_M of
## height, for rain or snow up high) round `pos`: {"base" (its first game
## hour), "cum" (hours of heavy rain before base + i), "pos" (its middle,
## where the weather is read, so every caller and co-op player gets the same
## answer)}. Its first hour is as far back as a print lasts; one kept for
## more than RAIN_KEEP_H starts over.
static func _rain_cell(a: GameAuthority, pos: Vector3) -> Dictionary:
	var kept: Dictionary = a.get_meta("footprint_rain", {})
	if kept.is_empty() or bool(kept["fixed"]) != Climate.is_fixed() or int(kept["seed"]) != Climate.weather_seed():
		kept = {"fixed": Climate.is_fixed(), "seed": Climate.weather_seed(), "at": {}}
		a.set_meta("footprint_rain", kept)
	var at: Dictionary = kept["at"]
	var k := Vector3i(floori(pos.x / WET_CELL_M), floori(pos.y / RAIN_BAND_M), floori(pos.z / WET_CELL_M))
	var now := floori(a.clock.hours)
	var cell: Dictionary = at.get(k, {})
	if cell.is_empty() or now - int(cell["base"]) > RAIN_KEEP_H or now < int(cell["base"]):
		var mid := Vector3((float(k.x) + 0.5) * WET_CELL_M, (float(k.y) + 0.5) * RAIN_BAND_M, (float(k.z) + 0.5) * WET_CELL_M)
		cell = {"base": now - ceili(_longest_h()) - 1, "cum": PackedFloat32Array([0.0]), "pos": mid}
		at[k] = cell
	return cell


## The longest a print lasts on any ground, in game hours.
static func _longest_h() -> float:
	var longest := 0.0
	for g in cfg()["life_h"]:
		longest = maxf(longest, float(cfg()["life_h"][g]))
	return longest


## What the crosshair says about block `b`'s top: "" with no print on it.
static func reading(a: GameAuthority, b: Vector3i) -> String:
	var p: Array = all(a).get(Vector2i(b.x, b.z), [])
	if p.is_empty() or kind(p[WALKER]).is_empty() or floori(float(p[Y]) - 0.05) != b.y or clearness(a, p) <= 0.0:
		return ""
	return "%s in the %s, %s, heading %s" % [kind(p[WALKER])["name"], p[GROUND], age_words(age_h(a, p)), heading(float(p[YAW]))]


static func age_words(h: float) -> String:
	if h < 1.0:
		return "fresh"
	if h < 3.0:
		return "an hour or two old"
	if h < 9.0:
		return "a few hours old"
	if h < 18.0:
		return "about half a day old"
	return "about a day old" if h < 36.0 else "more than a day old"


## The compass word for a yaw (0 looks along +Z, south, as animals' do).
static func heading(yaw: float) -> String:
	return COMPASS[posmod(roundi(yaw / (PI / 4.0)), 8)]


## Forget the prints that have outlived the longest-lasting ground (from
## `Trails.fade`, once a game hour). Stop at the
## first young one. Backdated prints behind it still disappear on time
## through `clearness`, even if their slots are reclaimed a few hours later.
static func fade(a: GameAuthority) -> int:
	var longest := _longest_h()
	var gone: Array[Vector2i] = []
	for k in all(a):
		if age_h(a, all(a)[k]) < longest:
			break
		gone.append(k)
	for k in gone:
		Trails.drop(a, "prints", k)
	return gone.size()


## The land animals that have no print yet: they walk without leaving one. The
## smoke test fails on any, so a new animal gets its line in "walkers"; in the
## game it is only a line in the log, not an error on the screen.
static func missing(animals: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var walkers: Dictionary = (animals.get("footprints", {}) as Dictionary).get("walkers", {})
	var species: Dictionary = animals.get("species", {})
	for sp: String in species:
		if species[sp].get("habitat", "") != "water" and not walkers.has(sp):
			out.append(sp)
	return out


## The shoes that have no print yet: they leave a bare foot's (smoke test).
static func shoes_missing(items: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in items:
		if str((items[id] as Dictionary).get("wear", "")) == "shoes" and not (cfg()["shoes"] as Dictionary).has(id):
			out.append(id)
	return out


static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = db["animals"].get("footprints", {})
	for n in ["approach_m", "approach_prints", "approach_recent_h", "approach_oldest_h", "max", "mud_water_m", "mud_wet", "bury_cm", "view_m"]:
		if float(c.get(n, 0.0)) <= 0.0:
			errors.append("animals.json footprints: %s must be above 0" % n)
	if int(c.get("approach_prints", 0)) < 1 or float(c.get("approach_recent_h", 0)) > float(c.get("approach_oldest_h", 0)):
		errors.append("animals.json footprints: check approach count and age range")
	if float(c.get("heavy_rain_age", -1.0)) < 0.0:
		errors.append("animals.json footprints: heavy_rain_age must be 0 or more")
	for g in ["snow", "mud", "sand"]:
		if float((c.get("life_h", {}) as Dictionary).get(g, 0.0)) <= 0.0:
			errors.append("animals.json footprints: life_h needs %s above 0" % g)
	var walkers: Dictionary = c.get("walkers", {})
	var species: Dictionary = db["animals"].get("species", {})
	if not walkers.has("player"):
		errors.append("animals.json footprints: walkers needs the player")
	for wk in walkers:
		if wk != "player" and not species.has(wk):
			errors.append("animals.json footprints: unknown walker '%s'" % wk)
	var shoes: Dictionary = c.get("shoes", {})
	for id in shoes:
		if str((db["items"].get(id, {}) as Dictionary).get("wear", "")) != "shoes":
			errors.append("animals.json footprints: '%s' in shoes is not something worn on the feet" % id)
	var kinds := walkers.duplicate()
	kinds.merge(shoes)
	for wk in kinds:
		var d: Dictionary = kinds[wk]
		if not FootprintViews.PRINTS.has(d.get("print", "")) or float(d.get("size_m", 0.0)) <= 0.0 or str(d.get("name", "")) == "":
			errors.append("animals.json footprints: '%s' needs a known print, a size_m and a name" % wk)
	var none := missing(db["animals"])
	if not none.is_empty():
		push_warning("animals.json footprints: no print for %s, so they leave no tracks" % ", ".join(none))
