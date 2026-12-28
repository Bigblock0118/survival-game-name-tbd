class_name SeaDangers
extends RefCounted
## Sea animals that hurt you (asked for by Kyle, 2026-12-24: "sea animals
## that will hurt you").
##
## - Jellyfish drifting in summer swarms sting a player who swims or wades
##   through them: the lion's mane hard (painful, not deadly, question 4708),
##   the moon jellyfish barely. Worn hides keep part of a sting off, as they do
##   bees' (`Stings.guard`).
## - The common stingray lies buried in sandy shallows in summer. Tread on one
##   and it lashes its tail spine into your foot; shuffle (hold sneak) and it
##   swims off first.
## - The conger eel lurks in holes in rocky beds and bites a swimmer who comes
##   right up to it.
## - Orcas hunt porpoises and dolphins (they flee when a pod comes near) and
##   may surge up under a canoe and tip it over, but never attack a swimmer
##   (question 4707).
## - The weever is never seen: it lies buried in the sand of the shallows in
##   summer, and a barefoot wader treads on one now and then (a chance per
##   metre walked there). Anything worn on the feet keeps it off.
##
## A sting stays with you as pain that eases over game hours ("sea_sting" in
## the vitals, one at a time, the worse kept), slowing a stung foot; another
## sting while one is still hurting hurts more. Numbers in
## data/survival.json "sea_stings" and on each species' "stings".
## The adder (Kyle, 2026-12-28) bites the same way on land (its "stings" with
## "on_land"), after a hiss as a warning.
##
## Called from Animals.step (each species with "stings") and the survival
## tick (the weever), on the host.

const KEY := "sea_sting"


static func cfg() -> Dictionary:
	return Survival.cfg("sea_stings")


## Kinds of sting: name, hours of pain, speed while it hurts, feet guard.
static func kind(k: String) -> Dictionary:
	return (cfg().get("kinds", {}) as Dictionary).get(k, {})


## Called from Animals.step for a species with "stings": stings the nearest
## player in reach (with a pause between stings), or, for a stingray, swims
## off from a player shuffling up to it. Never stops the animal's own step.
static func touch(a: GameAuthority, e: Dictionary) -> void:
	var s := Animals.spec(e["species"])
	if s.has("hunts"):
		_hunt(a, e, s["hunts"])
	if s.has("tips_canoes"):
		_tip(a, e, s["tips_canoes"])
	if not s.has("stings"):
		return
	var st: Dictionary = s["stings"]
	var pos: Vector3 = e["pos"]
	var reach := float(st.get("m", 1.0))
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue
		var pp: Vector3 = a.players[pid]["pos"]
		var d := _reach_d(pp, pos)
		if d > maxf(maxf(reach, float(st.get("shuffle_m", 0.0))), float(st.get("warn_m", 0.0))):
			continue
		if not bool(st.get("on_land", false)) and PlayerSurvival.water_depth(a, pid) <= 0.0:
			continue   # only in the water with it
		if st.has("warns") and d > reach and a.clock.hours >= float(e.get("warned_h", -1.0)):
			e["warned_h"] = a.clock.hours + 0.5   # the adder hisses before it bites
			a.feedback.emit(pid, str(st["warns"]))
		if float(st.get("shuffle_m", 0.0)) > 0.0 and AnimalSenses.sneaking(a, pid) and d <= float(st["shuffle_m"]) and e.get("state", "") != "flee":
			Animals.scare(a, e, pp, Animals.scare_hours(e))   # shuffled up: it glides off (question 5111)
			continue
		if d > reach or a.clock.hours < float(e.get("stung_h", -1.0)):
			continue
		e["stung_h"] = a.clock.hours + float(st.get("pause_s", 4.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		var k := str(st.get("kind", "jelly"))
		var dmg := sting(a, pid, k, float(st.get("damage", 1.0)), str(e["species"]))
		a.feedback.emit(pid, line(a, pid, k, dmg, Animals.name_of(e).to_lower()))
		if bool(st.get("then_flees", false)):
			Animals.scare(a, e, pp, Animals.scare_hours(e))
		return


## An orca puts the porpoises and dolphins near it to flight, every few
## seconds at most (its "hunts": species, m, every_s).
static func _hunt(a: GameAuthority, e: Dictionary, h: Dictionary) -> void:
	if a.clock.hours < float(e.get("hunt_h", -1.0)):
		return
	e["hunt_h"] = a.clock.hours + float(h.get("every_s", 3.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	var prey: Array = h.get("species", [])
	var pos: Vector3 = e["pos"]
	for o in a.entities.near(pos, float(h.get("m", 40.0)), "animal"):
		var oe: Dictionary = o
		if prey.has(str(oe.get("species", ""))) and str(oe.get("state", "")) != "flee":
			Animals.scare(a, oe, pos, Animals.scare_hours(oe))


## An orca passing close under a player's canoe may tip it over (its
## "tips_canoes": m, chance, pause_s, says): the rider is put out into the
## sea. Never more than once in pause_s for that orca.
static func _tip(a: GameAuthority, e: Dictionary, tc: Dictionary) -> void:
	if a.clock.hours < float(e.get("tip_h", -1.0)):
		return
	var pos: Vector3 = e["pos"]
	for pid in a.players:
		var boat := Canoes.riding(a, pid)
		if boat.is_empty():
			continue
		var bp: Vector3 = boat["pos"]
		if Vector2(bp.x - pos.x, bp.z - pos.z).length() > float(tc.get("m", 4.0)):
			continue
		e["tip_h"] = a.clock.hours + float(tc.get("pause_s", 40.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		if randf() >= float(tc.get("chance", 0.3)):
			return   # it passes under and goes on
		tip_over(a, pid)
		a.feedback.emit(pid, str(tc.get("says", "Your canoe tips over!")))
		return


## Tip player `pid` out of their canoe into the water beside it (an orca's
## bump). The canoe stays afloat, the right way up, with its load.
static func tip_over(a: GameAuthority, pid: int) -> void:
	Canoes.get_out(a, pid)


## Distance from the player's body to the animal: their feet to head, so a
## jelly at chest height or a ray under the feet both count.
static func _reach_d(pp: Vector3, pos: Vector3) -> float:
	var y := clampf(pos.y, pp.y, pp.y + 1.6)
	return Vector3(pp.x, y, pp.z).distance_to(pos)


## Called each survival tick for a player wading in the sea: the weever, by
## chance per metre walked over a sandy bed in its months, barefoot.
static func step_wading(a: GameAuthority, pid: int, moved_m: float) -> void:
	var w: Dictionary = cfg().get("weever", {})
	if moved_m <= 0.0 or w.is_empty():
		return
	var pp: Vector3 = a.players[pid]["pos"]
	if not Sea.at(a.world, floori(pp.x), floori(pp.z)):
		return
	if not FishWaters.in_months(w.get("months", [0, 11]), Calendar.month(a.clock.hours)):
		return
	var depth := PlayerSurvival.water_depth(a, pid)
	if depth <= 0.0 or depth > float(w.get("max_depth_m", 0.9)):
		return
	if FishHabits.bed_kind(a, pp.x, pp.z, pp.y) != "sand":
		return
	if feet_guard(a, pid, "weever") >= 1.0:
		return
	if randf() >= 1.0 - pow(1.0 - float(w.get("per_m", 0.004)), moved_m):
		return
	var dmg := sting(a, pid, "weever", float(w.get("damage", 6.0)), "weever")
	a.feedback.emit(pid, line(a, pid, "weever", dmg, "weever"))


## The share of a sting of kind `k` the player's feet keep off: any worn
## shoes give the kind's "feet" share (all of a weever's, half a stingray's).
static func feet_guard(a: GameAuthority, pid: int, k: String) -> float:
	var f := float(kind(k).get("feet", 0.0))
	if f <= 0.0:
		return 0.0
	var inv := a.inventory(pid)
	for st in Inventory.worn_stacks(inv):
		if st is Dictionary and str(GameData.item(str(st.get("item", ""))).get("wear", "")) == "shoes":
			return f
	return 0.0


## Sting player `pid`: `base` health, more while an earlier sting still hurts
## (again_mult), less what their clothes or shoes keep off. The pain stays
## for the kind's hours. Returns the health lost.
static func sting(a: GameAuthority, pid: int, k: String, base: float, cause: String) -> float:
	var v := a.vitals(pid)
	var kd := kind(k)
	var guard := feet_guard(a, pid, k) if float(kd.get("feet", 0.0)) > 0.0 else Stings.guard(a, pid)
	var dmg := base * (1.0 - guard)
	if hurting(v):
		dmg *= float(cfg().get("again_mult", 1.5))
	if dmg <= 0.0:
		return 0.0
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)
	Survival.hurt(v, dmg)
	var hours := float(kd.get("hours", 2.0)) * (1.0 - guard * 0.5)
	var had: Dictionary = v.get(KEY, {})
	if had.is_empty() or float(had.get("h", 0.0)) < hours or float(kind(str(had.get("kind", ""))).get("speed", 1.0)) >= float(kd.get("speed", 1.0)):
		v[KEY] = {"kind": k, "h": maxf(hours, float(had.get("h", 0.0)))}
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, cause)
	return dmg


static func hurting(v: Dictionary) -> bool:
	return float((v.get(KEY, {}) as Dictionary).get("h", 0.0)) > 0.0


## The line the player reads after a sting.
static func line(a: GameAuthority, pid: int, k: String, dmg: float, who: String) -> String:
	var hp := roundi(Survival.health(a.vitals(pid)))
	var txt := str(kind(k).get("says", "Something in the water stings you"))
	if dmg <= 0.0:
		return "%s, but your %s keep it off." % [txt.replace("{who}", who), "shoes" if float(kind(k).get("feet", 0.0)) > 0.0 else "clothes"]
	return "%s (health %d)." % [txt.replace("{who}", who), hp]


## The sting's effect for Survival's list ({} when nothing hurts): the
## kind's name and speed (a stung foot limps).
static func effect(v: Dictionary) -> Dictionary:
	var had: Dictionary = v.get(KEY, {})
	if float(had.get("h", 0.0)) <= 0.0:
		return {}
	var kd := kind(str(had.get("kind", "")))
	var out := {"name": str(kd.get("name", "Sting"))}
	if float(kd.get("speed", 1.0)) < 1.0:
		out["speed"] = float(kd["speed"])
		out["sprint"] = false
	return out


## Called from Survival.step: the pain eases with game time.
static func step(v: Dictionary, dt: float) -> Array:
	var had: Dictionary = v.get(KEY, {})
	if had.is_empty():
		return []
	var h := float(had.get("h", 0.0)) - dt
	if h > 0.0:
		had["h"] = h
		return []
	v.erase(KEY)
	return [{"kind": "healed", "text": str(kind(str(had.get("kind", ""))).get("eased", "The sting has eased."))}]


## Checks for data/survival.json "sea_stings" (GameData's validation).
static func validate(c: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var kinds: Dictionary = c.get("kinds", {})
	for k in ["jelly", "weever", "stingray"]:
		if not kinds.has(k):
			errors.append("survival.json sea_stings: missing kind %s" % k)
	for k in kinds:
		var kd: Dictionary = kinds[k]
		for f in ["name", "says", "eased"]:
			if str(kd.get(f, "")) == "":
				errors.append("survival.json sea_stings %s: missing %s" % [k, f])
		if float(kd.get("hours", 0.0)) <= 0.0 or float(kd.get("speed", 1.0)) <= 0.0 or float(kd.get("speed", 1.0)) > 1.0:
			errors.append("survival.json sea_stings %s: hours above 0 and speed in (0, 1]" % k)
	var w: Dictionary = c.get("weever", {})
	if float(w.get("per_m", 0.0)) <= 0.0 or float(w.get("damage", 0.0)) <= 0.0 or (w.get("months", []) as Array).size() != 2:
		errors.append("survival.json sea_stings weever: per_m and damage above 0, months [from, to]")
	return errors
