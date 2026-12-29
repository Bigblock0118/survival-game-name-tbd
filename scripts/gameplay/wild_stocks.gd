class_name WildStocks
extends RefCounted
## Game and fish stocks (Block, question 2210, 2026-12-22: game and fish
## both). The land is split into squares (`cell_m` on a side); each square
## keeps a stock level per group of species (deer, boar, small game, fish...),
## 1 when full. Kills, catches and live takes lower it, and it grows back by
## itself over game weeks. Spawning near players and trap catch chances follow
## the level where they happen, so a valley hunted every day or a stream
## fished hard gives less until it has rested.
##
## Kept on the host in `GameAuthority.stocks` and saved with it; sent to
## co-op clients as shared state ("stocks"), so their inspect remarks read it.
## Only squares something was taken from are kept, as
## {"cx,cz": {group: [level, game hour it was that]}}: the level now is worked
## out from those two when asked (nothing ticks). Numbers in data/animals.json
## "stocks".


static func cfg() -> Dictionary:
	return GameData.animals_cfg("stocks")


## The group a species counts in ("" for none). Wolves and bears share
## "predators" (Block, question 2233).
static func group_of(species: String) -> String:
	var groups: Dictionary = cfg().get("groups", {})
	for g in groups:
		if ((groups[g] as Dictionary).get("species", []) as Array).has(species):
			return str(g)
	return ""


static func group_cfg(group: String) -> Dictionary:
	return (cfg().get("groups", {}) as Dictionary).get(group, {})


## The square holding `pos`, as its saved key.
static func cell_key(pos: Vector3) -> String:
	var m := float(cfg().get("cell_m", 256.0))
	return "%d,%d" % [int(floor(pos.x / m)), int(floor(pos.z / m))]


## Level of a group at game hour `now`, from a saved [level, hour]: the gap
## to full closes by 1 - 1/e every recover_days.
static func grown(rec: Array, now: float, recover_days: float) -> float:
	var lv := float(rec[0])
	var dt := maxf(0.0, now - float(rec[1]))
	return clampf(1.0 - (1.0 - lv) * exp(-dt / maxf(1.0, recover_days * 24.0)), 0.0, 1.0)


## The group's stock level (0..1) in the square at `pos` now.
static func level(a: GameAuthority, group: String, pos: Vector3) -> float:
	if group == "":
		return 1.0
	var cell: Dictionary = a.stocks.get(cell_key(pos), {})
	if not cell.has(group):
		return 1.0
	return grown(cell[group], a.clock.hours, float(group_cfg(group).get("recover_days", 10.0)))


## The level for a species' group at `pos` (1 for species in no group).
static func level_for(a: GameAuthority, species: String, pos: Vector3) -> float:
	return level(a, group_of(species), pos)


## Take `count` of `species` from the stock at `pos` (host only). `young`
## takes young_mult as much. Tells player `pid` (when given) once the place
## has become thin. Returns the level after.
static func take(a: GameAuthority, species: String, pos: Vector3, count := 1, young := false, pid := -1) -> float:
	var g := group_of(species)
	if g == "" or count <= 0:
		return 1.0
	var c := cfg()
	var before := level(a, g, pos)
	var amount := float(group_cfg(g).get("take", 0.1)) * float(count)
	if young:
		amount *= float(c.get("young_mult", 0.5))
	var after := maxf(0.0, before - amount)
	var key := cell_key(pos)
	var cell: Dictionary = a.stocks.get(key, {})
	cell[g] = [after, a.clock.hours]
	a.stocks[key] = cell
	if pid >= 0 and a.players.has(pid):
		var said := band_text(g, before)
		var now := band_text(g, after)
		if now != "" and now != said:
			a.feedback.emit(pid, now)
	return after


## The remark for a group at this level ("" while it is still plentiful).
static func band_text(group: String, lv: float) -> String:
	var c := cfg()
	var gc := group_cfg(group)
	if lv < float(c.get("scarce", 0.3)):
		return str(gc.get("scarce_text", ""))
	if lv < float(c.get("few", 0.6)):
		return str(gc.get("few_text", ""))
	return ""


## How many of a species may be kept near a player where the level is `lv`:
## max_near scaled by it, none once it is below empty_below.
static func max_near(max_n: int, lv: float) -> int:
	if lv >= 1.0:
		return max_n
	if lv < float(cfg().get("empty_below", 0.08)):
		return 0
	return mini(max_n, int(ceil(float(max_n) * lv)))


## A trap's catch chances scaled by the stock at the trap.
static func scaled_odds(a: GameAuthority, odds: Dictionary, pos: Vector3) -> Dictionary:
	odds = Deltas.odds(a.world, odds, pos)   # more fish in a river's delta (Kyle, 2026-12-28)
	if a.stocks.is_empty():
		return odds
	var out := {}
	for sp in odds:
		out[sp] = float(odds[sp]) * level_for(a, str(sp), pos)
	return out


## What the character notices about the stocks at what they inspect (I):
## the water's fish, a trap's or animal's own kinds, or on land the thinnest
## land group. "" when all is plentiful.
static func remark(a: GameAuthority, pid: int, target: Dictionary) -> String:
	if a.stocks.is_empty() or not a.players.has(pid):
		return ""
	var pos: Vector3 = a.players[pid]["pos"]
	var groups: Array = []
	match str(target.get("kind", "")):
		"water":
			groups = ["fish", "waterfowl"]
		"entity":
			var e := a.entities.get_entity(int(target.get("id", -1)))
			if e.has("pos"):
				pos = e["pos"]
			if e.has("species"):
				groups = [group_of(str(e["species"]))]
			elif str(e.get("type", "")) == "trap":
				var catch: Dictionary = Traps.kind_cfg(str(e.get("kind", ""))).get("catch", {})
				for sp in catch:
					var g := group_of(str(sp))
					if g != "" and not groups.has(g):
						groups.append(g)
		_:
			groups = land_groups()
	var worst := ""
	var worst_lv := 2.0
	for g in groups:
		if str(g) == "":
			continue
		var lv := level(a, str(g), pos)
		if lv < worst_lv:
			worst_lv = lv
			worst = str(g)
	return band_text(worst, worst_lv) if worst != "" else ""


## The groups whose species live on land.
static func land_groups() -> Array:
	var out: Array = []
	for g in cfg().get("groups", {}):
		if not str(g) in ["fish", "waterfowl"]:
			out.append(str(g))
	return out


## Saved form: squares back at full are left out.
static func to_save(a: GameAuthority) -> Dictionary:
	var out := {}
	for key in a.stocks:
		var cell := {}
		var kept: Dictionary = a.stocks[key]
		for g in kept:
			if level(a, str(g), _cell_centre(str(key))) < 0.995:
				cell[g] = (kept[g] as Array).duplicate()
		if not cell.is_empty():
			out[key] = cell
	return out


static func from_save(a: GameAuthority, d: Variant) -> void:
	a.stocks = {}
	if not d is Dictionary:
		return
	for key in d:
		var cell := {}
		for g in d[key]:
			var rec: Array = d[key][g]
			if rec.size() >= 2:
				cell[str(g)] = [float(rec[0]), float(rec[1])]
		a.stocks[str(key)] = cell


## Co-op client: the host's stocks, as sent in shared state.
static func mirror(a: GameAuthority, d: Variant) -> void:
	from_save(a, d)


static func _cell_centre(key: String) -> Vector3:
	var m := float(cfg().get("cell_m", 256.0))
	var parts := key.split(",")
	return Vector3((float(parts[0]) + 0.5) * m, 0.0, (float(parts[1]) + 0.5) * m)
