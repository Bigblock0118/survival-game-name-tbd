extends RefCounted
## Smoke checks for what camp people do beyond trade (Block, 2026-12-29:
## learn by watching, hear what they need, a place at their fire, have them
## come to you; CampLife). Found and run by itself (smoke_NAME.gd). Uses the
## shared world's first band camp and puts everything back.


static func run(t) -> void:
	print("-- Camp people: lessons, needs, their fire and beds, winter visits")
	var a: GameAuthority = t.authority
	_data(t)
	_jobs_drawn(t)
	var s := {}
	for x in SettlementSites.sites_of(a.world):
		if s.is_empty() or x.get("first", false):
			s = x
	t.check(not s.is_empty(), "there is a camp to live beside")
	if s.is_empty():
		return
	var saved := {"p": (a.players[1] as Dictionary).duplicate(true), "h": a.clock.hours, "set": a.settlements.duplicate(true), "frozen": a.survival_frozen, "all": a.players}
	a.players = {1: a.players[1]}
	a.survival_frozen = true
	a.settlements = {}
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	var said: Array[String] = []
	var hear := func(_pid, text): said.append(str(text))
	a.feedback.connect(hear)
	t._stand((s["pos"] as Vector3) + Vector3(20, 0, 0))
	a.clock.hours = floorf(a.clock.hours / 24.0) * 24.0 + 12.0
	Settlements.step(a, 2.0)
	_lessons(t, a, s, said)
	_needs(t, a, s, said)
	_fire(t, a, s, said)
	_bed(t, a, s, said)
	_warning(t, a, s)
	_visits(t, a, s, said)
	_coop(t)
	a.feedback.disconnect(hear)
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.players = saved["all"]
	a.players[1] = saved["p"]
	a.settlements = saved["set"]
	a.clock.hours = saved["h"]
	a.survival_frozen = saved["frozen"]


static func _data(t) -> void:
	var errs: Array[String] = []
	CampLife.validate(errs)
	CampJobs.validate(errs)
	t.check(errs.is_empty(), "data/camp_people.json and its jobs name only real things (%s)" % [errs])
	var pages := []
	for job in CampLessons.cfg()["jobs"]:
		var page := str(CampLessons.job_cfg(job)["page"])
		if GuideBook.title("entry:" + page) == page:
			pages.append(job)
	t.check(pages.is_empty(), "every lesson has its field guide page (%s)" % [pages])


## Each job as it is drawn: a stance of its own, things in the hands, strokes
## and rests.
static func _jobs_drawn(t) -> void:
	var still := []
	var bare := []
	for job: String in CampJobs.cfg():
		var model := PlayerModel.build({}, Callable(), "male", {})
		var s := PeopleLife.new_state(3)
		for i in 40:
			PeopleLife.advance(s, CampJobs.PREFIX + job, 0.05)
		var seen := {}
		for i in 12:
			s["t"] = i * 0.1
			var p := PeopleLife.pose(s, {})
			ActionMotions.pose(model, p["motion"], p["t"], p["pose"], {}, 1.0, p["leave"])
			PeopleLife.hold(s, model, {})
			seen[(PeopleLife._hand(s, model, "r") * 50.0).round()] = true
		if seen.size() < 3:
			still.append(job)
		if s["prop"] == null and CampJobs.tool(s) == "":
			bare.append(job)
		s["t"] = float(CampJobs.cfg()[job]["strokes"]) * float(CampJobs.cfg()[job]["every_s"]) + 0.1
		if not CampJobs.resting(s):
			still.append(job + " (no rest)")
		model.free()
	t.check(still.is_empty(), "every job moves the hands and rests between (%s)" % [still])
	t.check(bare.is_empty(), "every job has its tool or piece in hand (%s)" % [bare])


## One of the camp's people, stood still beside the player and at `job`.
static func _worker(a: GameAuthority, job: String) -> Dictionary:
	var e: Dictionary = a.entities.typed(Settlements.TYPE)[0]
	for k in ["fight", "bench"]:
		e.erase(k)
	e["pos"] = e["to"]
	e["t1"] = a.clock.hours - 0.01
	e["rest_h"] = a.clock.hours + 5.0
	e["job"] = job
	e["fire"] = Vector3.INF
	return e


static func _look_at(a: GameAuthority, e: Dictionary, m: float, off := 0.0) -> void:
	var p: Dictionary = a.players[1]
	p["pos"] = (e["pos"] as Vector3) + Vector3(0, 0, m)
	p["yaw"] = off   # facing -z, toward them
	LookPitch.keep(a, 1, -0.2)


static func _lessons(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var people := a.entities.typed(Settlements.TYPE)
	t.check(not people.is_empty(), "the camp's people are out")
	if people.is_empty():
		return
	var e: Dictionary = people[0].duplicate(true)
	e["role"] = "toolmaker"
	var got := {}
	var longer := true
	for i in 60:
		a.clock.hours += 0.01
		e["t1"] = a.clock.hours
		e["rest_h"] = 0.0
		CampLessons.assign(a, e)
		got[str(e.get("job", ""))] = true
		if e.has("job"):
			longer = longer and float(e["rest_h"]) - float(e["t1"]) > 60.0 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	t.check(got.has("knap") and got.has("") and got.size() == 2 and longer, "a toolmaker mostly knaps by day, and stays at it a minute or more (%s)" % [got.keys()])
	var noon := a.clock.hours
	a.clock.hours = floorf(noon / 24.0) * 24.0 + 23.0
	CampLessons.assign(a, e)
	t.check(not e.has("job"), "nobody works at night")
	a.clock.hours = noon
	var p: Dictionary = a.players[1]
	p.erase(CampLessons.SEEN)
	p["journal"] = []
	p.erase("seat")
	var w := _worker(a, "knap")
	var out := {str(s["id"]): [w]}
	_look_at(a, w, 3.0)
	t.check(CampLessons.hint(a, 1, w).contains("watch to learn"), "the box says there is something to learn (%s)" % CampLessons.hint(a, 1, w))
	for i in 20:
		CampLessons.step(a, out)
	var after := CampLessons.progress(a, 1, "knap")
	_look_at(a, w, 3.0, 1.2)
	CampLessons.step(a, out)
	_look_at(a, w, 9.0)
	CampLessons.step(a, out)
	t.check(after > 0.2 and after < 0.6 and CampLessons.progress(a, 1, "knap") == after, "only watching from near teaches (%.2f)" % after)
	_look_at(a, w, 3.0)
	var wall := Vector3i(((w["pos"] as Vector3) + Vector3(0, 0.1, 1.5)).floor())
	var was := [a.world.get_block(wall.x, wall.y, wall.z), a.world.get_block(wall.x, wall.y + 1, wall.z)]
	for i in 2:
		a.world.set_block(wall.x, wall.y + i, wall.z, VoxelDefs.DIRT)
	t.check(CampLessons.watching(a, 1, out).is_empty(), "nor through a wall")
	for i in 2:
		a.world.set_block(wall.x, wall.y + i, wall.z, was[i])
	var xp := float((p.get("skills", {}) as Dictionary).get("knap", 0.0))
	_look_at(a, w, 3.0)
	said.clear()
	for i in 60:
		CampLessons.step(a, out)
	t.check(CampLessons.learned(a, 1, "knap") and said.size() == 1 and said[0].contains("field guide"), "a minute in all teaches it, once (%s)" % [said])
	t.check(float((p.get("skills", {}) as Dictionary).get("knap", 0.0)) > xp, "with some practice in knapping")
	var line := ""
	for en in Journal.entries(a, 1):
		if str(en["k"]).begins_with("lesson:knap"):
			line = CampLessons.journal_text(str(en["k"]).trim_prefix("lesson:"))
	t.check(line.contains("knap stone"), "and a line in the journal (%s)" % line)
	t.check(CampLessons.watching(a, 1, out).is_empty() and not CampLessons.hint(a, 1, w).contains("learn"), "nothing more to learn from that")
	w["job"] = "net"
	var rec := Settlements.record(a, str(s["id"]))
	t.check(not CampLessons.watching(a, 1, out).is_empty(), "another job is another lesson")
	rec["goodwill"] = {"1": 0.0}
	rec["anger"] = {"1": {"until": a.clock.hours + 50.0}}
	if TraderAnger.is_angry(rec, 1):
		t.check(CampLessons.watching(a, 1, out).is_empty(), "an angry camp teaches nothing")
	rec.erase("anger")
	w.erase("job")


static func _food(n: int) -> Dictionary:
	return Quality.make_stack("fish_dried", n)


static func _needs(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	rec.erase("lack")
	rec["goodwill"] = {}
	var kind := CampNeeds.choose(a, rec)
	rec["stores"] = [Quality.make_stack("salt", 500), _food(500)]
	t.check(kind != "" and CampNeeds.choose(a, rec) == kind, "a camp lacks one thing all season (%s)" % kind)
	var e := _worker(a, "")
	e.erase("job")
	a.players[1]["pos"] = (e["pos"] as Vector3) + Vector3(1.5, 0, 0)
	said.clear()
	Settlements.interact(a, 1, int(e["id"]), e)
	t.check(said.has(CampNeeds.words(rec)), "talking names it (%s)" % [said])
	rec["lack"] = {"kind": "food", "sn": Settlements.season_no(a.clock.hours), "got_h": 0.0}
	var before := Settlements.goodwill(rec, 1)
	t.check(CampNeeds.traded(a, rec, 1, [_food(3)], []) and Settlements.goodwill(rec, 1) > before, "bringing it earns goodwill beyond the trade")
	CampNeeds.traded(a, rec, 1, [], [_food(3)])
	t.check(absf(Settlements.goodwill(rec, 1) - before) < 0.01, "and taking it back again undoes that")
	CampNeeds.traded(a, rec, 1, [_food(400)], [])
	var most := Settlements.goodwill(rec, 1)
	CampNeeds.traded(a, rec, 1, [_food(400)], [])
	t.check(most <= float(CampNeeds.cfg()["goal_h"]) * float(CampNeeds.cfg()["bonus"]) + 0.01 and Settlements.goodwill(rec, 1) == most, "up to a limit each season (%.1f)" % most)
	t.check(not CampNeeds.traded(a, rec, 1, [Quality.make_stack("stone_axe_head")], []), "other things earn no more than they did")


static func _fire(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	var p: Dictionary = a.players[1]
	var fire := {}
	for f in a.entities.typed("fire"):
		if str(f.get("band", "")) == str(s["id"]):
			fire = f
	t.check(not fire.is_empty() and CampWelcome.seat_fire(fire), "the camp's own fire burns, with nothing of yours on it")
	if fire.is_empty():
		return
	p["pos"] = (fire["pos"] as Vector3) + Vector3(1.4, 0, 0)
	rec["goodwill"] = {"1": 0.0}
	CampWelcome.sit(a, 1, fire)
	t.check(not CampWelcome.seated(a, 1), "a stranger gets no place at their fire")
	rec["goodwill"] = {"1": 5.0}
	var res: Dictionary = a.request_interact(1, {"kind": "entity", "id": int(fire["id"])})
	t.check(res.get("action", "") == "sit" and CampWelcome.seated(a, 1), "someone they are glad to see sits down with E (%s)" % [res])
	var noon := a.clock.hours
	a.clock.hours = floorf(noon / 24.0) * 24.0 + 18.0
	p["seat"]["h"] = a.clock.hours - 1.0
	rec["stores"] = [Quality.make_stack("meat_cooked", 4)]
	a.vitals(1)["kcal"] = 800.0
	said.clear()
	CampWelcome.step(a)
	var left := int((rec["stores"] as Array)[0]["count"]) if not (rec["stores"] as Array).is_empty() else 0
	t.check(float(a.vitals(1)["kcal"]) > 850.0 and said.size() == 1, "in the evening they share a meal (%s)" % [said])
	var full := float(a.vitals(1)["kcal"])
	CampWelcome.step(a)
	t.check(float(a.vitals(1)["kcal"]) == full, "once a day")
	if not BandRaids.hungry(a, rec):
		t.check(left < 4, "out of their own stores (%d left)" % left)
	a.clock.hours += 24.0
	rec["stores"] = []
	CampWelcome.step(a)
	t.check(float(a.vitals(1)["kcal"]) > full, "with nothing ready it is broth")
	p["pos"] = (p["pos"] as Vector3) + Vector3(1.5, 0, 0)
	CampWelcome.step(a)
	t.check(not CampWelcome.seated(a, 1), "walking off gets you up")
	p["pos"] = (fire["pos"] as Vector3) + Vector3(1.4, 0, 0)
	CampWelcome.sit(a, 1, fire)
	a.request_camp(1, "stand", -1)
	t.check(not CampWelcome.seated(a, 1), "and so does a step")
	a.clock.hours = noon


static func _bed(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	var p: Dictionary = a.players[1]
	var b := Camps.bed_block(SettlementGrowth.all_lean_tos(s, rec)[0])
	var at := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	t.check(CampWelcome.bed_owner(a, at) == rec, "the bed under their lean-to is known as theirs")
	t.check(CampWelcome.bed_owner(a, at + Vector3(6, 0, 6)).is_empty(), "the ground beside it isn't")
	rec["goodwill"] = {"1": 8.0}
	t.check(CampWelcome.lie_down(a, 1, at) != "" and not p.has(CampWelcome.GUEST), "only a friend may lie in it")
	rec["goodwill"] = {"1": 20.0}
	said.clear()
	t.check(CampWelcome.lie_down(a, 1, at) == "" and said.size() == 1, "a friend may, and they keep watch (%s)" % [said])
	t.check(not CampWelcome.safe(a, 1), "a guest who is up looks after themself")
	p["pos"] = at
	a.vitals(1)["asleep"] = true
	var wolf := {"type": "animal", "species": "wolf", "pos": at + Vector3(4, 0, 0)}
	t.check(CampWelcome.safe(a, 1) == a._asleep(1) and a._asleep(1), "asleep there they are safe")
	t.check(int(Animals._nearest_player(a, wolf["pos"])[0]) != 1, "no animal takes note of them")
	a.vitals(1)["asleep"] = false
	CampWelcome.step(a)
	t.check(not p.has(CampWelcome.GUEST), "and once up, a guest no more")
	t.check(CampWelcome.lie_down(a, 1, at + Vector3(30, 0, 0)) == "" and not p.has(CampWelcome.GUEST), "a bed elsewhere is just a bed")


static func _warning(t, a: GameAuthority, s: Dictionary) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	rec.erase("warned")
	for w in a.entities.near(s["pos"], 300.0, "animal"):
		if str(w.get("species", "")) == "wolf":
			a.entities.remove(int(w["id"]))
	var id := a.entities.add({"type": "animal", "species": "wolf", "pos": (s["pos"] as Vector3) + Vector3(60, 0, 0), "state": "idle"})
	rec["goodwill"] = {"1": 8.0}
	t.check(CampWelcome.warn(a, 1, rec) == "", "only friends are warned")
	rec["goodwill"] = {"1": 20.0}
	var said := CampWelcome.warn(a, 1, rec)
	t.check(said.contains("wolves to the east"), "a friend hears of wolves and which way (%s)" % said)
	t.check(CampWelcome.warn(a, 1, rec) == "", "once a day")
	a.entities.remove(id)


static func _visits(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	var sid := str(s["id"])
	var p: Dictionary = a.players[1]
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	while Calendar.season(a.clock.hours) != "winter":
		a.clock.hours += 24.0
	a.clock.hours = floorf(a.clock.hours / 24.0) * 24.0 + 10.0
	Settlements.catch_up(a, rec)
	rec["goodwill"] = {"1": 0.0}
	rec["stores"] = []
	var home: Variant = _home(a, s)
	t.check(home != null, "there is open ground for a home in reach of the camp")
	if home == null:
		return
	p["pos"] = home
	p.erase("camp")
	var days := 0
	var asked := false
	for i in 20:
		asked = asked or CampVisits.called_on(a, sid) == 1
	t.check(not asked, "nobody comes to a player with no camp of their own")
	p["camp"] = {"pos": home, "block": Vector3i(home)}
	while CampVisits.called_on(a, sid) != 1 and days < 12:
		a.clock.hours += 24.0
		days += 1
	t.check(days < 12, "a hungry camp sends someone to a player at home (after %d days)" % days)
	p["pos"] = (home as Vector3) + Vector3(60, 0, 0)
	t.check(CampVisits.called_on(a, sid) == -1, "never while the player is away")
	p["pos"] = home
	rec["stores"] = [_food(400)]
	rec["supplied_h"] = 10.0
	t.check(CampVisits.called_on(a, sid) == -1, "nor when the camp was kept in food")
	rec["supplied_h"] = 0.0
	said.clear()
	var free := CampVisits._who(a, sid, rec)
	var seen := a.entities.add({"type": Settlements.TYPE, "sid": sid, "n": free, "name": "x", "pos": s["pos"], "to": s["pos"], "role": "hunter"})
	t.check(free >= 0 and CampVisits._who(a, sid, rec) != free, "someone out at the camp isn't sent as well")
	a.entities.remove(seen)
	var e := CampVisits.send(a, sid, 1)
	t.check(not e.is_empty() and said.size() == 1, "they set out (%s)" % [said])
	t.check(BandRaids.hungry(a, rec), "from a camp that has eaten what it had")
	if e.is_empty():
		return
	t.check((e["pos"] as Vector3).distance_to(home) > 6.0 and (e["to"] as Vector3).distance_to(home) < 4.0, "walking in from %.0f m to your side" % (e["pos"] as Vector3).distance_to(home))
	t.check(CampVisits.called_on(a, sid) == -1, "and no one else this winter")
	t.check(CampVisits.holds_off(a, rec) and BandRaids.cause(a, rec, 1, {"id": 1}) == "", "a camp that asks doesn't steal")
	var out := {}
	Settlements.step(a, 2.0)
	t.check(a.entities.get_entity(int(e["id"])) == e and not out.has(sid), "they aren't called in with the others")
	a.clock.hours = float(e["t1"]) + 0.01
	said.clear()
	CampVisits.step(a)
	t.check((e["pos"] as Vector3) == (e["to"] as Vector3) and said.size() == 1 and said[0].contains("spare some food"), "there they ask for food (%s)" % [said])
	t.check(Settlements.interact(a, 1, int(e["id"]), e).get("action", "") == "open_trade", "E opens the window to give")
	t._clear_inv()
	Inventory.add(a.inventory(1), _food(30))
	var addr := ""
	for x in Inventory.addresses(a.inventory(1)):
		var st = Inventory.get_slot(a.inventory(1), x)
		if addr == "" and st != null and st["item"] == "fish_dried":
			addr = str(x)
	var key := Storage.selection_key(Inventory.get_slot(a.inventory(1), addr))
	var n := int(Inventory.get_slot(a.inventory(1), addr)["count"])
	var gw := Settlements.goodwill(rec, 1)
	var res := a.request_trade(1, int(e["id"]), [[addr, n, key]], [])
	t.check(res.get("ok", false) and (e["visit"] as Dictionary).has("leaving"), "given enough, they thank you and go (%s)" % [res])
	t.check(Settlements.goodwill(rec, 1) >= gw + float(CampVisits.cfg()["fed_h"]) and Settlements.held_h(rec, "food") > 0.0, "it is remembered, and is in their stores")
	t.check(not a.request_camp(1, "send_away", int(e["id"])).get("ok", false), "too late to send them away")
	a.clock.hours = float(e["t1"]) + 0.01
	CampVisits.step(a)
	t.check(a.entities.get_entity(int(e["id"])).is_empty() and CampVisits.holds_off(a, rec), "home again, and fed this winter")
	# Sent away, and left waiting.
	for how in ["sent", "waited"]:
		rec["visit_sn"] = -1
		e = CampVisits.send(a, sid, 1)
		if e.is_empty():
			t.check(false, "another visitor sets out (%s)" % how)
			return
		a.clock.hours = float(e["t1"]) + 0.01
		CampVisits.step(a)
		gw = Settlements.goodwill(rec, 1)
		if how == "sent":
			a.request_camp(1, "send_away", int(e["id"]))
		else:
			a.clock.hours += float(CampVisits.cfg()["wait_h"]) + 0.1
			CampVisits.step(a)
		t.check((e["visit"] as Dictionary).has("leaving") and absf(gw - float(CampVisits.cfg()["sent_h"]) - Settlements.goodwill(rec, 1)) < 0.01, "%s, they think a little less of you" % how)
		a.entities.remove(int(e["id"]))
	var had: Variant = a.players.get(2)
	a.players[2] = {"pos": e["pos"]}
	gw = Settlements.goodwill(rec, 1)
	var hers := Settlements.goodwill(rec, 2)
	e["visit"].erase("leaving")
	CampVisits._turned_down(a, e, "", 2)
	var cost := float(CampVisits.cfg()["sent_h"])
	t.check(is_equal_approx(hers - Settlements.goodwill(rec, 2), cost) and gw - Settlements.goodwill(rec, 1) < cost * 0.5, "whoever sends a visitor away answers for it, not the one they came for")
	e["visit"].erase("leaving")
	e["visit"]["pid"] = 77
	gw = Settlements.goodwill(rec, 1)
	CampVisits._turned_down(a, e, "")
	t.check((e["visit"] as Dictionary).has("leaving") and is_equal_approx(gw, Settlements.goodwill(rec, 1)) and not (rec["goodwill"] as Dictionary).has("77"),
		"a visitor whose host has left the game goes home without blaming anyone")
	t.check(LoadReset.keys().has("camp_visit_acc"), "a loaded game doesn't wait on the last one's visits")
	(rec["goodwill"] as Dictionary).erase("2")
	if had == null:
		a.players.erase(2)
	else:
		a.players[2] = had


## Open level ground near the camp for a home: somewhere a visitor can walk in.
static func _home(a: GameAuthority, s: Dictionary) -> Variant:
	for d in [150.0, 170.0, 190.0, 210.0, 240.0]:
		for k in 16:
			var x := (s["pos"] as Vector3).x + cos(k * TAU / 16.0) * float(d)
			var z := (s["pos"] as Vector3).z + sin(k * TAU / 16.0) * float(d)
			if not a.world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
				continue
			var g: Variant = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, 200.0))
			if g != null and not CampVisits._way_in(a, g, s["pos"]).is_empty():
				return g
	return null


static func _coop(t) -> void:
	t.check(ReplicaAuthority.FORWARDED.has("request_camp"), "a co-op player's answer goes to the host")
