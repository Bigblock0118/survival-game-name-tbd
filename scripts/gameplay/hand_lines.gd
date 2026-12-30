class_name HandLines
extends RefCounted
## Which items are fished as a hand line, their bait, and which fish take the
## hook where and how soon (Block, question 3565 (b); Kyle, question 4955). The
## throw, the strike and the fight are LineFishing's.
##
## A fish that lives at that depth (FishHabits: adult cod keep to deep water,
## flounder to the bed) and in that water takes it far sooner than it would a
## set line ('mult' times a set line's chance an hour).
## Numbers in data/animals.json "hand_lines" (first draft).

const SALT := 49550


static func cfg() -> Dictionary:
	return Animals.cfg("hand_lines")


## Can this item be fished as a hand line? (A set trap kind with
## "hand_line": true: the hook lines, not the gorge.)
static func is_hand_line(item_id: String) -> bool:
	return Traps.is_trap_item(item_id) and bool(Traps.kind_cfg(item_id).get("hand_line", false))


## The first bait for `kind` that player `pid` carries, "" for none.
static func bait_of(a: GameAuthority, pid: int, kind: String) -> String:
	for iid in Traps.kind_cfg(kind).get("bait", []):
		if a.count_item(pid, str(iid)) > 0:
			return str(iid)
	return ""


## "raw meat or raw fish": what `kind` can be baited with.
static func bait_names(kind: String) -> String:
	var names := PackedStringArray()
	for iid in Traps.kind_cfg(kind).get("bait", []):
		names.append(ItemDefs.item_name(str(iid)).to_lower())
	return " or ".join(names)


## The hourly chance each fish takes the hook at `p`, with the hook `hook_m`
## down in water `depth` deep over a bed at `bed` ({species: chance}).
static func odds_at(a: GameAuthority, kind: String, p: Vector3, depth: float, bed: float, hook_m: float) -> Dictionary:
	var catch: Dictionary = Traps.kind_cfg(kind).get("catch", {})
	var hour := fmod(a.clock.hours, 24.0)
	var place := SeaPlaces.name_at(a.world, p.x, p.z)   # a fishing bank bites best (Kyle, 2026-12-28)
	var out := {}
	for sp in catch:
		var s := str(sp)
		if Animals.spec(s).is_empty() or not Animals.in_waters(a, s, p.x, p.z) or not Animals.active(s, hour):
			continue
		if not FishHabits.depth_fits(s, depth):
			continue
		if bool(Animals.spec(s).get("bottom", false)):
			# A bed fish takes only a hook that reaches the bed.
			if hook_m < depth - 0.01 or not FishHabits.bed_fits(a, s, p.x, p.z, bed):
				continue
		else:
			var r := FishHabits.depth_range(s)
			if hook_m < minf(r.x, depth) - 0.01:
				continue   # the hook hangs above the water it keeps to
		out[s] = float(catch[sp]) * SeaPlaceLife.crowd(s, place)
	return WildStocks.scaled_odds(a, out, p)   # fished out (question 2210)


## When the next fish takes the hook, and which: a wait drawn from the
## summed chance an hour (times 'mult'), the fish by its share of it.
static func roll_bite(a: GameAuthority, pid: int, ln: Dictionary, odds: Dictionary) -> void:
	var total := 0.0
	for sp in odds:
		total += float(odds[sp])
	var rate := total * float(cfg().get("mult", 12.0))
	if rate <= 0.0:
		return
	var key := int(floor(a.clock.hours * 600.0))
	var u := clampf(WorldGenerator.hash3(pid, key, 1, SALT), 0.0, 0.999)
	ln["bite_h"] = a.clock.hours - log(1.0 - u) / rate
	var pick := WorldGenerator.hash3(pid, key, 2, SALT) * total
	for sp in odds:
		pick -= float(odds[sp])
		ln["species"] = sp
		if pick <= 0.0:
			break


## Where a line let down from canoe `e` goes into the water: beside the hull, on
## the side looked to, or the other side or right under it where it's too shallow.
static func over_side(a: GameAuthority, e: Dictionary, from: Vector3, dir: Vector3, least: float) -> Vector3:
	var yaw := float(e.get("yaw", 0.0))
	var bow := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (Canoes.half_size(e).x + 0.6)
	if side.dot(dir) < 0.0:
		side = -side
	var by := from + bow * clampf(bow.dot(dir), -1.0, 1.0) * 0.9
	for p: Vector3 in [by + side, by - side]:
		if FishHabits.water_here(a, p.x, p.z).x >= least:
			return p
	return e["pos"]


## A line let down from a canoe goes with it as the stream carries it, and
## counts as moved off only by what the canoe does faster than drift_mps.
static func drift(a: GameAuthority, pid: int, ln: Dictionary, dt: float) -> void:
	var e := Canoes.riding(a, pid)
	if not ln.has("rel") or e.is_empty():
		return
	var now: Vector3 = a.players[pid]["pos"]
	ln["from"] = (ln["from"] as Vector3).move_toward(now, float(cfg()["drift_mps"]) * dt)
	var p := over_side(a, e, now, (ln["rel"] as Vector3).rotated(Vector3.UP, float(e.get("yaw", 0.0))), 0.1)
	ln["at"] = Vector3(p.x, (ln["at"] as Vector3).y, p.z)
