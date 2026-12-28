class_name NetInterest
extends RefCounted
## Which of the host's changes each co-op player gets now (efficiency audit,
## question 1604, Block: now). `NetSync.collect()` gathers every change in
## the world; a client is sent the entities and chunks within NEAR_M of its
## player (as far as any view distance draws), and the rest is kept for it,
## by place, until its player comes near (`take()`). Removed entities,
## players, shared state and the clock go to everyone at once.
##
## Before, every client got every change wherever it happened, so on an
## endless map with players far apart each paid for the others' land.
## Players near each other see no difference: nothing is held back.
##
## Trail wear (question 1661, Block: split it by place now) goes the same way:
## a change to a worn column (`TRAIL_PARTS`: "wear", "tracks"... in the trails state,
## sent as changes by `NetSync`) far from a player is kept for it by place,
## and sent as the host has it now when the player comes near. Trails sent
## whole (the first time, and once after a player joins) go to everyone.

## Farthest a client draws land (view distance up to 400 m, GameSettings,
## plus the renderer's 32 m margin) and half a chunk more.
const NEAR_M := 448.0
const CELL_M := 64.0      # owed changes are kept in squares of this size
## Parts of the trails state keyed by column (Vector2i x, z of a 1 m block),
## held back by place; its other keys go to everyone.
const TRAIL_PARTS := ["wear", "tracks", "was", "prints", "snow"]

## pid -> {"e": {cell: {id: true}}, "at": {id: cell}, "m": {id: true},
## "c": {cell: {chunk coord: saved chunk}}, "t": {cell: {part: {column: true}}}}.
## "m" marks owed entities that move without a signal (animals), checked
## wherever they have gone; "t" the trail columns owed, by part of the trails state.
var _owed := {}


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL_M), floori(p.z / CELL_M))


static func near(at: Vector3, p: Vector3) -> bool:
	return Vector2(at.x - p.x, at.z - p.z).length_squared() <= NEAR_M * NEAR_M


## Middle of the 1 m column `k` (x, z).
static func column_mid(k: Vector2i) -> Vector3:
	return Vector3(k.x + 0.5, 0.0, k.y + 0.5)


## Middle of a chunk at chunk coord `cc` (16 blocks of 1 m).
static func chunk_mid(cc: Vector3i) -> Vector3:
	return Vector3(cc.x * 16 + 8, cc.y * 16 + 8, cc.z * 16 + 8)


func forget(pid: int) -> void:
	_owed.erase(pid)


func clear() -> void:
	_owed.clear()


## How many entities and chunks are kept for `pid`.
func owes(pid: int) -> int:
	var o: Dictionary = _owed.get(pid, {})
	var n := (o.get("at", {}) as Dictionary).size()
	for cell in o.get("c", {}):
		n += (o["c"][cell] as Dictionary).size()
	return n


## How many trail columns are kept for `pid` (question 1661).
func owes_trails(pid: int) -> int:
	var o: Dictionary = _owed.get(pid, {})
	var n := 0
	for cell in o.get("t", {}):
		for part in o["t"][cell]:
			n += (o["t"][cell][part] as Dictionary).size()
	return n


func _book(pid: int) -> Dictionary:
	if not _owed.has(pid):
		_owed[pid] = {"e": {}, "at": {}, "m": {}, "c": {}, "t": {}}
	return _owed[pid]


func _owe_entity(o: Dictionary, e: Dictionary) -> void:
	var id := int(e["id"])
	_unowe_entity(o, id)
	var cell := cell_of(e["pos"])
	var by_cell: Dictionary = o["e"]
	if not by_cell.has(cell):
		by_cell[cell] = {}
	(by_cell[cell] as Dictionary)[id] = true
	(o["at"] as Dictionary)[id] = cell
	if str(e.get("type", "")) == "animal":
		(o["m"] as Dictionary)[id] = true


func _unowe_entity(o: Dictionary, id: int) -> void:
	var at: Dictionary = o["at"]
	if not at.has(id):
		return
	var cell: Vector2i = at[id]
	at.erase(id)
	(o["m"] as Dictionary).erase(id)
	var by_cell: Dictionary = o["e"]
	if by_cell.has(cell):
		(by_cell[cell] as Dictionary).erase(id)
		if (by_cell[cell] as Dictionary).is_empty():
			by_cell.erase(cell)


## What of `d` (from `NetSync.collect`) goes to the player `pid` standing at
## `at` now: changes far from it are kept, and what was kept that is now near
## is added. Returns `d` itself when nothing was held back or added.
## `trails` is the host's trails state (`GameAuthority.trails`), read for
## kept trail columns the player has come near.
func take(pid: int, at: Vector3, d: Dictionary, ents: EntityManager, trails: Dictionary = {}) -> Dictionary:
	var o := _book(pid)
	var out := d
	var copied := false
	# Entities: near ones go, far ones are kept; a removal goes everywhere and
	# cancels anything kept for that id.
	for id in d.get("del", []):
		_unowe_entity(o, int(id))
	var put: Array = d.get("put", [])
	if not put.is_empty():
		var keep := []
		for e in put:
			var ed: Dictionary = e
			if not ed.has("pos") or near(ed["pos"], at):
				keep.append(ed)
				_unowe_entity(o, int(ed["id"]))
			else:
				_owe_entity(o, ed)   # kept once, where it is now
		if keep.size() != put.size():
			out = d.duplicate()
			copied = true
			if keep.is_empty():
				out.erase("put")
			else:
				out["put"] = keep
	var chunks: Dictionary = d.get("chunks", {})
	if not chunks.is_empty():
		var keep_c := {}
		for cc in chunks:
			if near(chunk_mid(cc), at):
				keep_c[cc] = chunks[cc]
			else:
				var cell := cell_of(chunk_mid(cc))
				var by_cell: Dictionary = o["c"]
				if not by_cell.has(cell):
					by_cell[cell] = {}
				(by_cell[cell] as Dictionary)[cc] = chunks[cc]   # the newest form wins
		if keep_c.size() != chunks.size():
			if not copied:
				out = d.duplicate()
				copied = true
			if keep_c.is_empty():
				out.erase("chunks")
			else:
				out["chunks"] = keep_c
	# A chunk sent now replaces anything kept for it.
	for cc in (out.get("chunks", {}) as Dictionary):
		var cell := cell_of(chunk_mid(cc))
		if (o["c"] as Dictionary).has(cell):
			(o["c"][cell] as Dictionary).erase(cc)
			if (o["c"][cell] as Dictionary).is_empty():
				(o["c"] as Dictionary).erase(cell)
	# Trail wear: changes to far columns are kept (question 1661); trails sent
	# whole carry every column as it is now, so nothing kept is owed any more.
	if (out.get("state", {}) as Dictionary).has("trails"):
		(o["t"] as Dictionary).clear()
	var td: Dictionary = (out.get("state_d", {}) as Dictionary).get("trails", {})
	if not td.is_empty():
		var near_td := _split_trails(o, at, td)
		if not is_same(near_td, td):
			if not copied:
				out = d.duplicate()
				copied = true
			var sd: Dictionary = (out["state_d"] as Dictionary).duplicate()
			if near_td.is_empty():
				sd.erase("trails")
			else:
				sd["trails"] = near_td
			if sd.is_empty():
				out.erase("state_d")
			else:
				out["state_d"] = sd
	var more := _release(o, at, ents, out.get("put", []))
	var t_more := _release_trails(o, at, trails)
	if not t_more.is_empty():
		more["trails"] = t_more
	if more.is_empty():
		return out
	if not copied:
		out = d.duplicate()
	if more.has("trails"):
		var sd2: Dictionary = (out.get("state_d", {}) as Dictionary).duplicate()
		sd2["trails"] = _join_trails(sd2.get("trails", {}), more["trails"])
		out["state_d"] = sd2
	if more.has("put"):
		out["put"] = (out.get("put", []) as Array) + (more["put"] as Array)
	if more.has("chunks"):
		var mc: Dictionary = (out.get("chunks", {}) as Dictionary).duplicate()
		mc.merge(more["chunks"], true)
		out["chunks"] = mc
	return out


## What was kept for this player and is near `at` now: entities as they are
## now, chunks as last changed. Skips entities already in `sending`.
func _release(o: Dictionary, at: Vector3, ents: EntityManager, sending: Array) -> Dictionary:
	var put := []
	var chunks := {}
	var moving: Dictionary = o["m"]
	# Animals may have walked anywhere: look at each where it is now.
	for id in moving.keys():
		var e := ents.get_entity(int(id))
		if e.is_empty():
			_unowe_entity(o, int(id))
		elif near(e["pos"], at):
			_unowe_entity(o, int(id))
			put.append(e)
	var by_e: Dictionary = o["e"]
	var by_c: Dictionary = o["c"]
	if not by_e.is_empty() or not by_c.is_empty():
		var c0 := cell_of(at)
		var r := ceili(NEAR_M / CELL_M)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var cell := c0 + Vector2i(dx, dz)
				if by_e.has(cell):
					for id in (by_e[cell] as Dictionary).keys():
						var e := ents.get_entity(int(id))
						if e.is_empty():
							_unowe_entity(o, int(id))
						elif near(e["pos"], at):
							_unowe_entity(o, int(id))
							put.append(e)
						elif cell_of(e["pos"]) != cell:
							_owe_entity(o, e)   # it moved since: kept where it is now
				if by_c.has(cell):
					for cc in (by_c[cell] as Dictionary).keys():
						if near(chunk_mid(cc), at):
							chunks[cc] = by_c[cell][cc]
							(by_c[cell] as Dictionary).erase(cc)
					if (by_c[cell] as Dictionary).is_empty():
						by_c.erase(cell)
	if not sending.is_empty() and not put.is_empty():
		var ids := {}
		for e in sending:
			ids[int(e["id"])] = true
		put = put.filter(func(e): return not ids.has(int(e["id"])))
	var out := {}
	if not put.is_empty():
		out["put"] = put
	if not chunks.is_empty():
		out["chunks"] = chunks
	return out


## The part of a trails change (`StateDelta` form) near `at`; changes to far
## columns are kept in `o`, a change sent now cancels one kept for its column.
## Returns `td` itself when nothing was held back.
func _split_trails(o: Dictionary, at: Vector3, td: Dictionary) -> Dictionary:
	var n: Dictionary = td.get("n", {})
	var out_n := {}
	var held := false
	for part in n:
		var pd: Dictionary = n[part]
		if not TRAIL_PARTS.has(part):
			out_n[part] = pd
			continue
		var s_near := {}
		var d_near := []
		var s: Dictionary = pd.get("s", {})
		for k in s:
			if near(column_mid(k), at):
				s_near[k] = s[k]
				_unowe_trail(o, part, k)
			else:
				_owe_trail(o, part, k)
				held = true
		for k in pd.get("d", []):
			if near(column_mid(k), at):
				d_near.append(k)
				_unowe_trail(o, part, k)
			else:
				_owe_trail(o, part, k)
				held = true
		var pn := {}
		if not s_near.is_empty():
			pn["s"] = s_near
		if not d_near.is_empty():
			pn["d"] = d_near
		if not pn.is_empty():
			out_n[part] = pn
	if not held:
		return td
	var out := td.duplicate()
	if out_n.is_empty():
		out.erase("n")
	else:
		out["n"] = out_n
	return out


func _owe_trail(o: Dictionary, part: String, k: Vector2i) -> void:
	var cell := cell_of(column_mid(k))
	var by_cell: Dictionary = o["t"]
	if not by_cell.has(cell):
		by_cell[cell] = {}
	if not (by_cell[cell] as Dictionary).has(part):
		by_cell[cell][part] = {}
	(by_cell[cell][part] as Dictionary)[k] = true


func _unowe_trail(o: Dictionary, part: String, k: Vector2i) -> void:
	var cell := cell_of(column_mid(k))
	var by_cell: Dictionary = o["t"]
	if not by_cell.has(cell) or not (by_cell[cell] as Dictionary).has(part):
		return
	(by_cell[cell][part] as Dictionary).erase(k)
	if (by_cell[cell][part] as Dictionary).is_empty():
		(by_cell[cell] as Dictionary).erase(part)
		if (by_cell[cell] as Dictionary).is_empty():
			by_cell.erase(cell)


## Kept trail columns now near `at`, as a trails change: each set to what the
## host has now, or dropped if it has faded away there since.
func _release_trails(o: Dictionary, at: Vector3, trails: Dictionary) -> Dictionary:
	var by_cell: Dictionary = o["t"]
	if by_cell.is_empty() or trails.is_empty():
		return {}   # nothing kept, or no host state to read it from
	var n := {}
	var c0 := cell_of(at)
	var r := ceili(NEAR_M / CELL_M)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell := c0 + Vector2i(dx, dz)
			if not by_cell.has(cell):
				continue
			for part in (by_cell[cell] as Dictionary).keys():
				var now: Dictionary = trails.get(part, {})
				var cols: Dictionary = by_cell[cell][part]
				for k in cols.keys():
					if not near(column_mid(k), at):
						continue
					cols.erase(k)
					if not n.has(part):
						n[part] = {}
					var pn: Dictionary = n[part]
					if now.has(k):
						var v = now[k]
						if not pn.has("s"):
							pn["s"] = {}
						pn["s"][k] = v.duplicate() if typeof(v) == TYPE_ARRAY else v
					else:
						if not pn.has("d"):
							pn["d"] = []
						(pn["d"] as Array).append(k)
				if cols.is_empty():
					(by_cell[cell] as Dictionary).erase(part)
			if (by_cell[cell] as Dictionary).is_empty():
				by_cell.erase(cell)
	if n.is_empty():
		return {}
	return {"n": n}


## Two trails changes as one (the second's columns never in the first).
static func _join_trails(a: Dictionary, b: Dictionary) -> Dictionary:
	if a.is_empty():
		return b
	var out := a.duplicate()
	var n: Dictionary = (a.get("n", {}) as Dictionary).duplicate()
	var bn: Dictionary = b.get("n", {})
	for part in bn:
		var pa: Dictionary = (n.get(part, {}) as Dictionary).duplicate()
		var pb: Dictionary = bn[part]
		if pb.has("s"):
			var s: Dictionary = (pa.get("s", {}) as Dictionary).duplicate()
			s.merge(pb["s"], true)
			pa["s"] = s
		if pb.has("d"):
			pa["d"] = (pa.get("d", []) as Array) + (pb["d"] as Array)
		n[part] = pa
	out["n"] = n
	return out
