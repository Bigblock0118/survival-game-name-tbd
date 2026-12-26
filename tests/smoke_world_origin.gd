extends RefCounted
## Smoke checks for the floating origin (WorldOrigin; Block, 2026-12-26: a
## world that feels endless; docs/design/world-origin.md): the drawn world is
## moved to keep the camera near 0, while every node's own position, and so
## the game state, stays in world coordinates. A found step (own file).


static func run(t) -> void:
	print("-- the floating origin keeps the drawn world round the camera")
	WorldOrigin.reset()
	var step := float(WorldOrigin.STEP)
	# Where the origin goes.
	var o0 := Vector3.ZERO
	t.check(WorldOrigin.origin_for(Vector3(900, 40, -1000), o0) == o0
		and WorldOrigin.origin_for(Vector3(-1024, 0, 1024), o0) == o0,
		"the origin stays put while the camera is within SHIFT_M of it")
	var o1 := WorldOrigin.origin_for(Vector3(50300.0, 90.0, -40700.0), o0)
	t.check(o1 == Vector3(50176, 0, -40448) and fmod(o1.x, step) == 0.0 and fmod(o1.z, step) == 0.0 and o1.y == 0.0,
		"far out it moves in whole regions to under the camera, never in height (%s)" % str(o1))
	# A stand-in for main: world nodes are its children, at world positions.
	var root := Node3D.new()
	t.root.add_child(root)
	var body := Node3D.new()   # the player
	root.add_child(body)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	body.add_child(cam)
	var thing := Node3D.new()   # an entity's view
	root.add_child(thing)
	var top := Node3D.new()   # a top-level node drawn in world coordinates
	top.top_level = true
	root.add_child(top)
	var sound := Node3D.new()   # a sound put down by its global position
	root.add_child(sound)
	var far := Vector3(50300.37, 64.0, -40700.81)
	body.position = far
	thing.position = far + Vector3(3.25, 0.5, -2.0)
	var thing_was := thing.position
	t.check(not WorldOrigin.follow(root, null) and WorldOrigin.at() == Vector3.ZERO,
		"no camera, no move")
	t.check(WorldOrigin.follow(root, cam) and WorldOrigin.at() == o1 and root.position == -o1,
		"walking far out moves the origin, and main by minus it")
	t.check(not WorldOrigin.follow(root, cam), "standing still doesn't move it again")
	t.check(cam.global_position.length() < WorldOrigin.SHIFT_M * 1.5 and thing.global_position.length() < WorldOrigin.SHIFT_M * 1.5,
		"what is drawn lies near 0 (camera at %s)" % str(cam.global_position))
	t.check(thing.position == thing_was and body.position == far,
		"every node's own position (the game state) is left in world coordinates")
	t.check(WorldOrigin.world_of(thing) == thing_was and WorldOrigin.world_of(body) == far,
		"world_of gives back exactly the world position, to the last bit")
	var at := far + Vector3(-7.5, 1.0, 12.25)
	WorldOrigin.place(sound, at)
	t.check(sound.position == at and WorldOrigin.world_of(sound) == at,
		"place puts a node at a world position by its global position")
	WorldOrigin.place(top, at)
	t.check(top.global_position == at - o1 and WorldOrigin.world_of(top) == at,
		"place works on a top-level node too")
	t.check(WorldOrigin.drawn(at) == at - o1, "drawn turns a world position into the shifted one")
	# Walking on keeps everything in step; walking back home puts it back.
	body.position = Vector3(-1200.0, 30.0, 700.0)
	WorldOrigin.follow(root, cam)
	t.check(WorldOrigin.at() == Vector3(-1024, 0, 512) and thing.position == thing_was and WorldOrigin.world_of(thing) == thing_was,
		"a second move keeps nodes where they are in the world (origin %s)" % str(WorldOrigin.at()))
	body.position = Vector3(10.0, 30.0, 10.0)
	WorldOrigin.follow(root, cam)
	t.check(WorldOrigin.at() == Vector3(0, 0, 512) or WorldOrigin.at() == Vector3.ZERO,
		"back near the start the origin comes back near 0 (%s)" % str(WorldOrigin.at()))
	# Precision: a node 50 km out keeps the 4 mm steps a float has out there
	# (its own position is stored in world coordinates), and drawing it after
	# the move adds no error: its shifted position is exact.
	body.position = far
	WorldOrigin.follow(root, cam)
	var fine := Vector3(o1.x + 0.00390625, 64.0, o1.z - 0.0078125)
	thing.position = fine
	t.check(thing.global_position.x == 0.00390625 and thing.global_position.z == -0.0078125,
		"the smallest step a float has 50 km out shows exactly once drawn (%s)" % str(thing.global_position))
	# Shaders: a pattern that goes by where a thing stands (a fade's jitter,
	# a tuft's bend, a tree's tint, a sway's phase) reads its place in the
	# world, or all of them would jump at once when the origin moves.
	var bad: Array[String] = _drawn_place_hashes("res://scripts")
	t.check(bad.is_empty(), "no shader hashes a model's drawn position without adding world_origin (%s)" % ", ".join(bad))
	# Game code: a node's `global_position` is where it is drawn. Only code
	# that compares one drawn place with another, or sets a 2D control, reads
	# it raw; the rest goes through WorldOrigin.world_of and place. A branch
	# written before the far world reads it as a place in the world, which is
	# right only within 1,024 blocks of the start (the ocean pack's whales,
	# harpoon line and ink clouds did, 2026-12-26).
	var raw: Array[String] = _raw_global_positions("res://scripts")
	t.check(raw.is_empty(), "no game code reads or sets a node's global_position as a place in the world; use WorldOrigin.world_of or place (%s)" % ", ".join(raw))
	var fade := FileAccess.get_file_as_string("res://scripts/entities/fade_dither.gdshaderinc")
	t.check(fade.count("fade_hash(origin.xz + world_origin.xz)") == 2, "both fade ramps move each instance's band by its place in the world")
	# Engine metadata and the scene are left as found.
	WorldOrigin.reset(root)
	t.check(WorldOrigin.at() == Vector3.ZERO and root.position == Vector3.ZERO, "reset puts the origin back at 0")
	root.queue_free()


## The shader lines under `dir` that put a model's drawn position
## (MODEL_MATRIX[3]) through a hash, floor, fract or dot without world_origin.
static func _drawn_place_hashes(dir: String) -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.create_from_string("(hash|floor|fract|dot)\\s*\\(")
	for f in DirAccess.get_files_at(dir):
		if not (f.ends_with(".gdshader") or f.ends_with(".gdshaderinc")):
			continue
		var n := 0
		for line in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
			n += 1
			var code := line.split("//")[0]
			if code.contains("MODEL_MATRIX[3].x") and re.search(code) != null and not code.contains("world_origin"):
				out.append("%s:%d" % [f, n])
			# The camera's position is a drawn one too: beside a place in
			# the world (`world_pos`) it needs the origin added.
			if code.contains("CAMERA_POSITION_WORLD") and code.contains("world_pos") and not code.contains("world_origin"):
				out.append("%s:%d" % [f, n])
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_drawn_place_hashes(dir + "/" + d))
	return out


## How many lines of each script may use `global_position` raw: each compares
## two drawn places, or sets a 2D control. `world_origin.gd` is the helper.
const RAW_OK := {"world_origin.gd": 3, "light_views.gd": 2, "pad_input.gd": 2, "main.gd": 1}


## The script lines under `dir` that use a node's `global_position` beyond
## the few in RAW_OK, as "file (lines found, allowed)".
static func _raw_global_positions(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		var n := 0
		for line in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
			if line.split("#")[0].contains("global_position"):
				n += 1
		var ok := int(RAW_OK.get(f, 0))
		if n > ok:
			out.append("%s (%d, %d allowed)" % [f, n, ok])
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_raw_global_positions(dir + "/" + d))
	return out
