extends RefCounted
## Smoke checks for footsteps (asked for by Block, 2026-12-21): the files and
## data, which surface each block type sounds like, gaits and their sounds,
## what a player stands on, and the node making steps, landings and captions
## for the local player and others. Kept in its own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.

const SITE := Vector3i(10, 40 + Basins.LIFT, 10)   # a strip of test blocks, put back after


static func run(t) -> void:
	print("-- footsteps: surfaces, gaits, landings, other players")
	_files(t)
	_recordings(t)
	_slider(t)
	_validate(t)
	_surfaces(t)
	_sounds(t)
	_ground(t)
	_node(t)


static func _files(t) -> void:
	var c := Footsteps.cfg()
	var n := 0
	var short := true
	for s in c["surfaces"]:
		for f in Footsteps.files_of(str(s)):
			var st := Footsteps.load_sound(f)
			if st != null:
				n += 1
				short = short and st.get_length() > 0.1 and st.get_length() < 1.0
	t.check(n == (c["surfaces"] as Dictionary).size() * int(c["variants"]) and short,
		"all %d footstep sounds load (ice borrows stone's), each under a second" % n)
	t.check(Footsteps.files_of("ice") == Footsteps.files_of("stone") and Footsteps.files_of("grass") == ["grass_1", "grass_2", "grass_3"],
		"each surface has its variants, and ice uses stone's files")


## The files are credited recordings (question 1300, decided by Block): every
## surface appears in SOURCES.md with a Freesound link and the CC0 licence, and
## the file says no longer that it is generated.
static func _recordings(t) -> void:
	var f := FileAccess.open(Footsteps.DIR + "SOURCES.md", FileAccess.READ)
	var txt := f.get_as_text() if f != null else ""
	var missing: Array[String] = []
	for s in Footsteps.cfg()["surfaces"]:
		var like := str(Footsteps.cfg()["surfaces"][s].get("like", s))
		if like == str(s) and not txt.contains("`%s`" % ("swim_1" if s == "swim" else s)):
			missing.append(str(s))
	t.check(f != null and missing.is_empty() and txt.contains("freesound.org/people/") and txt.contains("CC0") and not txt.contains("is **generated**"),
		"SOURCES.md credits a CC0 Freesound recording for every footstep surface (missing: %s)" % [missing])
	var lens := true
	for fn in ["swim_1", "swim_2", "swim_3", "wade_1", "stone_1", "snow_2", "soft_3", "wood_1"]:
		var st := Footsteps.load_sound(fn) as AudioStreamWAV
		lens = lens and st != null and st.mix_rate == 22050 and not st.stereo
	t.check(lens, "the cut recordings are 22 050 Hz mono WAVs like the other sounds")


## Footsteps have their own bus and volume slider (question 1301, decided by Block).
static func _slider(t) -> void:
	var o := GameSettings.option("sound", "footsteps")
	t.check(not o.is_empty() and int(o[2]) == 10 and GameSettings.OPTIONS.find(o) == GameSettings.OPTIONS.find(GameSettings.option("sound", "effects")) + 1,
		"Options, Sound has a Footsteps slider (default 10%, Block 2026-12-22) right after Effects")
	GameSettings.reset(false)
	GameSettings.apply_audio()
	var fi := AudioServer.get_bus_index(GameSettings.BUS_FOOTSTEPS)
	var ei := AudioServer.get_bus_index(GameSettings.BUS_EFFECTS)
	t.check(fi > 0 and AudioServer.get_bus_send(fi) == &"Master", "the Footsteps bus is made at startup and feeds the master volume")
	GameSettings.set_value("sound", "footsteps", 25, false)
	GameSettings.apply_audio()
	t.check(t._approx(AudioServer.get_bus_volume_db(fi), GameSettings.volume_db(25.0)) and t._approx(AudioServer.get_bus_volume_db(ei), GameSettings.volume_db(100.0))
		and GameSettings.value_text("sound", "footsteps") == "25%",
		"the Footsteps slider sets the footsteps' own volume, apart from the Effects one, and shows a percent")
	GameSettings.set_value("sound", "footsteps", 0, false)
	GameSettings.apply_audio()
	t.check(AudioServer.get_bus_volume_db(fi) <= -79.0 and AudioServer.get_bus_volume_db(ei) > -1.0, "at 0 the footsteps are silent and swings and hits still sound")
	var node := Footsteps.new()
	t.root.add_child(node)
	node.setup(t.authority, 1)
	var all_on_bus := not node._voices.is_empty()
	for v in node._voices:
		all_on_bus = all_on_bus and (v as AudioStreamPlayer3D).bus == GameSettings.BUS_FOOTSTEPS
	t.check(all_on_bus, "the footstep voices play on the Footsteps bus")
	node.queue_free()
	Ambience.apply_echo({"wet": 0.4, "room": 0.8, "predelay_ms": 90.0, "damping": 0.3})
	var rv := false
	for k in AudioServer.get_bus_effect_count(fi):
		rv = rv or (AudioServer.get_bus_effect(fi, k) is AudioEffectReverb and AudioServer.is_bus_effect_enabled(fi, k))
	t.check(rv, "in a cave the echo rings on the Footsteps bus too")
	Ambience.apply_echo({"wet": 0.0})
	GameSettings.reset(false)
	GameSettings.apply_audio()


static func _validate(t) -> void:
	var errs: Array[String] = []
	Footsteps.validate(GameData.sound(), errs)
	t.check(errs.is_empty(), "sound.json's footsteps section passes its checks (%s)" % [errs])
	var bad := GameData.sound().duplicate(true)
	bad["footsteps"]["gaits"]["walk"]["stride_m"] = 0.0
	bad["footsteps"]["blocks"].append(["lava", ["magma"]])
	bad["footsteps"]["surfaces"]["moss"] = {"db": -5.0}
	bad["footsteps"]["sprint_mps"] = 0.1
	var be: Array[String] = []
	Footsteps.validate(bad, be)
	t.check(be.size() >= 4, "a zero stride, an unknown surface, a surface with no files and a sprint slower than a step are caught (%d errors)" % be.size())


## Every block type on the map sounds like something, and the common ones
## like what a player expects.
static func _surfaces(t) -> void:
	var names := {}
	var all_known := true
	var surfaces: Dictionary = Footsteps.cfg()["surfaces"]
	for tn in (BlockRegistry.tables()["type_names"] as PackedStringArray):
		var s := Footsteps.surface_of_type(str(tn))
		names[s] = true
		all_known = all_known and surfaces.has(s)
	t.check(all_known and names.size() >= 6, "every block type sounds like a known surface (%d surfaces in use)" % names.size())
	var want := {"grass": "grass", "grass_half": "grass", "trodden_grass": "grass", "cut_sod": "grass", "sod_roof": "grass",
		"dirt": "dirt", "tilled_soil": "dirt", "clay": "dirt", "packed_earth": "dirt", "trail_earth": "dirt", "cob": "dirt",
		"sand": "sand", "loose_sand": "sand", "sand_bed_half": "sand",
		"gravel": "gravel", "loose_gravel": "gravel", "chert_rubble": "gravel", "sandstone_rubble": "gravel", "packed_gravel": "gravel",
		"granite": "stone", "limestone_half": "stone", "sandstone": "stone", "sandstone_slab": "stone", "shale_paving": "stone", "dry_stone_basalt": "stone", "bedrock": "stone",
		"beam": "wood", "plank_door": "wood", "log_wall": "wood", "bark_roof": "wood", "pole_post": "wood",
		"woven_mat": "soft", "leaf_bed": "soft", "cloth_blanket": "soft", "thatch_roof": "soft", "bough_roof": "soft"}
	var wrong := []
	for k in want:
		if Footsteps.surface_of_type(k) != want[k]:
			wrong.append("%s=%s" % [k, Footsteps.surface_of_type(k)])
	t.check(wrong.is_empty(), "common blocks sound as expected (wrong: %s)" % [wrong])
	var g := {"known": true, "grounded": true, "state": VoxelDefs.GRANITE, "ice": false}
	t.check(Footsteps.surface_for(t.world, Vector3(10, 41, 10), 12.0, g) == "stone", "standing on granite sounds like stone")
	t.check(Footsteps.surface_for(t.world, Vector3(10, 41, 10), 12.0, g, 41.5) == "wade", "feet in water sound like wading, whatever is under them")
	g["ice"] = true
	t.check(Footsteps.surface_for(t.world, Vector3(10, 41, 10), 12.0, g, 41.5) == "ice", "a frozen pond sounds like ice")


static func _sounds(t) -> void:
	t.check(Footsteps.gait_of(0.2, false) == "" and Footsteps.gait_of(0.2, true) == "", "standing nearly still makes no steps")
	t.check(Footsteps.gait_of(4.3, false) == "walk" and Footsteps.gait_of(6.8, false) == "sprint" and Footsteps.gait_of(1.5, true) == "sneak",
		"a walk, a sprint and a sneak are told apart")
	t.check(Footsteps.gait_of(6.8, true) == "sneak", "the sneak key wins over speed")
	var sn := Footsteps.step_sound("grass", "sneak", 1, 0.0)
	var wk := Footsteps.step_sound("grass", "walk", 1, 0.0)
	var sp := Footsteps.step_sound("grass", "sprint", 1, 0.0)
	t.check(float(sn["db"]) < float(wk["db"]) and float(wk["db"]) < float(sp["db"]), "sneaking is quieter than walking, and sprinting louder")
	t.check(Footsteps.step_sound("grass", "walk", 2, 0.0)["file"] == "grass_2" and Footsteps.step_sound("grass", "walk", 9, 0.0)["file"] == "grass_3",
		"a step picks its variant (clamped to the last)")
	var hi := Footsteps.step_sound("grass", "walk", 1, 1.0)
	var lo := Footsteps.step_sound("grass", "walk", 1, -1.0)
	t.check(float(hi["pitch"]) > 1.0 and float(lo["pitch"]) < 1.0, "pitch jitters a little either way")
	t.check(float(Footsteps.step_sound("ice", "walk", 1, 0.0)["pitch"]) > 1.2, "ice rings higher than the stone it borrows")
	t.check(Footsteps.step_sound("lava", "walk", 1, 0.0).is_empty(), "an unknown surface makes no sound")
	t.check(float(Footsteps.step_sound("soft", "walk", 1, 0.0)["db"]) < float(Footsteps.step_sound("stone", "walk", 1, 0.0)["db"]),
		"leaf litter and mats are quieter than stone")
	t.check(Footsteps.land_sound("stone", 0.2, 0.0).is_empty(), "a hop makes no landing sound")
	var small := Footsteps.land_sound("stone", 0.8, 0.0)
	var big := Footsteps.land_sound("stone", 3.0, 0.0)
	var huge := Footsteps.land_sound("stone", 9.0, 0.0)
	t.check(float(big["db"]) > float(small["db"]) and float(big["pitch"]) < float(small["pitch"]) and float(huge["db"]) == float(big["db"]),
		"a harder fall lands louder and lower, up to a full fall")
	t.check(float(small["db"]) > float(Footsteps.step_sound("stone", "walk", 1, 0.0)["db"]), "even a small drop lands louder than a step")


static func _ground(t) -> void:
	var w: VoxelWorld = t.world
	w.set_block(SITE.x, SITE.y, SITE.z, VoxelDefs.GRANITE)
	w.set_block(SITE.x, SITE.y + 1, SITE.z, VoxelDefs.AIR)
	var on := Footsteps.ground_at(w, Vector3(SITE.x + 0.5, SITE.y + 1.0, SITE.z + 0.5))
	t.check(bool(on["known"]) and bool(on["grounded"]) and int(on["state"]) == VoxelDefs.GRANITE, "feet on top of a block stand on it")
	var up := Footsteps.ground_at(w, Vector3(SITE.x + 0.5, SITE.y + 2.0, SITE.z + 0.5))
	t.check(bool(up["known"]) and not bool(up["grounded"]), "a metre above it is the air")
	var mat := BlockRegistry.state_of("woven_mat")
	w.set_block(SITE.x, SITE.y + 1, SITE.z, mat)
	var on_mat := Footsteps.ground_at(w, Vector3(SITE.x + 0.5, SITE.y + 1.125, SITE.z + 0.5))
	t.check(bool(on_mat["grounded"]) and Footsteps.surface_of_type(BlockRegistry.type_name(int(on_mat["state"]))) == "soft",
		"a reed mat laid on the block is what the feet are on, and it sounds soft")
	w.set_block(SITE.x, SITE.y + 1, SITE.z, VoxelDefs.AIR)
	w.set_block(SITE.x, SITE.y, SITE.z, VoxelDefs.AIR)
	var absent := Vector3(-1, -1, -1)
	for cx in range(w.size_chunks.x - 1, -1, -1):
		if not w.chunks.has(Vector3i(cx, 2, 0)) and w.in_map_column(cx, 0):
			absent = Vector3(cx * 16 + 8.5, 33.0, 8.5)
			break
	if absent.x >= 0.0:
		var before := w.chunks.size()
		var unk := Footsteps.ground_at(w, absent)
		t.check(not bool(unk["known"]) and w.chunks.size() == before, "a chunk that isn't loaded is unknown, and looking never loads it")
	else:
		t.check(true, "(every chunk of that row is loaded: nothing to check)")


## The node: a strip of granite, a made-up player walking, sprinting and
## sneaking along it, another player, a fall and a sleeper.
static func _node(t) -> void:
	var w: VoxelWorld = t.world
	var strip := 40
	for i in strip:
		w.set_block(SITE.x + i, SITE.y, SITE.z, VoxelDefs.GRANITE)
		w.set_block(SITE.x + i, SITE.y + 1, SITE.z, VoxelDefs.AIR)
		w.set_block(SITE.x + i, SITE.y + 2, SITE.z, VoxelDefs.AIR)
	var node := Footsteps.new()
	t.root.add_child(node)
	node.setup(t.authority, 1)
	var y := float(SITE.y + 1)
	var z := SITE.z + 0.5
	var walk := _walk(node, 2, 4.3, false, 20.0, y, z, SITE.x + 0.5)
	var sprint := _walk(node, 2, 6.8, false, 20.0, y, z, SITE.x + 0.5)
	var sneak := _walk(node, 2, 1.5, true, 20.0, y, z, SITE.x + 0.5)
	t.check(absi(walk - 10) <= 1 and absi(sprint - 8) <= 1 and absi(sneak - 18) <= 1,
		"over 20 m: about 10 steps walking, 8 sprinting, 18 sneaking (got %d, %d, %d)" % [walk, sprint, sneak])
	t.check(not node.captions().is_empty() and node.captions()[0] == "Footsteps", "another player's steps near you are captioned")
	t.check(_walk(node, 1, 0.0, false, 20.0, y, z, SITE.x + 0.5) == 0, "standing still is silent")
	var own := node.played
	node._heard = 0.0
	_walk(node, 1, 4.3, false, 10.0, y, z, SITE.x + 0.5)
	t.check(node.played > own and node.captions().is_empty(), "your own steps sound but aren't captioned")
	# Asleep, flying (no ground), and far away.
	var asleep := node.played
	_walk(node, 2, 4.3, false, 10.0, y, z, SITE.x + 0.5, {"asleep": true})
	t.check(node.played == asleep, "someone asleep makes no steps")
	var flying := node.played
	_walk(node, 2, 4.3, false, 10.0, y + 3.0, z, SITE.x + 0.5)
	t.check(node.played == flying, "in the air there are no steps")
	# A jump over nothing: steps stop, and landing from 3 m sounds.
	node._track.erase(2)
	var before := node.played
	var p := {"pos": Vector3(SITE.x + 0.5, y + 3.0, z), "vitals": {}, "sneak": false}
	node._step_player(2, p, 12.0, 1.0 / 60.0)
	for i in 30:
		p["pos"] = Vector3(SITE.x + 0.5, y + 3.0 - 0.1 * i, z)
		node._step_player(2, p, 12.0, 1.0 / 60.0)
	p["pos"] = Vector3(SITE.x + 0.5, y, z)
	node._step_player(2, p, 12.0, 1.0 / 60.0)
	t.check(node.played == before + 1, "landing from a 3 m fall makes a sound (got %d)" % (node.played - before))
	node._track.erase(2)
	var tp := {"pos": Vector3(SITE.x + 0.5, y, z), "vitals": {}, "sneak": false}
	node._step_player(2, tp, 12.0, 1.0 / 60.0)
	var b2 := node.played
	tp["pos"] = Vector3(SITE.x + 30.5, y, z)
	node._step_player(2, tp, 12.0, 1.0 / 60.0)
	t.check(node.played == b2, "being moved by the game (a respawn) isn't walking")
	for i in strip:
		w.set_block(SITE.x + i, SITE.y, SITE.z, VoxelDefs.AIR)
	node.queue_free()
	var amb := Ambience.new()
	t.root.add_child(amb)
	amb.setup(t.authority, 1)
	t.check(amb.footsteps != null and amb.footsteps.get_parent() == amb and amb.footsteps.pid == 1,
		"Ambience makes the footsteps and passes on who the local player is")
	amb.queue_free()


## Walk player `id` `metres` along the strip at `mps` and return the steps made.
static func _walk(node: Footsteps, id: int, mps: float, sneak: bool, metres: float, y: float, z: float, x0: float, vitals := {}) -> int:
	node._track.erase(id)
	var before := node.played
	var p := {"pos": Vector3(x0, y, z), "vitals": vitals, "sneak": sneak}
	node._step_player(id, p, 12.0, 1.0 / 60.0)
	var frames := int(metres / maxf(mps, 0.001) * 60.0) if mps > 0.0 else 120
	for i in frames:
		p["pos"] = Vector3(x0 + mps * float(i + 1) / 60.0, y, z)
		node._step_player(id, p, 12.0, 1.0 / 60.0)
	return node.played - before
