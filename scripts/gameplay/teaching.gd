class_name Teaching
extends RefCounted
## Teaching in co-op (asked for by Block, 2026-12-17; the sixth immersive
## progression aid): working beside another player who has more of the skill
## gives a small bonus to your skill gain, so players pass knowledge on the
## way people really did. Runs on the authority (the host in co-op) from
## Workpieces' practice, so no request is needed. Numbers in
## data/discovery.json "teaching".


static func cfg() -> Dictionary:
	return GameData.discovery().get("teaching", {})


## The best teacher for `kind` near player pid: {"pid", "gap"} or {}. A
## teacher is another player present (not away), awake, within near_m and at
## least min_gap skill levels ahead.
static func teacher(a: GameAuthority, pid: int, kind: String) -> Dictionary:
	var c := cfg()
	if c.is_empty() or not a.players.has(pid):
		return {}
	var pos: Vector3 = a.players[pid]["pos"]
	var mine := a.skill_level(pid, kind)
	var best := {}
	for other in a.players:
		if int(other) == pid:
			continue
		var p: Dictionary = a.players[other]
		if bool(p.get("vitals", {}).get("asleep", false)):
			continue
		if (p["pos"] as Vector3).distance_to(pos) > float(c.get("near_m", 6.0)):
			continue
		var gap := a.skill_level(int(other), kind) - mine
		if gap >= float(c.get("min_gap", 10.0)) and gap > float(best.get("gap", -INF)):
			best = {"pid": int(other), "gap": gap}
	return best


## The skill gain multiplier for pid practising `kind` now (1.0 alone): it
## grows with the teacher's lead, up to 1 + max_bonus at full_gap levels.
static func mult(a: GameAuthority, pid: int, kind: String) -> float:
	var t := teacher(a, pid, kind)
	if t.is_empty():
		return 1.0
	var c := cfg()
	var f := clampf(float(t["gap"]) / maxf(1.0, float(c.get("full_gap", 40.0))), 0.0, 1.0)
	return 1.0 + float(c.get("max_bonus", 0.5)) * f


## Practice with any teaching bonus applied; tells the learner once when a
## new teacher starts helping with a skill (kept in players[pid]["taught"]).
## The teacher gains teacher_share of the learner's practice too (Block,
## question 171: teaching sharpens your own craft).
static func practice_amount(a: GameAuthority, pid: int, kind: String, amount: float) -> float:
	var t := teacher(a, pid, kind)
	var p: Dictionary = a.players[pid]
	var taught: Dictionary = p.get("taught", {})
	var was := int(taught.get(kind, 0))
	var now := int(t.get("pid", 0))
	if now != was:
		taught[kind] = now
		p["taught"] = taught
		if now != 0:
			var who := str(a.players[now].get("name", "Player %d" % now))
			a.feedback.emit(pid, str(cfg().get("learning", "Working beside %s, you pick up their %s.")) % [who, Skills.kind_name(kind).to_lower()])
	if now != 0:
		Skills.add(a.players[now], kind, amount * float(cfg().get("teacher_share", 0.0)))
	return amount * mult(a, pid, kind)
