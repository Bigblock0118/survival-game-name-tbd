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

## Farthest a client draws land (view distance up to 400 m, GameSettings,
## plus the renderer's 32 m margin) and half a chunk more.
const NEAR_M := 448.0
const CELL_M := 64.0      # owed changes are kept in squares of this size

## pid -> {"e": {cell: {id: true}}, "at": {id: cell}, "m": {id: true},
## "c": {cell: {chunk coord: saved chunk}}}. "m" marks owed entities that
## move without a signal (animals), checked wherever they have gone.
var _owed := {}


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL_M), floori(p.z / CELL_M))


static func near(at: Vector3, p: Vector3) -> bool:
	return Vector2(at.x - p.x, at.z - p.z).length_squared() <= NEAR_M * NEAR_M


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


func _book(pid: int) -> Dictionary:
	if not _owed.has(pid):
		_owed[pid] = {"e": {}, "at": {}, "m": {}, "c": {}}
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
func take(pid: int, at: Vector3, d: Dictionary, ents: EntityManager) -> Dictionary:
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
	var more := _release(o, at, ents, out.get("put", []))
	if more.is_empty():
		return out
	if not copied:
		out = d.duplicate()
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
