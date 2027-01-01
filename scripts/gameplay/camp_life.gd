class_name CampLife
extends RefCounted
## Camp people do more than trade (Block, 2026-12-29; design in
## docs/design/camp-people.md). This is the one place Settlements asks:
## people at their real jobs to watch (CampLessons), what a camp lacks
## (CampNeeds), a place at its fire and a bed (CampWelcome) and its visits in
## winter (CampVisits). Numbers and lines in data/camp_people.json.

const FILE := "res://data/camp_people.json"
const META := "camp_people_data"


static func data() -> Dictionary:
	if not Engine.has_meta(META):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		Engine.set_meta(META, parsed if parsed is Dictionary else {})
	return Engine.get_meta(META)


static func cfg(section: String) -> Dictionary:
	return data().get(section, {})


## Checked at startup (Settlements.validate).
static func validate(errors: Array[String]) -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)
	for section in ["lessons", "needs", "welcome", "visits"]:
		if cfg(section).is_empty():
			errors.append("camp_people.json has no %s" % section)
			return
	var le := cfg("lessons")
	var jobs: Dictionary = le.get("jobs", {})
	for role in le.get("roles", {}):
		for job in le["roles"][role]:
			if not jobs.has(str(job)):
				errors.append("camp_people.json lessons: %s has unknown job '%s'" % [role, job])
	for job in jobs:
		for k in ["skill", "page", "doing", "name", "shown"]:
			if str((jobs[job] as Dictionary).get(k, "")) == "":
				errors.append("camp_people.json lessons: job '%s' has no %s" % [job, k])
		if not (Skills.cfg().get("names", {}) as Dictionary).has(str(jobs[job].get("skill", "?"))):
			errors.append("camp_people.json lessons: job '%s' has an unknown skill" % job)
	var kinds: Dictionary = Settlements.cfg("needs").get("kinds", {})
	for k in cfg("needs").get("kinds", {}):
		if not kinds.has(k):
			errors.append("camp_people.json needs: unknown kind '%s'" % k)
	for item in cfg("welcome").get("share", []):
		if not Survival.is_food(str(item)) or Settlements.kind_of(str(item)) != "food":
			errors.append("camp_people.json welcome: '%s' is not food a camp holds" % item)


## Whether player `pid` is welcome with band `rec` from `hours` of goodwill on.
static func likes(rec: Dictionary, pid: int, hours: float) -> bool:
	return not rec.is_empty() and not SettlementGrowth.is_abandoned(rec) and not TraderAnger.is_angry(rec, pid) \
		and Settlements.goodwill(rec, pid) >= hours


## Once a second (host, from Settlements.step), after the bands' people have
## moved on. `out`: band id -> its people near a player.
static func step(a: GameAuthority, out: Dictionary) -> void:
	CampLessons.step(a, out)
	CampWelcome.step(a)
	CampVisits.step(a)


## What a co-op client or the host's own player asks for beyond E: "stand" up
## from the fire, "send_away" a visitor (GameAuthority.request_camp).
static func ask(a: GameAuthority, pid: int, what: String, id: int) -> Dictionary:
	match what:
		"stand":
			return CampWelcome.stand(a, pid)
		"send_away":
			return CampVisits.send_away(a, pid, id)
	return a._fail(pid, "")


## Which first-time tip the person or fire aimed at brings up
## (data/tips/camp_people.json).
static func tip_of(a: GameAuthority, pid: int, target: Dictionary) -> String:
	var e := a.entities.get_entity(int(target.get("id", -1))) if target.get("kind", "") == "entity" else {}
	if e.is_empty():
		return ""
	if e.has("village") and str(e.get("type", "")) == Settlements.TYPE:
		return "stone_village" if VillageSites.kind_of(str(e["village"])) == "stone" else "village"
	if CampVisits.is_visitor(e):
		return "camp_visitor"
	if str(e.get("type", "")) == Settlements.TYPE and CampLessons.job_of(e, a.clock.hours) != "":
		return "camp_work"
	return "camp_fire" if str(e.get("type", "")) == "fire" and CampWelcome.seat_fire(e) and CampWelcome.sit_refusal(a, pid, e) == "" else ""
