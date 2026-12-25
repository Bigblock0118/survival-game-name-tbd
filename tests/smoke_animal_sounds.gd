extends RefCounted
## Smoke checks for animal sounds (asked for by Block, playtest 2026-12-19):
## the files, the data, which events and calls sound when, footsteps, pitch,
## muffling and the node hearing a real animal bolt and die. Kept in its own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


## Sounds no free (CC0) recording was found for: still made by
## tools/audio/make_animals.py (listed in assets/sounds/animals/SOURCES.md).
const GENERATED := ["beaver_slap", "goat_snort", "hare_scream"]
## Recorded sounds with fewer than four free recordings found: how many they have.
const SHORT := {"hare_thump": 2}


static func run(t) -> void:
	print("-- animal sounds: calls, alarms, footsteps")
	_files(t)
	_bears(t)
	_validate(t)
	_events(t)
	_calls(t)
	_steps_pitch_share(t)
	_node(t)
	_far_howls(t)


static func _files(t) -> void:
	var c := AnimalSounds.cfg()
	var ones := 0
	var short := true
	for f in c["sounds"]:
		var all_load := true
		for v in AnimalSounds.files_of(str(f)):
			var s := AnimalSounds.load_sound(str(v), false)
			all_load = all_load and s != null
			if s != null:
				short = short and s.get_length() > 0.1 and s.get_length() < 9.0
		if all_load:
			ones += 1
	t.check(ones == (c["sounds"] as Dictionary).size() and ones >= 30 and short,
		"all %d animal call, alarm and pain sounds load, each a few seconds at most" % ones)
	var loops := 0
	var looped := true
	for g in c["gaits"]:
		for k in ["run", "walk"]:
			var f := str(c["gaits"][g][k])
			if f == "":
				continue
			var s := AnimalSounds.load_sound(f, true) as AudioStreamWAV
			if s != null:
				loops += 1
				looped = looped and s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.get_length() >= 1.5
	t.check(loops == 5 and looped, "the five footstep sounds (hooves, paws, a hare bounding) load as loops")
	var plain := AnimalSounds.load_sound("run_hooves", false) as AudioStreamWAV
	t.check(plain != null and plain.loop_mode == AudioStreamWAV.LOOP_DISABLED, "loading a loop doesn't change the shared sound file")
	# Recorded clips, four to a sound so calls don't repeat (Kyle, 2026-12-24),
	# except the few sounds no free recording was found for (GENERATED).
	var four := true
	var short_of := []
	var ogg := true
	for f in c["sounds"]:
		var fs := AnimalSounds.files_of(str(f))
		if str(f) in GENERATED:
			continue
		var distinct := {}
		for v in fs:
			distinct[str(v)] = true
			var st := AnimalSounds.load_sound(str(v), false)
			ogg = ogg and st is AudioStreamOggVorbis
		var want: int = SHORT.get(str(f), 4)
		if fs.size() != want or distinct.size() != want:
			four = false
			short_of.append(str(f))
	t.check(four, "every recorded animal sound picks from four clips (the hare's thump two), so calls don't repeat (wrong: %s)" % ", ".join(short_of))
	t.check(ogg, "and the clips are Ogg Vorbis, a few kB a second")
	var gen := true
	for f in GENERATED:
		gen = gen and c["sounds"].has(f) and AnimalSounds.files_of(f) == [f] and AnimalSounds.load_sound(f, false) is AudioStreamWAV
	t.check(gen, "the sounds with no free recording yet (%s) are still the generated ones" % ", ".join(GENERATED))


## Bears have their own recorded sounds (question 1333, decided by Block), not the boar's.
static func _bears(t) -> void:
	var sp: Dictionary = AnimalSounds.cfg()["species"]["bear"]
	var own := true
	for ev in ["alert", "alarm", "charge", "hurt", "death"]:
		own = own and str(sp[ev]).begins_with("bear_") and AnimalSounds.load_sound(AnimalSounds.files_of(str(sp[ev]))[0], false) != null
	var growls := AnimalSounds.files_of("bear_growl")
	t.check(own and growls.size() == 4 and AnimalSounds.load_sound(growls[3], false) != null and str(sp["calls"][0]["sound"]) == "bear_growl",
		"a bear huffs, growls and roars with its own recordings (four growls to pick from), not the boar's grunts")
	var cap := true
	for s in ["bear_growl", "bear_huff", "bear_roar"]:
		cap = cap and str(AnimalSounds.sound_cfg(s)["caption"]).begins_with("Bear ")
	t.check(cap, "and each is captioned as the bear's")


static func _validate(t) -> void:
	var errs: Array[String] = []
	AnimalSounds.validate(GameData.sound(), {"species": GameData.animals_cfg("species")}, errs)
	t.check(errs.is_empty(), "sound.json's animal section passes its checks (%s)" % [errs])
	var bad := GameData.sound().duplicate(true)
	bad["animals"]["species"]["unicorn"] = {"gait": "wheels", "alarm": "neigh"}
	var be: Array[String] = []
	AnimalSounds.validate(bad, {"species": GameData.animals_cfg("species")}, be)
	t.check(be.size() >= 3, "a made-up species, gait and sound are caught at startup (%d errors)" % be.size())
	var every := true
	for sp in GameData.animals_cfg("species"):
		every = every and not AnimalSounds.species_cfg(str(sp)).is_empty()
	t.check(every, "every species on the map has its sounds")


static func _events(t) -> void:
	var e := {"species": "red_deer", "state": "flee", "hits": 0, "bite_h": -1.0}
	t.check(AnimalSounds.events({}, e).is_empty(), "an animal heard for the first time makes no state sound")
	var idle := {"state": "idle", "hits": 0, "bite_h": -1.0}
	t.check(AnimalSounds.events(idle, e) == ["alarm"], "an animal bolting sounds its alarm")
	t.check(AnimalSounds.events(e, e).is_empty(), "still fleeing: no second alarm")
	var hit := e.duplicate()
	hit["hits"] = 1
	hit["bite_h"] = 5.0
	t.check(AnimalSounds.events(e, hit) == ["hurt"], "a hit is heard as hurt (not as the bite timer it resets)")
	var w := {"species": "wolf", "state": "hunt", "hits": 0, "bite_h": 5.0}
	t.check(AnimalSounds.events({"state": "hunt", "hits": 0, "bite_h": 4.0}, w) == ["bite"], "a wolf biting is heard")
	t.check(AnimalSounds.events({"state": "idle", "hits": 0, "bite_h": 5.0}, w) == ["charge"], "a wolf closing in is heard (its growl)")
	t.check(AnimalSounds.events({"state": "chase", "hits": 0, "bite_h": 5.0}, w).is_empty(), "already closing in: no second growl")
	t.check(AnimalSounds.events(idle, {"state": "alert", "hits": 0, "bite_h": -1.0}) == ["alert"], "an animal stopping to watch is heard")
	t.check(AnimalSounds.sounds_for("red_deer", "alarm") == ["deer_bark"] and AnimalSounds.sounds_for("duck", "alarm") == ["duck_alarm", "wings_flap"]
		and AnimalSounds.sounds_for("boar", "hurt") == ["boar_squeal"] and AnimalSounds.sounds_for("trout", "alarm") == ["fish_splash"]
		and AnimalSounds.sounds_for("hare", "alarm").is_empty(),
		"each species has its own sounds: deer bark, ducks quack and take off, a boar squeals, fish splash, a hare bolts silently")


static func _calls(t) -> void:
	var stag := {"species": "red_deer", "state": "idle"}
	t.check(AnimalSounds.pick_call(stag, 20.0, "autumn", 30.0, 0.25, 0.0) == "deer_roar", "a red deer stag roars at dusk in the autumn rut")
	t.check(AnimalSounds.pick_call(stag, 20.0, "spring", 30.0, 0.25, 0.0) != "deer_roar", "no roaring outside the rut")
	t.check(AnimalSounds.pick_call(stag, 20.0, "autumn", 30.0, 0.25, 0.99) == "", "calls are only now and then")
	var wolf := {"species": "wolf", "state": "idle"}
	t.check(AnimalSounds.pick_call(wolf, 22.0, "winter", 50.0, 0.25, 0.0) == "wolf_howl" and AnimalSounds.pick_call(wolf, 12.0, "winter", 50.0, 0.25, 0.0) == "",
		"wolves howl at night, not at noon")
	var hunting := {"species": "wolf", "state": "hunt"}
	t.check(AnimalSounds.pick_call(hunting, 12.0, "winter", 8.0, 0.25, 0.0) == "wolf_growl" and AnimalSounds.pick_call(hunting, 12.0, "winter", 30.0, 0.25, 0.0) == "",
		"a wolf closing in growls when it is near")
	var dog := {"species": "wolf", "state": "idle", "kept": true}
	t.check(AnimalSounds.pick_call(dog, 22.0, "winter", 10.0, 0.25, 0.0) == "", "a kept wolf doesn't howl like a wild one")
	var ewe := {"species": "sheep", "state": "idle", "kept": true}
	t.check(AnimalSounds.pick_call(ewe, 12.0, "summer", 10.0, 0.25, 0.0).begins_with("sheep_baa"), "penned sheep bleat")
	var bolting := {"species": "sheep", "state": "flee"}
	t.check(AnimalSounds.pick_call(bolting, 12.0, "summer", 10.0, 0.25, 0.0) == "", "no idle calls while fleeing")
	t.check(AnimalSounds.pick_call({"species": "hare", "state": "idle"}, 22.0, "summer", 5.0, 0.25, 0.0) == "", "hares have no calls")
	var sheep_rate := 0.0
	for c in AnimalSounds.species_cfg("sheep")["calls"]:
		sheep_rate += float(c["per_min"])
	t.check(sheep_rate > 0.2 and sheep_rate < 3.0, "a sheep calls about %.1f times a minute" % sheep_rate)


static func _steps_pitch_share(t) -> void:
	var deer := {"species": "red_deer", "state": "flee"}
	t.check(AnimalSounds.gait_sound(deer, 10.0) == "run_hooves" and AnimalSounds.gait_sound(deer, 40.0) == "",
		"a deer galloping off is heard within the run distance")
	var walker := {"species": "red_deer", "state": "walk"}
	t.check(AnimalSounds.gait_sound(walker, 5.0) == "walk_hooves" and AnimalSounds.gait_sound(walker, 15.0) == "",
		"a deer walking is heard only close by")
	t.check(AnimalSounds.gait_sound({"species": "wolf", "state": "hunt"}, 10.0) == "run_paws"
		and AnimalSounds.gait_sound({"species": "hare", "state": "flee"}, 10.0) == "run_hop"
		and AnimalSounds.gait_sound({"species": "wolf", "state": "stalk"}, 5.0) == ""
		and AnimalSounds.gait_sound({"species": "trout", "state": "flee"}, 3.0) == "",
		"wolves run on paws, hares bound, a stalking fox or wolf is silent, fish have no footsteps")
	var red := AnimalSounds.pitch_of({"species": "red_deer"})
	var roe := AnimalSounds.pitch_of({"species": "roe_deer"})
	var lamb := AnimalSounds.pitch_of({"species": "sheep", "young": true})
	t.check(roe > red and lamb > AnimalSounds.pitch_of({"species": "sheep"}), "roe deer sound higher than red deer, lambs higher than sheep")
	var open := {"structure": "none", "under": false}
	t.check(AnimalSounds.share_for(open, {"outside": 1.0}) == 1.0
		and AnimalSounds.share_for({"structure": "shelter", "under": false}, {"outside": 1.0}) < 0.6
		and AnimalSounds.share_for({"structure": "none", "under": true}, {"outside": 1.0}) < 0.2
		and AnimalSounds.share_for(open, {"outside": 0.12}) < 0.2,
		"animals outside are muffled indoors, under water and deep in a cave")


static func _node(t) -> void:
	var a: GameAuthority = t.authority
	var ear: Vector3 = a.players[1]["pos"]
	var node := AnimalSounds.new()
	t.root.add_child(node)
	node.setup(a, 1)
	var deer := Animals.make("red_deer", ear + Vector3(6, 0, 0))
	var id := a.entities.add(deer)
	var e: Dictionary = a.entities.entities[id]
	node._listen(0.25)
	e["state"] = "flee"
	node._listen(0.25)
	t.check(node.captions().has("Deer barking"), "a real deer bolting near the player barks (captions: %s)" % [node.captions()])
	t.check(node._step_id.has(id), "its hoofbeats follow it as it runs")
	var pos: Vector3 = e["pos"]
	a.entities.remove(id)
	var cid := a.entities.add({"type": "carcass", "species": "red_deer", "kind": "red_deer", "pos": pos, "yaw": 0.0})
	node._heard.clear()
	node._listen(0.25)
	t.check(node.captions().has("Deer bleating") and not node._step_id.has(id), "killed, it gives a last cry where its carcass lies and its footsteps stop")
	node.share = 0.0
	node._heard.clear()
	var hare := Animals.make("hare", ear + Vector3(4, 0, 0))
	var hid := a.entities.add(hare)
	node._listen(0.25)
	(a.entities.entities[hid] as Dictionary)["hits"] = 1
	node._listen(0.25)
	t.check(node.captions().is_empty(), "nothing is heard when the ear is shut off (share 0)")
	a.entities.remove(hid)
	a.entities.remove(cid)
	node.queue_free()


## Far-off howls on a wolf night, before the wolves are near (decided by
## Kyle, question 793), and the animals' own volume slider (question 791).
static func _far_howls(t) -> void:
	var far: Dictionary = AnimalSounds.cfg().get("far_howl", {})
	t.check(not far.is_empty() and str(far["species"]) == "wolf" and float(far["per_min"]) > 0.0
		and float(far["place_m"]) < float(AnimalSounds.sound_cfg("wolf_howl")["far_m"]), "far-off howls are set up for wolves, placed within earshot")
	var dt := 60.0 / float(far["per_min"])   # a check this long always rolls a howl
	t.check(AnimalSounds.far_howl(true, false, true, dt, 0.5) == "wolf_howl", "on a wolf night with no wolf near, a far-off howl sounds (a lone wolf's on the first nights)")
	var pack := {}
	for i in 20:
		pack[AnimalSounds.far_howl(true, false, false, dt, (i + 0.5) / 20.0)] = true
	t.check(pack.has("wolf_chorus") and pack.has("wolf_howl") and pack.size() == 2, "once packs come it is a pack's chorus or a howl")
	t.check(AnimalSounds.far_howl(false, false, true, dt, 0.5) == "", "no far-off howl on a night without wolves, or by day")
	t.check(AnimalSounds.far_howl(true, true, false, dt, 0.5) == "", "nor once a wolf is near: its own howls take over")
	var quick := float(AnimalSounds.cfg().get("check_s", 0.25))
	var hits := 0
	for i in 1000:
		if AnimalSounds.far_howl(true, false, false, quick, (i + 0.5) / 1000.0) != "":
			hits += 1
	t.check(hits >= 1 and hits <= 5, "about one check in %d rolls one (%.1f a minute)" % [roundi(60.0 / quick / float(far["per_min"])), float(far["per_min"])])
	var d1 := AnimalSounds.far_howl_dir(3, 0.5)
	var d2 := AnimalSounds.far_howl_dir(3, 0.0)
	var d3 := AnimalSounds.far_howl_dir(4, 0.5)
	t.check(t._approx(d1.length(), 1.0) and d1.y == 0.0 and rad_to_deg(d1.angle_to(d2)) <= float(far["spread_deg"]) + 0.5 and d1.angle_to(d2) > 0.01
		and d1.angle_to(d3) > 0.01, "a night's howls come from one side, give or take, and another night's from another")
	var bad := GameData.sound().duplicate(true)
	bad["animals"]["far_howl"]["pack_sounds"] = ["dragon_roar"]
	bad["animals"]["far_howl"]["place_m"] = 0.0
	var be: Array[String] = []
	AnimalSounds.validate(bad, {"species": GameData.animals_cfg("species")}, be)
	t.check(be.size() >= 2, "a far-off howl with an unknown sound or no distance is caught at startup")
	# The node, on a real wolf night.
	var a: GameAuthority = t.authority
	var spec := Animals.spec("wolf")
	var was_hours: float = a.clock.hours
	var night := -1
	for n in range(int(spec.get("first_day", 1)), 60):
		if WorldGenerator.hash3(n, 0, 0, Animals.SALT_NIGHT) < float(spec["night_chance"]):
			night = n
			break
	a.clock.hours = float(spec["night_from"]) + 24.0 * night + 2.0
	t.check(night >= 0 and Animals.night_on(a, "wolf"), "found a wolf night for the test (night %d)" % (night + 1))
	GameSettings.apply_audio()   # makes the buses, as main does at startup
	var node := AnimalSounds.new()
	t.root.add_child(node)
	node.setup(a, 1)
	var ear: Vector3 = a.players[1]["pos"]
	for w in a.entities.within_xz(ear, 200.0, ["animal"]):
		if str(w["species"]) == "wolf":
			a.entities.remove(int(w["id"]))
	node._far_howl(far, "wolf", ear, false, dt * 2.0)
	var cap := str(far["caption"])
	var voice: AudioStreamPlayer3D = node._voices[posmod(node._next - 1, node._voices.size())]
	t.check(node.captions().has(cap) and voice.stream != null and t._approx(Vector2(voice.global_position.x - ear.x, voice.global_position.z - ear.z).length(), float(far["place_m"]))
		and voice.bus == GameSettings.BUS_ANIMALS,
		"on a wolf night the node plays a far-off howl %d m away, captioned \"%s\"" % [roundi(float(far["place_m"])), cap])
	t.check(voice.volume_db < float(AnimalSounds.sound_cfg("wolf_howl")["db"]), "quieter than a wolf howling nearby")
	node._heard.clear()
	node._far_howl(far, "wolf", ear, true, dt * 2.0)
	t.check(not node.captions().has(cap), "and stops once a wolf is near")
	a.clock.hours = float(spec["night_from"]) + 24.0 * night - 8.0
	node._far_howl(far, "wolf", ear, false, dt * 2.0)
	t.check(not node.captions().has(cap), "none by day")
	a.clock.hours = was_hours
	node.queue_free()
