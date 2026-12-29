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
	var waiting: Array = []   # [cell, k, player pos] of cells that may hold a camp, not yet decided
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
				waiting.append([cell, k, p])
	if not waiting.is_empty():
		# One cell's site search per check at most, so no frame takes several;
		# taken in turn, so a cell that must wait never holds up the others,
		# turned by the game minute, so nothing new is saved or sent for it.
		var turn := int(a.clock.hours * 60.0)
		var pick: Array = waiting[posmod(turn, waiting.size())]
		var k: String = pick[1]
		if not recs.has(k):
			var spot = _site(a, pick[0], pick[2], lay)
			if spot == null:
				recs[k] = {"cell": k, "none": true}
			elif not spot is String:   # "wait": not near enough, or its land isn't made yet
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
		if g == null or Bandits.near_band(a, g) or not _clear_of_trees(a, g) or not _flat(a.world, g):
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
		if g == null or Bandits.near_band(a, g) or not _clear_of_trees(a, g) :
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
	var rec := {"cell": k, "pos": at, "fire": fire, "stash": stash, "guards": rng.randi_range(int(gr[0]), int(gr[1])),
		"group": 2000000 + absi(hash(k)) % 1000000, "out": false, "cleared": false,
		"step": BanditPace.highest_near(a, at, float(c.get("lay_m", 180.0)))}
	_build(a, rec, rng)
	return rec


const DIRS := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


## The camp round the fire (Kyle, 2026-12-28: "make better bandits camps then
## the bands"): a lean-to, a ring of brush-and-stake fence with a gap toward
## the lookout's post, a raised cache with the best of what they stole, racks
## of stolen weapons and clothes, bracken beds, and goods lying about. Every
## piece is one the game already has, laid as a player would lay it (saved
## like a player's edit, taken down like any piece).
static func _build(a: GameAuthority, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var c := cfg()
	var w := a.world
	var at: Vector3 = r["pos"]
	var b0 := Vector3i(floori(at.x), floori(at.y + 0.5), floori(at.z))
	var f: Vector3i = DIRS[rng.randi() % 4]
	for k in 4:   # the lean-to's way: the first of the four that fits, from a seeded start
		var tf: Vector3i = DIRS[(DIRS.find(f) + k) % 4]
		if _lean_fits(w, {"pos": at, "fwd": tf, "parts": ["lean_to"]}, b0.y):
			f = tf
			break
	var rt := Vector3i(-f.z, 0, f.x)
	# Real edits (not quiet ones), so the chunks already drawn are drawn again.
	var touched := {}
	# The lean-to, open toward the fire, as an old camp's.
	var lean := {"pos": at, "fwd": f, "parts": ["lean_to"]}
	if _lean_fits(w, lean, b0.y):
		Camps.stamp_lean_to(w, lean, [], Camps.cfg().get("lean_to_pieces", {}))
		for piece in Camps.whole_blocks(lean):
			touched[(piece[0] as Vector3i)] = true
		touched[Camps.bed_block(lean)] = true
		r["lean"] = true
	# The fence: a ring of brush between stakes, the gap toward the lookout.
	var ring := int(c.get("fence_r", 7))
	var gate := deg_to_rad(float(c.get("gate_deg", 32.0)))
	var away := -Vector2(f.x, f.z)
	var laid := {}
	var steps := int(ceil(TAU * ring * 1.3))
	for i in steps:
		var ang := float(i) * TAU / float(steps)
		var dir := Vector2.from_angle(ang)
		if absf(dir.angle_to(away)) < gate:
			continue
		var col := Vector2i(b0.x + roundi(dir.x * ring), b0.z + roundi(dir.y * ring))
		if laid.has(col):
			continue
		laid[col] = true
		var gb = _ground_block(w, col, b0.y)
		if gb != null and not a.entities.within_xz(Vector3(col.x + 0.5, 0, col.y + 0.5), 0.9, ["tree"]).is_empty():
			gb = null   # a trunk stands there
		if gb == null:
			continue
		# Brush between stakes, and every other column a stake two blocks
		# high standing out of it: a rough palisade.
		var got: Array = []
		if str(c.get("fence_style", "wall")) == "wall":
			# A stockade: two upright logs, a sharpened stake on top.
			got = Shapes.stamp_generated(w, gb, "log_block", Vector3(dir.x, 0, dir.y))
			if not got.is_empty():
				got.append_array(Shapes.stamp_generated(w, (gb as Vector3i) + Vector3i.UP, "log_block", Vector3(dir.x, 0, dir.y)))
				got.append_array(Shapes.stamp_generated(w, (gb as Vector3i) + Vector3i.UP * 2, "wooden_post", Vector3(dir.x, 0, dir.y)))
		elif laid.size() % 2 == 0:
			got = Shapes.stamp_generated(w, gb, "wooden_post", Vector3(dir.x, 0, dir.y))
			if not got.is_empty():
				got.append_array(Shapes.stamp_generated(w, (gb as Vector3i) + Vector3i.UP, "wooden_post", Vector3(dir.x, 0, dir.y)))
		else:
			got = Shapes.stamp_generated(w, gb, "drive_fence", Vector3(dir.x, 0, dir.y))
		for pb in got:
			touched[pb] = true
	# Bracken beds by the fire, one for each of them.
	for i in mini(int(r["guards"]), 3):
		var side := rt * (2 if i % 2 == 0 else -2) - f * (1 + i / 2)
		var gb = _ground_block(w, Vector2i(b0.x + side.x, b0.z + side.z), b0.y)
		if gb != null:
			for pb in Shapes.stamp_generated(w, gb, "bracken_bedding", Vector3(rt)):
				touched[pb] = true
	for pb in touched:
		# The piece's own chunk and the one under it (the ground levelled for
		# it can lie across a chunk's floor).
		for under in [0, 1]:
			var cb: Vector3i = (pb as Vector3i) - Vector3i(0, under, 0)
			var ch := w.chunk_at(Vector3i(cb.x >> 4, cb.y >> 4, cb.z >> 4))
			if ch != null:
				ch.modified = true   # laid after the land was made: saved like a player's edit
	# The raised cache holds the best of it; racks show off what they took.
	r["cache"] = _put_store(a, r, b0 + rt * 4 + f, str(c.get("cache_item", "raised_cache")), _tier_loot(rng, c.get("cache", [])), f)
	r["tool_rack"] = _put_store(a, r, b0 - rt * 4 + f, "tool_rack", _tier_loot(rng, c.get("tool_rack", [])), -rt)
	r["clothes_rack"] = _put_store(a, r, b0 - rt * 4 - f * 2, "clothes_rack", _tier_loot(rng, c.get("clothes_rack", [])), -rt)
	# Stolen goods lying about.
	for st in _tier_loot(rng, c.get("lying", [])):
		var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 4.5)
		var g = Animals.land_spot(a, at.x + off.x, at.z + off.y, at.y)
		if g != null:
			a._spawn_item(st, (g as Vector3) + Vector3(0, 0.2, 0))
	# The lookout's post, out past the gap.
	var out := float(c.get("lookout_out", 11.0))
	for d: float in [out, out - 2.0, out + 2.0, out - 4.0]:
		for sd: float in [0.0, 2.0, -2.0]:
			var lp = Animals.land_spot(a, at.x - f.x * d + rt.x * sd, at.z - f.z * d + rt.z * sd, at.y)
			if lp == null:
				lp = Animals.land_spot(a, at.x - f.x * d + rt.x * sd, at.z - f.z * d + rt.z * sd, w.ground_height_at(at.x - f.x * d + rt.x * sd, at.z - f.z * d + rt.z * sd, at.y + 3.0))
			if lp != null and absf((lp as Vector3).y - at.y) <= 2.5:
				r["post"] = lp
				return


static func _lean_fits(w: VoxelWorld, lean: Dictionary, y: int) -> bool:
	for b in Camps.lean_to_footprint(lean):
		var bb: Vector3i = b
		if not w.filled.has(Vector2i(bb.x >> 4, bb.z >> 4)) or _open_y(w, bb.x, bb.z, y) != y \
				or w.get_block(bb.x, bb.y, bb.z) != VoxelDefs.AIR:
			return false
	for piece in Camps.whole_blocks(lean):
		var pb: Vector3i = piece[0]
		if w.get_block(pb.x, pb.y, pb.z) != VoxelDefs.AIR:
			return false
	return true


## Ground flat enough for a camp round `g`: most columns within 4 blocks at
## the fire's level, none more than 2 off it.
static func _flat(w: VoxelWorld, g: Vector3) -> bool:
	var y := floori(g.y + 0.5)
	var level := 0
	var n := 0
	for dx in range(-4, 5, 2):
		for dz in range(-4, 5, 2):
			var x := floori(g.x) + dx
			var z := floori(g.z) + dz
			if not w.filled.has(Vector2i(x >> 4, z >> 4)):
				return false
			var oy := _open_y(w, x, z, y)
			if absi(oy - y) > 2:
				return false
			n += 1
			level += 1 if oy == y else 0
	return level * 10 >= n * 6


## No tree within tree_clear_m of a camp's fire, so it has room to stand.
static func _clear_of_trees(a: GameAuthority, g: Vector3) -> bool:
	return a.entities.within_xz(g, float(cfg().get("tree_clear_m", 8.0)), ["tree"]).is_empty()


## The open block on the ground at column `col`, within 2 of height `y`; null
## where it is steep, wet, built on or not made.
static func _ground_block(w: VoxelWorld, col: Vector2i, y: int) -> Variant:
	if not w.filled.has(Vector2i(col.x >> 4, col.y >> 4)) or w.water_surface(col.x, col.y) >= 0:
		return null
	var oy := _open_y(w, col.x, col.y, y)
	if absi(oy - y) > 2 or w.get_block(col.x, oy, col.y) != VoxelDefs.AIR:
		return null
	return Vector3i(col.x, oy, col.y)


## The first open block over the ground at column (x, z), looking down from
## a little above `y` (a half-height ground block counts as ground).
static func _open_y(w: VoxelWorld, x: int, z: int, y: int) -> int:
	var h := w.ground_height_at(float(x) + 0.5, float(z) + 0.5, float(y) + 6.0)
	return ceili(h - 0.01)


## A store (cache or rack) stocked with `loot`, its open side toward `face`.
static func _put_store(a: GameAuthority, r: Dictionary, b: Vector3i, item_id: String, loot: Array, face: Vector3i) -> int:
	var at: Vector3 = r["pos"]
	var g = null
	for off in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(1, 0, 1), Vector3i(-1, 0, -1)]:
		var q: Vector3i = b + off
		if a.world.get_block(q.x, _open_y(a.world, q.x, q.z, q.y), q.z) != VoxelDefs.AIR:
			continue   # a piece of the camp stands there
		g = Animals.land_spot(a, float(q.x) + 0.5, float(q.z) + 0.5, a.world.ground_height_at(float(q.x) + 0.5, float(q.z) + 0.5, at.y + 4.0))
		if g != null and Storage.free_spot(a, g):
			break
		g = null
	if g == null:
		return -1
	var item := Quality.make_stack(item_id, 1)
	var slots: Array = []
	slots.resize(int(Storage.cdef(item_id).get("slots", 6)))
	var acc := Storage.accepts_cfg(item_id)
	var i := 0
	for st in loot:
		if i >= slots.size():
			break
		if not acc.is_empty() and Storage.refuse_item(acc, str(st["item"])) != "":
			continue
		slots[i] = st
		i += 1
	item["contents"] = slots
	return a.entities.add({"type": "storage", "pos": g, "item": item, "bandit_camp": str(r["cell"]),
		"yaw": atan2(float(face.x), float(face.z))})


## What a camp's stash holds: a few common things, a chance of good ones and
## a small chance of something rare (Kyle: "potentially good loot").
static func stash_loot(rng: RandomNumberGenerator) -> Array:
	return _tier_loot(rng, cfg().get("stash", []))


## Roll a list of loot tiers: each its chance, then picks of its goods
## without repeats.
static func _tier_loot(rng: RandomNumberGenerator, tiers: Array) -> Array:
	var out: Array = []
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
	grow(a, r, BanditPace.highest_near(a, at, float(cfg().get("wake_m", 90.0))))
	var step := int(r.get("step", 0))
	var n := int(r["guards"])
	for i in n:
		var ang := TAU * float(i) / float(maxi(1, n)) + 0.4
		var g = Animals.land_spot(a, at.x + cos(ang) * 2.2, at.z + sin(ang) * 2.2, at.y)
		var pos: Vector3 = g if g != null else at
		if i == 0 and r.has("post"):
			pos = r["post"]   # the lookout, out past the gap in the fence
		var e := {"type": Bandits.TYPE, "group": int(r["group"]), "n": i, "camp": str(r["cell"]),
			"body": "female" if rng.randf() < 0.3 else "male",
			"look": Bandits._look(rng), "worn": Bandits._wear(),
			"loot": [], "taken": [],
			"pos": pos, "to": pos, "t0": a.clock.hours, "t1": a.clock.hours, "yaw": ang + PI, "face": ang + PI,
			"fight": "guard", "foe": -1, "since_h": a.clock.hours, "seen_h": a.clock.hours}
		if i == 0 and r.has("post"):
			e["post"] = r["post"]
			var to: Vector3 = (r["pos"] as Vector3) - pos
			e["yaw"] = atan2(-to.x, -to.z)   # facing out, away from the fire
			e["face"] = e["yaw"]
		BanditPace.dress(e, BanditPace.kit(rng, step))
		a.entities.add(e)
	r["out"] = true


## Camp `r` grows to gear step `to` when that is above its own (Kyle,
## 2026-12-29: camps grow as you build): for each step it climbs it sets out
## one more store, holding that step's goods (data/fighting.json "pace"
## camp_goods), and its guards come out at the new step. Each step's goods
## are set out once, so a looted camp never fills again with what was taken.
static func grow(a: GameAuthority, r: Dictionary, to: int) -> void:
	var from := int(r.get("step", 0))
	if to <= from or not r.has("pos"):
		return
	var at: Vector3 = r["pos"]
	var b0 := Vector3i(floori(at.x), floori(at.y + 0.5), floori(at.z))
	var rng := RandomNumberGenerator.new()
	for s in range(from + 1, to + 1):
		rng.seed = hash([a.world.world_seed, str(r["cell"]), s, SALT])
		var sc := BanditPace.step_cfg(s)
		var goods := _tier_loot(rng, sc.get("camp_goods", []))
		if not goods.is_empty():
			var ang := float(s) * 1.9 + 0.7
			var b := b0 + Vector3i(roundi(cos(ang) * 3.0), 0, roundi(sin(ang) * 3.0))
			var id := _put_store(a, r, b, str(sc.get("camp_store", "storage_basket")), goods, Vector3i(0, 0, 1))
			if id >= 0:
				var grown: Array = r.get("grown", [])
				grown.append(id)
				r["grown"] = grown
	r["step"] = to


## The guards of camp `r` that are about.
static func guards_of(a: GameAuthority, r: Dictionary) -> Array:
	var out: Array = []
	if not r.has("cell"):
		return out
	for e in a.entities.typed(Bandits.TYPE):
		if str(e.get("camp", "")) == str(r["cell"]):
			out.append(e)
	return out


static func record_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	var k := str(e.get("camp", ""))
	return records(a).get(k, {}) if k != "" else {}


## The guards of bandit `e`'s camp leave player `pid` be after robbing them,
## until `pid` strikes one of them again (unspare).
static func spare(a: GameAuthority, e: Dictionary, pid: int) -> void:
	var r := record_of(a, e)
	if r.is_empty():
		return
	if not r.has("spared"):
		r["spared"] = {}
	(r["spared"] as Dictionary)[str(pid)] = true


static func unspare(a: GameAuthority, e: Dictionary, pid: int) -> void:
	var r := record_of(a, e)
	if r.has("spared"):
		(r["spared"] as Dictionary).erase(str(pid))


## A guard back at the fire: what they took goes into the stash.
static func _home(a: GameAuthority, r: Dictionary, e: Dictionary) -> void:
	var taken: Array = e.get("taken", [])
	if taken.is_empty():
		return
	var stash := a.entities.get_entity(int(r.get("stash", -1)))
	var left: Array = taken.duplicate()
	if not stash.is_empty():
		var slots: Array = Storage.contents(stash)
		left = []
		for st in taken:
			var put := false
			for i in slots.size():
				if slots[i] == null:
					slots[i] = st
					put = true
					break
			if not put:
				left.append(st)
		a.entities.changed(int(r["stash"]))
	# A full or carried-off stash: the rest is dropped by the fire, never lost.
	var at: Vector3 = r["pos"]
	for st in left:
		a._spawn_item(st, at + Vector3(0.6, 0.3, 0.6))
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
	var home: Vector3 = e.get("post", r["pos"])
	var st := str(e.get("fight", ""))
	if st == "leave":
		if Vector2(home.x - at.x, home.z - at.z).length() > 2.6:
			if not Fighters._leg(a, e, at, home, false):
				Fighters._stand(a, e, at, a.clock.hours)
			return
		_home(a, r, e)
		Fighters.start(a, e, "guard", -1)
		e["foe"] = -1
	var gm := float(cfg().get("lookout_m", 35.0)) if e.has("post") else float(cfg().get("guard_m", 22.0))
	for pid in a.players:
		if OneLife.is_out(a, int(pid)) or not Fighters._foe_ok(a, int(pid)) or (r.get("spared", {}) as Dictionary).has(str(pid)):
			continue
		var fp: Vector3 = a.players[pid]["pos"]
		if Vector2(fp.x - home.x, fp.z - home.z).length() <= gm:
			for o in guards_of(a, r):
				if str(o.get("fight", "")) == "guard":
					Fighters.start(a, o, "fight", int(pid))
			a.feedback.emit(int(pid), "A whistle from the lookout, and grey faces rise behind a brush fence: you've walked into a camp of the ash-marked." if e.has("post") \
				else "Grey faces rise from a cold fire: you've walked into a camp of the ash-marked.")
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
	for i in 48:
		var ang := float(i) * TAU / 16.0 + float(i / 16) * 0.2
		r = float(cfg().get("debug_m", 45.0)) * [1.0, 0.7, 1.4][i / 16]
		var x := p.x + cos(ang) * r
		var z := p.z + sin(ang) * r
		if not a.world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
			continue
		var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, p.y + 30.0))
		if g == null or Bandits.near_band(a, g) or not _clear_of_trees(a, g) or not _flat(a.world, g):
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
	var a0 := 0.0
	if r.has("post"):
		var pp: Vector3 = r["post"]
		a0 = atan2(at.z - pp.z, at.x - pp.x)   # the far side from the lookout
	for i in 12:
		var ang := a0 + float((i + 1) / 2) * TAU / 12.0 * (1.0 if i % 2 == 0 else -1.0)   # nearest the far side first
		var x := at.x + cos(ang) * d
		var z := at.z + sin(ang) * d
		var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, at.y + 30.0))
		if g != null:
			return g
	return at + Vector3(d, 0, 0)
