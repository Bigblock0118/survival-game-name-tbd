extends RefCounted
## Smoke checks for co-op emotes (asked for by Block, 2026-12-18): the list
## and its motions, the authority's checks, the co-op forwarding, another
## player's body playing it with what they do under their name, and the
## wheel's pick. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op emotes")
	var a: GameAuthority = t.authority
	var ids := Emotes.ids()
	for want in ["wave", "beckon", "stop", "point", "yes", "no", "shrug", "cheer"]:
		t.check(ids.has(want), "there is a '%s' emote" % want)
	var errs: Array[String] = []
	Emotes.validate(GameData.motions(), errs)
	t.check(errs.is_empty(), "the emote list checks out (%s)" % str(errs))
	for id in ids:
		var m := Emotes.motion_of(id)
		t.check(ActionMotions.has_motion(m) and not ActionMotions.tp_sample(m, 0.45).is_empty() and Emotes.seconds(id) >= 1.0,
			"emote '%s' has a body motion that lasts %.1f s" % [id, Emotes.seconds(id)])
	var wave := ActionMotions.tp_sample("emote_wave", 0.3)
	t.check((wave.get("shoulder_r", Vector3.ZERO) as Vector3).z < -120.0, "a wave raises the right arm high")
	var shake := ActionMotions.tp_sample("emote_no", 0.17)
	var nod := ActionMotions.tp_sample("emote_yes", 0.2)
	t.check(absf((shake.get("neck", Vector3.ZERO) as Vector3).y) > 20.0 and absf((nod.get("neck", Vector3.ZERO) as Vector3).x) > 15.0,
		"no turns the head side to side, yes nods it")

	# The authority: known emotes only, awake, not flooding.
	var held := {"ms": 100000}
	var saved_ms: Callable = a.now_ms
	a.now_ms = func() -> int: return int(held["ms"])
	if a.has_meta(Emotes.META):
		a.remove_meta(Emotes.META)
	var r := a.request_emote(1, "wave")
	t.check(r.get("ok", false) and str(r.get("emote", "")) == "wave" and str(r.get("action", "")) == "emote",
		"request_emote accepts a wave")
	r = a.request_emote(1, "yes")
	t.check(not r.get("ok", true) and str(r.get("reason", "")) == "rate", "a second emote straight after is refused as too fast")
	held["ms"] = 100000 + int(Emotes.gap_s() * 1000.0) + 1
	t.check(a.request_emote(1, "yes").get("ok", false), "after %.1f s the next emote goes" % Emotes.gap_s())
	held["ms"] = 200000
	t.check(not a.request_emote(1, "moonwalk").get("ok", true), "an unknown emote is refused")
	var v: Dictionary = a.vitals(1)
	var was_asleep: bool = bool(v.get("asleep", false))
	v["asleep"] = true
	held["ms"] = 300000
	t.check(str(a.request_emote(1, "wave").get("reason", "")) == "asleep", "a sleeping player can't emote")
	v["asleep"] = was_asleep
	a.now_ms = saved_ms
	t.check(not a.players[1].has("last_emote") and not a.players[1].has(Emotes.META), "emotes keep nothing in the saved player")

	# Co-op: clients forward it, and the host shows it to the others.
	t.check(ReplicaAuthority.FORWARDED.has("request_emote") and ReplicaAuthority.args_ok("request_emote", ["wave"])
		and not ReplicaAuthority.args_ok("request_emote", [3]), "co-op clients forward request_emote (a string) to the host")
	t.check(NetSession.ACTIONS.has("request_emote"), "the host passes another player's emote on to everyone else")

	# Another player's body: the motion plays and "waves" shows under their name.
	var pos: Vector3 = a.players[1]["pos"]
	a.add_player(2, pos + Vector3(2, 0, 0))
	var view := RemotePlayers.new()
	view.setup(a)
	view._process(0.016)
	t.check(view._shown.has(2), "player 2 is drawn for player 1")
	if view._shown.has(2):
		var s: Dictionary = view._shown[2]
		view.act(2, "request_emote", {"ok": true, "action": "emote", "emote": "wave"})
		t.check(str(s.get("motion", "")) == "emote_wave" and absf(float(s["motion_len"]) - Emotes.seconds("wave")) < 0.01,
			"their body plays the wave for its own %.1f s" % Emotes.seconds("wave"))
		t.check(view.emote_text(2) == "waves", "\"waves\" shows under their name (%s)" % view.emote_text(2))
		view._process(0.5)
		var sh := (s["node"] as Node3D).get_node("PlayerModel/hips/torso/shoulder_r") as Node3D
		var lift := rad_to_deg(sh.quaternion.angle_to(Quaternion.from_euler(sh.get_meta("rest_rot"))))
		t.check(lift > 90.0, "half a second in, their right arm is up (%.0f degrees)" % lift)
		for i in 5:
			view._process(0.5)
		t.check(view.emote_text(2) == "" and str(s.get("motion", "")) == "", "when it ends the words go and the body is back to its stance")
		view.act(2, "request_emote", {"ok": false, "reason": "asleep"})
		t.check(str(s.get("motion", "")) == "" and view.emote_text(2) == "", "a refused emote plays nothing")
	for k in view._shown.keys():
		((view._shown[k] as Dictionary)["node"] as Node3D).free()
	view.free()
	a.players.erase(2)

	# The wheel: wedges clockwise from the top, the middle cancels.
	var n := ids.size()
	t.check(EmoteWheel.pick_at(Vector2(0, -100), n) == 0 and EmoteWheel.pick_at(Vector2(100, 0), n) == n / 4
		and EmoteWheel.pick_at(Vector2(0, 100), n) == n / 2 and EmoteWheel.pick_at(Vector2(-100, 0), n) == 3 * n / 4,
		"the wheel's wedges run clockwise from the top")
	t.check(EmoteWheel.pick_at(Vector2(10, 10), n) == -1, "pointing at the middle picks nothing")
	var wheel := EmoteWheel.new()
	var got := []
	wheel.picked.connect(func(id): got.append(id))
	wheel.open()
	wheel._sel = 2
	wheel.close()
	wheel.open()
	wheel._sel = 1
	wheel.close(true)
	wheel.open()
	wheel.close()
	t.check(got == [ids[2]], "letting go picks the emote pointed at; cancelling or the middle sends nothing (%s)" % str(got))
	wheel.free()
	_wheel_placement(t)
	t.check(HUD.HELP.contains("Emotes      hold B"), "F1 help says how to emote")
	t.check(FileAccess.get_file_as_string("res://data/guide.json").contains("\"id\": \"emotes\""),
		"the field guide has an Emotes page")


## The wheel opens round the middle of the view at any window size and UI
## scale (Block, 2026-12-21: on his 5160x2161 screen it was off the top right).
## It was added while the view was another size, then the view grew (the UI
## scale doing it, as `content_scale_factor` shrinks or grows the view the HUD
## is laid out in); it must still fill the view, so its middle is the view's.
static func _wheel_placement(t) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(800, 600)
	t.get_root().add_child(vp)
	var layer := CanvasLayer.new()
	vp.add_child(layer)
	var wheel := EmoteWheel.new()
	layer.add_child(wheel)
	# Views for 1600x900, 4K, 21:9 1440p and Block's 5160x2161 (2.0 UI scale),
	# at HUD sizes 0.75 to 1.5, plus a small window.
	var views: Array[Vector2] = [Vector2(1600, 900), Vector2(1920, 1080), Vector2(2560, 1080), Vector2(3440, 1440),
		Vector2(2580, 1080.5), Vector2(5160, 2161) / 1.5, Vector2(5160, 2161) / 2.0 / 0.75, Vector2(5160, 2161) / 2.0 / 1.5, Vector2(640, 480)]
	var ok := true
	var bad := ""
	for v in views:
		vp.size = Vector2i(v.round())
		var want := Vector2(vp.size)
		var mid := wheel.global_position + wheel.size * 0.5
		if not (wheel.size.is_equal_approx(want) and wheel.global_position.is_zero_approx()
				and mid.is_equal_approx(want * 0.5)):
			ok = false
			bad = "%s: wheel %s at %s" % [str(want), str(wheel.size), str(wheel.global_position)]
			break
	t.check(ok, "the emote wheel fills the view and opens round its middle at every window size and UI scale (%s)" % bad)
	vp.free()
