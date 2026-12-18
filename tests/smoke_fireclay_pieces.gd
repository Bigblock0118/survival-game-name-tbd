extends RefCounted
## Smoke checks for the fireclay cooking pot and fireclay bricks (asked for by
## Block, 2026-12-18, question 633): the pot lasts far longer over flames than
## a clay pot (FirePots), and bricks laid flat make a brick hearth
## (BrickHearths). Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Fireclay cooking pot and bricks (Block, question 633)")
	var a: GameAuthority = t.authority
	# Recipes and items.
	var pr: Dictionary = GameData.recipe("unfired_fireclay_pot")
	t.check(Coiling.is_coil(pr) and Coiling.validate("unfired_fireclay_pot", pr).is_empty() and str(pr.get("input", "")) == "fireclay"
		and Pottery.clay_of("unfired_fireclay_pot") == 3, "the fireclay pot is coiled from 3 fireclay")
	t.check(str(Pottery.gdef("unfired_fireclay_pot").get("fires_into", "")) == "fireclay_pot" and Boiling.fireproof(Quality.make_stack("fireclay_pot")),
		"it fires into a fireclay cooking pot that stands the flames")
	var br: Dictionary = GameData.recipe("unfired_fireclay_brick")
	var uses := 1
	for sg in br.get("stages", []):
		uses += int((sg.get("uses", {}) as Dictionary).get("fireclay", 0))
	t.check(str(br.get("input", "")) == "fireclay" and uses == 3 and str(Pottery.gdef("unfired_fireclay_brick").get("fires_into", "")) == "fireclay_brick",
		"a fireclay brick is kneaded from 3 fireclay and fired like a pot")
	t.check(ItemDefs.places_shape("fireclay_brick") == GameData.voxel_id("FIRECLAY_PAVING"), "a fired brick lays as brick paving")
	t.check(PotModels.has_shape("brick") and EntityViews.SCATTER_SHAPES.has("brick") and EntityViews.shape_of("fireclay_brick") == "brick",
		"bricks have their own box model")

	# Wear over the flames: fireclay lasts about four times as long.
	var clay := Quality.make_stack("clay_pot")
	var fc := Quality.make_stack("fireclay_pot")
	t.check(FirePots.life_h(clay) > 0.0 and FirePots.life_h(fc) >= 3.5 * FirePots.life_h(clay),
		"a fireclay pot lasts about four times as long over flames as a clay pot (%.0f h vs %.0f h)" % [FirePots.life_h(fc), FirePots.life_h(clay)])
	var hard := clay.duplicate(true)
	hard["fire_hard"] = true
	t.check(FirePots.life_h(hard) > FirePots.life_h(clay), "a hard-fired pot lasts longer than an ordinary one")
	var pos := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	var e := Fires.make_fire(pos)
	e["stage"] = "fuel"
	e["burn_h"] = 5.0
	var st := Quality.make_stack("clay_pot")
	st["water_l"] = 1.0
	e["pot"] = {"stack": st, "food": [], "heat_h": 0.0}
	Boiling.step(e, 1.0)
	t.check(Boiling.has_pot(e) and float(st.get(FirePots.KEY, 0.0)) > 0.99, "an hour over the flames marks the pot")
	e["stage"] = "embers"
	Boiling.step(e, 1.0)
	t.check(absf(float(st[FirePots.KEY]) - 1.0) < 0.001, "on embers alone it doesn't wear")
	e["stage"] = "fuel"
	st[FirePots.KEY] = FirePots.life_h(st) * 0.9
	t.check(FirePots.tag(st) != "", "a pot near the end of its life says it will crack soon")
	var texts := Boiling.step(e, FirePots.life_h(st) * 0.2)
	t.check(not Boiling.has_pot(e) and not texts.is_empty(), "a clay pot worn out by the flames cracks")
	var st2 := Quality.make_stack("fireclay_pot")
	st2["water_l"] = 1.0
	e["pot"] = {"stack": st2, "food": [], "heat_h": 0.0}
	Boiling.step(e, FirePots.life_h(clay) * 1.1)
	t.check(Boiling.has_pot(e), "a fireclay pot is still whole after the time that cracks a clay pot")

	# A brick hearth.
	var w: VoxelWorld = t.world
	var bx := site.x + 3
	var bz := site.z + 3
	var by := site.y + 1
	var saved: int = w.get_block(bx, by, bz)
	w.set_block(bx, by, bz, GameData.voxel_id("FIRECLAY_PAVING"))
	var top := Vector3(bx + 0.5, by + 1.0 / 16.0, bz + 0.5)
	t.check(Fires.on_hearth(a, top), "a fire on fireclay bricks is on a hearth")
	t.check(BrickHearths.embers_mult({"hearth": true, "brick_hearth": true}) > BrickHearths.embers_mult({"hearth": true})
		and BrickHearths.embers_mult({"hearth": true}) > BrickHearths.embers_mult({}), "embers last longer on bricks than on shale, and on shale than bare ground")
	w.set_block(bx, by, bz, saved)
	var f := {"brick_hearth": true}
	t.check(BrickHearths.firing_level(f, 0.7) > 0.7 and BrickHearths.firing_level({}, 0.7) == 0.7, "a brick hearth fires pots hotter")
	var piece := {"stack": Quality.make_stack("unfired_pot"), "dry_at": 1.0}
	var c0 := Pottery.crack_chance(piece)
	piece["brick"] = true
	t.check(Pottery.crack_chance(piece) < c0, "pots fired on a brick hearth crack less (%.2f vs %.2f)" % [Pottery.crack_chance(piece), c0])
