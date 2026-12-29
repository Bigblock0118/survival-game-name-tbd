extends "res://tools/bench/sun_bench.gd"
## What each part of the terrain look costs on the graphics card (Block,
## 2026-12-28; docs/design/block-looks.md): the same view with one part taken
## away at a time, in one game copy, with no keys to press.
##
##   git show origin/main:scripts/world/blocks.gdshader > before.txt
##   godot --path . -s res://tools/bench/look_bench.gd [-- --preset=N --sweep=S --spots=spawn,forest --before=PATH]
##
## Run it with a window on a real graphics card and no other copy of the game
## open. `--before` is an older block shader to measure against (that row is
## left out without it; its colours are wrong, only its cost counts). Rows
## with everything on come between the others, so a card that warms up or
## clocks down shows. Nothing is saved; it writes
## user://look_bench_<date>.txt and prints "LOOK BENCH DONE". About 4 minutes
## a preset with the default 6 s sweeps.


func _with(label: String, sweep_s: float, off: Callable, on: Callable) -> void:
	await _row("all on", sweep_s)
	off.call()
	await _row(label, sweep_s)
	on.call()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	while not main._ready_done:
		await process_frame
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.persist = false
		cc.choose()
	main.apply_quality(clampi(int(_arg("preset", "2")), 0, 2), false)   # not saved to the settings file
	main.clock.paused = true
	main.benchmark.main = main
	main.player.input_enabled = false
	var sweep_s := float(_arg("sweep", "6"))
	_out("Stone and Embers - terrain look bench")
	_out("Date: %s" % Time.get_datetime_string_from_system())
	_out("GPU: %s   Renderer: %s   Window: %s   Quality preset: %s" % [RenderingServer.get_video_adapter_name(),
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), str(root.get_visible_rect().size), main.quality_name()])
	_out(BuildInfo.line())
	var before: Shader = null
	var path := _arg("before", "")
	if path != "":
		before = Shader.new()
		before.code = FileAccess.get_file_as_string(path).replace("layer = UV.x;", "layer = floor(UV.x + 0.01);")
	var ground: ShaderMaterial = main.renderer.opaque_material
	var now := ground.shader
	var env: Environment = main.env
	var contact: Node3D = main.find_child("ContactShade", true, false)
	var spawn: Vector3 = main.player.position
	for spot in _arg("spots", "spawn,forest").split(","):
		var at := spawn if spot != "forest" else _forest_spot(spawn)
		_out("")
		_out("Spot %s at %s, %d trees within 48 m:" % [spot, str(Vector3i(at)), main.entities.within_xz(at, 48.0, ["tree"]).size()])
		await _go(at)
		_out("  %-24s %6s %6s %6s %7s %6s %6s %7s %6s %6s" % ["", "sun°", "splits", "FPS", "GPU ms", "calls", "Mtris", "shCalls", "shMtri", "1%low"])
		for rain in [false, true]:
			Climate.set_weather_override("rain" if rain else "clear")
			main.clock.hours = _hour_for(90.0) + (6.0 if rain else 0.0)
			if before != null:
				await _with("rain, old shader" if rain else "old block shader", sweep_s,
					func() -> void: ground.shader = before, func() -> void: ground.shader = now)
			if rain:
				continue
			var ssao := env.ssao_enabled
			await _with("other way, SSAO %s" % ("off" if ssao else "on"), sweep_s,
				func() -> void: env.ssao_enabled = not ssao, func() -> void: env.ssao_enabled = ssao)
			await _with("no rings at trunks", sweep_s,
				func() -> void: contact.visible = false, func() -> void: contact.visible = true)
			await _with("Filmic, no saturation", sweep_s,
				func() -> void:
					env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
					env.adjustment_enabled = false,
				func() -> void:
					env.tonemap_mode = Environment.TONE_MAPPER_AGX
					env.adjustment_enabled = true)
		await _row("all on, rain", sweep_s)
	Climate.set_weather_override("")
	var out := "user://look_bench_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("LOOK BENCH DONE: %s" % ProjectSettings.globalize_path(out))
	main.queue_free()
	await process_frame
	load("res://tests/exit_cleanup.gd").free_cached_resources()
	quit(0)
