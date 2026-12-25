class_name AnimalGroups
extends RefCounted
## Herds and packs (animal AI pass, first draft). A species with "group"
## [min, max] in data/animals.json spawns that many together, each member's
## "herd" set to the leader's id (the leader's own id on the leader). Herd
## members keep near their leader; one that bolts sets off the rest (and
## other prey close by). Wolves hunt as a pack: one closes in to bite at a
## time while the others circle, and the pack leaves when its leader is
## beaten off. Numbers in data/animals.json "groups".

const SALT_GROUP := 7721


static func cfg() -> Dictionary:
	return GameData.animals_cfg("groups")


## [min, max] animals spawned together, or [1, 1].
## How far a herd member strays from its leader (`key` herd_m) or spawns and
## gathers round it (spread_m): the species' "school" overrides the groups
## numbers, so herring keep together as a school (sea life, Kyle, 2026-12-23).
static func herd_num(species: String, key: String, fallback: float) -> float:
	var sc: Dictionary = Animals.spec(species).get("school", {})
	return float(sc.get(key, cfg().get(key, fallback)))


static func group_range(species: String) -> Array:
	var g: Array = Animals.spec(species).get("group", [1, 1])
	return [int(g[0]), int(g[1])]


## Spawn the rest of a group around a freshly spawned leader (its id `lid`).
## Members that find no suitable ground nearby are skipped. Returns the ids
## spawned (the leader's not included).
static func spawn_members(a: GameAuthority, lid: int, leader: Dictionary, size: int) -> Array:
	var out := []
	if size <= 1:
		return out
	leader["herd"] = lid
	var sp: String = leader["species"]
	var lp: Vector3 = leader["pos"]
	var spread := herd_num(sp, "spread_m", 3.0)
	for i in range(1, size):
		for t in 6:
			var ang := WorldGenerator.hash3(lid, i, t, SALT_GROUP) * TAU
			var d := spread * (0.5 + WorldGenerator.hash3(lid, i, t, SALT_GROUP + 1))
			var p = Animals.habitat_spot(a, sp, lp.x + cos(ang) * d, lp.z + sin(ang) * d)
			if p == null and Animals.spec(sp).get("habitat", "") != "water":
				p = Animals.land_spot(a, lp.x + cos(ang) * d, lp.z + sin(ang) * d, lp.y)
			if p == null or StoreRooms.indoors(a.world, p):
				continue   # a herd member never appears inside a closed room (Kyle, 2026-12-24)
			var m := Animals.make(sp, p)
			m["until_h"] = leader.get("until_h", a.clock.hours)
			m["herd"] = lid
			var mid := a.entities.add(m)
			Husbandry.spawn_young(a, mid, m)
			out.append(mid)
			break
	return out


## The living members of a herd (kept animals and young never count).
static func members(a: GameAuthority, herd: int) -> Array:
	var out := []
	for o in a.entities.typed_shared("animal"):
		if int(o.get("herd", -1)) == herd and not Husbandry.is_kept(o) and not Husbandry.is_young(o):
			out.append(o)
	return out


## This animal's leader, or {} when it leads (or runs alone). When the old
## leader is gone, the lowest id left takes over the herd.
static func leader_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	if not e.has("herd"):
		return {}
	var hid := int(e["herd"])
	if hid == int(e.get("id", -1)):
		return {}
	var l := a.entities.get_entity(hid)
	if not l.is_empty() and l.get("type", "") == "animal" and int(l.get("herd", -1)) == hid:
		return l
	# The leader died or left: the lowest id left leads the rest.
	var rest := members(a, hid)
	if rest.is_empty():
		e.erase("herd")
		return {}
	var nid := int(rest[0]["id"])
	for o in rest:
		nid = mini(nid, int(o["id"]))
	for o in rest:
		o["herd"] = nid
	if nid == int(e.get("id", -1)):
		return {}
	return a.entities.get_entity(nid)


## Where an idle herd member should head: back beside its leader when it has
## strayed past herd_m, else null (it wanders, kept near the leader).
static func herd_goal(a: GameAuthority, e: Dictionary) -> Variant:
	var l := leader_of(a, e)
	if l.is_empty():
		return null
	var lp: Vector3 = l["pos"]
	var pos: Vector3 = e["pos"]
	if Vector2(pos.x - lp.x, pos.z - lp.z).length() <= herd_num(e["species"], "herd_m", 7.0):
		return null
	var ang := WorldGenerator.hash3(int(e.get("id", 0)), 0, 0, SALT_GROUP + 2) * TAU
	var r := herd_num(e["species"], "spread_m", 3.0)
	return lp + Vector3(cos(ang) * r, 0, sin(ang) * r)


## Keep a wander goal within herd_m of the leader.
static func clamp_to_herd(a: GameAuthority, e: Dictionary, goal: Vector3) -> Vector3:
	var l := leader_of(a, e)
	if l.is_empty():
		return goal
	var lp: Vector3 = l["pos"]
	var off := Vector3(goal.x - lp.x, 0, goal.z - lp.z)
	var hm := herd_num(e["species"], "herd_m", 7.0) * 0.8
	if off.length() <= hm:
		return goal
	return Vector3(lp.x, goal.y, lp.z) + off.normalized() * hm


## One animal bolted from `threat`: its herd, its own kind within alarm_m and
## any other prey within mixed_alarm_m bolt too (wolves and kept animals
## don't). `hours` is how long they stay scared. Returns how many were set off.
static func alarm(a: GameAuthority, e: Dictionary, threat: Vector3, hours: float) -> int:
	var c := cfg()
	var pos: Vector3 = e["pos"]
	var hid := int(e.get("herd", -1))
	var n := 0
	for o in a.entities.typed_shared("animal"):
		if int(o["id"]) == int(e["id"]) or o["species"] == "wolf" or Husbandry.is_kept(o) or o["state"] in ["flee", "charge"] \
				or Predators.hunting(o):   # the hunter itself isn't scared off by its own rush
			continue
		var d := (o["pos"] as Vector3).distance_to(pos)
		var kin: bool = (hid >= 0 and int(o.get("herd", -2)) == hid) or (o["species"] == e["species"] and d <= float(c.get("alarm_m", 25.0)))
		if not kin and d > float(c.get("mixed_alarm_m", 8.0)):
			continue
		if not kin and (Animals.spec(o["species"]).get("habitat", "") == "water") != (Animals.spec(e["species"]).get("habitat", "") == "water"):
			continue   # fish don't hear deer, nor deer fish
		Animals.scare(a, o, threat, hours)
		n += 1
	return n


# --- wolf packs --------------------------------------------------------------

## The pack's wolves that are hunting, in id order.
static func hunting_pack(a: GameAuthority, e: Dictionary) -> Array:
	if not e.has("herd"):
		return [e]
	var out := []
	for o in members(a, int(e["herd"])):
		if o["state"] == "hunt":
			out.append(o)
	var eid := int(e.get("id", -1))
	if not out.any(func(o): return int(o["id"]) == eid):
		out.append(e)
	out.sort_custom(func(x, y): return int(x.get("id", 0)) < int(y.get("id", 0)))
	return out


## Is it this wolf's turn to close in and bite? One wolf of the hunting pack
## at a time, turns passing every turn_s seconds. A lone wolf always is.
static func is_lunger(a: GameAuthority, e: Dictionary) -> bool:
	var pack := hunting_pack(a, e)
	if pack.size() <= 1:
		return true
	var turn_h := float(cfg().get("turn_s", 5.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	var i := int(floor(a.clock.hours / turn_h)) % pack.size()
	return int(pack[i].get("id", -1)) == int(e.get("id", -1))


## Where a wolf waiting its turn circles: a slot on a ring of circle_m round
## the player, the ring turning slowly so the pack keeps moving.
static func circle_spot(a: GameAuthority, e: Dictionary, pp: Vector3) -> Vector3:
	var pack := hunting_pack(a, e)
	var i := 0
	for k in pack.size():
		if int(pack[k].get("id", -1)) == int(e.get("id", -1)):
			i = k
	var turn_h := float(cfg().get("circle_turn_s", 20.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	var ang := TAU * float(i) / float(maxi(1, pack.size())) + TAU * fmod(a.clock.hours / turn_h, 1.0)
	var r := float(cfg().get("circle_m", 5.0))
	return pp + Vector3(cos(ang) * r, 0, sin(ang) * r)


## A wolf was beaten off: if it led the pack, the whole pack leaves.
## Returns how many others left with it.
static func pack_breaks(a: GameAuthority, e: Dictionary) -> int:
	if not e.has("herd") or int(e["herd"]) != int(e.get("id", -1)):
		return 0
	var n := 0
	for o in members(a, int(e["herd"])):
		if int(o["id"]) != int(e["id"]) and o["state"] != "leave":
			o["state"] = "leave"
			n += 1
	return n
