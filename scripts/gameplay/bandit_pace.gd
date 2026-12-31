class_name BanditPace
extends RefCounted
## The ash-marked keep pace with you (asked for by Kyle, 2026-12-29: "We want
## the enemy's to progress at the same speed as you", then "Both": their gear
## rises as yours does, and their camps grow as you build). First draft.
##
## A player's gear step is the highest step of data/fighting.json "pace"
## whose made_any lists an item that player has made themselves (the
## journal's "made:" entries, TechTree.made): stone, better stone, copper,
## bronze. Measured by the best gear made, not by days or guide pages: the
## coordinator's default, 2026-12-29, Kyle can change it (question 140001).
##
## A roaming group takes the step of the player it comes for. Each bandit is
## at that step or, by below_chance, one below: never ahead of you. A step
## sets their weapons, their armour (which softens your blows as yours
## softens theirs) and their weapons' quality (weapon_q + q_per_step a step).
##
## A camp keeps the step it was laid at; when it wakes with players near at
## a higher step it grows (BanditCamps.grow): its guards come out at the new
## step and it sets out one more store of that step's goods. Co-op: a camp
## takes the highest step among the players near it (question 140002).
##
## Static, data-driven; reads only the journal and the players.


static func cfg() -> Dictionary:
	return Fighters.cfg("pace")


static func steps() -> Array:
	return cfg().get("steps", [])


## Player `pid`'s gear step, 0 for one who has made nothing on the list.
static func step_of(a: GameAuthority, pid: int) -> int:
	var st := steps()
	for i in range(st.size() - 1, 0, -1):
		for id in (st[i] as Dictionary).get("made_any", []):
			if TechTree.made(a, pid, str(id)):
				return i
	return 0


## The highest step among the players within `m` of `p` (0 with none).
static func highest_near(a: GameAuthority, p: Vector3, m: float) -> int:
	var best := 0
	for pid in a.players:
		var pp: Vector3 = a.players[pid]["pos"]
		if pp.distance_to(p) <= m:
			best = maxi(best, step_of(a, int(pid)))
	return best


static func step_cfg(i: int) -> Dictionary:
	var st := steps()
	if st.is_empty():
		return {}
	return st[clampi(i, 0, st.size() - 1)]


## What one bandit of a group at `step` carries: {"step", "weapon", "q",
## "armour": [item ids]}, rolled from `rng`.
static func kit(rng: RandomNumberGenerator, step: int) -> Dictionary:
	var c := cfg()
	var s := step
	if s > 0 and rng.randf() < float(c.get("below_chance", 0.4)):
		s -= 1   # some of a group lag a step behind
	var sc := step_cfg(s)
	var weapons: Array = sc.get("weapons", Bandits.cfg().get("weapons", ["club"]))
	var armour: Array = []
	for pair in sc.get("armour", []):
		var pa: Array = pair
		if rng.randf() < float(pa[1]):
			armour.append(str(pa[0]))
	var q := float(Fighters.cfg("fight").get("weapon_q", 35.0)) + float(c.get("q_per_step", 0.0)) * float(s)
	return {"step": s, "weapon": str(weapons[rng.randi() % weapons.size()]), "q": q, "armour": armour}


## Put kit `k` on bandit entity `e`: weapon, quality and armour, worn over
## their clothes in the armour's own slot, so it is drawn.
static func dress(e: Dictionary, k: Dictionary) -> void:
	e["weapon"] = k["weapon"]
	e["q"] = k["q"]
	e["step"] = k["step"]
	var arm: Array = k["armour"]
	if arm.is_empty():
		return
	e["armour"] = arm.duplicate()
	var worn: Dictionary = e["worn"]
	var mats: Dictionary = worn.get("mats", {})
	for id in arm:
		var slot := str(GameData.item(str(id)).get("wear", ""))
		if slot != "":
			worn[slot] = str(id)
			mats.erase(slot)   # the armour's own look, not the clothes' hide


## The share of a blow that bandit `e`'s armour stops, capped like a player's.
static func armour_share(e: Dictionary) -> float:
	var s := 0.0
	for id in e.get("armour", []):
		s += float((GameData.item(str(id)).get("armour", {}) as Dictionary).get("stop", 0.0))
	return minf(s, float(Guard.cfg().get("armour_most", 0.6)))


## The quality of bandit or person `e`'s weapon.
static func weapon_q(e: Dictionary) -> float:
	return float(e.get("q", Fighters.cfg("fight").get("weapon_q", 35.0)))
