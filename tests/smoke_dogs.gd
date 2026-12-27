extends RefCounted
## Smoke checks for dogs, step one (Block, question 95508, 2026-12-27: a dog
## follows, stays to guard, warns, goes hungry and leaves, and fights to
## only to defend you or the camp (Block, question 95509 (a)); Dogs).
## A found step (tests/step_finder.gd): it finds its own site.


static func run(t) -> void:
	print("-- Dogs: follow, stay and guard, warn, hunger, defend")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the dog tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	a.survival_frozen = true
	var said: Array[String] = []
	var listen := func(pid: int, text: String) -> void:
		if pid == 1:
			said.append(text)
	a.feedback.connect(listen)
	var gy := w.surface_block_y(site.x + 2, site.z + 2) + 1.0
	var at := Vector3(site.x + 2.5, gy, site.z + 2.5)
	t._stand(at)
	var made: Array[int] = []

	# Data: the dog's rules are known.
	var dc: Dictionary = Dogs.cfg()
	t.check(Dogs.fights() == "defend" and (dc["warns"] as Array).has("wolf") and (dc["warns"] as Array).has("bear"),
		"a dog fights only to defend and warns of wolves and bears (data; Block, question 95509 (a))")

	var dog := _dog(a, at + Vector3(1.5, 0, 0))
	var did := int(dog["id"])
	made.append(did)
	t.check(Husbandry.is_dog(dog) and Dogs.mode(dog) == Dogs.MODE_FOLLOW and Dogs.on_duty(dog), "a fed dog starts out following")

	# E by its owner: stay, then follow again.
	var r := a.request_interact(1, {"kind": "entity", "id": did})
	t.check(r.get("action", "") == "dog_stay" and Dogs.mode(dog) == Dogs.MODE_STAY and dog.has("stay_at") and Husbandry.dog_near(a, at),
		"E on your dog tells it to stay and guard the spot (%s)" % str(r))
	t.check(Husbandry.describe(dog).contains("guarding"), "the target box says it is guarding (%s)" % Husbandry.describe(dog))
	# Staying, it doesn't follow a player walking off.
	t._stand(at + Vector3(0, 0, 12))
	dog["look_h"] = a.clock.hours + 100.0
	var spot: Vector3 = dog["stay_at"]
	for i in 40:
		Husbandry.step_move(a, dog, 0.1)
	t.check(Vector2((dog["pos"] as Vector3).x - spot.x, (dog["pos"] as Vector3).z - spot.z).length() <= float(dc["stay_m"]) + 1.0,
		"a dog told to stay keeps to its spot when you walk off")
	t._stand(dog["pos"] + Vector3(0, 0, 1.5))
	r = a.request_interact(1, {"kind": "entity", "id": did})
	t._stand(dog["pos"] + Vector3(0, 0, 12))
	t.check(r.get("action", "") == "dog_follow" and Dogs.mode(dog) == Dogs.MODE_FOLLOW and not dog.has("stay_at"),
		"E again calls it to follow (%s)" % str(r))
	var d0 := (dog["pos"] as Vector3).distance_to(a.players[1]["pos"])
	for i in 40:
		Husbandry.step_move(a, dog, 0.1)
	var d1 := (dog["pos"] as Vector3).distance_to(a.players[1]["pos"])
	t.check(d1 < d0 - 2.0, "a following dog comes after you (%.1f m -> %.1f m)" % [d0, d1])

	# Someone else's E only reads it.
	dog["owner"] = 2
	r = Dogs.command(a, 1, did, dog)
	t.check(r.get("action", "") == "inspect" and Dogs.mode(dog) == Dogs.MODE_FOLLOW, "another player's E doesn't command your dog")
	dog["owner"] = 1

	# Gestures: Stop makes it stay, Come here calls it back.
	_reset_emotes(a)
	r = a.request_emote(1, "stop")
	t.check(r.get("ok", false) and Dogs.mode(dog) == Dogs.MODE_STAY, "the Stop gesture makes your dog stay (%s)" % str(r))
	_reset_emotes(a)
	said.clear()
	r = a.request_emote(1, "beckon")
	t.check(r.get("ok", false) and Dogs.mode(dog) == Dogs.MODE_FOLLOW and said.any(func(s: String) -> bool: return s.contains("comes running")),
		"the Come here gesture calls it to follow (%s)" % str(said))
	_reset_emotes(a)

	# Warning: a wild wolf within warn_m, further than a player notices it.
	var wolf := Animals.make("wolf", Vector3(dog["pos"].x + 20.0, gy, dog["pos"].z))
	var wid := a.entities.add(wolf)
	made.append(wid)
	dog.erase("look_h")
	dog.erase("warn_id")
	said.clear()
	Dogs._look(a, dog)
	t.check(dog["state"] == "growl" and int(dog["warn_id"]) == wid and said.any(func(s: String) -> bool: return s.contains("growls") and s.contains("wolf")),
		"a dog growls toward a wolf it senses and tells you (%s)" % str(said))
	t.check(AnimalSounds.events({"state": "idle"}, dog).has("charge"), "the growl is heard (its kind's growl)")
	said.clear()
	dog.erase("look_h")
	Dogs._look(a, dog)
	t.check(said.is_empty(), "it doesn't warn of the same wolf again straight away")
	var goat := Animals.make("goat", dog["pos"] + Vector3(5, 0, 0))
	goat["kept"] = true
	t.check(not Dogs.is_threat(goat) and Dogs.is_threat(wolf) and Dogs.is_threat(Animals.make("fox", at)), "kept animals are no threat; wolves and raiders are")

	# Defend: an idle wolf isn't fought, one hunting you is.
	dog["state"] = "idle"
	dog.erase("foe_pick_h")
	t.check(Dogs.pick_foe(a, dog).is_empty(), "a wolf that isn't after you isn't fought")
	wolf["pos"] = a.players[1]["pos"] + Vector3(3, 0, 0)
	a.entities.moved(wid)
	wolf["state"] = "hunt"
	var foe := Dogs.pick_foe(a, dog)
	t.check(int(foe.get("id", -1)) == wid, "a wolf hunting you within defend_m is the dog's foe")
	dc["fights"] = "never"
	t.check(Dogs.pick_foe(a, dog).is_empty(), "with fights 'never' it only warns (question 95509 (b))")
	dc["fights"] = "defend"
	var hp0 := float(wolf["hp"])
	var dh0 := float(dog["health"])
	Dogs.bite(a, dog, wolf)
	var ws := Animals.spec("wolf")
	t.check(is_equal_approx(float(wolf["hp"]), hp0 - float(ws["bite_damage"])) and is_equal_approx(float(dog["health"]), dh0 - float(ws["bite_damage"]) * float(dc["hurt_mult"])),
		"a bite each way: the wolf loses its kind's bite, the dog takes the wolf's bite x hurt_mult")
	Dogs.bite(a, dog, wolf)
	t.check(wolf["state"] == "flee", "two dog bites drive a wolf off (its flee_after_hits)")
	dog["foe"] = wid
	dog["state"] = "fight"
	Dogs._step_fight(a, dog, Animals.spec("wolf"), 0.1)
	t.check(not dog.has("foe") and dog["state"] == "idle", "the dog breaks off when its foe runs")
	# A kill leaves a carcass.
	var fox := Animals.make("fox", dog["pos"] + Vector3(1, 0, 0))
	fox["hp"] = 1.0
	var fid := a.entities.add(fox)
	Dogs.bite(a, dog, fox)
	t.check(a.entities.get_entity(fid).is_empty() and not a.entities.within_xz(fox["pos"], 1.0, ["carcass"]).is_empty(), "a foe killed by the dog leaves a carcass")
	for c in a.entities.within_xz(fox["pos"], 1.0, ["carcass"]):
		a.entities.remove(int(c["id"]))

	# Hunger: empty, it goes off; fed, it comes back; long hungry, it leaves.
	dog["fed"] = 0.01
	var hh := float(dog["health"])
	dog["need_h"] = a.clock.hours - 2.0
	said.clear()
	Husbandry.step(a, did, dog)
	t.check(Dogs.hungry(dog) and not Husbandry.dog_near(a, dog["pos"]) and is_equal_approx(float(dog["health"]), hh)
		and said.any(func(s: String) -> bool: return s.contains("hungry")),
		"an unfed dog goes off finding food: no guarding, no health lost, and you're told (%s)" % str(said))
	t._stand(dog["pos"] + Vector3(0, 0, 1.5))
	r = a.request_interact(1, {"kind": "entity", "id": did})
	t.check(r.get("action", "") == "inspect" and Dogs.mode(dog) == Dogs.MODE_FOLLOW, "a hungry dog won't take a command (%s)" % str(r))
	_reset_emotes(a)
	said.clear()
	a.request_emote(1, "stop")
	t.check(Dogs.mode(dog) == Dogs.MODE_FOLLOW and said.any(func(s: String) -> bool: return s.contains("doesn't come")), "or come to a gesture (%s)" % str(said))
	_reset_emotes(a)
	t.check(not Dogs.step_move(a, dog, 0.1), "a hungry dog doesn't follow (it forages like a kept animal)")
	dog["fed"] = 0.5
	dog["need_h"] = a.clock.hours - 1.0
	Husbandry.step(a, did, dog)
	t.check(Dogs.on_duty(dog) and not dog.has("hungry_h"), "fed again, it is back on duty")
	dog["fed"] = 0.0
	dog["hungry_h"] = float(dc["leave_h"]) - 1.0
	dog["need_h"] = a.clock.hours - 2.0
	said.clear()
	Husbandry.step(a, did, dog)
	t.check(a.entities.get_entity(did).is_empty() and said.any(func(s: String) -> bool: return s.contains("gone for good")),
		"a dog hungry for leave_h hours leaves for good (%s)" % str(said))

	# A dog can die fighting.
	var dog2 := _dog(a, at + Vector3(-1.5, 0, 0))
	made.append(int(dog2["id"]))
	dog2["health"] = 3.0
	var bear := Animals.make("bear", dog2["pos"] + Vector3(1, 0, 0))
	var bid := a.entities.add(bear)
	made.append(bid)
	said.clear()
	Dogs.bite(a, dog2, bear)
	t.check(a.entities.get_entity(int(dog2["id"])).is_empty() and said.any(func(s: String) -> bool: return s.contains("killed fighting")),
		"a dog badly hurt by a bear dies (a carcass) (%s)" % str(said))

	for id in made:
		if not a.entities.get_entity(id).is_empty():
			a.entities.remove(id)
	for c in a.entities.within_xz(at, 6.0, ["carcass"]):
		a.entities.remove(int(c["id"]))
	a.feedback.disconnect(listen)
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _dog(a: GameAuthority, p: Vector3) -> Dictionary:
	var e := Animals.make("wolf", p)
	e["kept"] = true
	e["owner"] = 1
	e["tame"] = 1.0
	e["fed"] = 0.8
	e["health"] = 100.0
	e["born_h"] = a.clock.hours - 24.0 * 30.0
	e["need_h"] = a.clock.hours
	e["manure_h"] = a.clock.hours
	a.entities.add(e)
	return e


## The emote gap is kept by real time: clear it so the next gesture counts.
static func _reset_emotes(a: GameAuthority) -> void:
	if a.has_meta(Emotes.META):
		a.remove_meta(Emotes.META)
