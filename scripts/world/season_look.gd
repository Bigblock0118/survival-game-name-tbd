class_name SeasonLook
extends RefCounted
## The season's look (Block, question 202: "new art now": autumn leaf colour,
## bare branches, dead stalks; first draft). Numbers in data/climate.json
## "season_look". Look only: nothing reads it for gameplay, and like the
## weather it is worked out from the clock, so nothing is saved.
##
## `state(hours, lat)` is the shader global `season_look`
## (scripts/world/season.gdshaderinc): x autumn (0 to 1 over the autumn, 1
## through the winter), y bare from the winter (1 at its end, 0 once the
## spring's leaves are out), z grass dried to straw, w spring growth (fresh,
## brighter leaves and the evergreens' lime new shoots; asked for by Kyle,
## 2026-12-19: 1 through the early spring, gone by early summer). The colder north turns
## earlier in autumn and leafs out later in spring (`lat_days_per_deg`).
## A fixed climate (tests) is always in full summer leaf.


static func cfg() -> Dictionary:
	return GameData.climate("season_look")


static func state(hours: float, lat := 0.0) -> Vector4:
	if Climate.is_fixed():
		return Vector4.ZERO
	var c := cfg()
	var shift_h := lat * Calendar.year_day(float(c["lat_days_per_deg"])) * 24.0
	var autumn := _autumn(hours + shift_h)
	var bare := _bare(hours - shift_h)
	return Vector4(autumn, bare, _dry(hours + shift_h * 0.5), _fresh(hours - shift_h))


## 0 to 1 over the autumn, 1 in winter, 0 in spring and summer.
static func _autumn(h: float) -> float:
	match Calendar.season_index(h):
		2:
			return Calendar.season_frac(h)
		3:
			return 1.0
	return 0.0


## 1 in winter (left to the autumn), falling to 0 by `leaf_out` of the spring.
static func _bare(h: float) -> float:
	if Calendar.season_index(h) != 0:
		return 0.0
	return 1.0 - smoothstep(0.0, float(cfg()["leaf_out"]), Calendar.season_frac(h))


## Spring growth: 1 from the start of the spring to `fresh_until` of it,
## fading to 0 by `summer_by` of the summer.
static func _fresh(h: float) -> float:
	var c: Dictionary = cfg()["spring"]
	var f := Calendar.season_frac(h)
	match Calendar.season_index(h):
		0:
			return 1.0 - smoothstep(float(c["fresh_until"]), 1.0 + float(c["summer_by"]), f)
		1:
			return 1.0 - smoothstep(float(c["fresh_until"]) - 1.0, float(c["summer_by"]), f)
	return 0.0


## Grass dryness: greening through the early spring, a little dry late in
## summer, drying through the autumn, straw in winter.
static func _dry(h: float) -> float:
	var c: Dictionary = cfg()["dry"]
	var f := Calendar.season_frac(h)
	match Calendar.season_index(h):
		0:
			return float(c["winter"]) * (1.0 - smoothstep(0.0, float(c["green_by"]), f))
		1:
			return float(c["late_summer"]) * smoothstep(0.5, 1.0, f)
		2:
			return lerpf(float(c["late_summer"]), float(c["winter"]), f)
	return float(c["winter"])


## A deciduous species' look: {"autumn_col": Color, "turn": Vector4} (the
## autumn share when its leaves turn and when they fall), or empty for an
## evergreen species.
static func leaf_params(species: String) -> Dictionary:
	var sp: Dictionary = cfg()["deciduous"]
	if not sp.has(species):
		return {}
	var d: Dictionary = sp[species]
	var col: Array = d["colour"]
	var turn: Array = d["turn"]
	return {"autumn_col": Color(float(col[0]), float(col[1]), float(col[2])),
		"turn": Vector4(float(turn[0]), float(turn[1]), float(turn[2]), float(turn[3])),
		"code": int(d["code"])}


## A built tree's crown code for the shader (entity_textured.gdshader): the
## deciduous species' 1-3 (turn and fall) and the evergreens' 4-6 (spring
## shoots), or 0 for none.
static func crown_code(species: String) -> int:
	var c := cfg()
	for sec in ["deciduous", "evergreen"]:
		if (c[sec] as Dictionary).has(species):
			return int(c[sec][species]["code"])
	return 0


## Spring lift [hue pull, brightness, saturation] for Block's pack models and
## their far views (pack_tree and tree_impostor shaders).
static func model_lift() -> Vector3:
	var l: Array = cfg()["spring"]["lift_models"]
	return Vector3(float(l[0]), float(l[1]), float(l[2]))


## Spring lift for the built trees' leaf cards and crowns (entity_textured's
## SPRING_LIFT_CARDS), which their far views take too, so a built tree is as
## bright in spring on both sides of its hand-over (tree_impostor shader).
static func card_lift() -> Vector3:
	var l: Array = cfg()["spring"]["lift_cards"]
	return Vector3(float(l[0]), float(l[1]), float(l[2]))


## Sets the shader globals from the clock at a latitude and height (WeatherView).
static func apply(hours: float, lat: float, cool := 0.0) -> void:
	RenderingServer.global_shader_parameter_set("season_look", state(hours, lat))
	RenderingServer.global_shader_parameter_set("frost_look", WinterSigns.frost(hours, lat, cool))
