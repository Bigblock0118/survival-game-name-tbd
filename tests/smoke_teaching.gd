extends RefCounted
## Smoke checks for teaching in co-op (Block's progression aid 6,
## 2026-12-17; Teaching, data/discovery.json "teaching"). Run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- progression aids: teaching")
	var a: GameAuthority = t.authority
	var p1: Dictionary = a.players[1]
	var saved_skills = (p1.get("skills", {}) as Dictionary).duplicate(true)
	var pos: Vector3 = p1["pos"]
	p1["skills"] = {"knap": 0.0}
	t.check(is_equal_approx(Teaching.mult(a, 1, "knap"), 1.0), "alone, skill grows at the normal rate")
	a.add_player(2, pos + Vector3(2, 0, 0))
	var p2: Dictionary = a.players[2]
	p2["name"] = "Kyle"
	p2["skills"] = {"knap": 400.0}   # level 66 or so
	var m := Teaching.mult(a, 1, "knap")
	t.check(m > 1.0 and m <= 1.0 + float(Teaching.cfg()["max_bonus"]) + 0.001,
		"beside a much better knapper, knapping skill grows faster (x%.2f)" % m)
	t.check(is_equal_approx(Teaching.mult(a, 1, "carve"), 1.0), "only the skill they have more of")
	t.check(is_equal_approx(Teaching.mult(a, 2, "knap"), 1.0), "the teacher gains nothing extra from a beginner")
	var x0 := Skills.xp(p1, "knap")
	var tx0 := Skills.xp(p2, "knap")
	var msgs := []
	var cb := func(pid, text): if pid == 1: msgs.append(text)
	a.feedback.connect(cb)
	Workpieces._practice(a, 1, "knap", 1.0)
	Workpieces._practice(a, 1, "knap", 1.0)
	a.feedback.disconnect(cb)
	t.check(Skills.xp(p1, "knap") - x0 > 2.0, "practice beside a teacher counts for more")
	var tg := Skills.xp(p2, "knap") - tx0
	t.check(is_equal_approx(tg, 2.0 * float(Teaching.cfg()["teacher_share"])) and tg > 0.0,
		"the teacher gains a little skill from teaching (%.2f)" % tg)
	var said := 0
	for s in msgs:
		if str(s).contains("Kyle"):
			said += 1
	t.check(said == 1, "the learner is told once who they are learning from (%d)" % said)
	p2["pos"] = pos + Vector3(30, 0, 0)
	t.check(is_equal_approx(Teaching.mult(a, 1, "knap"), 1.0), "a teacher far off doesn't help")
	p2["pos"] = pos + Vector3(2, 0, 0)
	p2["vitals"]["asleep"] = true
	t.check(is_equal_approx(Teaching.mult(a, 1, "knap"), 1.0), "a sleeping teacher doesn't help")
	p2["vitals"]["asleep"] = false
	p2["skills"] = {"knap": 2.0}
	t.check(is_equal_approx(Teaching.mult(a, 1, "knap"), 1.0), "someone only a little better is no teacher")
	a.players.erase(2)
	p1["skills"] = saved_skills
	p1.erase("taught")
