extends SceneTree
## Throwaway (all-PRs test build only): load a copy of a save, press F6's "nearest sea shore", and log
## every frame's time to a file so a stall shows where it began. Usage:
##   godot --headless --path game -s freeze_pc.gd -- --save=C:/path/autosave.sav --out=C:/path/out.log [--jump=to_sea]
var _out: FileAccess
var _beat := 0
var _tag := "boot"
var _stop := false

func _log(s: String) -> void:
	print(s)
	if _out != null:
		_out.store_line(s)
		_out.flush()

func _watch() -> void:
	var last := -1
	var still := 0
	while not _stop:
		OS.delay_msec(5000)
		if _beat == last:
			still += 5
			var f := FileAccess.open(_stall_path, FileAccess.WRITE)
			if f != null:
				f.store_line("STALLED %d s in '%s' (beat %d)" % [still, _tag, _beat])
				f.close()
		else:
			still = 0
		last = _beat

var _stall_path := ""

func _initialize() -> void:
	_run()

func _frames(main: Node, n: int, tag: String) -> void:
	_tag = tag
	for i in n:
		var t2 := Time.get_ticks_msec()
		await process_frame
		_beat += 1
		var dt := Time.get_ticks_msec() - t2
		if dt > 1000 or i % 100 == 0:
			_log("  %s frame %d ms %d pos %s" % [tag, i, dt, str(main.player.position)])

func _run() -> void:
	var save := ""
	var out := ""
	var jump := "to_sea"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="): save = a.substr(7)
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--jump="): jump = a.substr(7)
	_out = FileAccess.open(out, FileAccess.WRITE)
	_stall_path = out + ".stall"
	var th := Thread.new()
	th.start(_watch)
	SaveSlots.set_launch({"seed": 1214010048})
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var guard := 0
	while not main._ready_done and guard < 3000:
		await process_frame
		_beat += 1
		guard += 1
	var cc = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.queue_free()
	main.get_tree().paused = false
	main.authority.player_died.connect(func(_p, c, at): _log("DIED %s at %s" % [c, str(at)]))
	_log("booted %s" % str(main._ready_done))
	_tag = "load_save"
	var err: String = main._load_save(save)
	_log("load_save: '%s' hours %f pos %s edited %d" % [err, main.clock.hours, str(main.player.position), main.world.edit_count])
	await _frames(main, 120, "after_load")
	_tag = "jump_call " + jump
	_log("ACTION " + jump)
	var t := Time.get_ticks_msec()
	main._debug_action(jump)
	_log("  returned ms %d pos %s" % [Time.get_ticks_msec() - t, str(main.player.position)])
	await _frames(main, 900, "after_jump")
	_log("DONE no hang")
	_stop = true
	th.wait_to_finish()
	quit(0)
