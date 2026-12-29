extends RefCounted
## A blow lands when the tool does (HitFeel, data/motions.json "impact_feel";
## Block, 2026-12-28): nothing sounds or flies at the click, only a solid
## contact stops the tool and dips the view, and a co-op host's answer and
## another player's blow wait the same way.


static func run(t) -> void:
	print("-- hit feel")
	var hit := {"ok": true, "action": "chop"}
	t.check(HitFeel.solid(hit) and HitFeel.solid({"ok": true, "action": "thrust", "hit": true})
		and HitFeel.solid({"ok": true, "action": "forge", "move": "draw"}), "an axe in a tree, a spear in an animal and a hammer that moves metal stop the tool")
	t.check(not HitFeel.solid({"ok": false, "action": "chop"}) and not HitFeel.solid({"ok": true, "action": "thrust", "missed": true})
		and not HitFeel.solid({"ok": true, "action": "strike", "hit": false}) and not HitFeel.solid({"ok": true, "action": "scoop"}),
		"a miss or a scoop never does")
	t.check(not HitFeel.waits({"ok": true, "action": "craft"}) and not HitFeel.waits({"ok": true, "stop": true}) and HitFeel.waits(hit),
		"a hand move on a piece and a stopped hold answer at once; a swing waits")
	t.check(HitFeel.spring(0.0) == 0.0 and HitFeel.spring(HitFeel.KICK_S) == 0.0 and absf(HitFeel.spring(0.035) - 1.0) < 0.05,
		"the view dips quickly and is still again")
	# A snapping motion is fastest into its impact.
	var at := ActionMotions.impact("strike")
	var y := func(u: float) -> float: return (ActionMotions.fp_sample("strike", u)[1] as Vector3).x
	t.check(absf(y.call(at) - y.call(at - 0.02)) > 2.0 * absf(y.call(at - 0.09) - y.call(at - 0.11)), "a strike speeds up into the blow")

	var cam := Camera3D.new()
	var fb := ActionFeedback.new()
	t.get_root().add_child(cam)
	cam.add_child(fb)
	fb.setup(cam)
	fb.set_tool("hafted_stone_axe")
	var kicks: Array[Vector2] = []
	fb.kicked.connect(func(k: Vector2): kicks.append(k))
	var target := {"position": Vector3.ZERO, "normal": Vector3i.UP}
	var len := ActionMotions.duration("chop", 1.0)
	var impact := ActionMotions.impact("chop")
	fb.on_swing(hit, target, 1.0)
	t.check(fb._next_particles == 0 and kicks.is_empty(), "no chips and no kick at the click")
	fb._process(len * impact * 0.5)
	t.check(fb._next_particles == 0, "nor on the way down")
	fb._process(len * impact * 0.55)
	t.check(fb._next_particles == 1 and is_equal_approx(fb.motion_t(), impact), "the chips fly as the axe arrives")
	fb._process(0.02)
	t.check(is_equal_approx(fb.motion_t(), impact) and not kicks.is_empty() and kicks[-1].x < 0.0, "the axe stops on the wood and the view dips")
	for i in 30:
		fb._process(0.05)
	t.check(fb.current_motion() == "" and kicks[-1] == Vector2.ZERO, "then both come back to rest")
	# A second swing before the first has landed brings the first blow with it.
	fb.on_swing(hit, target, 1.0)
	fb.on_swing(hit, target, 1.0)
	t.check(fb._next_particles == 2, "a blow is never lost to the next swing")
	for i in 30:
		fb._process(0.05)
	kicks.clear()
	fb.on_swing({"ok": false, "reason": "no"}, target, 1.0)
	for i in 30:
		fb._process(0.05)
	t.check(kicks.is_empty(), "a miss never dips the view")
	# A co-op client: the host's answer joins the swing already in the air.
	var before: int = fb._next_particles
	fb.on_swing({"ok": true, "pending": true}, target, 1.0)
	fb.answer(hit, target)
	t.check(fb._next_particles == before, "a host's early answer waits for the tool")
	for i in 30:
		fb._process(0.05)
	t.check(fb._next_particles == (before + 1) % fb._particles.size(), "and lands with it")
	before = fb._next_particles
	fb.on_swing({"ok": true, "pending": true}, target, 1.0)
	for i in 30:
		fb._process(0.05)
	fb.answer(hit, target)
	t.check(fb._next_particles == (before + 1) % fb._particles.size(), "a late answer plays at once")
	# Another player's blow, timed to their body.
	before = fb._next_particles
	fb.later(0.3, hit, target)
	fb._process(0.2)
	t.check(fb._next_particles == before, "another player's chips wait for their swing")
	fb._process(0.2)
	t.check(fb._next_particles == (before + 1) % fb._particles.size(), "and fly when it gets there")
	cam.free()
