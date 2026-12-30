extends RefCounted
## Smoke checks for farm and herd work by hand (Block, 2026-12-29; SeedCast,
## Sheaves, HandMilking, WoolPluck, HerdCalm; docs/design/farm-work-by-hand.md).
## Found by tests/step_finder.gd.

const R := 4

static func run(t) -> void:
	print("-- Sowing, sheaves, milking and wool by hand")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(300, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the plots")
	if site == Vector3i(-1, -1, -1):
		return
	var p: Dictionary = a.players[1]
	var was := {"pos": p["pos"], "h": a.clock.hours, "frozen": a.survival_frozen, "wild": a.wildlife, "skill": (p.get("skills", {}) as Dictionary).duplicate(), "blocks": _level(a, site)}
	a.survival_frozen = true
	a.wildlife = false
	p["skills"] = {}
	t._clear_inv()
	t._put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	_sowing(t, a, site)
	_sheaves(t, a, site)
	_milking(t, a, site)
	_wool(t, a, site)
	_calm(t, a, site)
	_wired(t, a)
	for e: Dictionary in a.entities.within_xz(Vector3(site) + Vector3(0.5, 1, 0.5), R + 2.0, ["plant", "item", "animal"]):
		a.entities.remove(int(e["id"]))
	for b: Vector3i in was["blocks"]:
		a.world.set_block(b.x, b.y, b.z, was["blocks"][b])
	p["skills"] = was["skill"]
	p.erase(HandMilking.KEY)
	a.clock.hours = was["h"]
	a.survival_frozen = was["frozen"]
	a.wildlife = was["wild"]
	t._clear_inv()
	a.update_player_position(1, was["pos"])


static func _level(a: GameAuthority, s: Vector3i) -> Dictionary:
	var out := {}
	for x in range(-R, R + 1):
		for z in range(-R, R + 1):
			for y in range(-1, 4):
				var b := Vector3i(s.x + x, s.y + y, s.z + z)
				out[b] = a.world.get_block_raw(b.x, b.y, b.z)
				a.world.set_block(b.x, b.y, b.z, VoxelDefs.GRASS if y == 0 else (BlockRegistry.id("dirt") if y < 0 else VoxelDefs.AIR))
	for e: Dictionary in a.entities.within_xz(Vector3(s) + Vector3(0.5, 1, 0.5), R + 1.0, ["plant", "item", "log", "tree", "animal"]):
		a.entities.remove(int(e["id"]))
	return out


## Enough time since the last stroke for the next.
static func _rested(a: GameAuthority) -> void:
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000


static func _cast(a: GameAuthority, b: Vector3i, k: int) -> Dictionary:
	_rested(a)
	return a.request_farm_work(1, "sow", {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i.UP, "position": SeedCast.spot(b, k)})


static func _sowing(t, a: GameAuthority, s: Vector3i) -> void:
	var b := Vector3i(s.x, s.y, s.z)
	var b2 := b + Vector3i(1, 0, 0)
	for q in [b, b2]:
		a.world.set_block(q.x, q.y, q.z, Farming.tilled_id())
	a.give(1, "einkorn_grain", 5)
	t._select("einkorn_grain")
	var r := _cast(a, b, 0)
	var e := SeedCast.crop_at(a, b)
	t.check(r.get("action", "") == "sow" and e.get("cast", []) == [0] and a.count_item(1, "einkorn_grain") == 3,
		"the first cast takes the plot's 2 grains and covers the patch aimed at (%s)" % str(r))
	t.check(SeedCast.unsprouted(e) and SeedCast.crop_note(a, e).contains("Three patches are bare"), "only seed lies on the soil, and three patches read as bare")
	r = _cast(a, b, 0)
	t.check(r.get("reason", "") == "spot" and e["cast"] == [0], "seed is not cast twice on one patch")
	for k in [1, 2]:
		_cast(a, b, k)
	t.check(e["cast"] == [0, 1, 2] and a.count_item(1, "einkorn_grain") == 3, "the next casts go on with the same seed, at no more cost")
	t.check(absf(SeedCast.yield_mult(e) - 0.9335) < 0.01 and SeedCast.yield_mult({}) == 1.0, "one gap costs a fifteenth of the harvest, a crop from an older save nothing (%.3f)" % SeedCast.yield_mult(e))
	t.check(SeedCast.yield_mult({"cast": [0]}) >= 0.795, "a plot with three gaps gives a fifth less (%.3f)" % SeedCast.yield_mult({"cast": [0]}))
	a.clock.hours += 30.0
	r = _cast(a, b, 3)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("too late"), "a day later the gap can't be filled (%s)" % str(r.get("reason", "")))
	a.clock.hours -= 30.0
	r = _cast(a, b, 3)
	t.check(r.get("ok", false) and SeedCast.yield_mult(e) == 1.0 and SeedCast.crop_note(a, e) == "", "filled the same day, the crop is even")
	r = _cast(a, b, 1)
	t.check(not r.get("ok", false), "a sown plot takes no more seed")
	# A practised hand covers more with one cast.
	a.players[1]["skills"][SeedCast.SKILL] = 100000.0
	var said: Array[String] = []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	r = _cast(a, b2, 0)
	a.feedback.disconnect(hear)
	t.check(not said.any(func(x: String) -> bool: return x.begins_with("You sow")), "sweeping on to the next plot doesn't tell of the soil again")
	var e2 := SeedCast.crop_at(a, b2)
	t.check(int(r.get("patches", 0)) == HandMoves.pace(a.skill_level(1, SeedCast.SKILL)) and int(r["patches"]) > 1, "a practised hand covers %d patches with one cast" % int(r.get("patches", 0)))
	a.players[1]["skills"].erase(SeedCast.SKILL)
	# The last of the seed: the emptied hand still sows the plot it was taken for, and no other.
	t._clear_inv()
	var b3 := b + Vector3i(0, 0, 1)
	a.world.set_block(b3.x, b3.y, b3.z, Farming.tilled_id())
	a.world.set_block(b3.x, b3.y + 1, b3.z, VoxelDefs.AIR)
	a.give(1, "einkorn_grain", 2)
	t._select("einkorn_grain")
	var casts := range(4).map(func(k: int) -> bool: return _cast(a, b3, k).get("ok", false))
	var e3 := SeedCast.crop_at(a, b3)
	t.check(casts == [true, true, true, true] and SeedCast.yield_mult(e3) == 1.0 and a.count_item(1, "einkorn_grain") == 0,
		"the last two grains still sow their whole plot from an empty hand (%s)" % [casts])
	t.check(not a.players[1].has(SeedCast.LEFT) and not _cast(a, b2, 3).get("ok", false), "an empty hand fills no other plot")
	a.entities.remove(int(e3["id"]))
	# Seen by everyone from the crop itself.
	var v := SeedViews.new()
	v.authority = a
	v.multimesh = MultiMesh.new()
	v.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	v.multimesh.use_colors = true
	v.refresh(Vector3(b))
	t.check(v.multimesh.instance_count == SeedViews.PER_PATCH * (4 + (e2["cast"] as Array).size()), "seed is drawn on each patch that was sown (%d grains)" % v.multimesh.instance_count)
	e["g"] = 0.2
	e2["g"] = 0.2
	v.refresh(Vector3(b))
	t.check(v.multimesh.instance_count == 0 and not SeedCast.unsprouted(e), "once the shoots are up the seed is gone")
	var grown := float(e["g"])
	e["g"] = 0.02
	e["browsed"] = {"by": "red_deer", "h": a.clock.hours}
	t.check(not SeedCast.unsprouted(e), "a crop deer bit back to the ground isn't seed again")
	e["g"] = grown
	e.erase("browsed")
	v.free()
	var st := SeedCast.stand({"cast": [0, 1]})
	t.check((st[0] as Vector3).is_equal_approx(Vector3(0, 0, -0.25)) and float(st[1]) < 0.8, "a crop with gaps stands over the patches that were sown")
	_fills_plot(t)
	t._clear_inv()


## Close up a crop has a stand on each patch sown, reaching the plot's edges
## (Block, 2026-12-29: "crops should fill out the tilled fields more").
static func _fills_plot(t) -> void:
	var one := Transform3D(Basis(), Vector3(0.5, 1.0, 0.5))
	for sp in ["emmer", "wild_barley", "pea", "lentil", "flax", "nettle"]:
		for stage in ["young", "mature"]:
			var paths: Array = BlockTextures.model("plant.%s_%s" % [sp, stage])["near"]
			var e := {"type": "plant", "species": sp, "crop": true, "id": 77, "pos": Vector3(0.5, 1.0, 0.5), "g": 0.5}
			var parts := CropStands.near_parts(e, paths, str(paths[0]), one)
			var box := AABB()
			for p: Array in parts.slice(0, 4):
				var b := (p[1][0] as Transform3D) * VoxelItems.mesh(str(p[0]).trim_prefix(VoxelItems.PATH)).get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
			t.check(parts.size() == 5 and box.size.x > 0.78 and box.size.z > 0.78 and box.size.x < 1.5 and box.size.z < 1.5,
				"a %s %s crop fills its plot (%.2f by %.2f m)" % [stage, sp, box.size.x, box.size.z])
	var e := {"type": "plant", "species": "emmer", "crop": true, "id": 77, "pos": Vector3(0.5, 1.0, 0.5), "g": 0.5, "cast": [0, 3]}
	var two := CropStands.near_parts(e, ["voxel:plant.emmer_mature_1"], "voxel:plant.emmer_mature_1", one)
	t.check(two.size() == 3 and (two[0][1][0] as Transform3D).origin.x < 0.4 and (two[1][1][0] as Transform3D).origin.x > 0.6, "patches left bare stay bare")
	t.check(float(two[0][3]) == CropStands.NEAR_M and float(two[2][2]) < CropStands.NEAR_M and not CropStands.is_crop({"type": "plant", "species": "nettle"}),
		"past %d m it is one wide stand, and wild stands are as they were" % roundi(CropStands.NEAR_M))


static func _sheaves(t, a: GameAuthority, s: Vector3i) -> void:
	for g in ["einkorn", "barley", "emmer", "domestic_barley"]:
		var rec := GameData.recipe(g + "_sheaf")
		var it := GameData.item(g + "_sheaf")
		var dry := GameData.item(g + "_sheaf_dry")
		var ears := str(rec.get("input", ""))
		var ein := GameData.item(ears)
		var one: Dictionary = ein.get("threshes_into", {})
		var used := 1 + int((rec["stages"][0]["uses"] as Dictionary).get(ears, 0))
		var gt: Dictionary = it.get("threshes_into", {})
		var dt: Dictionary = dry.get("threshes_into", {})
		t.check(used == 8 and int(gt["count"]) == used and int(dt["count"]) == used and gt["item"] == one["item"] and dt["item"] == one["item"] \
			and int(gt["also"]["straw"]) == used * int(one["also"]["straw"]) and gt["also"] == dt["also"],
			"a %s sheaf threshes into just what its %d ears would" % [g, used])
		t.check(is_equal_approx(float(gt["work"]), float(one["work"]) * used) and is_equal_approx(float(dt["work"]), float(gt["work"]) * 2.0 / 3.0),
			"bound green it is as much work as loose ears, dry a third less")
		t.check(str(Sheaves.rule(g + "_sheaf").get("item", "")) == g + "_sheaf_dry" and Sheaves.rule(g + "_sheaf_dry").is_empty()
			and float(dry["weight"]) < float(it["weight"]) and is_equal_approx(float(it["weight"]), float(ein["weight"]) * used), "it dries into a lighter one")
		t.check(VoxelItems.has_model(g + "_sheaf") and VoxelItems.has_model(g + "_sheaf_dry") and BlockTextures.icon(g + "_sheaf") != null and BlockTextures.icon(g + "_sheaf_dry") != null, "both have their icon and model")
	t.check(not HandMoves.craft("einkorn_sheaf").is_empty(), "it is bound by hand")
	# It dries standing in the field, and rain sets it back.
	var fixed: bool = Climate.is_fixed()
	var at := Vector3(s.x + 0.5, s.y + 1, s.z - 1.5)
	var id := a._spawn_item(Quality.make_stack("einkorn_sheaf", 1), at)
	var e := a.entities.get_entity(id)
	t.check(Gathering.item_may_change(a, e), "a green sheaf on the ground is looked at as time passes")
	Climate.set_fixed(false)
	var before := Climate.weather_override()
	Climate.set_weather_override("cloudy")
	a.clock.hours += 12.0
	Sheaves.step(a, e, 12.0)
	var got := float(e.get("cure", 0.0))
	t.check(got > 6.0 and e["item"] == "einkorn_sheaf" and Sheaves.words(e).contains("% dry"), "half a dry day dries it by %.1f of 48 hours (%s)" % [got, Sheaves.words(e)])
	Climate.set_weather_override("heavy_rain")
	a.clock.hours += 6.0
	Sheaves.step(a, e, 6.0)
	t.check(float(e["cure"]) < got, "six hours of rain set it back to %.1f" % float(e["cure"]))
	Climate.set_weather_override("cloudy")
	e["cure"] = 40.0
	a.clock.hours += 12.0
	t.check(Sheaves.step(a, e, 12.0) and e["item"] == "einkorn_sheaf_dry" and not e.has("cure"), "dry through, it turns to a dry sheaf")
	Climate.set_weather_override(before)
	Climate.set_fixed(fixed)
	a.entities.remove(id)
	a.clock.hours -= 30.0
	# Saved seed keeps its line through the binding.
	var st := Quality.make_stack("einkorn_sheaf", 1)
	var better := Quality.make_stack("einkorn_ears", 6)
	Domestication.set_line(better, 2)
	Sheaves.keep_line(st, [Quality.make_stack("einkorn_ears", 2), better])
	t.check(Domestication.line_of(st) == 1, "a sheaf of mixed ears keeps the seed line they make together (%d)" % Domestication.line_of(st))


static func _kept(a: GameAuthority, species: String, at: Vector3) -> Dictionary:
	var e := Animals.make(species, at)
	e.merge({"kept": true, "owner": 1, "fed": 0.9, "health": 90.0, "born_h": a.clock.hours - 3000.0, "need_h": a.clock.hours, "yaw": 0.0}, true)
	return a.entities.get_entity(a.entities.add(e))


## One squeeze held for `s` seconds.
static func _squeeze(a: GameAuthority, at: Dictionary, s: float) -> Dictionary:
	var r := a.request_farm_work(1, "squeeze", at)
	if not r.get("ok", false):
		return r
	a.players[1][HandMilking.KEY]["at"] = int(a.now_ms.call()) - roundi(s * 1000.0)
	return a.request_farm_work(1, "let_go", at)


static func _milking(t, a: GameAuthority, s: Vector3i) -> void:
	var c := HandMilking.cfg()
	var goat := _kept(a, "goat", Vector3(s.x + 1.5, s.y + 1, s.z + 0.5))
	var id := int(goat["id"])
	var at := {"kind": "entity", "id": id}
	goat["birth_h"] = a.clock.hours - 48.0
	goat["milk_l"] = 1.0
	a.give(1, "bark_container", 1)
	t._select("bark_container")
	var pot = Inventory.held(a.inventory(1))
	var mark := float(c["mark_s"])
	var r := _squeeze(a, at, 0.15)
	t.check(r.get("action", "") == "squeeze_off" and r["early"] and Liquids.amount(pot) == 0.0 and float(goat["milk_l"]) == 1.0, "let go too soon, nothing comes and no milk is lost")
	r = _squeeze(a, at, mark)
	t.check(r.get("action", "") == "milk" and absf(Liquids.amount(pot) - 0.25) < 0.01, "let go at the mark, an eighth of a full udder squirts in (%.2f l)" % Liquids.amount(pot))
	t.check(HerdCalm.standing(a, goat), "the goat stands still while hands are on it")
	var n := 1
	while not r.get("done", false) and n < 20:
		r = _squeeze(a, at, mark + 0.1)
		n += 1
	t.check(n == 4 and absf(Liquids.amount(pot) - 1.0) < 0.01 and float(goat["milk_l"]) < 0.001, "%d squeezes milk a litre dry, as much as ever (%.2f l)" % [n, Liquids.amount(pot)])
	r = _squeeze(a, at, mark)
	t.check(str(r.get("reason", "")).contains("milked dry"), "then it is dry (%s)" % str(r.get("reason", "")))
	r = a.request_farm_work(1, "let_go", at)
	t.check(not r.get("ok", false), "letting go with nothing in the hand brings nothing")
	t.check(HandMilking.window(100.0) > HandMilking.window(0.0), "a practised hand has more leeway at the mark")
	# The vessel under the animal and the squirt into it, read from the animal.
	var views := MilkViews.new()
	views.setup(a, null)
	goat["milk_l"] = 1.0
	views.look(goat["pos"])
	t.check(views.get_child_count() == 0, "nothing stands under a goat nobody milks")
	goat["milk_l"] = 0.75
	views.look(goat["pos"])
	views._move(MilkViews.SQUIRT_S * 0.3)
	var seen: Dictionary = views._set.get(id, {"drops": []})
	t.check(views.get_child_count() == 1 and (seen["drops"] as Array).any(func(d: Node3D) -> bool: return d.visible), "when its milk goes down, a vessel stands there and milk squirts in")
	views._move(MilkViews.KEEP_S + 0.1)
	t.check(views._set.is_empty(), "the vessel is gone soon after the last squeeze")
	views.free()
	# The bar.
	var cue := MilkCue.new()
	goat["milk_l"] = 1.0
	goat.erase("fret")
	cue.step(a, 1, at, mark, 0.016)
	t.check(cue.on() and cue.ready and absf(cue.mark - mark / float(c["full_s"])) < 0.001 and str(cue.box()[1]) == "Let go", "the bar shows the mark and says when to let go")
	cue.step(a, 1, {}, -1.0, 0.016)
	t.check(not cue.on(), "looking away puts the bar away")
	a.entities.remove(id)
	t._clear_inv()


static func _wool(t, a: GameAuthority, s: Vector3i) -> void:
	var h := a.clock.hours
	for i in 24:   # to a day of the moult
		if Husbandry.wool_cfg("sheep")["seasons"].has(Calendar.season(a.clock.hours)):
			break
		a.clock.hours += 24.0 * 7.0
	var sheep := _kept(a, "sheep", Vector3(s.x + 1.5, s.y + 1, s.z + 0.5))
	var id := int(sheep["id"])
	sheep["wool_h"] = a.clock.hours - 24.0 * 80.0
	t.check(Husbandry.wool_ready(a, sheep), "the sheep's wool is loose")
	var plain := AnimalModels.look_key(sheep)
	t.check(WoolPluck.step(a, sheep) and AnimalModels.look_key(sheep) != plain, "loose tufts show on it")
	# Aim: a look at a tuft from the side finds it, and one from the far side does not.
	var eye := (sheep["pos"] as Vector3) + Vector3(1.8, 1.4, 0.0)
	var goal := WoolTufts.place(sheep) * WoolTufts.spot(1)
	var got := WoolTufts.aim(sheep, eye, (goal - eye).normalized())
	t.check(int(got.get("spot", -1)) == 1 and not got["bare"], "looking at a tuft finds it")
	var far_side := WoolTufts.place(sheep) * WoolTufts.spot(7)
	t.check(int(WoolTufts.aim(sheep, eye, (far_side - eye).normalized()).get("spot", -1)) != 7, "the far flank is out of reach: walk round")
	var r := {}
	var n := 0
	for k in range(WoolTufts.count()):
		_rested(a)
		r = a.request_farm_work(1, "pluck", {"kind": "entity", "id": id, "spot": k})
		n += 1 if r.get("action", "") == "pluck" else 0
		if k == 7:
			t.check(a.count_item(1, "raw_wool") == 2 and WoolPluck.done(sheep).size() == 8, "half the tufts give half the wool")
			_rested(a)
			t.check(a.request_farm_work(1, "pluck", {"kind": "entity", "id": id, "spot": 0}).get("reason", "") == "spot", "a tuft is plucked once")
	t.check(n == WoolTufts.count() and r.get("done", false) and a.count_item(1, "raw_wool") == int(Husbandry.wool_cfg("sheep")["count"]), "a whole fleece gives %d wool, as it always did" % a.count_item(1, "raw_wool"))
	t.check(not Husbandry.wool_ready(a, sheep) and not sheep.has("tufts") and AnimalModels.look_key(sheep) == plain, "then it has no loose wool left this year")
	var body := Node3D.new()
	WoolTufts.dress(body, {"moult": true, "tufts": [0, 1, 2]})
	t.check(body.get_child_count() == 2 + 3 + 3 * (WoolTufts.count() - 3), "loose tufts hang off the coat, the winter coat lies on each flank and the short coat shows where tufts are gone")
	body.free()
	a.entities.remove(id)
	a.clock.hours = h
	t._clear_inv()


static func _calm(t, a: GameAuthority, s: Vector3i) -> void:
	var goat := _kept(a, "goat", Vector3(s.x + 1.5, s.y + 1, s.z + 0.5))
	var id := int(goat["id"])
	goat["birth_h"] = a.clock.hours - 48.0
	goat["milk_l"] = 1.5
	a.give(1, "bark_container", 1)
	t._select("bark_container")
	var at := {"kind": "entity", "id": id}
	var r := {}
	var n := 0
	while not r.get("away", false) and n < 12:
		r = _squeeze(a, at, 0.1)
		n += 1
	t.check(n >= 2 and n <= 5 and HerdCalm.wary(a, goat) and not HerdCalm.standing(a, goat), "after %d clumsy squeezes the goat steps away" % n)
	t.check(is_equal_approx(float(goat["milk_l"]), 1.5), "its milk is still there")
	r = _squeeze(a, at, float(HandMilking.cfg()["mark_s"]))
	t.check(str(r.get("reason", "")).contains("restless"), "it won't be touched until it calms down (%s)" % str(r.get("reason", "")))
	a.clock.hours += float(HerdCalm.cfg()["wary_h"]) + 0.01
	r = _squeeze(a, at, float(HandMilking.cfg()["mark_s"]))
	t.check(r.get("action", "") == "milk", "a few minutes later it stands again")
	a.clock.hours += 2.0
	t.check(HerdCalm.fret(a, goat) == 0.0, "left in peace it forgets")
	var calm := HerdCalm.patience(a, 1, goat)
	goat["tame"] = 1.0
	t.check(HerdCalm.patience(a, 1, goat) > calm, "a tamer animal puts up with more")
	a.entities.remove(id)
	t._clear_inv()


static func _wired(t, a: GameAuthority) -> void:
	for m in ["sow", "milk", "pluck"]:
		t.check(ActionMotions.has_motion(m), "the hands have a motion for it: %s" % m)
	t.check(ActionMotions.pick("hands", "gather", "sow") == "sow" and ActionMotions.pick("hands", "gather", "squeeze") == "milk" and ActionMotions.pick("hands", "gather") == "gather", "other players see each job's own motion")
	for e in ["sowing", "sheaves", "milking", "wool_plucking"]:
		t.check(GuideBook.exists("entry:" + e), "the guide has a page: %s" % e)
	for k in ["sow_by_hand", "sheaves", "milking", "wool_plucking"]:
		t.check((GameData.tips().get("tips", GameData.tips()) as Dictionary).has(k), "a first-time tip: %s" % k)
	t.check((GameData.skill_cfg()["names"] as Dictionary).has("farm") and (GameData.skill_cfg()["names"] as Dictionary).has("herd"), "farm work and herd work are skills")
	t.check(a.request_farm_work(1, "nonsense", {}).get("ok", true) == false, "an unknown kind of work is refused")
