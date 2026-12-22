extends RefCounted
## Smoke checks for the loading screen (asked for by Kyle, 2026-12-22):
## LoadProgress' share and stages, the words and tips on LoadingScreen, and
## how it is opened, taken over and let go. Run from smoke_test.gd with `t` =
## the smoke test.


static func run(t) -> void:
	print("-- loading screen")
	_progress(t)
	_words(t)
	_screen(t)


static func _progress(t) -> void:
	var seen: Array = []
	LoadProgress.at(0.5)   # no load running: nothing to do
	t.check(not LoadProgress.active() and seen.is_empty(), "with no load running, reporting progress does nothing")
	LoadProgress.begin([["a", 1.0], ["b", 3.0]], func(id: String, f: float): seen.append([id, f]))
	LoadProgress.stage("a")
	LoadProgress.stage("nowhere")
	t.check(seen == [["a", 0.0]], "a stage draws at once, and one the load doesn't list is passed over")
	LoadProgress.at(0.5)
	t.check(seen.size() == 1, "progress between frames costs no drawing")
	LoadProgress.stage("b")
	t.check(seen.size() == 2 and is_equal_approx(seen[1][1], 0.25), "a stage starts where the weights before it end")
	LoadProgress.split(1, 2)
	OS.delay_usec(LoadProgress.EVERY_US + 2000)
	LoadProgress.at(0.5)
	t.check(is_equal_approx(seen[-1][1], 0.25 + 0.75 * 0.75), "the second of two jobs counts from the middle of its stage")
	LoadProgress.split(0, 2)
	OS.delay_usec(LoadProgress.EVERY_US + 2000)
	LoadProgress.at(0.0)
	t.check(is_equal_approx(seen[-1][1], 0.25 + 0.75 * 0.75), "the bar never goes back")
	var n := seen.size()
	var gid := WorkerThreadPool.add_group_task(func(_i: int): OS.delay_usec(40000), 4, 2, true, "load_progress_test")
	LoadProgress.wait_group(gid, 4)
	t.check(seen.size() > n, "frames are drawn while the worker threads are waited for")
	LoadProgress.end()
	t.check(not LoadProgress.active(), "a finished load draws nothing more")


static func _words(t) -> void:
	var known := true
	for id in LoadingScreen.START + LoadingScreen.RELOAD:
		known = known and LoadingScreen.STAGES.has(id)
	t.check(known and LoadingScreen.stages(["save"]) == [["save", LoadingScreen.STAGES["save"][1]]], "every stage of a load has words and a weight")
	var a := LoadingScreen.tip_at(0, 1.0)
	var b := LoadingScreen.tip_at(LoadingScreen.TIPS.size() - 1, LoadingScreen.TIP_S + 1.0)
	t.check(a[0] == LoadingScreen.TIPS[0] and is_equal_approx(a[1], 1.0) and b[0] == LoadingScreen.TIPS[0],
		"a tip stays %d s, then the next one comes, round to the first" % int(LoadingScreen.TIP_S))
	t.check(float(LoadingScreen.tip_at(0, LoadingScreen.TIP_S - 0.01)[1]) < 0.1, "tips fade into each other")
	t.check(StartMenu.loading_words({"join": {}})[0] == "Joining a co-op game" and StartMenu.loading_words({"world": "no_such_world"}) == ["", ""],
		"the screen says when a co-op game is joined, and copes with an unknown world")


static func _screen(t) -> void:
	var root: Window = t.root
	var was_3d := root.disable_3d
	var s := LoadingScreen.open(root, "Birchwater", "early spring")
	t.check(LoadingScreen.take(root) == s and s.title == "Birchwater", "the game takes over the screen the start screen opened")
	s.follow(LoadingScreen.START)
	t.check(root.disable_3d and LoadProgress.active(), "while loading, the half-made world isn't drawn")
	LoadProgress.stage("around")
	t.check(s.frames_drawn > 0 and s.share > 0.0 and s.stage_text() == LoadingScreen.STAGES["around"][0],
		"the screen follows the load: its stage's words and share")
	s.wait_for("Looking for the host")
	t.check(not LoadProgress.active() and s.share < 0.0 and s.can_cancel and s.stage_text() == "Looking for the host", "waiting for a host shows no percentage and can be given up")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	var gave_up := [0]
	s.cancelled.connect(func(): gave_up[0] += 1)
	s._input(esc)
	s._input(esc)
	t.check(gave_up[0] == 1, "Esc gives up waiting, once")
	s.finish()
	t.check(root.disable_3d == false, "the world is drawn again when the load is done")
	for i in LoadingScreen.SETTLE_FRAMES + 30:
		s._process(0.05)
	t.check(s.is_queued_for_deletion(), "the screen fades out and goes")
	s.name = "Gone"
	var s2 := LoadingScreen.open(root)
	s2.follow(["save"])
	s2.drop()
	t.check(LoadingScreen.take(root) != s2 and not LoadProgress.active() and not root.disable_3d, "a load given up leaves nothing behind")
	root.get_node(LoadingScreen.NODE).free()
	s.free()
	s2.free()
	root.disable_3d = was_3d
