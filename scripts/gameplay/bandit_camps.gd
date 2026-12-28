class_name BanditCamps
extends RefCounted
## Rare hidden camps of the ash-marked (asked for by Kyle, 2026-12-28: "we
## need to add rare bandit camps around", "make them have potentially good
## loot there"; design in docs/design/fighting-and-bandits.md).
##
## A camp is a cold fire pit with a stash of stolen goods beside it, kept by
## two or three of the ash-marked. Each `cell_m` square of the world may hold
## one (`chance`, about one in ten; Kyle: "make sure bandit camps are rare"), never within band_keep_m of a band camp nor near the start.
## Nothing is made until a player comes within `lay_m`: then the site is
## chosen from the world seed and laid out (one record in
## `a.settlements["bandit_camps"]`, saved with the bands), so a world that is
## never walked costs nothing. The guards stand by the fire while a player is
## within `wake_m` and are put away when every player is far off; they fight
## anyone who comes within `guard_m`. Kill or drive off every guard and the
## camp is cleared for good (the coordinator's default, 2026-12-28, which Kyle
## can change: guards coming back after a season, or camps sending out the
## roaming groups, are the other two choices). Numbers in data/fighting.json
## "camps".

const SALT := 6113
const KEY := "bandit_camps"


static func cfg() -> Dictionary:
	return Fighters.data().get("camps", {})


## Every camp record by cell key: {"cell", "none"} for a cell with none, or
## {"cell", "pos", "fire", "stash", "guards", "out", "cleared"}.
static func records(a: GameAuthority) -> Dictionary:
	if not a.settlements.has(KEY):
		a.settlements[KEY] = {}
	return a.settlements[KEY]


## The live camps (with a site), for tests and the F6 panel.
static func camps(a: GameAuthority) -> Array:
	var out: Array = []
	for k in records(a):
		var r: Dictionary = records(a)[k]
		if r.has("pos"):
			out.append(r)
	return out


static func _cell_of(p: Vector3, size: float) -> Vector2i:
	return Vector2i(floori(p.x / size), floori(p.z / size))


static func step(a: GameAuthority, delta: float) -> void:
	var c := cfg()
	if c.is_empty():
		return
	var acc := float(a.get_meta("bandit_camp_acc", 0.0)) + delta
	if acc < float(c.get("check_s", 4.0)):
		a.set_meta("bandit_camp_acc", acc)
		return
	a.set_meta("bandit_camp_acc", 0.0)
	var size := float(c.get("cell_m", 512.0))
	var lay := float(c.get("lay_m", 180.0))
	var recs := records(a)
	var searched := 0   # one cell's site search per check at most, so no frame takes several
	for pid in a.players:
		var p: Vector3 = a.players[pid]["pos"]
		var cc := _cell_of(p, size)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cell := cc + Vector2i(dx, dz)
				var k := "%d,%d" % [cell.x, cell.y]
				if recs.has(k):
					continue
				if WorldGenerator.hash3(cell.x, cell.y, 1, a.world.world_seed + SALT) >= float(c.get("chance", 0.1)):
					recs[k] = {"cell": k, "none": true}   # most cells: no camp, decided at once
					continue
				if searched > 0:
					continue
				searched += 1
				var spot = _site(a, cell, p, lay)
				if spot is String:   # "wait": not near enough, or its land isn't made yet
					continue
				if spot == null:
					recs[k] = {"cell": k, "none": true}
				else:
					recs[k] = lay_out(a, k, spot)
	for k in recs:
		var r: Dictionary = recs[k]
		if r.has("pos") and not bool(r.get("cleared", false)):
			_wake_or_sleep(a, r)


## Where cell `cell`'s camp goes: a Vector3, null when the cell has none, or
## "wait" while no player is within `lay` of it or its land isn't made.
static func _site(a: GameAuthority, cell: Vector2i, p: Vector3, lay: float) -> Variant:
	var c := cfg()
	var size := float(c.get("cell_m", 512.0))
	var sd := a.world.world_seed + SALT
	if WorldGenerator.hash3(cell.x, cell.y, 1, sd) >= float(c.get("chance", 0.3)):
		return null
	var edge := 40.0
	var waiting := false
	if WorldGenerator.hash3(cell.x, cell.y, 2, sd) < float(c.get("river_share", 0.4)):
		# Some camps keep watch over a river crossing (Kyle, 2026-12-28): a
		# river is a quick road, and a risky one. No crossing found on the
		# land made so far, and the camp goes on the open ground as any other.
		var ford = _crossing_site(a, cell, p, lay)
		if ford is Vector3:
			return ford
	for k in int(c.get("tries", 10)):
		var x := cell.x * size + edge + WorldGenerator.hash3(cell.x, cell.y, 10 + k, sd) * (size - 2.0 * edge)
		var z := cell.y * size + edge + WorldGenerator.hash3(cell.x, cell.y, 40 + k, sd) * (size - 2.0 * edge)
		if Vector2(x - p.x, z - p.z).length() > lay:
			waiting = true   # wait until a player is close enough that this land is made
			continue
		var start: Array = c.get("keep_from_start", [108, 128, 320])
		if Vector2(x - float(start[0]), z - float(start[1])).length() < float(start[2]):
			continue
		if not a.world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
			waiting = true
			continue
		var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, p.y + 30.0))
		if g == null or Bandits.near_band(a, g):
			continue
		return g
	return "wait" if waiting else null


## A river crossing in cell `cell`, on land a player has made within `lay`
## of `p`: a bank spot by flowing water no wider than ford_m, with land on the
## far side. Found by stepping down the generator's distance to water from
## seeded points, so it follows whatever rivers the generator makes. A Vector3,
## or null.
static func _crossing_site(a: GameAuthority, cell: Vector2i, p: Vector3, lay: float) -> Variant:
	var c := cfg()
	var size := float(c.get("cell_m", 512.0))
	var sd := a.world.world_seed + SALT
	var w := a.world
	for k in int(c.get("river_tries", 48)):
		var x := cell.x * size + 24.0 + WorldGenerator.hash3(cell.x, cell.y, 100 + k, sd) * (size - 48.0)
		var z := cell.y * size + 24.0 + WorldGenerator.hash3(cell.x, cell.y, 200 + k, sd) * (size - 48.0)
		if Vector2(x - p.x, z - p.z).length() > lay:
			continue
		var bank := _to_bank(w, Vector2(x, z), size, cell)
		if bank == Vector2.INF:
			continue
		var across := _ford_dir(w, bank)
		if across == Vector2.ZERO:
			continue
		var g = Animals.land_spot(a, bank.x, bank.y, w.ground_height_at(bank.x, bank.y, p.y + 30.0))
		if g == null or Bandits.near_band(a, g):
			continue
		var start: Array = c.get("keep_from_start", [108, 128, 320])
		if Vector2((g as Vector3).x - float(start[0]), (g as Vector3).z - float(start[1])).length() < float(start[2]):
			continue
		return g
	return null


static func _made(w: VoxelWorld, q: Vector2) -> bool:
	return w.filled.has(Vector2i(floori(q.x) >> 4, floori(q.y) >> 4))


## Step from `q` down the generator's distance to water until about bank_m
## from it, staying in `cell` and on made land; Vector2.INF if it doesn't get there.
static func _to_bank(w: VoxelWorld, q: Vector2, size: float, cell: Vector2i) -> Vector2:
	var bank := float(cfg().get("bank_m", 4.0))
	for i in 12:
		if not _made(w, q):
			return Vector2.INF
		var d := w.wdist(floori(q.x), floori(q.y))
		if d == INF or d > 120.0:
			return Vector2.INF   # far from any water
		if d <= bank:
			return q if w.water_surface(floori(q.x), floori(q.y)) < 0 else Vector2.INF
		var gx := w.wdist(floori(q.x) + 2, floori(q.y)) - w.wdist(floori(q.x) - 2, floori(q.y))
		var gz := w.wdist(floori(q.x), floori(q.y) + 2) - w.wdist(floori(q.x), floori(q.y) - 2)
		var gr := Vector2(gx, gz)
		if gr.length() < 0.01 or is_inf(gr.x) or is_inf(gr.y):
			return Vector2.INF
		q -= gr.normalized() * maxf(1.0, d - bank)
		if floori(q.x / size) != cell.x or floori(q.y / size) != cell.y:
			return Vector2.INF
	return Vector2.INF


## The way across flowing water from bank `b` when it is narrow enough to
## ford (no wider than ford_m, land on the far side); Vector2.ZERO otherwise.
static func _ford_dir(w: VoxelWorld, b: Vector2) -> Vector2:
	var most := float(cfg().get("ford_m", 14.0))
	for i in 8:
		var dir := Vector2.from_angle(float(i) * TAU / 8.0)
		var wet := 0
		var flowing := false
		var j := 1
		while j <= int(most) + 8:
			var q := b + dir * float(j)
			if not _made(w, q):
				break
			var qx := floori(q.x)
			var qz := floori(q.y)
			if w.water_surface(qx, qz) >= 0:
				wet += 1
				flowing = flowing or w.flow_at(qx, qz).length() > 0.05
			elif wet > 0:
				if flowing and wet <= int(most):
					return dir   # across and out the far side
				break
			elif j > 8:
				break   # no water this way
			j += 1
	return Vector2.ZERO


## Lay out a camp at `at`: the cold fire, the stash beside it, and its guards'
## number. Returns its record.
static func lay_out(a: GameAuthority, k: String, at: Vector3) -> Dictionary:
	var c := cfg()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.world.world_seed, k, SALT])
	var pit := Fires.make_fire(at)
	pit["ash"] = 0.6   # a cold fire, kept small and fed at night
	pit["bandit_camp"] = k
	var fire := a.entities.add(pit)
	var side := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)).normalized() * 1.8
	var sp = Animals.land_spot(a, at.x + side.x, at.z + side.z, at.y)
	var spos: Vector3 = sp if sp != null else at + side
	var item := Quality.make_stack(str(c.get("stash_item", "storage_basket")), 1)
	var slots: Array = []
	slots.resize(int(Storage.cdef(item["item"]).get("slots", 16)))
	var loot := stash_loot(rng)
	for i in mini(loot.size(), slots.size()):
		slots[i] = loot[i]
	item["contents"] = slots
	var stash := a.entities.add({"type": "storage", "pos": spos, "item": item, "bandit_camp": k})
	var gr: Array = c.get("guards", [2, 3])
	return {"cell": k, "pos": at, "fire": fire, "stash": stash, "guards": rng.randi_range(int(gr[0]), int(gr[1])),
		"group": 2000000 + absi(hash(k)) % 1000000, "out": false, "cleared": false}


## What a camp's stash holds: a few common things, a chance of good ones and
## a small chance of something rare (Kyle: "potentially good loot").
static func stash_loot(rng: RandomNumberGenerator) -> Array:
	var c := cfg()
	var out: Array = []
	var tiers: Array = c.get("stash", [])
	for t in tiers:
		var tier: Dictionary = t
		if rng.randf() >= float(tier.get("chance", 1.0)):
			continue
		var pr: Array = tier.get("picks", [1, 1])
		var goods: Array = (tier.get("goods", []) as Array).duplicate()
		for i in rng.randi_range(int(pr[0]), int(pr[1])):
			if goods.is_empty():
				break
			var gd: Dictionary = goods.pop_at(rng.randi() % goods.size())
			var cr: Array = gd.get("count", [1, 1])
			var n := rng.randi_range(int(cr[0]), int(cr[1]))
			var st: Dictionary
			if gd.has("material"):
				st = Quality.make_stack(str(gd["item"]), n, [{"material": str(gd["material"]), "condition": "sound"}])
			else:
				st = Quality.make_stack(str(gd["item"]), n)
			out.append(st)
	return out


## Guards stand by the fire while a player is near; put away when all are far.
static func _wake_or_sleep(a: GameAuthority, r: Dictionary) -> void:
	var c := cfg()
	var at: Vector3 = r["pos"]
	var near := Bandits.nearest_player_m(a, at)
	if not bool(r.get("out", false)):
		if near <= float(c.get("wake_m", 90.0)) and int(r.get("guards", 0)) > 0:
			_guards_out(a, r)
		return
	if near > float(Bandits.cfg().get("despawn_m", 120.0)) + 20.0:
		for e in guards_of(a, r):
			if str(e.get("fight", "")) == "flee":
				lost_guard(a, e, -1)   # ran off and didn't come back
			else:
				_home(a, r, e)
			a.entities.remove(int(e["id"]))
		r["out"] = false


static func _guards_out(a: GameAuthority, r: Dictionary) -> void:
	var at: Vector3 = r["pos"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.world.world_seed, str(r["cell"]), int(a.clock.hours)])
	var weapons: Array = Bandits.cfg().get("weapons", ["club"])
	var n := int(r["guards"])
	for i in n:
		var ang := TAU * float(i) / float(maxi(1, n)) + 0.4
		var g = Animals.land_spot(a, at.x + cos(ang) * 2.2, at.z + sin(ang) * 2.2, at.y)
		var pos: Vector3 = g if g != null else at
		var e := {"type": Bandits.TYPE, "group": int(r["group"]), "n": i, "camp": str(r["cell"]),
			"body": "female" if rng.randf() < 0.3 else "male",
			"look": Bandits._look(rng), "worn": Bandits._wear(), "weapon": str(weapons[rng.randi() % weapons.size()]),
			"loot": [], "taken": [],
			"pos": pos, "to": pos, "t0": a.clock.hours, "t1": a.clock.hours, "yaw": ang + PI, "face": ang + PI,
			"fight": "guard", "foe": -1, "since_h": a.clock.hours, "seen_h": a.clock.hours}
		a.entities.add(e)
	r["out"] = true


## The guards of camp `r` that are about.
static func guards_of(a: GameAuthority, r: Dictionary) -> Array:
	var out: Array = []
	for e in a.entities.typed(Bandits.TYPE):
		if str(e.get("camp", "")) == str(r["cell"]):
			out.append(e)
	return out


static func record_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	var k := str(e.get("camp", ""))
	return records(a).get(k, {}) if k != "" else {}


## A guard back at the fire: what they took goes into the stash.
static func _home(a: GameAuthority, r: Dictionary, e: Dictionary) -> void:
	var taken: Array = e.get("taken", [])
	if taken.is_empty():
		return
	var stash := a.entities.get_entity(int(r.get("stash", -1)))
	if not stash.is_empty():
		var slots: Array = Storage.contents(stash)
		for st in taken:
			for i in slots.size():
				if slots[i] == null:
					slots[i] = st
					break
		a.entities.changed(int(r["stash"]))
	e["taken"] = []


## One guard's turn: watch from the fire; anyone within guard_m is set on by
## the whole camp. A guard sent "leave" (after robbing you, or calmed) walks
## back to the fire and keeps watch again.
static func guard_step(a: GameAuthority, e: Dictionary) -> void:
	var r := record_of(a, e)
	var at := Settlements.pos_at(e, a.clock.hours)
	if r.is_empty():
		a.entities.remove(int(e["id"]))
		return
	var home: Vector3 = r["pos"]
	var st := str(e.get("fight", ""))
	if st == "leave":
		if Vector2(home.x - at.x, home.z - at.z).length() > 2.6:
			if not Fighters._leg(a, e, at, home, false):
				Fighters._stand(a, e, at, a.clock.hours)
			return
		_home(a, r, e)
		Fighters.start(a, e, "guard", -1)
		e["foe"] = -1
	var gm := float(cfg().get("guard_m", 22.0))
	for pid in a.players:
		if OneLife.is_out(a, int(pid)) or not Fighters._foe_ok(a, int(pid)):
			continue
		var fp: Vector3 = a.players[pid]["pos"]
		if Vector2(fp.x - home.x, fp.z - home.z).length() <= gm:
			for o in guards_of(a, r):
				if str(o.get("fight", "")) == "guard":
					Fighters.start(a, o, "fight", int(pid))
			a.feedback.emit(int(pid), "Grey faces rise from a cold fire: you've walked into a camp of the ash-marked.")
			return
	Fighters._stand(a, e, at, a.clock.hours + Fighters.game_h(0.6))


## May guard `e` chase a foe at `fp`? Only within chase_m of their fire.
static func may_chase(a: GameAuthority, e: Dictionary, fp: Vector3) -> bool:
	var r := record_of(a, e)
	if r.is_empty():
		return true
	var home: Vector3 = r["pos"]
	return Vector2(fp.x - home.x, fp.z - home.z).length() <= float(cfg().get("chase_m", 60.0))


## A guard is gone for good (killed, or fled out of sight): one fewer at the
## camp; the last one gone leaves it cleared, its stash for the taking.
static func lost_guard(a: GameAuthority, e: Dictionary, pid: int) -> void:
	var r := record_of(a, e)
	if r.is_empty():
		return
	r["guards"] = maxi(0, int(r.get("guards", 0)) - 1)
	if int(r["guards"]) == 0 and not bool(r.get("cleared", false)):
		r["cleared"] = true
		r["out"] = false
		if a.players.has(pid):
			a.feedback.emit(pid, "That was the last of them: the camp of the ash-marked is yours, and their stash by the fire with it.")


## Debug (F6, asked for by Kyle, 2026-12-28, to test them): lay a camp out
## about debug_m from player `pid` now. Says why when there's no room for one.
static func debug_make(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {}
	var p: Vector3 = a.players[pid]["pos"]
	var r := float(cfg().get("debug_m", 45.0))
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var x := p.x + cos(ang) * r
		var z := p.z + sin(ang) * r
		if not a.world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
			continue
		var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, p.y + 30.0))
		if g == null or Bandits.near_band(a, g):
			continue
		var n := 0
		while records(a).has("debug,%d" % n):
			n += 1
		var k := "debug,%d" % n
		var rec := lay_out(a, k, g)
		records(a)[k] = rec
		var dir: String = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][int(round(ang / (TAU / 8.0))) % 8]
		a.feedback.emit(pid, "A camp of the ash-marked is now about %s to the %s, %d of them keeping it." % [Units.length(r), dir, int(rec["guards"])])
		return rec
	a.feedback.emit(pid, "No room for a camp of the ash-marked here (water, steep ground, or a band's camp too near). Try more open ground.")
	return {}


## Debug (F6 jump, asked for by Kyle, 2026-12-28): the nearest camp that may
## still be kept, within `max_cells` cells of `from`: {"key", "cell", "pos",
## "laid"}, where an unlaid camp's pos is its first spot to try; {} if none.
static func nearest_target(a: GameAuthority, from: Vector3, max_cells := 8, skip: Dictionary = {}) -> Dictionary:
	var c := cfg()
	var size := float(c.get("cell_m", 512.0))
	var sd := a.world.world_seed + SALT
	var start: Array = c.get("keep_from_start", [108, 128, 320])
	var cc := _cell_of(from, size)
	var recs := records(a)
	var best := {}
	var bd := INF
	for dx in range(-max_cells, max_cells + 1):
		for dz in range(-max_cells, max_cells + 1):
			var cell := cc + Vector2i(dx, dz)
			var k := "%d,%d" % [cell.x, cell.y]
			if skip.has(k):
				continue
			var pos := Vector3.INF
			var laid := false
			if recs.has(k):
				var r: Dictionary = recs[k]
				if not r.has("pos") or bool(r.get("cleared", false)):
					continue
				pos = r["pos"]
				laid = true
			elif WorldGenerator.hash3(cell.x, cell.y, 1, sd) < float(c.get("chance", 0.1)):
				pos = Vector3(cell.x * size + size * 0.5, 0, cell.y * size + size * 0.5)
				if Vector2(pos.x - float(start[0]), pos.z - float(start[1])).length() < float(start[2]):
					continue
			else:
				continue
			var d := Vector2(pos.x - from.x, pos.z - from.z).length()
			if d < bd:
				bd = d
				best = {"key": k, "cell": cell, "pos": pos, "laid": laid}
	return best


## Lay target `tg`'s camp out now, with a player standing near it (after the
## jump made its land): its record, or {} when it has no room (marked none).
static func lay_now(a: GameAuthority, tg: Dictionary, p: Vector3) -> Dictionary:
	var k := str(tg["key"])
	if records(a).has(k):
		return records(a)[k]
	var spot = _site(a, tg["cell"], p, INF)
	if spot is Vector3:
		records(a)[k] = lay_out(a, k, spot)
		return records(a)[k]
	if spot == null:
		records(a)[k] = {"cell": k, "none": true}
	return {}


## Where to stand to look at camp `r`: on land beyond its guards' watch.
static func lookout(a: GameAuthority, r: Dictionary) -> Vector3:
	var at: Vector3 = r["pos"]
	var d := float(cfg().get("guard_m", 22.0)) + 15.0
	for i in 12:
		var ang := float(i) * TAU / 12.0
		var x := at.x + cos(ang) * d
		var z := at.z + sin(ang) * d
		var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, at.y + 30.0))
		if g != null:
			return g
	return at + Vector3(d, 0, 0)
