extends RefCounted
## Jobs as other players see them (WorkPose) and the lean of head and back
## toward where someone looks (LookPitch); Block's animation notes,
## 2026-12-28.


static func _hips(rp: RemotePlayers) -> Node3D:
	return (rp._shown[7]["node"] as Node3D).get_node("PlayerModel/hips")


static func _frames(rp: RemotePlayers, seconds: float) -> void:
	for i in int(seconds * 30.0):
		rp._process(1.0 / 30.0)


## The body fits the height of the work: the hand meets it, the feet stay down.
static func _fits(t) -> void:
	var poses: Dictionary = GameData.motions()["work_poses"]
	var bad := []
	for p: Array in [["knap", "knap"], ["hammer", "hammer"], ["mortar", "pound"], ["quern", "rub"], ["scrape", "scrape"], ["drill", "drill"], ["piece", "cut"]]:
		var job: Dictionary = poses[p[0]]
		var hips := []
		for height: float in [0.05, 0.35, 0.65, 1.0]:
			var fit := WorkFit.solve(job, p[1], height)
			var rig := Node3D.new()
			PlayerModel._joints(rig, false, 1.0)
			ActionMotions.pose(rig, p[1], ActionMotions.impact(p[1]), fit["base"], {}, 1.0, WorkFit.LEGS, fit["add"])
			WorkFit.plant(rig)
			var off := WorkFit.hand_y(rig) - (height + float(job["over"]))
			hips.append((rig.get_node("hips") as Node3D).position.y)
			# On the ground a hand may stop a little short of it, never above the knee.
			if off < -0.05 or off > (0.2 if height < 0.1 else 0.05):
				bad.append([p[0], height, snappedf(off, 0.01)])
			rig.free()
		if not (hips[0] < 0.6 and hips[0] < hips[3] and hips[3] > 0.8):
			bad.append([p[0], "hips", hips])
	t.check(bad.is_empty(), "every job's body goes down to the height of its piece %s" % str(bad))


static func run(t) -> void:
	print("-- work poses")
	var a := GameAuthority.new()
	a.entities = EntityManager.new()
	a.clock = GameClock.new()
	var pieces := [["axe_head", "stone", "knap"], ["scrape_hare", "ground", "scrape"], ["forge_copper_bar", "stone_anvil", "hammer"],
		["forge_copper_bar", "stone", "hammer"], ["stone_block_granite", "stone", "hammer"]]
	var wrong := []
	for p: Array in pieces:
		var got := WorkPose.of_piece({"type": "workpiece", "recipe": p[0], "surface": p[1], "stage": 0})
		if got != p[2]:
			wrong.append([p[0], p[1], got])
	var want := {
		a.entities.add({"type": "mortar", "pos": Vector3.ZERO, "stack": Quality.make_stack("mortar_stone"), "load": {}, "work": 0.0, "done": []}): "mortar",
		a.entities.add({"type": "pounding", "kind": Pounding.QUERN, "pos": Vector3.ZERO, "stack": {}, "heap": [], "work": {}}): "quern",
		a.entities.add({"type": "pounding", "kind": Pounding.STONE, "pos": Vector3.ZERO, "stack": {}, "heap": [], "work": {}}): "crush",
		a.entities.add({"type": "pounding", "kind": Pounding.FLOOR, "pos": Vector3.ZERO, "stack": {}, "heap": [], "work": {}}): "",
		-1: "",
	}
	for id: int in want:
		if WorkPose.of(a, id) != want[id]:
			wrong.append([want[id], WorkPose.of(a, id)])
	t.check(wrong.is_empty(), "each kind of work has its pose %s" % str(wrong))
	var poses: Dictionary = GameData.motions()["work_poses"]
	t.check(["knap", "scrape", "hammer", "mortar", "quern", "crush", "drill", "piece"].all(func(p: String) -> bool: return poses.has(p)),
		"and every pose is in motions.json")
	var knap := {"pose": "knap", "top": 0.1}
	var drill := {"pose": "drill", "top": 0.1}
	t.check(not WorkPose.tag({"ok": false}, knap).has(WorkPose.KEY)
		and not WorkPose.tag({"ok": true, "action": "tongs"}, drill).has(WorkPose.KEY)
		and WorkPose.tag({"ok": true, "action": "drill"}, drill)[WorkPose.KEY] == "drill",
		"a refused blow and tongs at a fire show no pose; drilling does")
	_fits(t)

	# The authority puts it on the result of a real swing.
	a.add_player(1, Vector3.ZERO)
	(a.players[1]["inv"]["hotbar"] as Array)[0] = Quality.make_stack("hammerstone")
	a.players[1]["inv"]["selected"] = 0
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var mortar := a.entities.add({"type": "mortar", "pos": Vector3(0, 0, 1), "stack": Quality.make_stack("mortar_stone"),
		"load": Quality.make_stack("acorns", 4), "work": 0.0, "done": []})
	var res := a.request_swing(1, {"kind": "entity", "id": mortar})
	t.check(res.get("ok", false) and str(res.get(WorkPose.KEY, "")) == "mortar" and float(res.get(WorkPose.TOP, 0.0)) > 0.1,
		"pounding at a mortar says so, and how high it is %s" % str(res))

	# Where they look travels with their position, and isn't saved.
	a.update_player_facing(1, 0.5, -0.8)
	t.check(is_equal_approx(LookPitch.of(a, 1), -0.8) and not (a.players[1] as Dictionary).has("pitch"),
		"the pitch is kept beside the player, not in what is saved")
	t.check(LookPitch.META in LoadReset.keys(), "and a load drops it")
	var moves: Dictionary = NetSync.new(null, a.entities, a, GameClock.new()).fast()[0]["moves"]
	var b := GameAuthority.new()
	b.add_player(1, Vector3.ZERO)
	NetSync.apply_fast({"moves": moves}, a.entities, b, null, 2)
	t.check(is_equal_approx(LookPitch.of(b, 1), -0.8), "the fast channel carries it to another game")
	var down := LookPitch.lean(-1.5)
	var up := LookPitch.lean(1.5)
	t.check(is_equal_approx((down["torso"] as Vector3).x + (down["neck"] as Vector3).x, 25.0)
		and is_equal_approx((up["torso"] as Vector3).x + (up["neck"] as Vector3).x, -25.0),
		"looking down leans forward, up leans back, 25 degrees at most")

	# On the other screen.
	a.add_player(7, Vector3.ZERO)
	(a.players[7]["inv"]["hotbar"] as Array)[0] = Quality.make_stack("hammerstone")
	a.players[7]["inv"]["selected"] = 0
	var rp := RemotePlayers.new()
	rp.setup(a)
	t.get_root().add_child(rp)
	rp._process(0.03)
	rp.act(7, "request_craft_strike", {"ok": true, "action": "strike", WorkPose.KEY: "knap", WorkPose.TOP: 0.05})
	_frames(rp, 1.8)
	var rig: Dictionary = rp._shown[7]["rig"]
	var low := _hips(rp).position.y
	t.check(rig["stance"] == "work" and low < 0.6, "a friend knapping on the ground goes right down %.2f" % low)
	rp.act(7, "request_craft_strike", {"ok": true, "action": "forge", WorkPose.KEY: "hammer", WorkPose.TOP: 0.7})
	t.check(str(rp._shown[7]["motion"]) == "hammer", "at the anvil they swing the hammer")
	_frames(rp, 1.8)
	t.check(rig["stance"] == "work" and _hips(rp).position.y > 0.8, "and stand to a high face %.2f" % _hips(rp).position.y)
	var quern := {"ok": true, "action": "crush", WorkPose.KEY: "quern", WorkPose.TOP: 0.2}
	rp.act(7, "request_swing", quern)
	_frames(rp, 0.6)
	var before: float = rp._shown[7]["motion_t"]
	rp.act(7, "request_swing", quern)
	t.check(float(rp._shown[7]["motion_t"]) >= before, "grinding goes on from stroke to stroke")
	var lowest := 1.0
	for i in 8:   # strokes keep coming past the motion's own length
		rp.act(7, "request_swing", quern)
		_frames(rp, 0.6)
		lowest = minf(lowest, float(rp._shown[7].get("motion_t", 0.0)) if str(rp._shown[7]["motion"]) == "rub" else 0.0)
	t.check(lowest >= ActionMotions.loop_of("rub").x - 0.001, "round its loop, never back to the start")
	_frames(rp, 3.0)
	t.check(str(rp._shown[7]["motion"]) == "", "and ends when the strokes stop")
	var torso := _hips(rp).get_node("torso") as Node3D
	var level := torso.rotation.x
	LookPitch.keep(a, 7, -1.0)
	_frames(rp, 1.0)
	t.check(rad_to_deg(torso.rotation.x - level) > 6.0, "a friend looking down leans forward")
	rp.free()
