extends RefCounted
## Smoke checks that the F6 debug menu fits the screen (Block's screenshot,
## 2026-12-28: the Player page ran off both sides of a 2576 x 1080 screen).
## Its rows of buttons wrap, its pages scroll, and it never opens bigger than
## the screen, whatever the screen size. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Debug menu: fits the screen")
	GameData.ensure_loaded()
	var a := ReplicaAuthority.new()
	a.ui_pid = 1
	a.players[1] = {"pos": Vector3.ZERO}
	var clock := GameClock.new()
	for sz in [Vector2i(2576, 1080), Vector2i(1280, 720), Vector2i(800, 600), Vector2i(640, 480)]:
		var vp := SubViewport.new()
		vp.size = sz
		t.root.add_child(vp)
		var menu := DebugMenu.new()
		vp.add_child(menu)
		menu.setup(a, clock)
		menu.open()
		var vs := Vector2(sz)
		t.check(menu.size.x <= vs.x and menu.size.y <= vs.y,
			"debug menu at %s: opens no bigger than the screen (%s)" % [str(sz), str(menu.size)])
		t.check(menu.position.x >= 0.0 and menu.position.y >= 0.0 and menu.position.x + menu.size.x <= vs.x,
			"debug menu at %s: opens fully on the screen (%s)" % [str(sz), str(menu.position)])
		var wide := 0
		for l in menu._wide:
			if l.custom_minimum_size.x > vs.x:
				wide += 1
		t.check(wide == 0, "debug menu at %s: its notes are never wider than the screen" % str(sz))
		menu.close()
		vp.queue_free()
	# Every row of buttons wraps: none is a plain HBoxContainer that grows with its buttons.
	var vp2 := SubViewport.new()
	t.root.add_child(vp2)
	var m := DebugMenu.new()
	vp2.add_child(m)
	m.setup(a, clock)
	var plain := 0
	var todo: Array[Node] = [m._tabs]
	while not todo.is_empty():
		var n: Node = todo.pop_front()
		if n is HBoxContainer and n.get_parent() is VBoxContainer and (n.get_parent() as Node).get_parent() == m._tabs:
			plain += 1
		todo.append_array(n.get_children())
	t.check(plain == 0, "debug menu: its rows of buttons wrap (%d plain rows left on the pages)" % plain)
	vp2.queue_free()
	a.free()
	clock.free()
