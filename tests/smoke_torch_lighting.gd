extends RefCounted
## Smoke checks for lighting a torch with a fire starter (asked for by Block,
## 2026-12-23; TorchLighting): a torch set in the ground is lit by holding LMB
## on it with a fire drill, bow drill or pyrite while carrying tinder. It takes
## the strokes that tinder would on a fire, uses one tinder, needs a striker
## for pyrite, and the target box says so. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Torch lighting with a fire starter")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved_pos: Vector3 = p["pos"]
	var at := Vector3(site.x + 0.5, a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 4.0), site.z + 0.5)
	p["pos"] = at + Vector3(1.2, 0, 0)
	t._clear_inv()

	# A torch pushed into the ground, unlit.
	var tid := a.entities.add({"type": Lights.PLACED, "pos": at, "stack": Quality.make_stack("bark_torch")}, true)
	var e: Dictionary = a.entities.get_entity(tid)
	var tgt := {"kind": "entity", "id": tid}
	t.check(not Lights.is_lit(a, e["stack"]), "a torch set in the ground starts unlit")

	# No tinder carried: refused, and says why.
	var r: Dictionary = t._swing("fire_drill", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("tinder"), "with no tinder the drill can't light it (%s)" % r.get("reason", ""))

	# With dry tinder: the strokes a fire with that tinder takes.
	a.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "retted", 2))
	var fake := {"tinder": {"material": "birch_bark", "condition": "retted"}}
	var need := Fires.strokes_needed(fake, "fire_drill", 50.0)
	var pl := TorchLighting.plan(a, 1, e, "fire_drill", 50.0)
	t.check(str(pl["why"]) == "" and int(pl["need"]) == need, "a fire drill needs the same %d strokes as on a fire (plan %d)" % [need, int(pl["need"])])
	t.check(a._swing_seconds_base(1, tgt, false) > 0.0, "holding the drill on the torch is a hold-LMB action")
	var box := LightHints.starter_act(_ctx(t, "fire_drill"), e)
	t.check(bool(box[2]) and str(box[1]).contains("%d strokes" % need), "the target box offers it: %s" % box[1])
	for i in need:
		r = t._swing("fire_drill", tgt)
		if i == need - 2:
			t.check(a.work_progress(1, tgt) > 0.5, "the hold ring fills as you drill (%.2f)" % a.work_progress(1, tgt))
	t.check(r.get("lit", false) and Lights.is_lit(a, e["stack"]), "%d strokes light the torch (%s)" % [need, r.get("reason", r.get("action", ""))])
	t.check(a.count_item(1, "tinder_bundle") == 1 and not e.has("drill"), "one tinder bundle is used, and the count resets")
	r = t._swing("fire_drill", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("already lit"), "a lit torch isn't drilled again")

	# Damp tinder takes more strokes; it never fails by chance.
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "fresh", 1))
	e["stack"] = Quality.make_stack("bark_torch")
	var damp := int(TorchLighting.plan(a, 1, e, "fire_drill", 50.0)["need"])
	t.check(damp > need, "fresh (damper) tinder needs more strokes (%d vs %d)" % [damp, need])
	t.check(int(TorchLighting.plan(a, 1, e, "bow_drill", 50.0)["need"]) < damp, "a bow drill needs fewer")

	# Pyrite needs a striker carried, like on a fire.
	t._clear_inv()
	t._hold("pyrite")   # first, so the tinder doesn't land in the slot it takes
	a.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "retted", 1))
	r = t._swing("pyrite", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("flint"), "pyrite with no striker is refused (%s)" % r.get("reason", ""))
	a.give_stack(1, Quality.make_stack("chert_flake"))
	pl = TorchLighting.plan(a, 1, e, "pyrite", 50.0)
	t.check(str(pl["why"]) == "" and bool(pl["spark"]), "with a chert flake carried, pyrite sparks can light it")
	for i in int(pl["need"]):
		r = t._swing("pyrite", tgt)
	t.check(r.get("lit", false) and Lights.is_lit(a, e["stack"]), "struck sparks light the torch")

	# A burned-down torch can't be lit.
	e["stack"] = Quality.make_stack("bark_torch")
	e["stack"]["burn_h"] = 0.0
	a.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "retted", 1))
	r = t._swing("fire_drill", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("burned down"), "a burned-down torch can't be lit (%s)" % r.get("reason", ""))

	# Another tool on an unlit torch: the box says what lights it.
	e["stack"] = Quality.make_stack("bark_torch")
	box = LightHints.starter_act(_ctx(t, ToolDefs.HAND), e)
	t.check(not bool(box[2]) and str(box[1]).contains("fire drill"), "empty-handed, the box names the fire starters (%s)" % box[1])

	a.entities.remove(tid)
	t._clear_inv()
	p["pos"] = saved_pos


static func _ctx(t, tool: String) -> HintCtx:
	var c := HintCtx.new()
	c.authority = t.authority
	c.entities = t.authority.entities
	c.world = t.authority.world
	c.clock = t.authority.clock
	c.pid = 1
	c.tool = tool
	c.tool_q = 50.0
	return c
