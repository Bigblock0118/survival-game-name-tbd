class_name Arrivals
extends RefCounted
## Host: a joined player who turns up in land this game hasn't made yet (an F6
## jump on their side, a long flight) is held where the host last had them
## while the land there is made in the background, and moved there once it
## is (2026-12-28, the co-op jump freezes). Taking the move at once made the
## host build that land on the spot, the first thing reading it there paying
## for the whole region: 9 to 19 s of a frozen game for everyone when Kyle
## jumped to the sea in test build 6.
## While held, the player's requests are judged where the host last had them,
## and the others see them there. Held moves live in the authority's meta,
## not saved and not sent: a save keeps the last place the host took.
## A join is held the same way when the joiner would stand in land not made
## (a new player's spawn far from the host, a returning one where they left):
## the host answers their hello once that land is made (`join_held`), where
## a frame of 9 s followed the join before.

const META := "arrivals"      # authority meta: player id -> {"pos": Vector3, "since": msec}
const JOINS := "arrival_joins"   # authority meta: joining peer -> {"pos": Vector3, "since": msec, "ready": bool}
const READY_M := GameAuthority.ENSURE_NOW_M   # the regions within this of the new place are made first (the host would make them at once)
const FILL_M := 24.0          # then the chunk columns within this are filled on the worker threads
const GIVE_UP_MS := 90000     # a move held this long is taken anyway


## A joined player's move to `pos` (NetSession._c_move): false when the host
## can take it now, true when it is held until the land there is made. A
## player already held stays held (at the newest place) until `step` takes
## them, so a walk on from where they landed doesn't fill columns at once.
static func hold(a: GameAuthority, pid: int, pos: Vector3) -> bool:
	var held := _held(a)
	if not held.has(pid) and ready_near(a.world, pos, READY_M):
		return false
	var since := int((held.get(pid, {}) as Dictionary).get("since", Time.get_ticks_msec()))
	held[pid] = {"pos": pos, "since": since}
	a.set_meta(META, held)
	return true


## Every frame on the host: take each held move whose land is made, once the
## columns round it are filled too (started here on the worker threads).
static func step(a: GameAuthority) -> void:
	var held := _held(a)
	var joins: Dictionary = a.get_meta(JOINS) if a.has_meta(JOINS) else {}
	if held.is_empty() and joins.is_empty():
		return
	var w := a.world
	w.prefill_poll()   # finish the fills whose workers are done
	for pid in held.keys():
		var h: Dictionary = held[pid]
		if not a.players.has(pid):
			held.erase(pid)
		elif made(w, h):
			held.erase(pid)
			a.update_player_position(pid, h["pos"])
	for peer in joins.keys():
		var j: Dictionary = joins[peer]
		if not bool(j["ready"]) and made(w, j):
			j["ready"] = true   # NetSession answers the hello (joins_ready)


## True when the land round a held place is made: its regions (made in the
## background first; GameAuthority.tick queues them), then the columns
## round it, filled on the worker threads (started here). Or it waited
## GIVE_UP_MS.
static func made(w: VoxelWorld, h: Dictionary) -> bool:
	if Time.get_ticks_msec() - int(h["since"]) >= GIVE_UP_MS:
		return true
	var pos: Vector3 = h["pos"]
	if not ready_near(w, pos, READY_M):
		return false
	var cols := w.columns_near(pos, FILL_M)
	w.prefill_start(cols)   # only those not filled or started yet
	return filled_all(w, cols)


## True when every one of the chunk columns `cols` is filled.
static func filled_all(w: VoxelWorld, cols: Array) -> bool:
	for cc in cols:
		if not w.filled.has(cc):
			return false
	return true


## True when `pid` is held: the host still has them where they were.
static func is_held(a: GameAuthority, pid: int) -> bool:
	return a.has_meta(META) and (a.get_meta(META) as Dictionary).has(pid)


## Where a joiner with `player_name` will stand: where they left, for one
## coming back, else `spawn` (as NetSync.join_player places them).
static func join_spot(a: GameAuthority, player_name: String, spawn: Vector3) -> Vector3:
	for pid in a.away:
		if str(a.away[pid].get("name", "")) == player_name:
			return a.away[pid]["pos"]
	return spawn


## A hello from `peer` whose player would stand at `pos` (NetSession): true
## when it is held until the land there is made, false when it can be
## answered now.
static func join_held(a: GameAuthority, peer: int, pos: Vector3) -> bool:
	var joins: Dictionary = a.get_meta(JOINS) if a.has_meta(JOINS) else {}
	if ready_near(a.world, pos, READY_M):
		joins.erase(peer)
		return false
	if not joins.has(peer):
		joins[peer] = {"pos": pos, "since": Time.get_ticks_msec(), "ready": false}
	a.set_meta(JOINS, joins)
	return true


## The held joins whose land is made (or that waited GIVE_UP_MS), taken off
## the list: NetSession answers their hellos now.
static func joins_ready(a: GameAuthority) -> Array:
	var out: Array = []
	if not a.has_meta(JOINS):
		return out
	var joins: Dictionary = a.get_meta(JOINS)
	for peer in joins.keys():
		if bool((joins[peer] as Dictionary)["ready"]):
			out.append(peer)
			joins.erase(peer)
	return out


## A held joiner left before their hello was answered.
static func drop_join(a: GameAuthority, peer: int) -> void:
	if a.has_meta(JOINS):
		(a.get_meta(JOINS) as Dictionary).erase(peer)


## Hosting stopped: nobody is held any more.
static func clear(a: GameAuthority) -> void:
	for key in [META, JOINS]:
		if a.has_meta(key):
			a.remove_meta(key)


## Where held players are going: kept round like players' own places (land
## isn't let go or stowed there) and queued for the background first.
static func points(a: GameAuthority) -> Array:
	var out: Array = []
	for key in [META, JOINS]:
		if a.has_meta(key):
			for h in (a.get_meta(key) as Dictionary).values():
				out.append((h as Dictionary)["pos"])
	return out


## True when every region within `reach` m of `pos` is made (none still to
## make or being made in the background), the same regions
## `VoxelWorld.ensure_regions_near` would make at once.
static func ready_near(w: VoxelWorld, pos: Vector3, reach: float) -> bool:
	if w.gen == null:
		return true
	var R := float(WorldGenerator.REGION)
	for rz in range(floori((pos.z - reach) / R), floori((pos.z + reach) / R) + 1):
		for rx in range(floori((pos.x - reach) / R), floori((pos.x + reach) / R) + 1):
			var r := Vector2i(rx, rz)
			if not w.gen.region_in_map(r) or (w.gen.is_built(r) and not w.gen.is_building(r)):
				continue
			var dx := maxf(0.0, maxf(rx * R - pos.x, pos.x - (rx + 1) * R))
			var dz := maxf(0.0, maxf(rz * R - pos.z, pos.z - (rz + 1) * R))
			if sqrt(dx * dx + dz * dz) <= reach:
				return false
	return true


static func _held(a: GameAuthority) -> Dictionary:
	return a.get_meta(META) if a.has_meta(META) else {}
