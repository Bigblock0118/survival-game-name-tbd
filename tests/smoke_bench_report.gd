extends RefCounted
## Smoke checks for the F10 report's additions (Block, 2026-12-22: questions
## 1850, 1911, 1920 and 1921): the slowest frames kept whole, the tick's
## parts nested under their part, the animals line split, the shadow cost
## line, and the build's commit read from the clone. The whole report is
## checked by the boot test, which runs F10. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- F10 report: slowest frames, animals in parts, shadow cost, build")
	# Slowest frames: kept whole, slowest first, only the SLOWEST of them.
	FrameTimes.start()
	var lengths := [5, 40, 12, 3, 80, 7, 60, 20, 1, 33]
	for i in lengths.size():
		var d: Dictionary = Engine.get_meta(FrameTimes.META)
		var cur: Dictionary = d["cur"]
		cur["= a span"] = int(lengths[i]) * 1000
		cur["= another span"] = 500
		cur["a part"] = i * 100
		FrameTimes.next_frame()
	var got := FrameTimes.stop()
	var slow: Array = got["slowest"]
	var ms: Array = []
	for f in slow:
		ms.append(snappedf(float(f["ms"]), 0.1))
	t.check(slow.size() == FrameTimes.SLOWEST and ms == [80.5, 60.5, 40.5, 33.5, 20.5],
		"F10 keeps the five slowest frames, slowest first, timed by their spans (%s)" % str(ms))
	var first_parts: Array = slow[0]["parts"]
	var has_part := false
	for p in first_parts:
		if String(p[0]) == "a part" and is_equal_approx(float(p[1]), 0.4):
			has_part = true
	t.check(int(slow[0]["frame"]) == 4 and has_part and first_parts.size() == 3,
		"a slow frame keeps every part's time in it (frame %d, %s)" % [int(slow[0]["frame"]), str(first_parts)])
	t.check(not FrameTimes.recording(), "the slow frames end with the recording")
	# The tick's parts nest: "tick: animals: near steps" under "tick: animals".
	t.check(Benchmark._tick_parent(Animals.FT_NEAR) == "tick: animals" and Benchmark._tick_parent("tick: animals") == ""
		and Benchmark._tick_parent(Animals.FT_HERDS) == "tick: animals" and Benchmark._tick_parent("player") == "",
		"the animals line's parts belong under it in the report")
	var tree := Benchmark._part_tree([["player", 2.0], ["game tick (GameAuthority.tick)", 5.0], [Animals.FT_NEAR, 1.0],
		["tick: animals", 3.0], ["= every node's _process", 9.0], ["tick: new land (regions, entities joining)", 2.0]])
	t.check(tree.size() == 5 and tree[2] == [1, "animals", 3.0] and tree[3] == [2, "near steps (every frame)", 1.0] and tree[4][0] == 1,
		"a slow frame's parts are listed as a tree, the animals' parts under animals (%s)" % str(tree))
	# The animals line in parts, recorded while F10 records (question 1920).
	FrameTimes.start()
	Animals.step_all(t.authority, 0.016)
	FrameTimes.next_frame()
	var parts: Array = FrameTimes.stop()["parts"]
	var keys: Array = []
	for p in parts:
		keys.append(String(p[0]))
	t.check(keys.has(Animals.FT_TRACK), "stepping the animals marks its parts for F10 (%s)" % str(keys))
	_people_lines(t)
	# The shadow cost line: as set minus shadows off.
	var on := {"frame_ms": 30.0, "render_gpu_ms": 20.0, "draw_calls": 2000, "primitives": 6000000,
		"parts": {"parts": [[Benchmark.SPAN_DRAW, 9.0, 12.0]]}}
	var off := {"frame_ms": 22.0, "render_gpu_ms": 13.0, "draw_calls": 1300, "primitives": 3500000,
		"parts": {"parts": [[Benchmark.SPAN_DRAW, 6.5, 9.0]]}}
	var line := Benchmark.shadow_cost_line(on, off)
	t.check(line.contains("frame 8.00 ms") and line.contains("drawing 2.50 ms") and line.contains("GPU 7.00 ms")
		and line.contains("700 draw calls") and line.contains("2.50 M triangles"), "F10 prints what shadows cost (%s)" % line)
	t.check(Benchmark.shadow_cost_line(on, {}).contains("shadows are off"), "with shadows off there is no shadow cost to print")
	t.check(Benchmark.shadow_pass_line({"shadow_calls": 512.0, "shadow_prims": 2400000.0}).contains("512 draw calls   2.40 M triangles"),
		"F10 prints the shadow pass's own draws and triangles")
	# The build's commit, read from a clone's files without running git.
	var dir := "user://smoke_build_info"
	DirAccess.make_dir_recursive_absolute(dir + "/.git/refs/heads")
	var abs := ProjectSettings.globalize_path(dir)
	_write(dir + "/.git/HEAD", "ref: refs/heads/main\n")
	_write(dir + "/.git/refs/heads/main", "0123456789abcdef0123456789abcdef01234567\n")
	t.check(BuildInfo._ref_sha(BuildInfo._git_dir(abs), "refs/heads/main").begins_with("0123456789"), "the build's commit is read from the branch's ref file")
	DirAccess.remove_absolute(dir + "/.git/refs/heads/main")
	_write(dir + "/.git/packed-refs", "# pack-refs with: peeled\nfedcba9876543210fedcba9876543210fedcba98 refs/heads/main\n")
	t.check(BuildInfo._ref_sha(BuildInfo._git_dir(abs), "refs/heads/main").begins_with("fedcba9876"), "or from packed-refs once git has packed it")
	t.check(BuildInfo._git_dir(abs + "/nothing_here") == "", "no clone, no commit")
	# Exported builds stamp their commit into scripts/update/build_commit.txt (question 2092).
	_write(dir + "/build_commit_valid.txt", "0123456789abcdef0123456789abcdef01234567\n")
	_write(dir + "/build_commit_raw.txt", "$Format:%H$\n")
	t.check(BuildInfo.stamped_commit(dir + "/build_commit_valid.txt") == "0123456789",
		"exported build commit is read from build_commit.txt")
	t.check(BuildInfo.stamped_commit(dir + "/build_commit_raw.txt") == "",
		"unexpanded $Format:%H$ placeholder is ignored")
	t.check(BuildInfo.stamped_commit(dir + "/missing_commit.txt") == "",
		"missing build_commit.txt gives empty commit")
	t.check(BuildInfo.line_for("", "0123456789") == "Build: commit 0123456789 (exported)",
		"F10 build line uses stamped commit when not in a git clone")
	t.check(BuildInfo.line_for("", "").contains("no commit is known"),
		"F10 build line still notes when neither clone nor stamped commit exists")
	print("build line here: ", BuildInfo.line())
	t.check(BuildInfo.line().begins_with("Build: "), "F10 always prints a build line")


## Camp people and fighters have their own F10 line: the settlements' one was
## never printed (no line to sit under) and both counted in the curing one.
static func _people_lines(t) -> void:
	t.check(Benchmark._tick_parent(Settlements.FT_STEP) == "tick: people"
		and Benchmark._tick_parent(Fighters.FT_STEP) == "tick: people", "camp people and fighters sit under one F10 line")
	var was: bool = t.authority.people
	t.authority.people = true
	FrameTimes.start()
	t.authority.tick(0.016)
	FrameTimes.next_frame()
	var keys: Array = []
	for p: Array in FrameTimes.stop()["parts"]:
		keys.append(String(p[0]))
	t.authority.people = was
	t.check(keys.has("tick: people"), "a tick marks the people's line for F10 (%s)" % str(keys))
	var unseen: Array = []
	for k: String in keys:
		var parent := Benchmark._tick_parent(k)
		if parent != "" and not keys.has(parent):
			unseen.append(k)
	t.check(unseen.is_empty(), "every F10 tick part has its line to sit under, or it is never printed (%s)" % str(unseen))


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
