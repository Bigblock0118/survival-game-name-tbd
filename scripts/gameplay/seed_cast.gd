class_name SeedCast
extends RefCounted
## Sowing by casting seed (asked for by Block, 2026-12-29: "Even sowing gives an
## even crop, and a clumsy cast leaves gaps"; docs/design/farm-work-by-hand.md).
## A plot has four patches, a quarter each. The first cast takes the plot's seed
## out of the stack and sets the crop growing (Farming.sow); each cast covers the
## patch aimed at, a practised one two or three (HandMoves.pace). A patch missed
## can be filled for fill_h hours, with that seed in hand and at no cost, since
## the plot's seed was already taken: when that was the last of it, the empty hand
## goes on with that plot ("cast_hand" on the player, seed_for). What is still bare at harvest makes the
## yield up to a fifth less.
##
## The crop keeps the patches cast in "cast" (missing: sown whole, as on older
## saves). Numbers in data/soil.json "farming" "cast".

const KEY := "cast"
const LEFT := "cast_hand"   # {"id", "item"}: the crop an emptied hand still has seed for
const SKILL := "farm"
const N := 4


static func cfg() -> Dictionary:
	return Farming.cfg()["cast"]


## The patch of plot `b` that world position `p` is over: 0 to 3, x then z.
static func patch_at(b: Vector3i, p: Vector3) -> int:
	return (1 if p.x - b.x >= 0.5 else 0) + (2 if p.z - b.z >= 0.5 else 0)


## The middle of patch `k`, on the soil.
static func spot(b: Vector3i, k: int) -> Vector3:
	return Vector3(b.x + 0.25 + 0.5 * (k % 2), b.y + 1.0, b.z + 0.25 + 0.5 * (k / 2))


## Is `item` seed, held over a tilled plot?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if Farming.sows(item) == "":
		return false
	var b := Farming.aimed_block(a, target)
	return b.y >= 0 and Farming.is_tilled(a.world.get_block(b.x, b.y, b.z))


## The seed player `pid` can cast at `target`, or "": what is held, or with an
## empty hand what is left of the last seed, for the plot it was taken for.
static func seed_for(a: GameAuthority, pid: int, target: Dictionary) -> String:
	var st = Inventory.held(a.inventory(pid))
	if st != null:
		return str(st["item"]) if wants(a, str(st["item"]), target) else ""
	var left: Dictionary = (a.players[pid] as Dictionary).get(LEFT, {})
	if left.is_empty():
		return ""
	var b := Farming.aimed_block(a, target)
	var e := crop_at(a, b) if b.y >= 0 else {}
	return str(left["item"]) if int(e.get("id", -1)) == int(left["id"]) and fills(a, e, str(left["item"])) else ""


static func crop_at(a: GameAuthority, b: Vector3i) -> Dictionary:
	var found := a.entities.near(Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5), 0.45, "plant")
	return {} if found.is_empty() else found[0]


## The patches of a crop still bare, [] when it was sown whole.
static func bare(e: Dictionary) -> Array:
	if not e.has(KEY):
		return []
	return range(N).filter(func(k: int) -> bool: return not (e[KEY] as Array).has(k))


## Can the gaps of crop `e` still be filled with `item`?
static func fills(a: GameAuthority, e: Dictionary, item: String) -> bool:
	return Farming.sows(item) == str(e["species"]) and not bare(e).is_empty() \
		and a.clock.hours - float(e.get("cast_h", 0.0)) <= float(cfg()["fill_h"])


## The patches a cast of `item` can cover on plot `b` now.
static func open(a: GameAuthority, b: Vector3i, item: String) -> Array:
	var e := crop_at(a, b)
	if e.is_empty():
		return range(N)
	return bare(e) if fills(a, e, item) else []


## Right click held over plot after plot: cast the held seed at the patch aimed at.
static func stroke(a: GameAuthority, pid: int, target: Dictionary, held := true) -> Dictionary:
	var inv := a.inventory(pid)
	var item := seed_for(a, pid, target)
	if item == "":
		return a._fail(pid, "")
	var b := Farming.aimed_block(a, target)
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 1.0, 0.5)):
		return a._fail(pid, "Too far away.")
	var free := open(a, b, item)
	var e := crop_at(a, b)
	if not e.is_empty() and not fills(a, e, item):
		if not bare(e).is_empty() and Farming.sows(item) == str(e["species"]):
			return a._fail(pid, "It's too late to fill the gaps: what was sown here has come up.")
		return a._fail(pid, "Something is already growing in this plot.")
	var at = target.get("position")
	var k := patch_at(b, at) if at is Vector3 else int(free[0])
	if not free.has(k):
		return {"ok": false, "reason": "spot"}   # there is seed here already
	if held and not a._rate_ok(pid, float(cfg()["stroke_s"])):
		return {"ok": false, "reason": "rate"}
	var out := {"ok": true, "action": "sow", "species": Farming.sows(item)}
	if e.is_empty():
		out = Farming.sow(a, pid, "hotbar:%d" % Inventory.selected(inv), b, not _just_sowed(a, b, out["species"]))
		if not out.get("ok", false):
			return out
		e = a.entities.get_entity(int(out["id"]))
		e[KEY] = []
		e["cast_h"] = a.clock.hours
		(a.players[pid] as Dictionary).erase(LEFT)
		if Inventory.held(inv) == null:
			a.players[pid][LEFT] = {"id": int(e["id"]), "item": item}
	out["id"] = int(e["id"])
	var n := 0
	for i in HandMoves.pace(a.skill_level(pid, SKILL)):
		if not (free.has(k)):
			if free.is_empty():
				break
			k = _nearest(b, free, spot(b, k))
		(e[KEY] as Array).append(k)
		free.erase(k)
		n += 1
	out["patches"] = n
	if free.is_empty():
		(a.players[pid] as Dictionary).erase(LEFT)
	out["position"] = spot(b, k)
	a.entities.changed(int(e["id"]))
	Workpieces._practice(a, pid, SKILL, float(cfg()["xp"]) * n)
	return out


## Was the same seed sown beside plot `b` a moment ago? Then the player has just
## been told how the soil suits it, and sweeping on doesn't tell it plot by plot.
static func _just_sowed(a: GameAuthority, b: Vector3i, species: String) -> bool:
	for e: Dictionary in a.entities.near(Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5), float(cfg()["told_m"]), "plant"):
		if str(e["species"]) == species and e.has(KEY) \
				and a.clock.hours - float(e.get("cast_h", -INF)) <= float(cfg()["told_h"]):
			return true
	return false


static func _nearest(b: Vector3i, free: Array, p: Vector3) -> int:
	var best := int(free[0])
	for k: int in free:
		if spot(b, k).distance_to(p) < spot(b, best).distance_to(p):
			best = k
	return best


## How much of the plot has seed, 0 to 1.
static func share(e: Dictionary) -> float:
	return 1.0 if not e.has(KEY) else float((e[KEY] as Array).size()) / N


## What the gaps cost at harvest: thin with next to nothing sown, 1 when even.
static func yield_mult(e: Dictionary) -> float:
	return lerpf(float(cfg()["thin"]), 1.0, share(e))


## Is it still only seed on the soil, nothing up yet? (Not a crop bitten
## or trampled back to the ground.)
static func unsprouted(e: Dictionary) -> bool:
	return e.has(KEY) and not e.has("browsed") and not e.has("trampled") and float(e.get("g", 0.0)) < float(cfg()["sprout"])


## The crop's line in the crosshair box, or "".
static func crop_note(a: GameAuthority, e: Dictionary) -> String:
	var gaps := bare(e).size()
	if gaps == 0:
		return ""
	var left := float(cfg()["fill_h"]) - (a.clock.hours - float(e.get("cast_h", 0.0)))
	return " %s bare%s." % [["", "One patch is", "Two patches are", "Three patches are"][gaps], ": cast seed there today to fill it" if left > 0.0 else ", so it will give less"]


## The stand's place and width in its plot: drawn over the patches that were
## sown, so the bare ones show. [offset, width].
static func stand(e: Dictionary) -> Array:
	var did: Array = e.get(KEY, [])
	if did.is_empty() or did.size() >= N:
		return [Vector3.ZERO, 1.0]
	var mid := Vector3.ZERO
	for k: int in did:
		mid += spot(Vector3i.ZERO, k) - Vector3(0.5, 1.0, 0.5)
	return [mid / did.size(), sqrt(share(e))]
