class_name HiveRaiders
extends RefCounted
## Hive raiders (Block's 2026-12-16 beekeeping tie-in, "badgers, and bears
## with world gen phase 2, knocking over hives"; Block chose the badger and
## the brown bear together, 2026-12-21).
##
## Like the food raiders (Raiders, WalkIns), in two ways:
## - Unseen: each whole game hour with no player within player_m, a kept
##   hive with bees and comb may be raided by a species out in its hours
##   (fire nearby: fire_mult, and the bear's own fire_mult of 0 keeps it off
##   entirely: Block, question 1331; a dog nearby keeps them off). Rolls are seeded
##   by the hive id and the hour, so co-op hosts agree.
## - Seen: an idle live raider picking where to go next may head for a hive
##   it can reach (walk_chance x its weight); a bear also goes for wild bee
##   nests. Reaching it, it raids it and wanders off.
## A badger digs at hives on the ground: one raised_m or more above the
## ground on every side (on a post or a wall top, "raised") is out of its
## reach. A bear reaches any hive. Each takes "take" combs, eats the brood
## with the last of them (the colony leaves), and leaves a kept hive tipped
## over: it builds no comb until a player sets it upright with E. A bear at
## a wild nest tears the hollow open. Numbers in data/animals.json
## "hive_raiders".

const SALT := 6271


static func cfg() -> Dictionary:
	return GameData.animals_cfg("hive_raiders")


static func species_cfg(sp: String) -> Dictionary:
	return (cfg().get("species", {}) as Dictionary).get(sp, {})


static func is_raider(sp: String) -> bool:
	return not species_cfg(sp).is_empty()


## Is the hive set at `micro` (the micro cell its base sits in) raised out
## of a badger's reach: the ground on every side at least raised_m below?
static func raised(a: GameAuthority, micro: Vector3i) -> bool:
	var drop := maxi(1, roundi(float(cfg().get("raised_m", 1.0)) / VoxelDefs.MICRO_SIZE))
	for d in [Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 0, 2), Vector3i(0, 0, -2)]:
		var c: Vector3i = micro + d
		for k in range(1, drop + 1):
			if a.world.get_micro(c.x, c.y - k, c.z) != VoxelDefs.AIR:
				return false
	return true


## Can species `sp` get at this hive (or wild nest)?
static func can_reach(sp: String, e: Dictionary) -> bool:
	var c := species_cfg(sp)
	if c.is_empty():
		return false
	if e.get("type", "") == "tree":
		return bool(c.get("wild", false))
	return not bool(e.get("raised", false)) or bool(c.get("raised", false))


## Does a lit fire keep this species away from the hive or nest at `pos`?
## True for a species whose own "fire_mult" is 0 (the brown bear, Block's
## answer to question 1331, 2026-12-21) with a lit fire within fire_m.
## Badgers only raid less often (the general fire_mult in step).
static func fire_keeps_off(a: GameAuthority, sp: String, pos: Vector3) -> bool:
	var sc := species_cfg(sp)
	if not sc.has("fire_mult") or float(sc["fire_mult"]) > 0.0:
		return false
	return Fires.light_within(a.entities, pos, float(cfg()["fire_m"]))


## Worth raiding: bees with comb (or brood) in it.
static func worth(a: GameAuthority, e: Dictionary) -> bool:
	if not Bees.bees_in(a, e):
		return false
	return Bees.combs(a, e) > 0 or BeeNests.brood_left(a, e)


## Roll each whole game hour since the last roll (kept hives, from the
## curing pass). True if the hive was raided.
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if not e.has("raid_h"):
		e["raid_h"] = a.clock.hours
		return false
	var c := cfg()
	var raided := false
	var guard := 0
	while a.clock.hours - float(e["raid_h"]) >= 1.0 and guard < 24 * 30:
		guard += 1
		e["raid_h"] = float(e["raid_h"]) + 1.0
		if raided or bool(e.get("tipped", false)) or not worth(a, e):
			continue
		var hour := int(floor(float(e["raid_h"])))
		if _player_near(a, e["pos"], float(c["player_m"])) or Husbandry.dog_near(a, e["pos"]):
			continue
		var p := float(c["base_chance"])
		var lit := Fires.light_within(a.entities, e["pos"], float(c["fire_m"]))
		if lit:
			p *= float(c["fire_mult"])
		var k := 0
		for sp in c["species"]:
			k += 1
			if not can_reach(sp, e) or not Raiders._about(sp, fmod(float(hour), 24.0)) or not Animals.night_on_day(a, sp, float(hour)):
				continue
			if lit and fire_keeps_off(a, sp, e["pos"]):
				continue   # a bear keeps clear of a lit fire (Q1331)
			if WorldGenerator.hash3(id, hour, k, SALT) < p * float(species_cfg(sp).get("weight", 1.0)):
				raid(a, e, sp, float(hour))
				raided = true
				break
	return raided


static func _player_near(a: GameAuthority, pos: Vector3, m: float) -> bool:
	for pid in a.players:
		if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(pos) < m:
			return true
	return false


## Species `sp` raids hive or nest `e` at game hour `h`: takes its combs,
## the brood with the last of them, and knocks a kept hive over.
static func raid(a: GameAuthority, e: Dictionary, sp: String, h: float) -> void:
	var c := species_cfg(sp)
	var tr: Array = c.get("take", [1, 1])
	var want := int(tr[0]) + int(WorldGenerator.hash3(int(e.get("id", 0)), int(h), 98, SALT) * float(int(tr[1]) - int(tr[0]) + 1))
	var n := Bees.combs(a, e)
	var took := mini(n, mini(want, int(tr[1])))
	if e.get("type", "") == "tree":
		e["nest_open"] = true   # clawed open
		e["nest_open_h"] = h
	e["combs"] = n - took
	e["combs_h"] = a.clock.hours
	Bees.mark_year(a, e)
	var ate_brood := false
	if n - took <= 0:
		# Down to the brood: it eats that too, and the colony leaves.
		ate_brood = true
		Bees._abscond(a, e)
		e["brood_h"] = a.clock.hours
	if e.get("type", "") == "beehive":
		e["tipped"] = true
	e["hive_raided"] = {"by": sp, "h": h, "n": took, "brood": ate_brood}
	a.entities.changed(int(e.get("id", 0)))


## E on a tipped hive: set it upright; the colony (if it stayed) goes on
## building comb from now.
static func set_upright(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	e["combs"] = int(e.get("combs", 0))
	e["combs_h"] = a.clock.hours
	e.erase("tipped")
	a.entities.changed(id)
	var r: Dictionary = e.get("hive_raided", {})
	var who := "Something" if r.is_empty() else "A " + Animals.name_of({"species": r["by"]}).to_lower()
	var msg := "You set the hive upright. %s had knocked it over" % who
	if bool(e["bees"]):
		msg += "; the bees are still in it and go back to work."
	else:
		msg += " and ate the brood: the colony has gone. Bait it with beeswax for a new swarm."
	if not bool(e.get("raised", false)):
		msg += "  Set it up on a post or a wall top, %s off the ground, and a badger can't reach it." % Units.length(float(cfg().get("raised_m", 1.0)), 0)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "set_upright"}


## A line for the HUD about raiders ("" if none).
static func describe(a: GameAuthority, e: Dictionary) -> String:
	var out := ""
	if bool(e.get("tipped", false)):
		var r: Dictionary = e.get("hive_raided", {})
		out += "  ·  knocked over" + ("" if r.is_empty() else " by a %s (%d comb%s eaten%s)" % [
			Animals.name_of({"species": r["by"]}).to_lower(), int(r["n"]), "" if int(r["n"]) == 1 else "s", ", and the brood" if bool(r.get("brood", false)) else ""]) + ": E sets it upright"
	if bool(e.get("raised", false)):
		out += "  ·  raised out of a badger's reach"
	return out


# --- live raiders (WalkIns) --------------------------------------------------

## A hive or wild nest within look_m for this raider to walk to, or {}.
static func pick(a: GameAuthority, e: Dictionary, look: float, roll: Callable) -> Dictionary:
	var sp := str(e.get("species", ""))
	if not is_raider(sp) or Husbandry.dog_near(a, e["pos"]):
		return {}
	var p := float(cfg().get("walk_chance", 0.25)) * float(species_cfg(sp).get("weight", 1.0))
	var k := 100
	for h in a.entities.near(e["pos"], look, "beehive"):
		k += 1
		if can_reach(sp, h) and worth(a, h) and not bool(h.get("tipped", false)) and not fire_keeps_off(a, sp, h["pos"]) and float(roll.call(k)) < p:
			return h
	if bool(species_cfg(sp).get("wild", false)):
		for t in a.entities.within_xz(e["pos"], look, ["tree"]):
			k += 1
			if Bees.has_hive(t) and worth(a, t) and not fire_keeps_off(a, sp, t["pos"]) and float(roll.call(k)) < p:
				return t
	return {}


## A live raider reached the hive or nest: it raids it now.
static func reached(a: GameAuthority, animal: Dictionary, h: Dictionary) -> void:
	if not worth(a, h) or fire_keeps_off(a, str(animal["species"]), h["pos"]):
		return   # a fire lit while it walked turns a bear back (Q1331)
	raid(a, h, str(animal["species"]), a.clock.hours)
