extends RefCounted
## Smoke checks for the season's look (Block, question 202: autumn leaf
## colour, bare branches, winter stages) and what winter stands give (Block,
## question 411: dead stalks give fibre, nothing to eat). Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test. Turns seasons on and puts the fixed climate back.

const DORMANT := ["nettle", "cattail", "reeds", "rushes", "hazel_coppice", "willow"]


## The first hour of season `si` (0 spring .. 3 winter) of the first year
## after the start, plus `frac` of the season, at midday.
static func _at(si: int, frac: float) -> float:
	var day := 24.0
	var sd := Calendar.season_days()
	var spring1 := (sd * 4.0 - Calendar.day_of_year(0.0)) * day   # the first full spring
	return spring1 + (float(si) + frac) * sd * day + 12.0


static func run(t, site: Vector3i) -> void:
	print("-- season look: leaf colour, bare trees, winter stands")
	var a: GameAuthority = t.authority
	var saved_h: float = a.clock.hours
	var c := SeasonLook.cfg()
	t.check(SeasonLook.state(_at(2, 0.5), 0.0) == Vector4.ZERO, "in a fixed climate (tests) the trees stay in summer leaf")
	t.check(ProjectSettings.has_setting("shader_globals/season_look"), "the season_look shader global is declared in project.godot")
	Climate.set_fixed(false)
	var summer := SeasonLook.state(_at(1, 0.3), 0.0)
	t.check(summer.x == 0.0 and summer.y == 0.0 and summer.z < 0.01, "early summer: full green leaf and green grass")
	var autumn := SeasonLook.state(_at(2, 0.5), 0.0)
	t.check(absf(autumn.x - 0.5) < 0.05 and autumn.y == 0.0, "mid autumn is halfway through the turn (%.2f)" % autumn.x)
	t.check(SeasonLook.state(_at(2, 0.5), 30.0).x > autumn.x + 0.05, "further north the leaves turn sooner")
	var winter := SeasonLook.state(_at(3, 0.5), 0.0)
	t.check(winter.x == 1.0 and absf(winter.z - float(c["dry"]["winter"])) < 0.001, "winter: bare trees and straw grass")
	t.check(SeasonLook.state(_at(0, 0.0), 0.0).y > 0.95, "the spring starts bare")
	var leafy := SeasonLook.state(_at(0, float(c["leaf_out"]) + 0.01), 0.0)
	t.check(leafy.y == 0.0 and leafy.x == 0.0, "the leaves are out by leaf_out of the spring")
	# Deciduous species, and the built-tree crown table in the shader kept in step.
	var shader_text := FileAccess.get_file_as_string("res://scripts/entities/entity_textured.gdshader")
	for sp in ["birch", "oak", "elm", "beech", "linden", "ash", "maple", "hornbeam", "crab_apple", "wild_cherry"]:
		var lp := SeasonLook.leaf_params(sp)
		t.check(not lp.is_empty() and int(lp["code"]) > 0, "%s drops its leaves" % sp)
		if lp.is_empty():
			continue
		var col: Color = lp["autumn_col"]
		var turn: Vector4 = lp["turn"]
		var vc := "vec3(%s, %s, %s)" % [str(snappedf(col.r, 0.01)), str(snappedf(col.g, 0.01)), str(snappedf(col.b, 0.01))]
		var vt := "vec4(%s, %s, %s, %s)" % [str(snappedf(turn.x, 0.01)), str(snappedf(turn.y, 0.01)), str(snappedf(turn.z, 0.01)), str(snappedf(turn.w, 0.01))]
		t.check(shader_text.contains(vc) and shader_text.contains(vt), "entity_textured.gdshader's %s colours match data/climate.json (%s %s)" % [sp, vc, vt])
	t.check(SeasonLook.leaf_params("pine").is_empty() and SeasonLook.leaf_params("spruce").is_empty(), "pines and spruces stay green")
	# Spring growth (Kyle, 2026-12-19): fresh leaves and the evergreens' shoots.
	var sc: Dictionary = c["spring"]
	t.check(SeasonLook.state(_at(0, 0.3), 0.0).w == 1.0, "early spring: full spring growth")
	var fade := SeasonLook.state(_at(1, float(sc["summer_by"]) * 0.5), 0.0).w
	t.check(fade > 0.0 and fade < 1.0, "it fades out in early summer (%.2f)" % fade)
	t.check(SeasonLook.state(_at(1, 0.6), 0.0).w == 0.0 and SeasonLook.state(_at(2, 0.5), 0.0).w == 0.0
		and SeasonLook.state(_at(3, 0.5), 0.0).w == 0.0, "no spring growth from midsummer to the end of winter")
	t.check(SeasonLook.state(_at(0, float(sc["fresh_until"]) + 0.3), 30.0).w > SeasonLook.state(_at(0, float(sc["fresh_until"]) + 0.3), 0.0).w,
		"further north the spring growth comes later")
	var codes := {}
	for sp in ["birch", "oak", "elm", "pine", "spruce", "yew", "beech", "linden", "ash", "maple", "hornbeam", "crab_apple", "wild_cherry"]:
		codes[SeasonLook.crown_code(sp)] = sp
	t.check(codes.size() == 13 and not codes.has(0), "every built species has its own crown code (%s)" % str(codes))
	for sp in ["pine", "spruce", "yew"]:
		t.check(SeasonLook.crown_code(sp) >= 4 and SeasonLook.crown_code(sp) <= 6, "%s gets spring shoots, not autumn colour" % sp)
	var inc := FileAccess.get_file_as_string("res://scripts/world/season.gdshaderinc")
	var lc: Array = sc["lift_cards"]
	var tc: Array = sc["tip_colour"]
	var lg: Array = sc["lift_grass"]
	var consts := {
		"SPRING_HUE = %s;" % str(float(sc["hue"])): "hue",
		"SPRING_LIFT_CARDS = vec3(%s, %s, %s);" % [str(float(lc[0])), str(float(lc[1])), str(float(lc[2]))]: "lift_cards",
		"SPRING_LIFT_GRASS = vec3(%s, %s, %s);" % [str(float(lg[0])), str(float(lg[1])), str(float(lg[2]))]: "lift_grass",
		"SPRING_TIP = vec3(%s, %s, %s) / 255.0;" % [str(float(tc[0])), str(float(tc[1])), str(float(tc[2]))]: "tip_colour",
		"SPRING_TIP_STRENGTH = %s;" % str(float(sc["tip_strength"])): "tip_strength",
		"SPRING_TIP_PX = %s;" % str(float(sc["tip_px"])): "tip_px",
		"SPRING_TIP_CELL = %s;" % str(float(sc["tip_cell"])): "tip_cell",
		"SPRING_TIP_SHARE = %s;" % str(float(sc["tip_share"])): "tip_share",
		"SPRING_SPECK_CELL = %s;" % str(float(sc["speck_cell"])): "speck_cell",
		"SPRING_SPECK_SHARE = %s;" % str(float(sc["speck_share"])): "speck_share",
		"SPRING_SPECK_STRENGTH = %s;" % str(float(sc["speck_strength"])): "speck_strength",
	}
	for k in consts:
		t.check(inc.contains(k), "season.gdshaderinc's spring %s matches data/climate.json (%s)" % [consts[k], k])
	# Question 910 (Block, 2026-12-20): grass blocks and tall grass green up
	# brighter through the early spring too, lifted before they dry.
	t.check(float(lg[1]) > 1.0 and float(lg[2]) >= 1.0 and float(lg[0]) > 0.0,
		"spring grass is lifted brighter (%s)" % str(lg))
	for f in ["res://scripts/world/blocks.gdshader", "res://scripts/world/grass_sway.gdshaderinc"]:
		t.check(FileAccess.get_file_as_string(f).contains("season_dry(season_spring_grass("),
			"%s greens up in spring before it dries" % f.get_file())
	var ml := SeasonLook.model_lift()
	t.check(ml.y > 1.0 and ml.z >= 1.0 and ml.x > 0.0, "pack oaks and birches get a brighter spring too (%s)" % str(ml))
	# Winter stages of the plants, with their art.
	var winter_h := _at(3, 0.5)
	var summer_h := _at(1, 0.5)
	var pos := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	for sp in DORMANT:
		var e := Gathering.make_plant(sp, pos)
		e.erase("sown_h")
		t.check(PlantGrowth.stage(e, winter_h) == "dormant" and PlantGrowth.stage(e, summer_h) != "dormant",
			"%s stands die back for the winter and grow again" % sp)
		t.check(BlockTextures.entity_variants("plant.%s_dormant" % sp) == 2, "%s has two winter looks" % sp)
	# Question 411: a dead winter nettle gives retted stalks and nothing to eat.
	var ne := Gathering.make_plant("nettle", pos)
	ne.erase("sown_h")
	var wg := Gathering.plant_gives(ne, winter_h)
	var sg := Gathering.plant_gives(ne, summer_h)
	t.check(wg.size() == 1 and String(wg[0]["item"]) == "nettle_stalks" and String(wg[0]["condition"]) == "retted",
		"a winter nettle gives only dead stalks, retted by the weather")
	t.check(sg.size() == 2, "a summer nettle still gives stalks and tops")
	var id := a.entities.add(ne)
	a.clock.hours = winter_h
	var tops0 := a.count_item(1, "nettle_tops")
	var stalks0 := a.count_item(1, "nettle_stalks")
	var res := Gathering.gather_plant(a, 1, id, a.entities.get_entity(id))
	t.check(res.get("ok", false) and a.count_item(1, "nettle_tops") == tops0 and a.count_item(1, "nettle_stalks") > stalks0,
		"gathering it in winter takes the stalks, no tops (%s)" % str(res))
	a.entities.remove(id)
	Climate.set_fixed(true)
	a.clock.hours = saved_h
