extends SceneTree
## A long trip, for measuring memory (a developer tool, not run in CI):
## boots the real game on Medium, jumps to a start, runs a long way in a
## straight line through land not made yet, prints the game's memory and what
## is loaded every 500 blocks, then saves and prints the save's size.
##
##   godot --headless --path . -s res://tests/long_trip.gd -- \
##       --from=300,-9000 --dist=8000 --speed=20 --north
##
## `--from=X,Z` is where it starts (the map's start without it), `--dist` how
## many blocks it runs (2000), `--speed` blocks a second (20, about three times
## a sprint), `--north` runs north instead of south. Each line starts "LONG".
## The first run with it was pull request 910's (docs/roadmap/far-world.md).
const LOG_EVERY_M := 500.0
const SETTLE_FRAMES := 600

var main: Node


func _init() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)
	_run()


func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return fallback


func _log(at: float) -> void:
	var w: VoxelWorld = main.world
	var line := "LONG %6d blocks  z %7d  static %5.0f MB  objects %7d  nodes %6d"
	line += "  chunks %6d  regions built %3d  entities %6d  origin %s"
	print(
		(
			line
			% [
				int(at),
				int(main.player.position.z),
				OS.get_static_memory_usage() / 1048576.0,
				int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				w.chunks.size(),
				w.gen.built_regions().size(),
				main.entities.entities.size(),
				str(WorldOrigin.at()),
			]
		)
	)


func _run() -> void:
	while not main._ready_done:
		await process_frame
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.persist = false
		cc.choose()
	main.apply_quality(1, false)
	var from := _arg("from", "")
	if from != "":
		var at := from.split(",")
		main._jump_far(Vector3(float(at[0]), 0.0, float(at[1])), "Crossing", true)
	for i in 120:
		await process_frame
	main.authority.survival_frozen = true
	main.set("_autosave_timer", -1.0e9)
	var p: Player = main.player
	var dist := float(_arg("dist", "2000"))
	var speed := float(_arg("speed", "20"))
	var north := OS.get_cmdline_user_args().has("--north")
	var dir := Vector3(0.2, 0.0, -1.0 if north else 1.0).normalized()
	var gone := 0.0
	var next := 0.0
	var worst := 0.0
	var slow := 0
	var last := Time.get_ticks_usec()
	var t0 := Time.get_ticks_msec()
	while gone < dist:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		worst = maxf(worst, ms)
		if ms > 100.0:
			slow += 1
		var dt := maxf(ms / 1000.0, 1.0 / 60.0)
		var np: Vector3 = p.position + dir * speed * dt
		np.y = float(main.world.ground_height_at(np.x, np.z, np.y + 6.0)) + 0.05
		p.position = np
		p.velocity = Vector3.ZERO
		main.authority.players[main.local_pid]["pos"] = np
		gone += speed * dt
		if gone >= next:
			_log(gone)
			next += LOG_EVERY_M
	_log(gone)
	print(
		(
			"LONG ran %d blocks in %d s real; worst frame %.0f ms, %d frames over 100 ms"
			% [int(gone), (Time.get_ticks_msec() - t0) / 1000, worst, slow]
		)
	)
	# Standing still afterwards shows what is given back by itself.
	for i in SETTLE_FRAMES:
		await process_frame
	_log(gone)
	var path := "user://long_trip_test.save"
	var r: Dictionary = SaveSystem.save_game(
		path, main.world, main.entities, main.authority, main.clock, {}
	)
	var f := FileAccess.open(path, FileAccess.READ)
	var kb: int = (f.get_length() / 1024) if f != null else -1
	if f != null:
		f.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LONG save: ok %s, %d KB" % [str(r.get("ok", r)), kb])
	load("res://tests/exit_cleanup.gd").free_cached_resources()
	quit()
