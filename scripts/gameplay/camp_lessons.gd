class_name CampLessons
extends RefCounted
## Learning by watching camp people at work (Block, 2026-12-29: "Learn by
## watching them work"; docs/design/camp-people.md). By day someone who comes
## to rest takes up one of their role's jobs ("job" on the entity, drawn by
## CampJobs). A player who stands or sits close and keeps their eyes on them
## for about a minute in all learns the technique: a journal line, its guide
## page and some practice. Nothing is locked behind it. Host only, but for the
## reading at the end. Numbers in data/camp_people.json "lessons".

const KEY := "lesson"        # journal: "lesson:knap|Asha"
const SEEN := "watched"      # players[pid]["watched"] = {job: seconds}
const SALT := 9271


static func cfg() -> Dictionary:
	return CampLife.cfg("lessons")


static func job_cfg(job: String) -> Dictionary:
	return (cfg().get("jobs", {}) as Dictionary).get(job, {})


# --- the work ------------------------------------------------------------------

## Person `e` has just set off for their next spot (Settlements._walk_on): do
## they take up a job there, and which? A job lasts longer than a rest. A
## smith works at the anvil or the furnace (`spot` 0 or 1 of the bench).
static func assign(a: GameAuthority, e: Dictionary, spot := 0) -> void:
	e.erase("job")
	e.erase("bench")
	var jobs: Array = (cfg().get("roles", {}) as Dictionary).get(str(e.get("role", "")), [])
	var hod := fposmod(a.clock.hours, 24.0)
	if jobs.is_empty() or e.has("visit") or hod < float(cfg().get("from_h", 6.5)) or hod >= float(cfg().get("to_h", 19.5)):
		return
	if Smithies.is_smith(e):
		if not e.has("spots") or spot > 1:
			return
		e["bench"] = spot
	var at := int(a.clock.hours * 60.0)
	var id := int(e.get("id", 0))
	if WorldGenerator.hash3(id, at, 7, SALT) >= float(cfg().get("job_chance", 0.75)):
		return
	var long: Array = cfg().get("job_s", [70.0, 120.0])
	e["job"] = str(jobs[int(WorldGenerator.hash3(id, at, 8, SALT) * jobs.size()) % jobs.size()])
	e["rest_h"] = float(e.get("t1", a.clock.hours)) + lerpf(float(long[0]), float(long[1]), WorldGenerator.hash3(id, at, 9, SALT)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## The job person `e` is at right now, or "": not while they walk, fight or
## turn on someone.
static func job_of(e: Dictionary, hours: float) -> String:
	if not e.has("job") or Settlements.walking(e, hours) or Fighters.in_fight(e) or PeopleLife._turned_away(e):
		return ""
	return str(e["job"])


# --- watching ------------------------------------------------------------------

## Once a second: each player's eyes on someone at work.
static func step(a: GameAuthority, out: Dictionary) -> void:
	for pid in a.players:
		if a._asleep(int(pid)) or OneLife.is_out(a, int(pid)):
			continue
		var e := watching(a, int(pid), out)
		if not e.is_empty():
			_saw(a, int(pid), e, float(Settlements.cfg("people").get("check_s", 1.0)))


## The person at work player `pid` is watching and can still learn from, or {}.
static func watching(a: GameAuthority, pid: int, out: Dictionary) -> Dictionary:
	var p: Dictionary = a.players[pid]
	var h := a.clock.hours
	var eye: Vector3 = (p["pos"] as Vector3) + Vector3(0, CampWelcome.eye_m() if CampWelcome.seated(a, pid) else 1.6, 0)
	var dir := look(float(p.get("yaw", 0.0)), LookPitch.of(a, pid))
	var best := {}
	var least := cos(deg_to_rad(float(cfg().get("look_deg", 14.0))))
	for sid in out:
		if TraderAnger.is_angry(Settlements.bands(a).get(sid, {}), pid):
			continue
		for e: Dictionary in out[sid]:
			var job := job_of(e, h)
			if job == "" or learned(a, pid, job):
				continue
			var to := Settlements.pos_at(e, h) + Vector3(0, 0.8, 0) - eye
			if to.length() > float(cfg().get("watch_m", 6.0)):
				continue
			var on := dir.dot(to.normalized())
			if on >= least:
				least = on
				best = e
	return best if not best.is_empty() and _in_sight(a, eye, Settlements.pos_at(best, h) + Vector3(0, 0.8, 0)) else {}


## Nothing built or grown of blocks between the two: no learning through a roof.
static func _in_sight(a: GameAuthority, eye: Vector3, at: Vector3) -> bool:
	var way := at - eye
	return not bool(VoxelRaycast.cast(a.world, eye, way.normalized(), way.length()).get("hit", false))


## The way a player with this yaw and pitch looks.
static func look(yaw: float, pitch: float) -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)) * Vector3.FORWARD


static func _saw(a: GameAuthority, pid: int, e: Dictionary, s: float) -> void:
	var p: Dictionary = a.players[pid]
	if not p.has(SEEN):
		p[SEEN] = {}
	var job := str(e["job"])
	p[SEEN][job] = float((p[SEEN] as Dictionary).get(job, 0.0)) + s
	if float(p[SEEN][job]) < float(cfg().get("watch_s", 60.0)):
		return
	(p[SEEN] as Dictionary).erase(job)
	var j := job_cfg(job)
	Journal.note(a, pid, "%s:%s|%s" % [KEY, job, str(e.get("name", "")).replace("|", "").replace(":", "")])
	Skills.add(p, str(j["skill"]), float(cfg().get("xp", 25.0)))
	a.feedback.emit(pid, "Watching %s, you see %s. %s (%s practice; field guide: %s)" % [str(e.get("name", "them")), str(j["name"]), str(j["shown"]),
		Skills.kind_name(str(j["skill"])), GuideBook.title("entry:" + str(j["page"]))])


static func learned(a: GameAuthority, pid: int, job: String) -> bool:
	for en: Dictionary in Journal.entries(a, pid):
		if str(en["k"]).begins_with("%s:%s|" % [KEY, job]):
			return true
	return false


# --- reading it ----------------------------------------------------------------

## How far player `pid` has got with watching `job`, 0 to 1.
static func progress(a: GameAuthority, pid: int, job: String) -> float:
	var seen: Dictionary = (a.players.get(pid, {}) as Dictionary).get(SEEN, {})
	return clampf(float(seen.get(job, 0.0)) / maxf(1.0, float(cfg().get("watch_s", 60.0))), 0.0, 1.0)


## The crosshair line of someone at work: what they are doing, and how far
## player `pid` has got with learning it (PeopleHints).
static func hint(a: GameAuthority, pid: int, e: Dictionary) -> String:
	var job := job_of(e, a.clock.hours)
	if job == "":
		return ""
	var doing := str(job_cfg(job).get("doing", ""))
	doing = doing.left(1).to_upper() + doing.substr(1)
	if learned(a, pid, job):
		return doing
	var p := progress(a, pid, job)
	return doing + (". Come close and watch to learn" if p <= 0.0 else ". You are learning: %d%%" % floori(p * 100.0))


## The journal line of a lesson ("knap|Asha").
static func journal_text(id: String) -> String:
	return "Watched %s and saw %s" % [id.get_slice("|", 1), str(job_cfg(id.get_slice("|", 0)).get("name", "a craft"))]
