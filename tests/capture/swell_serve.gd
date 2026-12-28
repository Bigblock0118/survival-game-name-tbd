extends SceneTree
## Trailer capture tool (asked for by Block, 2026-12-23: "Auto-capture tool on
## your PC"). A developer tool, not part of the game: it boots the real game
## (main.tscn, a new world from the default seed), hides the HUD, the hands and
## the aim outlines, and flies the camera along scripted shots from
## tests/capture/shots.json, holding the time of day, season and weather each
## shot asks for. Between shots the screen is black while the land is built.
##
## Record it with Godot's Movie Maker, which renders every frame at a fixed
## rate however slow the PC is, so the video never stutters:
##
##   godot --path . --write-movie D:/clips/batch1.avi --fixed-fps 60 -s res://tests/capture/capture_shots.gd -- --shots=camp_rise,camp_dusk_orbit
##
## The video size comes from override.cfg (1920x1080, or 1080x1920 for
## vertical clips), not --resolution: see docs/design/capture-tool.md.
## Options after `--`:
##   --shots=a,b      only these shots, in this order (all when left out)
##   --list=PATH      another shot list (res:// or an absolute path)
##   --preset=N       graphics preset, 0 Low, 1 Medium, 2 High (High when left out)
##   --stills=DIR     instead of moving, save the first, middle and last frame
##                    of each shot as PNG in DIR (for checking a shot list)
##   --hold=S         seconds of black before each shot while it settles (2)
##
## Writes <movie>.shots.json beside the movie (or shots.json in --stills): each
## shot's first and last frame, so the batch can be cut into clips. Never
## saves the world (autosave is off) and never writes the settings file.
## How it works and how to add shots: docs/design/capture-tool.md.

const CapturePath := preload("res://tests/capture/capture_path.gd")
const LIST := "res://tests/capture/swell_shots.json"
const SPOTS := ["sea"]
const NATURAL_H_PER_S := 24.0 / GameClock.REAL_SECONDS_PER_DAY
## Trees within this of the camera's path are taken away for the shot (a
## crown is about this wide), unless the camera is this high over the ground.
const PATH_CLEAR_M := 4.5
const PATH_CLEAR_UP_M := 28.0
## The lowest the camera goes over the ground, where heights come from the spot.
const EYE_CLEAR_M := 0.8

var main: Node
var spots := {}           # spot name -> {"p": ground point, "fwd": level forward}
var extra: Array[int] = []   # entities staged for one shot
var cover: ColorRect
var rows: Array = []      # what each shot filmed, for the sidecar file
var stills_dir := ""
var movie := ""
var notes: PackedStringArray = []
var out_dir := ""


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return fallback


## The movie Godot is writing (--write-movie), as a full path, or "".
func _movie_path() -> String:
	var p := Engine.get_write_movie_path()
	if p == "" or p.is_absolute_path():
		return p
	return ProjectSettings.globalize_path("res://" + p)


## Movie Maker writes frames at the project's window size, not the size
## given with --resolution (seen on Godot 4.8: a 480x270 window came out
## as a blurred 1600x900 movie), so the size is set in override.cfg.
func _check_movie_size() -> void:
	var want := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	if root.size != want:
		print("CAPTURE: WARNING the window is %dx%d but the movie is %dx%d, so it will be stretched. Put the size in override.cfg (docs/design/capture-tool.md)" % [root.size.x, root.size.y, want.x, want.y])


func _run() -> void:
	var list_path := _arg("list", LIST)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(list_path))
	if not (data is Dictionary) or not (data.get("shots") is Array):
		print("CAPTURE: can't read the shot list ", list_path)
		quit(1)
		return
	var all: Array = data["shots"]
	for sh: Dictionary in all:
		var bad := CapturePath.check_shot(sh, SPOTS)
		if bad != "":
			print("CAPTURE: ", bad)
			quit(1)
			return
	var want := _arg("shots", "")
	var shots: Array = []
	if want == "":
		shots = all
	else:
		for n in want.split(","):
			var found := false
			for sh: Dictionary in all:
				if str(sh["name"]) == n:
					shots.append(sh)
					found = true
			if not found:
				print("CAPTURE: no shot named ", n)
				quit(1)
				return
	stills_dir = _arg("stills", "")
	if stills_dir != "":
		DirAccess.make_dir_recursive_absolute(stills_dir)
	movie = _movie_path()
	if movie != "":
		_check_movie_size()
	_make_cover()
	pass
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var guard := 0
	while not main._ready_done and guard < 6000:
		await process_frame
		guard += 1
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.persist = false
		cc.choose()
	guard = 0
	while (LoadProgress.active() or (is_instance_valid(main.loading) and not main.loading.is_queued_for_deletion())) and guard < 6000:
		await process_frame
		guard += 1
	_setup(int(_arg("preset", "2")))
	var spawn: Vector3 = main.player.position
	spots["spawn"] = {"p": Vector3(spawn.x, _ground(spawn.x, spawn.z), spawn.z), "fwd": Vector3(0, 0, -1)}
	print("CAPTURE: %d shot(s), spawn %s, %s" % [shots.size(), spawn, ("stills in " + stills_dir) if stills_dir != "" else ("movie " + (movie if movie != "" else "(none: add --write-movie)"))])
	# --serve=DIR: wait for DIR/cmd.json ({"id", "shots", "map", "quit"}), film it,
	# write DIR/done_<id>.txt. Closes by itself after two hours without one.
	var dir := _arg("serve", "")
	if dir != "":
		_say(dir, "ready", "ready")
		var idle := Time.get_ticks_msec()
		while Time.get_ticks_msec() - idle < 7200000:
			OS.delay_msec(30)
			await process_frame
			if not FileAccess.file_exists(dir.path_join("cmd.json")):
				continue
			OS.delay_msec(300)
			var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("cmd.json")))
			DirAccess.remove_absolute(dir.path_join("cmd.json"))
			if not (got is Dictionary):
				_say(dir, "bad", "cmd.json does not parse")
				continue
			notes.clear()
			if got.has("size"):   # [wide, high] of the picture
				var sz := Vector2i(int(got["size"][0]), int(got["size"][1]))
				root.size = sz / 2
				root.content_scale_size = sz
				await process_frame
				notes.append("picture %s" % root.get_texture().get_size())
			if got.has("map"):
				_map(got["map"], dir)
			for sh2: Dictionary in got.get("shots", []):
				out_dir = dir.path_join(str(got["id"]))
				DirAccess.make_dir_recursive_absolute(out_dir)
				stills_dir = "" if bool(sh2.get("record", false)) else out_dir
				await _film(sh2)
			_say(dir, "done_" + str(got.get("id", "x")), "\n".join(notes))
			if bool(got.get("restart", false)):   # start again with the script as it is on disk now
				var again := OS.get_cmdline_args()
				again.append("--")
				again.append_array(OS.get_cmdline_user_args())
				print("RESTART ", again, " pid ", OS.create_process(OS.get_executable_path(), again))
				break
			if bool(got.get("quit", false)):
				break
			idle = Time.get_ticks_msec()
		quit()
		return
	for sh: Dictionary in shots:
		await _film(sh)
	_write_sidecar()
	print("CAPTURE DONE: %d shot(s)" % rows.size())
	quit()


## The game as a camera: no HUD, hands, outlines, saving or hunger, the clock
## held by the tool, the graphics preset applied without saving it.
func _setup(preset: int) -> void:
	main.set("_autosave_timer", -1.0e12)
	main.apply_quality(clampi(preset, 0, 2), false)
	Climate.set_fixed(false)
	main.authority.survival_frozen = true
	main.clock.paused = true
	main.player.flying = true
	main.player.input_enabled = false
	main.player.feedback.show_hands = false
	_hide_overlays()


func _hide_overlays() -> void:
	main.hud.visible = false
	main.player.feedback.visible = false
	var hl: Variant = main.player.get("_highlight")
	if hl is Node3D:
		(hl as Node3D).visible = false
	for c in main.player.camera.get_children():
		if c is Node3D:
			(c as Node3D).visible = false


## A black screen over everything, shown while a shot is set up.
func _make_cover() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	root.add_child.call_deferred(layer)
	cover = ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cover)


func _film(sh: Dictionary) -> void:
	var name := str(sh["name"])
	cover.visible = true
	for id in extra:
		if not main.entities.get_entity(id).is_empty():
			main.entities.remove(id)
	extra.clear()
	var at: Array = sh["at"]
	var face := deg_to_rad(float(sh.get("face", 0.0)))   # 0 north (-z), 90 east
	var spot := {"p": Vector3(float(at[0]), Basins.SEA_LEVEL + 1.0, float(at[1])), "fwd": Vector3(sin(face), 0, -cos(face))}
	main.world.tide_eases = false   # the clock moves smoothly here, so the tide follows it exactly
	if spot.is_empty():
		print("CAPTURE: %s skipped, no %s spot found" % [name, str(sh.get("spot"))])
		return
	var keys: Array = CapturePath.orbit_keys(sh["orbit"]) if sh.has("orbit") else sh["keys"]
	var o: Vector3 = spot["p"]
	var fwd: Vector3 = spot["fwd"]
	_build_near(o)
	var eyes: Array = []
	var looks: Array = []
	# "heights": "spot" measures u and lu from the spot's own floor (under a
	# rock roof the top of the ground is the hill above).
	var at_spot := str(sh.get("heights", "ground")) == "spot"
	for k: Dictionary in keys:
		var e := CapturePath.flat_point(o, fwd, float(k.get("f", 0.0)), float(k.get("s", 0.0)))
		e.y = _ground(e.x, e.z) + float(k.get("u", 2.0))
		if at_spot:
			e.y = maxf(o.y + float(k.get("u", 2.0)), _ground(e.x, e.z) + EYE_CLEAR_M)
		print("CAPTURE: %s eye %s ground %.1f" % [name, e, _ground(e.x, e.z)])
		var l := CapturePath.flat_point(o, fwd, float(k.get("lf", 10.0)), float(k.get("ls", 0.0)))
		l.y = (o.y if at_spot else _ground(l.x, l.z)) + float(k.get("lu", 1.0))
		eyes.append(e)
		looks.append(l)
	for e: Vector3 in eyes:
		if e.distance_to(o) > 60.0:
			_build_near(e)
	if bool(sh.get("clear_trees", false)):
		for i in eyes.size():
			_clear_trees(eyes[i], looks[i])
	if bool(sh.get("clear_path", true)):
		_clear_path(eyes, float(sh.get("ease", 1.0)))
	_stage(sh.get("props", []), o, fwd, at_spot)
	var h0 := float(sh["hour"])
	var seconds := float(sh["seconds"])
	var rate := float(sh.get("timelapse_h", 0.0)) / seconds if sh.has("timelapse_h") else NATURAL_H_PER_S
	Climate.set_weather_override(str(sh.get("weather", "clear")))
	main.clock.hours = h0
	main.authority.survived_until = h0
	var fov := float(sh.get("fov", 70.0))
	_place(eyes[0], looks[0], fov)
	_t("land")
	main.renderer.build_all_now()
	_t("mesh")
	main.views.build_near_now()
	# Settle behind the black: grass, plants and far views fade in over a
	# second or two, and rain and snow need a moment to fill the air.
	var hold := float(_arg("hold", "2"))
	var waited := 0.0
	while waited < hold:
		_place(eyes[0], looks[0], fov)
		main.clock.hours = h0
		await process_frame
		waited += main.get_process_delta_time()
	if true:
		var guard := 0
		while (main.renderer._fj_phase >= 0 or main.renderer._flow_stale(main.player.position) or not main.renderer._pending.is_empty() or not main.renderer._in_flight.is_empty()) and guard < 600:
			await process_frame
			guard += 1
		_t("settled %d" % guard)
	if stills_dir != "":
		await _stills(name, sh, eyes, looks, fov, h0, rate, seconds)
		return
	cover.visible = false
	var first := Engine.get_frames_drawn()
	var t := 0.0
	var zip := ZIPPacker.new()
	zip.open(out_dir.path_join(name + ".zip"))
	zip.compression_level = ZIPPacker.COMPRESSION_NONE
	var fi := 0
	while t < seconds - 0.001:
		var u := CapturePath.eased(t / seconds, float(sh.get("ease", 1.0)))
		_place(CapturePath.curve(eyes, u), CapturePath.curve(looks, u), fov)
		main.clock.hours = h0 + t * rate
		await process_frame
		await RenderingServer.frame_post_draw
		zip.start_file("%s_%04d.jpg" % [name, fi])
		zip.write_file(root.get_texture().get_image().save_jpg_to_buffer(0.95))
		zip.close_file()
		fi += 1
		t += 1.0 / 24.0
	zip.close()
	notes.append("%s recorded %d frames" % [name, fi])
	var last := Engine.get_frames_drawn()
	cover.visible = true
	rows.append({"name": name, "first_frame": first, "last_frame": last, "seconds": seconds,
		"date": Calendar.date_text(h0), "hour": snappedf(fposmod(h0, 24.0), 0.01), "spot": [o.x, o.y, o.z]})
	print("CAPTURE: %s frames %d-%d (%s %.2f h)" % [name, first, last, Calendar.date_text(h0), fposmod(h0, 24.0)])


## --stills: the first, middle and last frame of the shot as PNG files.
func _stills(name: String, sh: Dictionary, eyes: Array, looks: Array, fov: float, h0: float, rate: float, seconds: float) -> void:
	cover.visible = false
	for part: float in (sh.get("parts", [0.0, 0.5, 1.0]) as Array):
		var u := CapturePath.eased(part, float(sh.get("ease", 1.0)))
		for i in 3:   # a frame or two for the camera's views to catch up
			_place(CapturePath.curve(eyes, u), CapturePath.curve(looks, u), fov)
			main.clock.hours = h0 + part * seconds * rate
			await process_frame
		await RenderingServer.frame_post_draw
		var f := stills_dir.path_join("%s_%d.jpg" % [name, int(part * 100.0)])
		var im := root.get_texture().get_image()
		im.resize(im.get_width() / 2, im.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		im.save_jpg(f, 0.88)
		notes.append("%s part %.2f tide %.2f waves %.2f eye %s fps %d" % [name, part, main.world.tide_m, float(SeaWaves.state(main.world, eyes[0].x, eyes[0].z, main.clock.hours)["total"]), eyes[0], Engine.get_frames_per_second()])
	cover.visible = true
	rows.append({"name": name, "stills": true, "date": Calendar.date_text(h0), "hour": snappedf(fposmod(h0, 24.0), 0.01),
		"spot": [eyes[0].x, eyes[0].y, eyes[0].z]})
	print("tide %.2f waves %.2f " % [main.world.tide_m, float(SeaWaves.state(main.world, eyes[0].x, eyes[0].z, main.clock.hours)["total"])])
	print("CAPTURE: %s stills saved (%s %.2f h)" % [name, Calendar.date_text(h0), fposmod(h0, 24.0)])


func _t(w: String) -> void:
	print("T %s %.1f" % [w, Time.get_ticks_msec() / 1000.0])


func _write_sidecar() -> void:
	var path := ""
	if stills_dir != "":
		path = stills_dir.path_join("shots.json")
	elif movie != "":
		path = movie + ".shots.json"
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("CAPTURE: can't write ", path)
		return
	f.store_string(JSON.stringify({"movie": movie.get_file(), "fps": Engine.physics_ticks_per_second if movie == "" else _movie_fps(), "shots": rows}, "\t"))
	print("CAPTURE: shot list written to ", path)


## Movie Maker steps the game by exactly one frame of the movie (--fixed-fps).
func _movie_fps() -> int:
	return roundi(1.0 / maxf(root.get_process_delta_time(), 0.001))


## Eye at `eye` looking at `at`, the player (and so the land and views
## around them) moved with it.
func _place(eye: Vector3, at: Vector3, fov: float) -> void:
	var p: Player = main.player
	var pos := eye - Vector3(0, p.camera.position.y, 0)
	p.position = pos
	p.velocity = Vector3.ZERO
	main.authority.players[main.local_pid]["pos"] = pos
	var d := at - eye
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p._apply_look()
	p.camera.fov = fov
	_hide_overlays()


func _build_near(p: Vector3) -> void:
	main.world.ensure_regions_near([p], main.world.keep_m + GameAuthority.ENSURE_AHEAD_M, false)
	main.world.prefill(main.world.columns_near(p, 160.0))


## Ground height at (x, z): the built world where it is filled, else the
## generator's height (no fill on this thread for far points).
func _ground(x: float, z: float) -> float:
	var bx := floori(x)
	var bz := floori(z)
	if not main.world.filled.has(Vector2i(bx >> 4, bz >> 4)):
		return float(main.world.gen_height(bx, bz)) + 1.0
	var y: int = main.world.surface_block_y(bx, bz)
	return y + (0.5 if main.world.is_half_block(bx, y, bz) else 1.0)


## The hour a shot starts: a season (and how far into it), then a time of
## day, an hour or sunrise / sunset / noon / midnight, plus offset_h.
func _start_hour(sh: Dictionary, at: Vector3) -> float:
	var si := CapturePath.season_index(sh.get("season", null))
	var day0 := 24.0
	if si >= 0:
		day0 = _season_day(si, float(sh.get("season_frac", 0.3)))
	var t: Variant = sh.get("time", 12.0)
	var h := day0
	var lat := Climate.latitude_at(main.world, at)
	match str(t):
		"sunrise": h += Calendar.sunrise_h(day0 + 12.0, lat)
		"sunset": h += Calendar.sunset_h(day0 + 12.0, lat)
		"noon": h += 12.0
		"midnight": h += 0.0
		_: h += float(t)
	return h + float(sh.get("offset_h", 0.0))


## Midnight starting the first day `frac` of the way into season `si`.
func _season_day(si: int, frac: float) -> float:
	var h := 24.0
	while h < 24.0 * 400.0:
		if Calendar.season_index(h) == si and Calendar.season_frac(h) >= frac:
			return floorf(h / 24.0) * 24.0
		h += 6.0
	return 24.0


## Things put down for a shot: a burning fire, items on the ground. Offsets
## are in the spot's frame ("at": [along, across]).
func _stage(props: Array, o: Vector3, fwd: Vector3, at_spot: bool) -> void:
	for pr: Dictionary in props:
		var off: Array = pr.get("at", [0.0, 0.0])
		var p := CapturePath.flat_point(o, fwd, float(off[0]), float(off[1]))
		p.y = o.y if at_spot else _ground(p.x, p.z)
		match str(pr.get("kind", "")):
			"fire":
				extra.append(main.entities.add({"type": "fire", "pos": p, "stage": str(pr.get("stage", "fuel")), "stage_h": 0.0,
					"lay": [], "tinder": {}, "cook": [], "burn_h": 6.0, "heat_v": 0.0, "ash": 0.2, "drill": 0}))
			"item":
				var item := str(pr.get("item", ""))
				if GameData.has_item(item):
					extra.append(main.authority._spawn_item(Quality.make_stack(item, int(pr.get("count", 1))), p))
				else:
					print("CAPTURE: no item ", item)


## Take away trees standing between an eye and what it looks at (staging only;
## nothing is saved).
func _clear_trees(eye: Vector3, at: Vector3) -> void:
	var d := at - eye
	var gone := {}
	for i in range(0, int(d.length()) + 1):
		var q := eye + d.normalized() * float(i)
		for t in main.entities.within_xz(q, 2.5, ["tree"]):
			gone[int(t["id"]) if t is Dictionary else int(t)] = true
	for id in gone:
		main.entities.remove(id)


## Take away trees the camera would pass through: within PATH_CLEAR_M of
## its path, where it flies lower than a tall tree (staging only).
func _clear_path(eyes: Array, ease_amt: float) -> void:
	var gone := {}
	for i in 41:
		var e := CapturePath.curve(eyes, CapturePath.eased(float(i) / 40.0, ease_amt))
		if e.y - _ground(e.x, e.z) > PATH_CLEAR_UP_M:
			continue
		for t in main.entities.within_xz(e, PATH_CLEAR_M, ["tree"]):
			gone[int(t["id"]) if t is Dictionary else int(t)] = true
	for id in gone:
		main.entities.remove(id)
	if not gone.is_empty():
		print("CAPTURE: took %d tree(s) off the camera's path" % gone.size())


func _trees(p: Vector3, r: float) -> int:
	return main.entities.within_xz(p, r, ["tree"]).size()


func _spot(kind: String) -> Dictionary:
	if spots.has(kind):
		return spots[kind]
	var s := {}
	var spawn: Vector3 = spots["spawn"]["p"]
	match kind:
		"camp": s = _find_camp(spawn)
		"river": s = _find_river(spawn)
		"pond": s = _find_pond(spawn)
		"cave": s = _find_cave(spawn)
	if not s.is_empty():
		print("CAPTURE: spot %s at %s facing %s" % [kind, s["p"], s["fwd"]])
	spots[kind] = s
	await process_frame
	return s


## Level open grass near the start with trees close behind and to the sides:
## where a camp looks like a camp. Forward points at the trees.
func _find_camp(spawn: Vector3) -> Dictionary:
	var best := -INF
	var out := {}
	for r in range(0, 220, 6):
		for k in 20:
			var a := TAU * k / 20.0
			var p := spawn + Vector3(cos(a), 0, sin(a)) * r
			if r > 60:
				main.world.ensure_regions_near([p], 64.0, false)
			if _trees(p, 6.0) > 0 or main.world.wdist(floori(p.x), floori(p.z)) < 8.0:
				continue
			var g := _ground(p.x, p.z)
			var flat := true
			for j in 12:
				var b := TAU * j / 12.0
				for rr: float in [3.0, 6.0]:
					if absf(_ground(p.x + cos(b) * rr, p.z + sin(b) * rr) - g) > 0.6:
						flat = false
			if not flat:
				continue
			for k2 in 8:
				var yaw := TAU * k2 / 8.0
				var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
				var side := CapturePath.side_of(fwd)
				if _trees(p - fwd * 6.0, 4.0) > 0:
					continue
				var score := float(mini(_trees(p + fwd * 15.0, 9.0), 6)) \
					+ 0.5 * float(mini(_trees(p + fwd * 10.0 + side * 12.0, 8.0), 4) + mini(_trees(p + fwd * 10.0 - side * 12.0, 8.0), 4)) - 0.01 * r
				if score > best:
					best = score
					out = {"p": Vector3(floorf(p.x) + 0.5, g, floorf(p.z) + 0.5), "fwd": fwd}
	return out


## A flowing river with water along the view downstream: the spot is on the
## water, forward is downstream.
func _find_river(spawn: Vector3) -> Dictionary:
	var best := -INF
	var out := {}
	for r in range(20, 500, 12):
		for k in 24:
			var a := TAU * k / 24.0
			var p := spawn + Vector3(cos(a), 0, sin(a)) * r
			main.world.ensure_regions_near([p], 64.0, false)
			var wx := floori(p.x)
			var wz := floori(p.z)
			if main.world.water_surface(wx, wz) < 0 or main.world.wdist(wx, wz) > 0.5:
				continue
			var fl: Vector2 = main.world.flow_at(wx, wz)
			if fl.length() < 0.3:
				continue
			fl = fl.normalized()
			var wet := 0
			for i in range(1, 16):
				var q := Vector2(wx, wz) + fl * (i * 6.0)
				if main.world.water_surface(floori(q.x), floori(q.y)) >= 0:
					wet += 1
			if wet < 8:
				continue
			var score := float(wet) + 0.15 * float(mini(_trees(Vector3(wx + fl.x * 40.0, 0, wz + fl.y * 40.0), 40.0), 40)) - 0.005 * r
			if score > best:
				best = score
				out = {"p": Vector3(wx + 0.5, float(main.world.water_surface(wx, wz)) + 1.0, wz + 0.5), "fwd": Vector3(fl.x, 0, fl.y)}
	return out


## Still water with a dry, treeless bank: the spot is on the bank, forward
## looks across the water.
func _find_pond(spawn: Vector3) -> Dictionary:
	var best := -INF
	var out := {}
	for r in range(10, 450, 10):
		for k in 24:
			var a := TAU * k / 24.0
			var p := spawn + Vector3(cos(a), 0, sin(a)) * r
			main.world.ensure_regions_near([p], 64.0, false)
			var wx := floori(p.x)
			var wz := floori(p.z)
			if main.world.water_surface(wx, wz) < 0 or main.world.flow_at(wx, wz).length() > 0.05:
				continue
			var w0: float = main.world.water_surface(wx, wz) + 1.0
			for k2 in 12:
				var b := TAU * k2 / 12.0
				var dir := Vector2(cos(b), sin(b))
				var e := Vector2(wx, wz) + dir * 22.0
				if main.world.water_surface(floori(e.x), floori(e.y)) >= 0:
					continue
				var g := _ground(e.x, e.y)
				if g - w0 < 0.5 or g - w0 > 6.0 or _trees(Vector3(e.x, 0, e.y), 5.0) > 0:
					continue
				var wet := 0
				for i in range(1, 9):
					var q := e - dir * (i * 5.0)
					if main.world.water_surface(floori(q.x), floori(q.y)) >= 0:
						wet += 1
				if wet < 4:
					continue
				var score := float(wet) + 0.1 * float(mini(_trees(Vector3(wx, 0, wz), 30.0), 30)) - 0.005 * r
				if score > best:
					best = score
					out = {"p": Vector3(e.x, g, e.y), "fwd": Vector3(-dir.x, 0, -dir.y)}
	return out


## A cave mouth with rock over a passage you can stand in and level ground in
## front: the spot is the mouth, forward points into the cave.
func _find_cave(spawn: Vector3) -> Dictionary:
	var best := -INF
	var out := {}
	var r0 := Vector2i(floori(spawn.x / WorldGenerator.REGION), floori(spawn.z / WorldGenerator.REGION))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := (Vector2(r0 + Vector2i(dx, dz)) + Vector2(0.5, 0.5)) * WorldGenerator.REGION
			main.world.ensure_regions_near([Vector3(c.x, 0, c.y)], 260.0, false)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cc: Vector2i in main.world.columns.keys():
		var cv: Variant = main.world.column(cc)
		if not (cv is Array):
			continue
		var col: Array = cv
		if col.size() < 7 or not (col[6] is Dictionary) or (col[6] as Dictionary).is_empty():
			continue
		for ci in (col[6] as Dictionary):
			var sp: PackedInt32Array = col[6][ci]
			if sp.size() < 2:
				continue
			var x: int = cc.x * 16 + (int(ci) & 15)
			var z: int = cc.y * 16 + (int(ci) >> 4)
			var b := sp[sp.size() - 2]
			var t := sp[sp.size() - 1]
			var gh: int = main.world.gen_height(x, z)
			if gh < t + 3 or t - b < 2:
				continue
			for d: Vector2i in dirs:
				var m := Vector2i(x, z) - d * 2
				var gm: int = main.world.gen_height(m.x, m.y)
				if gm > b or gm < b - 2:
					continue
				var level := true
				for k in range(3, 16):
					var q := Vector2i(x, z) - d * k
					var gq: int = main.world.gen_height(q.x, q.y)
					if gq < 0 or gq > b + 1 or gq < b - 4:
						level = false
						break
				if not level or main.world.wdist(m.x, m.y) < 4.0:
					continue
				var score := minf(float(gh - t), 10.0) + float(t - b) - 0.01 * Vector2(x - spawn.x, z - spawn.z).length()
				if score > best:
					best = score
					out = {"p": Vector3(x + 0.5, b, z + 0.5), "fwd": Vector3(d.x, 0, d.y)}
	return out


## Heights round a place: {"at": [x, z], "half", "step", "out"}.
func _map(m: Dictionary, dir: String) -> void:
	var at: Array = m["at"]
	var half := int(m["half"])
	var st := int(m["step"])
	var c := Vector3(float(at[0]), 0, float(at[1]))
	main.world.ensure_regions_near([c], float(half) * 1.45, false)
	var rows2 := []
	for dz in range(-half, half, st):
		for dx in range(-half, half, st):
			rows2.append(int(main.world.gen_height(int(c.x) + dx, int(c.z) + dz)))
	var tr := []
	for t in main.entities.within_xz(c, float(half) * 1.4, ["tree"]):
		var e: Dictionary = t if t is Dictionary else main.entities.get_entity(int(t))
		tr.append([int(e["pos"].x), int(e["pos"].z)])
	var f := FileAccess.open(dir.path_join(str(m["out"])), FileAccess.WRITE)
	f.store_string(JSON.stringify({"at": at, "half": half, "step": st, "h": rows2, "trees": tr}))
	print("MAPPED ", at)


func _say(dir: String, name: String, text: String) -> void:
	var f := FileAccess.open(dir.path_join(name + ".txt"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("SAY ", name, ": ", text)
