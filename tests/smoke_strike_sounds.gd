extends RefCounted
## Every axe stroke on wood is heard (Block, 2026-12-29: "chopping timber needs
## to make actually noises when it strikes"): the standing tree, the felled log
## cut into raw timber (it was silent) and raw timber split on the ground (so
## was that). The results are the ones the firewood, bucking and felling code
## answers with.


static func run(t) -> void:
	print("-- strike sounds")
	var cam := Camera3D.new()
	var fb := ActionFeedback.new()
	t.get_root().add_child(cam)
	cam.add_child(fb)
	fb.setup(cam)
	fb.set_tool("stone_hand_axe")
	for action in ["chop", "buck", "split", "kindle"]:
		t.check(_heard(fb, {"ok": true, "action": action, "progress": 0.5}) == ["chop"], "a stroke (%s) sounds the axe in wood" % action)
	for pair in [["chop", "crash"], ["buck", "thud"], ["split", "wood_snap"]]:
		t.check(_heard(fb, {"ok": true, "action": pair[0], "completed": true}) == ["chop", pair[1]], "the stroke that finishes (%s) adds its own sound" % pair[0])
	# The sound comes with the blow, not the click.
	var before: int = fb._next_player
	fb.on_swing({"ok": true, "action": "buck"}, {"position": Vector3.ZERO}, 1.0)
	t.check(fb._next_player == before, "nothing sounds as the swing starts")
	for i in 30:
		fb._process(0.05)
	t.check(fb._next_player != before, "the log is heard when the axe arrives")
	cam.free()


## The names of the recordings `res` plays, in order.
static func _heard(fb: ActionFeedback, res: Dictionary) -> Array:
	var from: int = fb._next_player
	for p in fb._players:
		p.stream = null
	fb.effects(res, {"position": Vector3.ZERO, "normal": Vector3i.UP})
	var out := []
	for i in fb._players.size():
		var s: AudioStream = fb._players[(from + i) % fb._players.size()].stream
		if s != null:
			out.append(s.resource_path.get_file().get_basename().rstrip("_123"))
	return out
