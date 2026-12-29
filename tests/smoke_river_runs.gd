extends RefCounted
## Smoke checks for running a river by boat (RiverRuns; Kyle, 2026-12-28: "the
## current carries your raft or canoe downstream, all the way to the sea";
## Block, question 3564 (b)): the current carries a boat nobody paddles and
## swings its bow downstream, its push carries on over still water and dies
## away, rapids are ridden down over several frames and roll a canoe lying
## across them (never a raft), a waterfall throws everyone and the load out
## and is heard first, no boat climbs one, and a co-op mirror throws nobody.
## Builds its own river, with its own current, and puts the ground back after.

const LONG := 24
const DT := 1.0 / 30.0


static func run(t) -> void:
	print("-- running a river by boat (Kyle, 2026-12-28)")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(360, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the river")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var frozen := a.survival_frozen
	a.survival_frozen = true
	var said: Array[String] = []
	var hear := func(_pid: int, line: String) -> void: said.append(line)
	a.feedback.connect(hear)
	_push(t)
	# A step of one block: rapids.
	var was := _river(a, site, 1)
	_rapids(t, a, site, said)
	_put_back(a, was)
	# A drop of five: a waterfall.
	was = _river(a, site, 5)
	_waterfall(t, a, site, said)
	_put_back(a, was)
	# A lake with its slow drift toward the outlet.
	was = _river(a, site, 0, 0.03)
	_lake(t, a, site)
	_put_back(a, was)
	a.feedback.disconnect(hear)
	a.players[1].erase("boat")
	a.update_player_position(1, saved_pos)
	a.survival_frozen = frozen


static func _push(t) -> void:
	t.check(RiverRuns.push(Vector2(0.9, 0), Vector2.ZERO, 10.0, DT) == Vector2(0.9, 0), "a current pushes a boat at once")
	var c := Vector2(0.9, 0)
	var gone := 0.0
	for i in 60 * 30:
		c = RiverRuns.push(Vector2.ZERO, c, 10.0, DT)
		gone += c.x * DT
	t.check(c == Vector2.ZERO and gone > 6.0 and gone < 10.0, "over still water the push carries a boat on and dies away (%.1f m)" % gone)
	c = Vector2(0.9, 0)
	gone = 0.0
	for i in 60 * 30:
		c = RiverRuns.push(Vector2(0.03, 0), c, 10.0, DT)
		gone += (c.x - 0.03) * DT
	t.check(c == Vector2(0.03, 0) and gone > 6.0 and gone < 10.0, "onto a lake's slow drift it glides on the same way, then goes with the drift (%.1f m)" % gone)
	for it in ["dugout_canoe", "log_raft", "hide_boat"]:
		var b := Canoes.cfg({}, it)
		t.check(b.has("rapid_side") and float(b.get("swing_dps", 0.0)) > 0.0 and float(b.get("carry_s", 0.0)) > 0.0, "%s has its river numbers" % it)


## A river along +x, 3 m wide and 2 m deep, whose surface steps down `drop`
## blocks at its middle, running at 0.9 m/s. Returns what was there.
static func _river(a: GameAuthority, site: Vector3i, drop: int, flow := 0.9) -> Dictionary:
	var w := a.world
	var blocks := {}
	var flows := {}
	for x in range(site.x - 2, site.x + LONG + 2):
		for z in range(site.z - 2, site.z + 5):
			var wet := x >= site.x and x < site.x + LONG and z >= site.z and z < site.z + 3
			var top := site.y - (drop if x >= site.x + LONG / 2 else 0)
			for y in range(site.y - drop - 3, site.y + 5):
				blocks[Vector3i(x, y, z)] = w.get_block(x, y, z)
				var want := VoxelDefs.AIR if y > site.y else VoxelDefs.DIRT
				if wet and y > top:
					want = VoxelDefs.AIR
				elif wet and y > top - 2:
					want = VoxelDefs.WATER
				w.set_block(x, y, z, want)
			var f: PackedVector2Array = w.column(Vector2i(x >> 4, z >> 4))[2]
			var i := (x & 15) + (z & 15) * 16
			flows[Vector2i(x, z)] = f[i]
			_set_flow(w, x, z, Vector2(flow, 0.0) if wet else Vector2.ZERO)
	return {"blocks": blocks, "flows": flows}


static func _set_flow(w: VoxelWorld, x: int, z: int, v: Vector2) -> void:
	var c: Array = w.column(Vector2i(x >> 4, z >> 4))
	var f: PackedVector2Array = c[2]
	f[(x & 15) + (z & 15) * 16] = v
	c[2] = f


static func _put_back(a: GameAuthority, was: Dictionary) -> void:
	for k in was["flows"]:
		_set_flow(a.world, k.x, k.y, was["flows"][k])
	for k in was["blocks"]:
		a.world.set_block(k.x, k.y, k.z, int(was["blocks"][k]))


## Boat `item` on the upper reach, player 1 steering, lying at `yaw`.
static func _boat(a: GameAuthority, site: Vector3i, item: String, yaw: float) -> Dictionary:
	var st := Quality.make_stack(item)
	st["contents"] = [Quality.make_stack("chert_nodule"), Quality.make_stack("stick", 3), null]
	var id := a.entities.add({"type": "storage", "item": st, "pos": Vector3(site.x + 6.0, site.y + 1.0 - float(Canoes.cfg({}, item)["draft_m"]), site.z + 1.5),
		"yaw": yaw, "length": 2.0, "radius": 0.3, "logs": 4}, true)
	var e := a.entities.get_entity(id)
	e["rider"] = 1
	a.players[1]["boat"] = id
	a.players[1]["pos"] = Canoes.seat_pos(e, 1)
	return e


## Drift with nobody paddling for up to `secs`; `hold` keeps the heading.
static func _drift(a: GameAuthority, e: Dictionary, secs: float, hold := false) -> Dictionary:
	var pos: Vector3 = a.players[1]["pos"]
	var from := pos
	var head := float(e["yaw"])
	var speed := 0.0
	var spin := 0.0
	var carry := Vector2.ZERO
	var most := 0.0
	for i in int(secs / DT):
		var r := Canoes.step(a.world, e, pos, head, speed, 0.0, 0.0, 1.0, DT, spin, carry)
		most = maxf(most, pos.y - (r["pos"] as Vector3).y)
		pos = r["pos"]
		speed = r["speed"]
		spin = r["spin"]
		carry = r["carry"]
		if not hold:
			head = r["heading"]
			e["yaw"] = head
		a.update_player_position(1, pos)
		if not a.players[1].has("boat"):
			break
	return {"pos": pos, "went": pos.x - from.x, "fell": from.y - pos.y, "most": most, "yaw": head}


static func _clear(a: GameAuthority, e: Dictionary) -> int:
	var at: Vector3 = e["pos"]
	Canoes.get_out(a, 1)
	a.entities.remove(int(e["id"]))
	var n := 0
	for id in a.entities.entities.keys():
		var x: Dictionary = a.entities.entities[id]
		if x["type"] == "item" and str(x.get("item", "")) in ["chert_nodule", "stick"] and (x["pos"] as Vector3).distance_to(at) < 8.0:
			n += int(x.get("count", 1))
			a.entities.remove(id)
	return n


static func _rapids(t, a: GameAuthority, site: Vector3i, said: Array[String]) -> void:
	var loose := _clear(a, _boat(a, site, "log_raft", 0.0))   # whatever already lies there
	var down := PI / 2.0   # facing +x
	for item in ["dugout_canoe", "log_raft"]:
		var e := _boat(a, site, item, down - 1.0)
		said.clear()
		var r := _drift(a, e, 12.0)
		t.check(a.players[1].has("boat") and float(r["went"]) > 7.0 and absf(float(r["fell"]) - 1.0) < 0.01 and absf(angle_difference(float(r["yaw"]), down)) < 0.05,
			"with nobody paddling the current swings the %s's bow downstream and carries it down the rapids (%.1f m)" % [Canoes.noun(e), r["went"]])
		t.check(float(r["most"]) < 0.3, "it slides down the step, not all at once (%.2f m at most in a frame)" % r["most"])
		t.check(Storage.contents(e)[0] != null, "its load stays in it")
		_clear(a, e)
	var c := _boat(a, site, "dugout_canoe", 0.0)
	said.clear()
	_drift(a, c, 12.0, true)
	t.check(not a.players[1].has("boat") and not c.has("rider") and not c.has("river_y") and "\n".join(said).contains("Rapids ahead"),
		"lying across the current a canoe is warned, then rolled by the rapids")
	t.check(Storage.contents(c).count(null) == 3 and Canoes.afloat(a.world, c), "its load goes in the river and it stays afloat")
	var n := _clear(a, c) + loose
	t.check(n == 4 + loose, "nothing of the load is lost or doubled (%d of 4)" % (n - loose))
	var f := _boat(a, site, "log_raft", 0.0)
	_drift(a, f, 12.0, true)
	t.check(a.players[1].has("boat") and Storage.contents(f)[0] != null, "rapids never roll a raft")
	_clear(a, f)


## Kyle's lakes that drift toward their outlet (2026-12-28, pull request 1083).
static func _lake(t, a: GameAuthority, site: Vector3i) -> void:
	var e := _boat(a, site, "dugout_canoe", 0.6)
	var r := _drift(a, e, 5.0)
	t.check(absf(angle_difference(float(r["yaw"]), 0.6)) < 0.001 and float(r["went"]) > 0.05 and float(r["went"]) < 0.3,
		"on a lake a resting boat keeps its heading and only creeps along (%.2f m in 5 s)" % r["went"])
	_clear(a, e)


static func _waterfall(t, a: GameAuthority, site: Vector3i, said: Array[String]) -> void:
	var down := PI / 2.0
	var mid := site.x + LONG / 2
	var fall := {"pos": Vector3(mid, site.y - 4.0, site.z + 1.5), "dir": Vector2(1, 0), "hw": 1.5, "drop": 5.0}
	a.world.fall_feet.append(fall)
	var e := _boat(a, site, "log_raft", down)
	a.players[1]["vitals"]["wet"] = 0.0
	said.clear()
	_drift(a, e, 12.0)
	var lines := "\n".join(said)
	t.check(lines.contains("hear a waterfall") and lines.contains("over the waterfall"), "a waterfall is heard before the boat goes over it")
	t.check(not a.players[1].has("boat") and absf((e["pos"] as Vector3).y - (site.y - 4.0)) < 0.3 and Canoes.afloat(a.world, e),
		"it throws you out of any boat, which floats on in the pool below")
	t.check(Storage.contents(e).count(null) == 3 and _clear(a, e) == 4, "and the load goes into the pool")
	t.check(RiverRuns.fall_ahead(a.world, Vector3(mid + 5.0, site.y - 4.0, site.z + 1.5)) < 0.0, "no warning once you are below it")
	# Paddling up to its foot from below: no boat climbs it.
	e = _boat(a, site, "dugout_canoe", -down)
	var pos := Vector3(mid + 5.0, site.y - 4.0 + 0.02, site.z + 1.5)
	e["pos"] = pos - Vector3(0, Canoes.seat_m(e), 0)
	var speed := 0.0
	var carry := Vector2.ZERO
	for i in int(10.0 / DT):
		var r := Canoes.step(a.world, e, pos, -down, speed, 1.0, 0.0, 1.0, DT, 0.0, carry)
		pos = r["pos"]
		speed = r["speed"]
		carry = r["carry"]
	t.check(pos.y < site.y - 3.0, "no boat is paddled up a waterfall")
	_clear(a, e)
	a.world.fall_feet.erase(fall)
	# A lashed-on box sinks whole; a co-op mirror leaves the throwing to the host.
	e = _boat(a, site, "log_raft", down)
	e[Lifting.CARGO] = [{"item": Quality.make_stack("withy_pack_basket")}]
	var had := a.entities.entities.size()
	t.check(RiverRuns.spill(a, e) == 3 and a.entities.entities.size() == had + 3 and not e.has(Lifting.CARGO), "a basket lashed on a boat goes in whole")
	for id in a.entities.entities.keys():
		var x: Dictionary = a.entities.entities[id]
		if x["type"] == "storage" and int(id) != int(e["id"]) and (x["pos"] as Vector3).distance_to(e["pos"]) < 3.0:
			a.entities.remove(id)
	_clear(a, e)
	var mirror := ReplicaAuthority.new()
	t.check(not RiverRuns.follow(mirror, {}), "a co-op client's mirror throws nobody: the host does")
	mirror.free()
