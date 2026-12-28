class_name Footsteps
extends Node
## Footsteps (asked for by Block, 2026-12-21; first draft): a sound for every
## step a player takes, by what is under their feet (grass, dirt, sand,
## gravel, stone, lying snow, wood, soft leaf litter and mats, shallow water,
## ice, swimming strokes) and how they move (sneaking is quiet and slow,
## sprinting loud and long), and a heavier sound when they land from a fall.
## Made by Ambience (its child) and played on its own Footsteps bus, so Options ->
## Sound -> Footsteps (and Master) set its volume (question 1301, decided by
## Block), and a cave's echo rings on it.
## Numbers in data/sound.json "footsteps"; every file in
## assets/sounds/footsteps/ is cut from a free CC0 recording (question 1300,
## decided by Block) by tools/audio/cut_footsteps.py; see SOURCES.md there.
##
## Client side only, like Ambience: it reads the players' positions the
## authority holds (the replica's on a co-op client, so everyone else's steps
## are heard too) and never changes them, so it needs no `request_*` and no
## co-op forwarding. The rules are static (`surface_for`, `surface_of_type`,
## `gait_of`, `step_sound`, `land_sound`, `ground_at`) so the smoke test can
## check them; the node only plays what they say.

const DIR := "res://assets/sounds/footsteps/"

var authority: GameAuthority
var pid := 1                # the local player: heard at their feet, the others fall off with distance

var _track := {}            # player id -> {"pos", "speed", "dist", "idle", "air", "top", "last"}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var _cache := {}            # file -> AudioStream (null when missing)
var _heard := 0.0           # seconds the caption stays (somebody else's steps)
var played := 0             # steps and landings sounded so far (the smoke test counts them)


static func cfg() -> Dictionary:
	return GameData.sound().get("footsteps", {})


static func load_sound(file: String) -> AudioStream:
	var path := DIR + file + ".wav"
	if file == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func setup(a: GameAuthority, player_id: int) -> void:
	name = "Footsteps"
	authority = a
	pid = player_id
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 13
	for i in int(cfg().get("voices", 6)):
		var p := AudioStreamPlayer3D.new()
		p.bus = GameSettings.BUS_FOOTSTEPS
		add_child(p)
		_voices.append(p)


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("footsteps", t0)   # F10 report: where frame time goes


func _process_step(delta: float) -> void:
	if authority == null or authority.world == null or delta <= 0.0:
		return
	_heard = maxf(0.0, _heard - delta)
	if not authority.players.has(pid):
		_track.clear()
		return
	var hours: float = authority.clock.hours if authority.clock != null else 0.0
	var ear: Vector3 = authority.players[pid]["pos"]
	var hear := float(cfg().get("hear_m", 32.0))
	for id in _track.keys():
		if not authority.players.has(id):
			_track.erase(id)
	for id in authority.players:
		var p: Dictionary = authority.players[id]
		if id != pid and (p["pos"] as Vector3).distance_to(ear) > hear:
			_track.erase(id)   # too far to hear: start afresh when they come near
			continue
		_step_player(int(id), p, hours, delta)


## One player this frame: their speed, whether they stand on something, and
## the step or landing it makes.
func _step_player(id: int, p: Dictionary, hours: float, delta: float) -> void:
	var c := cfg()
	var pos: Vector3 = p["pos"]
	var tr: Dictionary = _track.get(id, {})
	if tr.is_empty():
		_track[id] = {"pos": pos, "speed": 0.0, "dist": 0.0, "idle": 0.0, "air": 0.0, "top": pos.y, "last": -1}
		return
	_ice_sound(id, p, tr, pos)
	var moved := Vector2(pos.x - (tr["pos"] as Vector3).x, pos.z - (tr["pos"] as Vector3).z).length()
	tr["pos"] = pos
	if moved > float(c.get("teleport_m", 4.0)):   # respawned or moved by the game: nothing to hear
		tr["speed"] = 0.0
		tr["dist"] = 0.0
		tr["air"] = 0.0
		tr["top"] = pos.y
		return
	var vit: Dictionary = p.get("vitals", {})
	if bool(vit.get("asleep", false)):
		tr["speed"] = 0.0
		tr["dist"] = 0.0
		return
	tr["speed"] = lerpf(float(tr["speed"]), moved / delta, clampf(delta / maxf(float(c.get("smooth_s", 0.12)), 0.001), 0.0, 1.0))
	var ground := Footsteps.ground_at(authority.world, pos)
	if not bool(ground["known"]):
		return   # its chunk isn't loaded yet: never fill one from here
	var water := Swimming.surface_at(authority.world, pos)
	var swimming := water != -INF and Swimming.is_swimming(water, pos, bool(ground["grounded"]))
	var speed := float(tr["speed"])
	if not bool(ground["grounded"]):
		tr["air"] = float(tr["air"]) + delta
		tr["top"] = maxf(float(tr["top"]), pos.y)
		if swimming:
			tr["air"] = 0.0
			tr["top"] = pos.y
			_swim(id, tr, pos, speed, moved)
		return
	# On the ground: a landing first, then steps.
	var fell := float(tr["top"]) - pos.y
	var was_air := float(tr["air"])
	tr["air"] = 0.0
	tr["top"] = pos.y
	var surface := Footsteps.surface_for(authority.world, pos, hours, ground, water)
	if was_air >= float(c["land"]["air_s"]) and fell >= float(c["land"]["min_fall_m"]):
		_play(id, pos, Footsteps.land_sound(surface, fell, 0.5), surface)
		tr["dist"] = 0.0
		return
	var gait := Footsteps.gait_of(speed, bool(p.get("sneak", false)))
	if gait == "":
		tr["idle"] = float(tr["idle"]) + delta
		if float(tr["idle"]) >= float(c.get("idle_s", 0.3)):
			# Standing: the first step comes a little way into the next walk.
			tr["dist"] = float(c["gaits"]["walk"]["stride_m"]) * float(c.get("first_share", 0.6))
		return
	tr["idle"] = 0.0
	tr["dist"] = float(tr["dist"]) + moved
	var stride := float(c["gaits"][gait]["stride_m"])
	if float(tr["dist"]) < stride:
		return
	tr["dist"] = fmod(float(tr["dist"]), stride)
	var snd := Footsteps.step_sound(surface, gait, _pick_variant(tr, surface), _rng.randf_range(-1.0, 1.0))
	_play(id, pos, snd, surface)


## The ice creaking or breaking under a player (ThinIce counts them on the
## player): the ice step, low and loud, and the splash of going through.
func _ice_sound(id: int, p: Dictionary, tr: Dictionary, pos: Vector3) -> void:
	var now: Array = p.get("ice_sound", [0, ""])
	var was := int(tr.get("ice_n", -1))
	tr["ice_n"] = int(now[0])
	if was < 0 or was == int(now[0]):
		return
	var broke := str(now[1]) == "break"
	var snd := Footsteps.step_sound("ice", "sprint", _pick_variant(tr, "ice"), 0.0)
	if not snd.is_empty():
		snd["pitch"] = float(snd["pitch"]) * (0.4 if broke else 0.6)
		snd["db"] = float(snd["db"]) + (12.0 if broke else 8.0)
	_play(id, pos, snd, "ice")
	if broke:
		_play(id, pos, Footsteps.land_sound("wade", 3.0, 0.5), "wade")


## A swimming stroke every swim stride.
func _swim(id: int, tr: Dictionary, pos: Vector3, speed: float, moved: float) -> void:
	var c := cfg()
	if speed < float(c.get("min_mps", 0.7)):
		return
	tr["dist"] = float(tr["dist"]) + moved
	var stride := float(c["swim"]["stride_m"])
	if float(tr["dist"]) < stride:
		return
	tr["dist"] = fmod(float(tr["dist"]), stride)
	var snd := Footsteps.step_sound("swim", "swim", _pick_variant(tr, "swim"), _rng.randf_range(-1.0, 1.0))
	_play(id, pos, snd, "swim")


## A variant 1..variants, never the one this player's last step used.
func _pick_variant(tr: Dictionary, surface: String) -> int:
	var n := maxi(1, int(cfg().get("variants", 3)))
	var v := _rng.randi_range(1, n)
	if n > 1 and v == int(tr["last"]):
		v = v % n + 1
	tr["last"] = v
	return v


## Play a step or landing where the player stands.
func _play(id: int, pos: Vector3, snd: Dictionary, surface: String) -> void:
	if snd.is_empty():
		return
	var s := _stream(str(snd["file"]))
	if s == null:
		return
	var c := cfg()
	var p := _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = s
	WorldOrigin.place(p, pos + Vector3(0, 0.1, 0))
	p.volume_db = float(snd["db"])
	p.pitch_scale = float(snd["pitch"])
	var own := id == pid
	p.unit_size = float(c.get("own_unit_m", 10.0)) if own else float(c.get("remote_unit_m", 3.0))
	p.max_distance = float(c.get("hear_m", 32.0)) + 4.0
	p.play()
	played += 1
	if not own:
		_heard = float(c.get("caption_s", 1.2))


func _stream(file: String) -> AudioStream:
	if not _cache.has(file):
		_cache[file] = Footsteps.load_sound(file)
	return _cache[file]


## What the sound captions add: others' footsteps near you (never your own).
func captions() -> Array[String]:
	var out: Array[String] = []
	if _heard > 0.0:
		out.append(str(cfg().get("caption", "Footsteps")))
	return out


# --- rules (static) -----------------------------------------------------------

## A micro cell's material, or -1 when its chunk isn't loaded (never filled
## from here: see "Keep every frame short" in CLAUDE.md).
static func _cell(w: VoxelWorld, mx: int, my: int, mz: int) -> int:
	var ch = w.chunks.get(Vector3i(mx >> 5, my >> 5, mz >> 5))
	if ch == null or (ch as ChunkData).pending:
		return -1
	return w.get_micro(mx, my, mz)


## What a player at `pos` stands on: {"known" (the chunk is loaded),
## "grounded", "state" (the block state under the feet), "ice" (a frozen
## pond holds them)}. Solid cells and shapes (mats, beds, paving, slabs, posts)
## under the feet count; air and open water don't.
static func ground_at(w: VoxelWorld, pos: Vector3) -> Dictionary:
	var m := _cell(w, floori(pos.x * 2.0), floori((pos.y - 0.03) * 2.0), floori(pos.z * 2.0))
	if m < 0:
		return {"known": false, "grounded": false, "state": VoxelDefs.AIR, "ice": false}
	if VoxelDefs.solid(m) or VoxelDefs.is_shape(m):
		return {"known": true, "grounded": true, "state": m, "ice": false}
	if m == VoxelDefs.WATER and Ice.holds(w, floori(pos.x * 2.0), floori((pos.y - 0.03) * 2.0), floori(pos.z * 2.0)):
		return {"known": true, "grounded": true, "state": m, "ice": true}
	return {"known": true, "grounded": false, "state": m, "ice": false}


## The surface a step sounds like: ice, wading, lying snow, then the block.
static func surface_for(w: VoxelWorld, pos: Vector3, hours: float, ground: Dictionary, water := -INF) -> String:
	if bool(ground.get("ice", false)):
		return "ice"
	if water != -INF:
		return "wade"
	if Snow.lying_cm(w, pos, hours) >= float(Snow.cfg()["show_cm"]):
		return "snow"
	return surface_of_type(BlockRegistry.type_name(int(ground.get("state", VoxelDefs.AIR))))


## The surface a block type sounds like: the first rule in sound.json
## "footsteps" "blocks" with a token in the name, else the default.
static func surface_of_type(type_name: String) -> String:
	var c := cfg()
	for rule in c.get("blocks", []):
		for tok in rule[1]:
			if type_name.contains(str(tok)):
				return str(rule[0])
	return str(c.get("default_surface", "dirt"))


## How someone moves: "" (too slow to step), "sneak", "walk" or "sprint".
static func gait_of(speed: float, sneak: bool) -> String:
	var c := cfg()
	if speed < float(c.get("min_mps", 0.7)):
		return ""
	if sneak:
		return "sneak"
	return "sprint" if speed >= float(c.get("sprint_mps", 5.6)) else "walk"


## Files of a surface (ice uses stone's): "<like>_1" to "<like>_<variants>".
static func files_of(surface: String) -> Array[String]:
	var c := cfg()
	var like := str(c.get("surfaces", {}).get(surface, {}).get("like", surface))
	var out: Array[String] = []
	for i in range(1, int(c.get("variants", 3)) + 1):
		out.append("%s_%d" % [like, i])
	return out


## One step: {"file", "db" (surface + gait), "pitch"}. `variant` 1..variants,
## `jitter` -1..1 moves the pitch by pitch_jitter.
static func step_sound(surface: String, gait: String, variant: int, jitter: float) -> Dictionary:
	var c := cfg()
	var sc: Dictionary = c.get("surfaces", {}).get(surface, {})
	var files := files_of(surface)
	if sc.is_empty() or files.is_empty():
		return {}
	var gdb := float(c["swim"]["db"]) if gait == "swim" else float(c["gaits"][gait]["db"])
	return {"file": files[clampi(variant - 1, 0, files.size() - 1)], "db": float(sc["db"]) + gdb,
		"pitch": float(sc.get("pitch", 1.0)) * (1.0 + jitter * float(c.get("pitch_jitter", 0.06)))}


## A landing after a fall of `fall_m`: a heavy step, louder and lower the
## further it fell; {} under min_fall_m.
static func land_sound(surface: String, fall_m: float, jitter: float) -> Dictionary:
	var c := cfg()
	var l: Dictionary = c["land"]
	if fall_m < float(l["min_fall_m"]):
		return {}
	var k := clampf((fall_m - float(l["min_fall_m"])) / maxf(float(l["full_fall_m"]) - float(l["min_fall_m"]), 0.01), 0.0, 1.0)
	var snd := step_sound(surface, "walk", 1 + int(absf(jitter) * 2.99), 0.0)
	if snd.is_empty():
		return {}
	snd["db"] = float(snd["db"]) + lerpf(float(l["db"][0]), float(l["db"][1]), k)
	snd["pitch"] = float(snd["pitch"]) * lerpf(float(l["pitch"][0]), float(l["pitch"][1]), k)
	return snd


## data/sound.json "footsteps" (GameData, at startup): numbers in range, every
## rule and surface known, every sound file there, and every block type
## in blocks.json sounds like something.
static func validate(sd: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = sd.get("footsteps", {})
	if c.is_empty():
		errors.append("sound.json: missing section 'footsteps'")
		return
	var surfaces: Dictionary = c.get("surfaces", {})
	for g in ["sneak", "walk", "sprint"]:
		if float(c.get("gaits", {}).get(g, {}).get("stride_m", 0.0)) <= 0.0:
			errors.append("sound.json footsteps: gait '%s' needs a stride_m above 0" % g)
	if float(c.get("swim", {}).get("stride_m", 0.0)) <= 0.0:
		errors.append("sound.json footsteps: swim needs a stride_m above 0")
	if float(c.get("sprint_mps", 0.0)) <= float(c.get("min_mps", 0.0)):
		errors.append("sound.json footsteps: sprint_mps must be above min_mps")
	var land: Dictionary = c.get("land", {})
	if float(land.get("full_fall_m", 0.0)) <= float(land.get("min_fall_m", 1.0)):
		errors.append("sound.json footsteps land: full_fall_m must be above min_fall_m")
	for k in ["db", "pitch"]:
		if (land.get(k, []) as Array).size() != 2:
			errors.append("sound.json footsteps land: %s must be [at the least fall, at full_fall_m]" % k)
	var variants := int(c.get("variants", 0))
	if variants < 1:
		errors.append("sound.json footsteps: variants must be 1 or more")
	for s in surfaces:
		var like := str(surfaces[s].get("like", s))
		if not surfaces.has(like):
			errors.append("sound.json footsteps: surface '%s' is like unknown '%s'" % [s, like])
			continue
		for i in range(1, variants + 1):
			if not ResourceLoader.exists(DIR + "%s_%d.wav" % [like, i]):
				errors.append("sound.json footsteps: no sound file assets/sounds/footsteps/%s_%d.wav" % [like, i])
	for need in ["wade", "swim", "ice"]:
		if not surfaces.has(need):
			errors.append("sound.json footsteps: missing surface '%s'" % need)
	for rule in c.get("blocks", []):
		if not surfaces.has(str(rule[0])):
			errors.append("sound.json footsteps blocks: unknown surface '%s'" % rule[0])
	if not surfaces.has(str(c.get("default_surface", ""))):
		errors.append("sound.json footsteps: default_surface isn't a surface")
