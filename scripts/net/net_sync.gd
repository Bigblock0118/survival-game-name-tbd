class_name NetSync
extends RefCounted
## Co-op replication without the transport (M6 co-op playtest). On the host,
## `collect()` gathers what changed since the last call: entities by stable id
## (added, changed, removed), edited chunks (blocks and per-block data), each
## player's state and the shared authority state (work in progress, tall grass,
## trails, dams' pools) and the clock. On a client, `apply()` writes such a delta into the
## mirror world, entity manager and ReplicaAuthority. NetSession sends them.
##
## Changes are found two ways: the entity manager's signals (immediate) and a
## rolling hash sweep over every entity (catches changes made without a
## signal, such as fuel burning down). Animals move every frame, so they go
## on the fast channel (`fast()`) instead of the sweep.

const SWEEP_PER_COLLECT := 700
## Shared authority state: key -> milliseconds between checks.
const STATE_EVERY_MS := {"work": 200, "grass": 1000, "trails": 4000, "beams": 1000, "climate": 1000, "dams": 1000, "races": 1000, "one_life": 1000, "stocks": 4000, "settlements": 1000, "debug": 1000, "rules": 1000, "ice": 200}
## Shared state keys sent as changes (`StateDelta`) once every client has
## them whole: they grow with the land walked (question 1604).
const DELTA_KEYS := ["trails", "grass", "dams", "races"]
## Player keys that change every frame or matter only on the host.
const PLAYER_SKIP := ["pos", "yaw", "move_m", "last_swing", "last_sip"]

var world: VoxelWorld
var entities: EntityManager
var authority: GameAuthority
var clock: GameClock

var _hash := {}       # entity id -> hash last sent (once `baseline()` has run)
var _based := false   # every entity hashed: taken when the first player joins, not when hosting starts
var _dirty := {}      # entity id -> true (send it)
var _removed := {}    # entity id -> true
var _sweep: Array = []
var _sweep_i := 0
var _player_hash := {}   # pid -> hash last sent
var _player_sent := {}   # pid -> the player as last sent, without PLAYER_SKIP (a copy), so the next send is a delta
var _state_hash := {}    # key -> hash last sent
var _state_sent := {}    # DELTA_KEYS key -> its saved form as last sent (a copy), so the next send is a delta
var _animal_hash := {}   # animal id -> hash of all but its pos and yaw, last seen by note_animals()
var _trails_whole := true   # send the trails state whole at its next change (no client has a copy to change yet)
var _trails_top := {}       # the trails state's single values ("fade_h", "seeded") as last sent
const FAST_ANIMALS := 40      # animals a fast packet (24 bytes each), under the MTU
const FAST_ANIMAL_M := 256.0  # animals sent to a player only within this
var _state_next := {}    # key -> msec of the next check
var running := false


func _init(w: VoxelWorld, e: EntityManager, a: GameAuthority, c: GameClock) -> void:
	world = w
	entities = e
	authority = a
	clock = c


## Start tracking from the current state (everything up to now is in the
## snapshot a joining player gets).
func start() -> void:
	if running:
		return
	running = true
	_based = false
	world.net_track = true
	entities.entity_added.connect(_on_added)
	entities.entity_changed.connect(_on_changed)
	entities.entity_removed.connect(_on_removed)
	entities.entities_reset.connect(rebase)
	entities.entities_reloaded.connect(rebase)
	entities.generated_added.connect(_on_generated)
	entities.generated_unloaded.connect(_on_unloaded)
	Trails.track_changes(authority.trails)
	rebase()


func stop() -> void:
	if not running:
		return
	running = false
	world.net_track = false
	Trails.stop_tracking(authority.trails)
	entities.entity_added.disconnect(_on_added)
	entities.entity_changed.disconnect(_on_changed)
	entities.entity_removed.disconnect(_on_removed)
	entities.entities_reset.disconnect(rebase)
	entities.entities_reloaded.disconnect(rebase)
	entities.generated_added.disconnect(_on_generated)
	entities.generated_unloaded.disconnect(_on_unloaded)


## Forget what was sent: the current state becomes the baseline (after a
## load the host sends every client a fresh snapshot instead of a delta).
func rebase() -> void:
	_hash.clear()
	_animal_hash.clear()
	_dirty.clear()
	_removed.clear()
	if _based:
		_hash_all()
	_sweep = []
	_sweep_i = 0
	world.net_dirty.clear()
	_player_hash.clear()
	_player_sent.clear()
	for pid in authority.players:
		_player_hash[pid] = player_hash(authority.players[pid])
	_state_hash.clear()
	_state_sent.clear()
	_trails_whole = true
	_note_trails_top()
	for k in STATE_EVERY_MS:
		if k != "trails":   # trails go by the columns Trails notes (question 2091), not a hash of the whole
			_state_hash[k] = shared_part(k).hash()


## Hash every entity, so the sweep can find changes made without a signal.
## Called before the first joining player's snapshot: until someone joins
## there is nobody to send a change to, and starting to host hashed all
## 76,000 entities of a new game at once (89 ms; question 1604).
func baseline() -> void:
	if _based:
		return
	_based = true
	_hash_all()


func _hash_all() -> void:
	for id in entities.entities:
		_hash[id] = (entities.entities[id] as Dictionary).hash()


## Send each of DELTA_KEYS, and each player, whole the next time it changes, to every client
## (a client that just joined has it only from the snapshot, not as the copy
## a delta is applied to).
func resend_whole() -> void:
	_state_sent.clear()
	_player_sent.clear()
	_trails_whole = true


func _on_added(id: int, _animate: bool) -> void:
	_dirty[id] = true
	_removed.erase(id)


## A region's generated entities: every peer makes the same ones from the
## seed, so they are only taken as the baseline, not sent.
func _on_generated(ids: Array) -> void:
	if not _based:
		return
	for id in ids:
		_hash[id] = (entities.entities[id] as Dictionary).hash()


## Generated entities of a far region let go (FarEntities): every peer keeps
## its own seed copy, so nothing is sent; they come back as the baseline
## (`_on_generated`).
func _on_unloaded(ids: Array) -> void:
	for id in ids:
		_hash.erase(id)
		_dirty.erase(id)


func _on_changed(id: int) -> void:
	_dirty[id] = true


func _on_removed(id: int) -> void:
	_dirty.erase(id)
	_hash.erase(id)
	_animal_hash.erase(id)
	_removed[id] = true


static func player_hash(p: Dictionary) -> int:
	return player_lite(p, false).hash()


## A player without the keys that change every frame or matter only on the
## host (PLAYER_SKIP); `deep` copies what is inside too.
static func player_lite(p: Dictionary, deep := true) -> Dictionary:
	var d := p.duplicate(deep)
	for k in PLAYER_SKIP:
		d.erase(k)
	return d


## The authority state every client mirrors, in its save form.
func shared_state() -> Dictionary:
	var out := {}
	for k in STATE_EVERY_MS:
		out[k] = shared_part(k)
	return out


## One key of `shared_state()`, so a check builds only the keys that are due.
func shared_part(k: String) -> Dictionary:
	match k:
		"work":
			return authority.work
		"grass":
			return TallGrass.to_save(authority.grass)
		"trails":
			return Trails.to_save(authority.trails)
		"beams":
			return authority.beams
		"climate":
			return {"weather": Climate.weather_override()}
		"dams":
			return Dams.for_clients(authority)
		"races":
			return RaceCopies.to_save(authority)   # dug channels that run
		"one_life":
			return authority.one_life
		"stocks":
			return authority.stocks   # game and fish stocks, for clients' remarks (question 2210)
		"settlements":
			return authority.settlements   # the bands' goods and goodwill, for the trade window (Settlements)
		"ice":
			return {"holes": authority.ice_holes}   # broken ice, quickly: the one who fell stands on it on their own screen until told (ThinIce)
		"rules":
			return {"pvp": Pvp.is_on(authority), "cheats": Cheats.is_on(authority)}   # the host's switches: PvP (Kyle, 2026-12-28), Allow debug / cheats (Block)
		"debug":
			return {"jimbo": Jimbo.is_on(authority), "block_prank": BlockPrank.is_on(authority)}   # PRANK: remove before release (Kyle, 2026-12-24) the "block_prank" key; Jimbo: the F6 Jimbo debuff, the host's switch (Block, 2026-12-23)
	return {}


## Forget what changed since the last call, with no client to send it to
## (`NetSession.flush`). A client that joins later has it all from the
## snapshot, and `resend_whole` sends trails, the other shared state and the
## players whole after it.
func drop_changes() -> void:
	_dirty.clear()
	_removed.clear()
	world.net_dirty.clear()
	Trails.take_changes(authority.trails)
	_trails_whole = true


## Everything that changed since the last call. `sweep` also checks the next
## slice of entities for changes made without a signal. Empty when nothing changed
## except the clock.
func collect(now_ms: int, sweep := true) -> Dictionary:
	var t0 := Time.get_ticks_usec()   # the F10 report's co-op parts (CoopBench, question 2090)
	var out := {}
	if sweep:
		_sweep_slice()
	var put := []
	for id in _dirty:
		var e: Dictionary = entities.get_entity(id)
		if e.is_empty():
			continue
		_hash[id] = e.hash()
		put.append(e)
	_dirty.clear()
	if not put.is_empty():
		out["put"] = put
	if not _removed.is_empty():
		out["del"] = _removed.keys()
		_removed.clear()
	if not world.net_dirty.is_empty():
		var chunks := {}
		for cc in world.net_dirty:
			var c := world.chunk_at(cc)
			if c != null:
				chunks[cc] = c.to_save()
		world.net_dirty.clear()
		out["chunks"] = chunks
	# A player goes whole the first time, then as changes (question 1604):
	# meters and the inventory changed a few keys a send, not the whole player.
	var pl := {}
	var pd := {}
	for pid in authority.players:
		var p: Dictionary = authority.players[pid]
		var h := player_hash(p)
		if int(_player_hash.get(pid, 0)) != h or not _player_hash.has(pid):
			_player_hash[pid] = h
			var lite := player_lite(p)
			if _player_sent.has(pid):
				var dd: Dictionary = StateDelta.diff(_player_sent[pid], lite, 3)
				if not dd.is_empty():
					pd[pid] = dd
			else:
				pl[pid] = p
			_player_sent[pid] = lite
	if not pl.is_empty():
		out["players"] = pl
	if not pd.is_empty():
		out["players_d"] = pd
	var gone := []
	for pid in _player_hash.keys():
		if not authority.players.has(pid):
			_player_hash.erase(pid)
			_player_sent.erase(pid)
			gone.append(pid)
	if not gone.is_empty():
		out["gone"] = gone
	t0 = FrameTimes.lap(CoopBench.FT_GATHER, t0)
	var due := []
	for k in STATE_EVERY_MS:
		if now_ms >= int(_state_next.get(k, 0)):
			_state_next[k] = now_ms + int(STATE_EVERY_MS[k])
			due.append(k)
	if not due.is_empty():
		var sv := {}
		var sd := {}
		for k in due:
			if k == "trails":
				_trails_check(sv, sd)
				continue
			var part := shared_part(k)
			var h: int = part.hash()
			if int(_state_hash.get(k, 0)) != h:
				_state_hash[k] = h
				if not DELTA_KEYS.has(k):
					sv[k] = part
					continue
				if _state_sent.has(k):
					var dd: Dictionary = StateDelta.diff(_state_sent[k], part)
					if not dd.is_empty():
						sd[k] = dd
				else:
					sv[k] = part
				_state_sent[k] = part.duplicate(true)
		if not sv.is_empty():
			out["state"] = sv
		if not sd.is_empty():
			out["state_d"] = sd
	FrameTimes.add(CoopBench.FT_STATE, t0)
	return out


## The trails state's check (question 2091, Block chose (a), 2026-12-22):
## a change made of the columns `Trails` noted since the last check, in
## `StateDelta` form so clients and `NetInterest` read it as before. The old
## check copied, hashed and compared the whole state every 4 s, which grew
## with the land covered (about 43 ms on Block's long-played co-op world).
## The state goes whole when no client has a copy to change (just after
## hosting starts or a player joins) or a load replaced it (not tracked).
func _trails_check(sv: Dictionary, sd: Dictionary) -> void:
	var t: Dictionary = authority.trails
	var notes = Trails.take_changes(t)
	var changed := notes == null
	var n := {}
	if notes != null:
		for part in notes:
			var cols: Dictionary = notes[part]
			if cols.is_empty():
				continue
			var cur: Dictionary = t.get(part, {})
			var s := {}
			var d := []
			for k in cols:
				if cur.has(k):
					var v = cur[k]
					s[k] = v.duplicate() if typeof(v) == TYPE_ARRAY else v
				else:
					d.append(k)
			var pn := {}
			if not s.is_empty():
				pn["s"] = s
			if not d.is_empty():
				pn["d"] = d
			n[part] = pn
			changed = true
	var top := {}
	for key in ["fade_h", "seeded"]:
		if t.has(key):
			var v = t[key]
			var o = _trails_top.get(key)
			if typeof(o) != typeof(v) or o != v:
				top[key] = v
	if not changed and top.is_empty():
		return
	if notes == null:
		Trails.track_changes(t)   # replaced whole (a load): note its changes from now on
	if _trails_whole or notes == null:
		sv["trails"] = Trails.to_save(t)
		_trails_whole = false
	else:
		var out := {}
		if not top.is_empty():
			out["s"] = top
		if not n.is_empty():
			out["n"] = n
		sd["trails"] = out
	_note_trails_top()


## Remember the trails state's single values as sent (or as clients have them).
func _note_trails_top() -> void:
	_trails_top.clear()
	for key in ["fade_h", "seeded"]:
		if authority.trails.has(key):
			_trails_top[key] = authority.trails[key]


func _sweep_slice() -> void:
	if not _based:
		return
	if _sweep_i >= _sweep.size():
		_sweep = entities.entities.keys()
		_sweep_i = 0
	var end := mini(_sweep.size(), _sweep_i + SWEEP_PER_COLLECT)
	for i in range(_sweep_i, end):
		var id: int = _sweep[i]
		var e: Dictionary = entities.get_entity(id)
		if e.is_empty() or e["type"] == "animal":
			continue
		if int(_hash.get(id, 0)) != e.hash():
			_dirty[id] = true
	_sweep_i = end


## Once a fast tick, before `fast`: an animal whose state changed apart from
## where it is and faces is sent whole, reliably, with the next delta.
func note_animals() -> void:
	for e in entities.typed("animal"):
		var id := int(e["id"])
		var lite: Dictionary = e.duplicate()
		lite.erase("pos")
		lite.erase("yaw")
		var h := lite.hash()
		if int(_animal_hash.get(id, 0)) != h:
			if _animal_hash.has(id):
				_dirty[id] = true
			_animal_hash[id] = h


## The fast, unreliable part sent every net tick: where each player stands
## and faces, the clock, and where the animals near `pid` are and face.
## Packets: the first carries players and the clock; animals go as packed
## ids and [x, y, z, yaw] floats, at most FAST_ANIMALS a packet, so no
## packet is split over the network's MTU (whole animal dictionaries for
## every animal in the world went over it). Any other change to an animal
## (state, health, goal...) goes reliably as an entity delta (`_dirty`).
func fast(pid: int = -1) -> Array:
	var moves := {}
	for p_id in authority.players:
		var p: Dictionary = authority.players[p_id]
		moves[p_id] = [p["pos"], float(p.get("yaw", 0.0)), LookPitch.of(authority, p_id)]
	var near: Vector3 = authority.players[pid]["pos"] if authority.players.has(pid) else Vector3.INF
	var ids := PackedInt64Array()
	var pos := PackedFloat32Array()
	for e in entities.typed("animal"):
		var id := int(e["id"])
		var ep: Vector3 = e["pos"]
		if near != Vector3.INF and Vector2(ep.x - near.x, ep.z - near.z).length() > FAST_ANIMAL_M:
			continue
		ids.append(id)
		pos.append_array([ep.x, ep.y, ep.z, float(e.get("yaw", 0.0))])
	var out: Array = [{"moves": moves, "hours": clock.hours, "scale": clock.time_scale}]
	if near != Vector3.INF:
		out[0]["swim_drift"] = authority.swim_drift(near)
	var i := 0
	while i < ids.size():
		var n := mini(FAST_ANIMALS, ids.size() - i)
		var d: Dictionary = out[out.size() - 1] if i == 0 else {}
		d["a_id"] = ids.slice(i, i + n)
		d["a_pos"] = pos.slice(i * 4, (i + n) * 4)
		if i > 0:
			out.append(d)
		i += n
	return out


# --------------------------------------------------------------------------
# Client side
# --------------------------------------------------------------------------

## Write a delta from collect() into the client's mirror.
static func apply(d: Dictionary, world: VoxelWorld, entities: EntityManager, authority: GameAuthority,
		local_pid: int) -> void:
	for e in d.get("put", []):
		entities.put(e)
	for id in d.get("del", []):
		if GeneratedEntities.is_generated_id(int(id)):
			# Removed on the host in land this client hasn't made yet (removals
			# go to everyone at once, NetInterest), or whose things are still
			# joining: remembered, so the seed's copy doesn't appear when the
			# land is made here (the 2026-12-23 bug test, Kyle).
			GeneratedEntities.note_removed(world, int(id))
		entities.remove(int(id))
	var chunks: Dictionary = d.get("chunks", {})
	for cc in chunks:
		world.net_take_chunk(cc, chunks[cc])
	var pl: Dictionary = d.get("players", {})
	if d.has("players_d") or not pl.is_empty() or d.has("gone"):
		pl = mirror_players(authority, pl, d.get("players_d", {}), d.get("gone", []))
	for pid in pl:
		var p: Dictionary = pl[pid]
		var old: Dictionary = authority.players.get(pid, {})
		if not p.has("pos") and not old.is_empty():
			for k in PLAYER_SKIP:   # a player sent as changes: where they stand comes on the fast channel
				if old.has(k):
					p[k] = old[k]
		if pid == local_pid and not old.is_empty():
			# This client moves its own player; the host follows it.
			p["pos"] = old["pos"]
			p["yaw"] = old.get("yaw", 0.0)
		authority.players[pid] = p
	for pid in d.get("gone", []):
		authority.players.erase(pid)
	var st: Dictionary = d.get("state", {})
	if d.has("state_d") or not st.is_empty():
		st = mirror_state(authority, st, d.get("state_d", {}))
	if st.has("work"):
		authority.work = st["work"]
	if st.has("grass"):
		authority.grass = TallGrass.from_save(st["grass"])
	if st.has("trails"):
		authority.trails = Trails.from_save(st["trails"])
	if st.has("beams"):
		authority.beams = (st["beams"] as Dictionary).duplicate(true)
	if st.has("dams"):
		Dams.mirror(authority, st["dams"])   # pools behind dams and their spills
	if st.has("races"):
		RaceCopies.from_save(authority, st["races"])   # after the pools, whose spills come first
	if st.has("one_life"):
		OneLife.mirror(authority, st["one_life"])   # the world ending for everyone (Block, question 1062)
	if st.has("stocks"):
		WildStocks.mirror(authority, st["stocks"])
	if st.has("settlements"):
		Settlements.mirror(authority, st["settlements"])
	if st.has("climate"):
		Climate.set_weather_override(str((st["climate"] as Dictionary).get("weather", "")))
	if st.has("ice"):
		authority.ice_holes = ThinIce.from_save((st["ice"] as Dictionary).get("holes"))
	if st.has("rules"):
		Pvp.set_on(authority, bool((st["rules"] as Dictionary).get("pvp", false)))
		Cheats.set_on(authority, bool((st["rules"] as Dictionary).get("cheats", false)))
	if st.has("debug"):
		Jimbo.set_on(authority, bool((st["debug"] as Dictionary).get("jimbo", false)))
		authority.set_meta(BlockPrank.META, bool((st["debug"] as Dictionary).get("block_prank", false)))   # PRANK: remove before release (Kyle, 2026-12-24)
	for pid in pl:
		authority.inventory_changed.emit(pid)


## Client: the whole saved form of each shared state key in a delta. A key
## sent whole is kept (authority meta "net_state") as the copy the next
## change to it (`state_d`, from `StateDelta.diff`) is applied to.
static func mirror_state(authority: Object, st: Dictionary, sd: Dictionary) -> Dictionary:
	var kept: Dictionary = authority.get_meta("net_state") if authority.has_meta("net_state") else {}
	authority.set_meta("net_state", kept)
	var out := st.duplicate()
	for k in st:
		if DELTA_KEYS.has(k):
			kept[k] = (st[k] as Dictionary).duplicate(true)
	for k in sd:
		if not kept.has(k):
			push_warning("co-op: a change to %s came before the whole of it; left as it was" % k)
			continue
		StateDelta.patch(kept[k], sd[k])
		out[k] = kept[k]
	return out


## Client: each player in a delta, whole. A player sent whole is kept
## (authority meta "net_players", without PLAYER_SKIP) as the copy the next
## change (`players_d`) is applied to; a changed player comes back as a
## fresh copy, so the client's own edits never reach what is kept.
static func mirror_players(authority: Object, pl: Dictionary, pd: Dictionary, gone: Array) -> Dictionary:
	var kept: Dictionary = authority.get_meta("net_players") if authority.has_meta("net_players") else {}
	authority.set_meta("net_players", kept)
	var out := pl.duplicate()
	for pid in pl:
		kept[pid] = player_lite(pl[pid])
	for pid in pd:
		if not kept.has(pid):
			push_warning("co-op: a change to player %s came before the whole player; left as it was" % str(pid))
			continue
		StateDelta.patch(kept[pid], pd[pid])
		out[pid] = (kept[pid] as Dictionary).duplicate(true)
	for pid in gone:
		kept.erase(pid)
	return out


## Write the fast part into the mirror. Animals are updated in place, so
## their views keep following them.
static func apply_fast(d: Dictionary, entities: EntityManager, authority: GameAuthority, clock: GameClock,
		local_pid: int) -> void:
	if authority is ReplicaAuthority and d.has("moves"):
		(authority as ReplicaAuthority).host_drift = d.get("swim_drift", Vector2.ZERO)
	var moves: Dictionary = d.get("moves", {})
	for pid in moves:
		if pid == local_pid or not authority.players.has(pid):
			continue
		authority.players[pid]["pos"] = moves[pid][0]
		authority.players[pid]["yaw"] = moves[pid][1]
		LookPitch.keep(authority, pid, moves[pid][2])
	var ids: PackedInt64Array = d.get("a_id", PackedInt64Array())
	var pos: PackedFloat32Array = d.get("a_pos", PackedFloat32Array())
	for i in mini(ids.size(), pos.size() / 4):
		var e: Dictionary = entities.get_entity(int(ids[i]))
		if e.is_empty():
			continue   # added (reliably) with the next delta
		e["pos"] = Vector3(pos[i * 4], pos[i * 4 + 1], pos[i * 4 + 2])
		e["yaw"] = pos[i * 4 + 3]
		entities.moved(int(ids[i]))
	if d.has("hours"):
		# Never step back more than a moment: the client's clock runs too.
		var h := float(d["hours"])
		if absf(h - clock.hours) > 0.02:
			clock.hours = h
		clock.time_scale = float(d.get("scale", 1.0))


# --------------------------------------------------------------------------
# Players joining and leaving (host)
# --------------------------------------------------------------------------

## The player id for `name`: a player who left comes back with everything
## they had; a new name gets the next free id and starts at `spawn`.
static func join_player(a: GameAuthority, player_name: String, spawn: Vector3) -> int:
	for pid in a.away:
		if str(a.away[pid].get("name", "")) == player_name:
			a.players[pid] = a.away[pid]
			a.away.erase(pid)
			a.add_player(pid, a.players[pid]["pos"])
			LoadReset.restart_clocks(a.players[pid])   # the host may have started the game again since
			return pid
	var next := 2
	for pid in a.players.keys() + a.away.keys():
		next = maxi(next, int(pid) + 1)
	a.add_player(next, spawn)
	a.players[next]["name"] = player_name
	return next


## A player left: they are kept aside (with what they carry) so nothing
## steps them, until the same name joins again. A canoe they sat in is left
## empty where it floats; they come back where they sat. A basket or chest in
## both hands is set down where they stand (`sets_down`), so the others don't
## lose what is in it until they come back (Block, 2026-12-28).
static func leave_player(a: GameAuthority, pid: int, sets_down := true) -> void:
	if pid == 1 or not a.players.has(pid):
		return
	if sets_down:
		Lifting.drop(a, pid, a.players[pid]["pos"])
	Canoes.get_out(a, pid)   # free the seat, so the canoe is shown empty and others can get in (Codex review of pull request 658)
	Haulers.unhitch(a, pid)   # drop the traces, so someone else can pull the hauler while they're away
	var p: Dictionary = a.players[pid]
	p.erase("open_store")
	GodMode.forget(a, pid)
	a.away[pid] = p
	a.players.erase(pid)
	PlayerSurvival.update_time_scale(a)


## Players other than the host who are in the authority but not connected
## (after loading a save): set them aside until they join.
static func park_absent(a: GameAuthority, connected: Array) -> void:
	for pid in a.players.keys():
		if pid != 1 and not connected.has(pid):
			leave_player(a, pid, false)   # the land round them isn't there yet to set anything down on


## Bytes for the wire: [uncompressed size, zstd bytes].
static func pack(v) -> Array:
	var raw := var_to_bytes(v)
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


static func unpack(size: int, data: PackedByteArray) -> Variant:
	if size <= 0 or size > 256 * 1024 * 1024:
		return null
	return bytes_to_var(data.decompress(size, FileAccess.COMPRESSION_ZSTD))
