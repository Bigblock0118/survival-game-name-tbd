class_name Herding
extends RefCounted
## Herding grown goats and sheep with drive fences (Block's answer to
## question 421, 2026-12-18: "grown ones can be driven with drive fences into
## a pit or a hurdle pen and kept"; first draft). Numbers in
## data/animals.json "drive_fences".
##
## - Drive fences already turn deer and boar (Animals.fenced_off); goats and
##   sheep are turned by them too ("turns"), so two arms of fence funnel a
##   frightened herd the way the hunter wants.
## - A pit trap whose cover has two fence arms meeting at it can catch a goat
##   or a sheep ("only_driven": no arms, no catch). E on the pit hauls the
##   animal out alive (haul_out) as a kept animal beside the pit.
## - A hurdle pen: a wild grown goat or sheep that finds itself inside a
##   closed pen (Husbandry.pen_of) made of at least min_barriers fence, hurdle
##   or wall pieces becomes a kept animal of the nearest player, and so does
##   the rest of its herd in there (pen_wild, from Animals.step). Close the
##   gate behind them.
## Host only: wild animals are stepped on the host, and the pit's E goes
## through the same request as any trap.

const SALT := 6131


static func cfg() -> Dictionary:
	return GameData.animals_cfg("drive_fences")


static func herd_cfg() -> Dictionary:
	return cfg().get("herd", {})


## Is this species herded into a pen or hauled alive from a pit?
static func herded(species: String) -> bool:
	return (herd_cfg().get("species", []) as Array).has(species)


## Does a pit hold this species alive (it comes out as a kept animal)?
static func pit_live(species: String) -> bool:
	return (cfg().get("live", []) as Array).has(species)


## A wild grown animal of a herded species.
static func candidate(e: Dictionary) -> bool:
	return e.get("type", "") == "animal" and herded(str(e.get("species", ""))) \
		and not Husbandry.is_kept(e) and not Husbandry.is_young(e)


## Is p probably inside a fenced yard? Looks along the four compass lines for
## a fence, hurdle or wall piece within ray_m, and wants it on at least
## rays_min of them (a cheap pre-test, so only an animal with fences round it
## ever flood-fills a pen).
static func fenced_round(a: GameAuthority, p: Vector3) -> bool:
	var hc := herd_cfg()
	var reach := int(hc.get("ray_m", 20.0))
	var want := int(hc.get("rays_min", 2))
	var hits := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for i in range(1, reach + 1):
			if Husbandry.barrier(a, Vector3(floorf(p.x) + 0.5 + d.x * i, p.y, floorf(p.z) + 0.5 + d.y * i)):
				hits += 1
				break
		if hits >= want:
			return true
	return false


## Fence, hurdle or wall pieces that bound a pen: the cells of its flood
## fill whose neighbours are barriers (each piece counted once).
static func barriers_of(a: GameAuthority, pen: Dictionary) -> int:
	var seen := {}
	var ys: Dictionary = pen["ys"]
	for k in pen["cells"]:
		var c: Vector2i = k
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or ys.has(n):
				continue
			if Husbandry.barrier(a, Vector3(n.x + 0.5, float(ys[c]), n.y + 0.5)):
				seen[n] = true
	return seen.size()


## Called from Animals.step for a wild animal: about every check_s seconds,
## when it stands by a fence, see whether it is shut in a pen. Returns true
## when it (and its herd) became kept.
static func pen_wild(a: GameAuthority, id: int, e: Dictionary, dt: float) -> bool:
	if not candidate(e):
		return false
	var hc := herd_cfg()
	e["herd_t"] = float(e.get("herd_t", _jitter(id))) + dt
	if float(e["herd_t"]) < float(hc.get("check_s", 3.0)):
		return false
	e["herd_t"] = 0.0
	var pos: Vector3 = e["pos"]
	if not fenced_round(a, pos):
		return false
	var pen := Husbandry.pen_of(a, pos)
	if not bool(pen["closed"]):
		return false
	var cells: Array = pen["cells"]
	if cells.size() < int(hc.get("pen_min_cells", 6)) or barriers_of(a, pen) < int(hc.get("min_barriers", 6)):
		return false
	var np := Animals._nearest_player(a, pos)
	if int(np[0]) < 0 or float(np[1]) > float(hc.get("owner_m", 40.0)):
		return false
	var owner := int(np[0])
	var got := 0
	var name := Animals.name_of(e).to_lower()
	for o in a.entities.typed("animal"):
		if not candidate(o):
			continue
		var op: Vector3 = o["pos"]
		if not cells.has(Vector2i(floori(op.x), floori(op.z))):
			continue
		keep(a, int(o["id"]), o, owner)
		got += 1
	if got > 0:
		a.feedback.emit(owner, "You've driven %s into the pen: %s kept now. Feed and water them, and keep the gate shut." % [
			"a %s" % name if got == 1 else "%d animals" % got, "it is" if got == 1 else "they are"])
	return got > 0


## Make a wild grown animal a kept one of `owner`, as if let out of a live
## item (Husbandry.let_out), loose in whatever pen it is in.
static func keep(a: GameAuthority, id: int, e: Dictionary, owner: int) -> void:
	make_kept(a, e, owner)
	a.entities.changed(id)


## The fields of a kept animal (see keep), set on `e` before or after adding it.
static func make_kept(a: GameAuthority, e: Dictionary, owner: int) -> void:
	e["kept"] = true
	e["owner"] = owner
	e["fed"] = float(herd_cfg().get("fed", 0.4))
	e["health"] = 80.0
	e["born_h"] = a.clock.hours - 24.0 * 30.0
	e["tame"] = 0.0
	e["need_h"] = a.clock.hours
	e["manure_h"] = a.clock.hours
	e["wool_h"] = a.clock.hours
	e["loose_h"] = 0.0
	e["state"] = "idle"
	e["until_h"] = a.clock.hours
	e["goal"] = e["pos"]
	for k in ["threat", "scared_h", "flee_pick_h", "prog", "herd_t"]:
		e.erase(k)


## E on a pit that holds a goat or sheep: haul it out alive. It stands beside
## the pit as a kept animal of the player (loose: pen it in).
static func haul_out(a: GameAuthority, pid: int, id: int, t: Dictionary) -> Dictionary:
	var sp := str(t["catch"])
	var from: Vector3 = t["pos"]
	var to: Vector3 = a.players[pid]["pos"]
	var dir := Vector3(to.x - from.x, 0.0, to.z - from.z)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(1, 0, 0)
	var spot = Animals.land_spot(a, from.x + dir.x * 1.2, from.z + dir.z * 1.2, from.y)
	var pos: Vector3 = spot if spot != null else from
	var e := Animals.make(sp, pos)
	make_kept(a, e, pid)
	var aid := a.entities.add(e)
	t["catch"] = ""
	t["rolled_h"] = a.clock.hours
	a.entities.changed(id)
	var nm := Animals.name_of(e).to_lower()
	Ownership.tell_owner(a, t, pid, "hauled a live %s out of your pit." % nm)
	a.feedback.emit(pid, "You haul the %s out of the pit alive. Pen it in with pen hurdles before it runs off." % nm)
	return {"ok": true, "action": "haul_out", "species": sp, "id": aid}


## A per-animal start offset so a herd isn't checked on the same frame.
static func _jitter(id: int) -> float:
	return WorldGenerator.hash3(id, 7, 3, SALT) * float(herd_cfg().get("check_s", 3.0))
