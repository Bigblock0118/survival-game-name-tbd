extends RefCounted
## Smoke checks for the sea animals that hurt you (asked for by Kyle,
## 2026-12-24): lion's mane and moon jellyfish stinging swimmers, the common
## stingray lashing a wader who treads on it (and gliding off from one who
## shuffles), the conger eel biting, the weever's hidden sting, shoes and
## hides keeping stings off, and the pain easing with time (SeaDangers).
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test. Works in a column of water hung in the
## air high above the test site, put back after.

const KINDS := ["orca", "lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel"]


static func run(t) -> void:
	print("-- sea dangers: jellyfish, stingray, conger, weever")
	_data(t)
	var a: GameAuthority = t.authority
	var pl: Dictionary = a.players[1]
	var was_pos: Vector3 = pl["pos"]
	var was_vitals: Dictionary = (pl["vitals"] as Dictionary).duplicate(true)
	var was_sneak: bool = bool(pl.get("sneak", false))
	var was_h: float = a.clock.hours
	var site: Vector3 = was_pos
	var x := floori(site.x * 2.0)
	var z := floori(site.z * 2.0)
	var y0 := floori((site.y + 40.0) * 2.0)
	var cells: Array[Vector3i] = []
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for i in 4:
				var c := Vector3i(x + dx, y0 + i, z + dz)
				if a.world.get_micro(c.x, c.y, c.z) == VoxelDefs.AIR:
					a.world.set_micro(c.x, c.y, c.z, VoxelDefs.WATER)
					cells.append(c)
	var feet := Vector3((x + 0.5) * 0.5, y0 * 0.5 + 0.05, (z + 0.5) * 0.5)
	pl["pos"] = feet
	t.check(PlayerSurvival.water_depth(a, 1) > 1.0, "the test stands in 2 m of water")
	_jelly(t, a, feet)
	_look(t)
	_stingray(t, a, feet)
	_conger(t, a, feet)
	_orca(t, a, feet)
	_guards(t, a)
	_eases(t, a)
	for c in cells:
		a.world.set_micro(c.x, c.y, c.z, VoxelDefs.AIR)
	pl["pos"] = was_pos
	pl["vitals"] = was_vitals
	pl["sneak"] = was_sneak
	a.clock.hours = was_h


static func _data(t) -> void:
	var sp: Dictionary = Animals.cfg("species")
	var ok := true
	for k in KINDS:
		var d: Dictionary = sp.get(k, {})
		if d.is_empty() or str(d.get("waters", "")) != "sea" or not (d.has("stings") or d.has("tips_canoes")) \
				or not AnimalModels.has_model(k) or Butchery.carcass_cfg(str(d.get("carcass", ""))).is_empty():
			ok = false
	t.check(ok, "the orca, jellyfish, stingray and conger are sea animals with models and carcasses")
	t.check((sp["lions_mane_jellyfish"]["months"] as Dictionary).has("sea") and (sp["common_stingray"]["months"] as Dictionary).has("sea"),
		"jellyfish and stingrays come inshore only in their summer months")
	var lion := float(sp["lions_mane_jellyfish"]["stings"]["damage"])
	var moon := float(sp["moon_jellyfish"]["stings"]["damage"])
	t.check(lion > moon * 5.0, "the lion's mane stings far harder than the moon jellyfish (%.1f vs %.1f)" % [lion, moon])
	var again := float(SeaDangers.cfg().get("again_mult", 1.0))
	t.check(lion * again * 6.0 < 100.0, "a lion's mane can't kill from full health even through a few stings (question 4708)")


static func _put(a: GameAuthority, sp: String, at: Vector3) -> Dictionary:
	var e := Animals.make(sp, at)
	a.entities.add(e)
	return e


static func _fresh(a: GameAuthority) -> Dictionary:
	var v := a.vitals(1)
	v["health"] = 100.0
	v.erase(SeaDangers.KEY)
	a.players[1]["sneak"] = false
	return v


static func _jelly(t, a: GameAuthority, feet: Vector3) -> void:
	var v := _fresh(a)
	var e := _put(a, "lions_mane_jellyfish", feet + Vector3(0.5, 0.8, 0.0))
	SeaDangers.touch(a, e)
	var h1 := Survival.health(v)
	t.check(h1 < 100.0 and SeaDangers.hurting(v), "a lion's mane drifting against a swimmer stings (health %.1f)" % h1)
	t.check(str(SeaDangers.effect(v).get("name", "")) == "Jellyfish stings" and not SeaDangers.effect(v).has("speed"),
		"the stings show as an effect that doesn't slow you")
	SeaDangers.touch(a, e)
	t.check(Survival.health(v) == h1, "it doesn't sting again at once (a pause between stings)")
	a.clock.hours += 0.1
	SeaDangers.touch(a, e)
	var h2 := Survival.health(v)
	t.check(h1 - h2 > (100.0 - h1) * 1.2, "a second sting while the first still hurts costs more (%.1f then %.1f)" % [100.0 - h1, h1 - h2])
	a.entities.remove(int(e["id"]))
	v = _fresh(a)
	var far := _put(a, "lions_mane_jellyfish", feet + Vector3(4.0, 0.8, 0.0))
	SeaDangers.touch(a, far)
	t.check(Survival.health(v) == 100.0, "a jellyfish a few metres off doesn't sting")
	a.entities.remove(int(far["id"]))
	v = _fresh(a)
	var moon := _put(a, "moon_jellyfish", feet + Vector3(0.3, 0.8, 0.0))
	SeaDangers.touch(a, moon)
	t.check(Survival.health(v) > 99.0, "a moon jellyfish barely stings (health %.1f)" % Survival.health(v))
	a.entities.remove(int(moon["id"]))


static func _stingray(t, a: GameAuthority, feet: Vector3) -> void:
	var v := _fresh(a)
	a.players[1]["sneak"] = true
	var e := _put(a, "common_stingray", feet + Vector3(1.2, 0.0, 0.0))
	SeaDangers.touch(a, e)
	t.check(Survival.health(v) == 100.0 and str(e["state"]) == "flee", "shuffling up (sneaking), the stingray glides off without striking")
	a.entities.remove(int(e["id"]))
	v = _fresh(a)
	var e2 := _put(a, "common_stingray", feet + Vector3(0.3, 0.0, 0.0))
	SeaDangers.touch(a, e2)
	var fx := SeaDangers.effect(v)
	t.check(Survival.health(v) < 95.0 and str(fx.get("name", "")) == "Stingray wound", "treading on a stingray, its spine lashes your foot (health %.1f)" % Survival.health(v))
	t.check(float(fx.get("speed", 1.0)) < 1.0 and not Survival.can_sprint(v), "the wound in your foot makes you limp")
	t.check(str(e2["state"]) == "flee", "and the ray swims off after")
	a.entities.remove(int(e2["id"]))


static func _conger(t, a: GameAuthority, feet: Vector3) -> void:
	var v := _fresh(a)
	var e := _put(a, "conger_eel", feet + Vector3(0.6, 0.2, 0.0))
	SeaDangers.touch(a, e)
	t.check(Survival.health(v) < 100.0 and str(SeaDangers.effect(v).get("name", "")) == "Eel bite", "a conger bites a swimmer who comes right up to its hole")
	a.entities.remove(int(e["id"]))
	v = _fresh(a)
	var pl: Dictionary = a.players[1]
	var was: Vector3 = pl["pos"]
	pl["pos"] = was + Vector3(0, 60, 0)   # out of the water, in the air above
	var dry := _put(a, "conger_eel", pl["pos"] + Vector3(0.5, 0, 0))
	SeaDangers.touch(a, dry)
	t.check(Survival.health(v) == 100.0, "nothing stings or bites a player out of the water")
	a.entities.remove(int(dry["id"]))
	pl["pos"] = was


static func _orca(t, a: GameAuthority, feet: Vector3) -> void:
	var v := _fresh(a)
	var o := _put(a, "orca", feet + Vector3(1.0, 0.0, 0.0))
	SeaDangers.touch(a, o)
	t.check(Survival.health(v) == 100.0 and not SeaDangers.hurting(v), "an orca swimming right by a swimmer leaves them alone (question 4707)")
	var p := _put(a, "harbour_porpoise", feet + Vector3(12.0, 0.0, 0.0))
	o.erase("hunt_h")
	SeaDangers.touch(a, o)
	t.check(str(p["state"]) == "flee", "porpoises flee from an orca pod")
	a.entities.remove(int(p["id"]))
	# A canoe beside it, with the player in it: a sure tip, then a pause.
	var canoe := {"type": "canoe", "pos": feet + Vector3(0.5, 0.0, 0.0), "rider": 1, "yaw": 0.0}
	var cid := a.entities.add(canoe)
	a.players[1]["boat"] = cid
	t.check(not Canoes.riding(a, 1).is_empty(), "the player sits in the test canoe")
	var tc: Dictionary = Animals.spec("orca")["tips_canoes"]
	var was := float(tc["chance"])
	tc["chance"] = 1.0
	o.erase("tip_h")
	SeaDangers.touch(a, o)
	t.check(Canoes.riding(a, 1).is_empty() and not a.players[1].has("boat"), "an orca passing under a canoe can tip its paddler out into the sea")
	canoe["rider"] = 1
	a.players[1]["boat"] = cid
	SeaDangers.touch(a, o)
	t.check(not Canoes.riding(a, 1).is_empty(), "and doesn't do it again straight away")
	tc["chance"] = was
	a.players[1].erase("boat")
	a.entities.remove(cid)
	a.entities.remove(int(o["id"]))


static func _guards(t, a: GameAuthority) -> void:
	var v := _fresh(a)
	var inv := a.inventory(1)
	var had: Array = (inv.get("worn", []) as Array).duplicate(true)
	inv["worn"] = []   # barefoot (the test player may start in clothes)
	t.check(SeaDangers.feet_guard(a, 1, "weever") == 0.0, "barefoot, nothing keeps a weever's spines off")
	var d1 := SeaDangers.sting(a, 1, "weever", 6.0, "weever")
	t.check(d1 > 0.0 and str(SeaDangers.effect(v).get("name", "")) == "Weever sting", "a weever stings a bare foot")
	inv["worn"] = [{"item": "foot_wraps", "count": 1}]
	t.check(SeaDangers.feet_guard(a, 1, "weever") >= 1.0 and SeaDangers.feet_guard(a, 1, "stingray") > 0.0
		and SeaDangers.feet_guard(a, 1, "stingray") < 1.0, "shoes keep all of a weever's sting off and some of a stingray's")
	_fresh(a)
	t.check(SeaDangers.sting(a, 1, "weever", 6.0, "weever") == 0.0, "in shoes, no weever sting")
	inv["worn"] = had
	_fresh(a)
	SeaDangers.step_wading(a, 1, 500.0)
	t.check(Survival.health(a.vitals(1)) == 100.0, "no weever off the sea (the test water is not the sea)")


## Jellyfish are hard to see (Kyle, 2026-12-28): see-through parts that fade
## by the water over them, near and in the joined far mesh alike.
static func _look(t) -> void:
	for k in ["moon_jellyfish", "lions_mane_jellyfish"]:
		var e := {"type": "animal", "species": k, "id": 1}
		var model := AnimalModels.build(e)
		var glass: Array[ShaderMaterial] = []
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if AnimalModels.is_glass(mi.material_override):
				glass.append(mi.material_override)
		var was := float(glass[0].get_shader_parameter("surface_y")) if not glass.is_empty() else 0.0
		AnimalModels.set_sea_surface(12.5)
		var ok := glass.size() > 4
		for m in glass:
			ok = ok and float(m.get_shader_parameter("surface_y")) == 12.5 and m.render_priority > 0
		t.check(ok, "%s: its clear parts are drawn after the sea and know how high it stands" % k)
		var far := AnimalFar.mesh_for(e)
		var clear := 0
		for i in far.get_surface_count():
			if AnimalModels.is_glass(far.surface_get_material(i)):
				clear += 1
		t.check(clear >= 2, "%s: from far off it stays see-through (%d clear surfaces)" % [k, clear])
		AnimalModels.set_sea_surface(was)
		model.free()


static func _eases(t, a: GameAuthority) -> void:
	var v := _fresh(a)
	SeaDangers.sting(a, 1, "stingray", 14.0, "common_stingray")
	var hours := float(SeaDangers.kind("stingray")["hours"])
	var ev := SeaDangers.step(v, hours * 0.5)
	t.check(ev.is_empty() and SeaDangers.hurting(v), "half way through, the wound still hurts")
	ev = SeaDangers.step(v, hours)
	t.check(not SeaDangers.hurting(v) and ev.size() == 1 and SeaDangers.effect(v).is_empty(), "then it eases, and says so")
	_fresh(a)
