extends RefCounted
## Smoke checks for throwing seen (ThrowWindup, ThrownViews; Block,
## 2026-12-28). Run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- Throwing, seen")
	var a: GameAuthority = t.authority
	var mo := GameData.motions()
	var tw := ActionMotions.throw_windup()
	t.check(float(tw["hold"]) < float(tw["release"]) and ActionMotions.fp_override("throw").size() >= 3
		and ActionMotions.has_motion("throw") and ActionMotions.is_baked("throw"),
		"the throw waits drawn back, lets go later, and keeps the pack's third person under its own first person")
	# First person: the grip goes back and up, then forward past where it rests.
	var drawn: Array = ActionMotions.fp_sample("throw", float(tw["hold"]))
	var after: Array = ActionMotions.fp_sample("throw", 0.7)
	t.check((drawn[0] as Vector3).y > 0.15 and (drawn[0] as Vector3).z > 0.05 and (after[0] as Vector3).z < -0.15
		and (ActionMotions.fp_sample("throw", 0.0)[0] as Vector3).length() < 0.001,
		"in your own view the arm draws back and up, then comes through forward")
	t.check(ActionMotions.fp_arms("throw", float(tw["hold"])).has("hand_l"), "the free hand comes off the shaft to point the way")
	var errors: Array[String] = []
	ActionMotions.validate(mo, errors)
	t.check(errors.is_empty(), "motions.json still validates (%s)" % str(errors))

	# The raise: allowed with a spear in hand, seen by others, changes nothing.
	t._clear_inv()
	t._hold("stone_tipped_spear")
	var before := str(a.inventory(1))
	var up := a.request_throw_ready(1, true)
	var down := a.request_throw_ready(1, false)
	t.check(up.get("ok", false) and str(up.get("action", "")) == "throw_ready" and bool(up["on"]) and down.get("ok", false) and str(a.inventory(1)) == before,
		"drawing back and lowering again changes nothing")
	t._clear_inv()
	t.check(not a.request_throw_ready(1, true).get("ok", false), "an empty hand has nothing to draw back")
	t.check(ReplicaAuthority.FORWARDED.has("request_throw_ready") and NetSession.ACTIONS.has("request_throw_ready")
		and NetSession.ACTIONS.has("request_throw"), "co-op players see the arm go back and the throw")

	# The throw says what flies and where, for the view.
	t._clear_inv()
	t._hold("stone_tipped_spear")
	t.tick(5000)
	var res: Dictionary = Hunting.throw(a, 1, Vector3(0, 0.3, -1).normalized(), 0.0)
	t.check(res.get("ok", false) and str(res.get("thrown", "")) == "stone_tipped_spear" and res.has("fly_end") and res.has("land"),
		"a throw's result names the spear and where it flew")
	# The flight: from the hand, up a shallow arc, to the end, then down.
	var f := {"from": Vector3(0, 2, 0), "to": Vector3(0, 2, -12), "down": Vector3(0, 0, -12), "s": 0.5, "rise": 0.4, "fall_s": 0.6}
	t.check(ThrownViews.at(f, 0.0).is_equal_approx(f["from"]) and ThrownViews.at(f, 0.25).y > 2.3
		and ThrownViews.at(f, 0.5).distance_to(f["to"]) < 0.01 and ThrownViews.at(f, 1.1).distance_to(f["down"]) < 0.01,
		"the drawn flight leaves the hand, arcs to where it flew and drops to the ground")
