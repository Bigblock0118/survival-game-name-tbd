class_name Soil
extends RefCounted
## Soil traits per column (Block, Q54): base quality, hardness, nutrients,
## moisture and drainage, generated with the world so M5 farming can read
## them. Static and read-only: the generator records each column's top soil
## block, its depth and its hill share in VoxelWorld.soil_at; the numbers
## are in data/soil.json. No mechanic reads these yet.

const TRAITS := ["hardness", "nutrients", "moisture", "drainage"]


static func cfg() -> Dictionary:
	return GameData.soil_cfg()


## The traits of the column at (x, z), each 0-1, plus "ground" (the generated
## top soil type name), "depth" (blocks) and "quality". {} on bare rock or
## outside the world.
## `ground` names the ground the traits are for when it isn't the generated
## top soil: bare subsoil dug down to and tilled has its own, poorer traits
## (question 98801), and none of a floodplain's silt.
static func traits(world: VoxelWorld, x: int, z: int, ground := "") -> Dictionary:
	var sg := world.soil_at(x, z)
	if sg.x < 0:
		return {}
	var top := sg.x
	var depth := sg.y
	var hill := float(sg.z) / 255.0
	if top == 0 or depth <= 0:
		return {}
	var c := cfg()
	var gname := BlockRegistry.type_name(top) if ground == "" else ground
	if ground != "":
		depth = mini(depth, WorldGenerator.SUBSOIL_FROM)
	var base: Dictionary = (c.get("grounds", {}) as Dictionary).get(gname, {})
	if base.is_empty():
		return {}
	var t := {"ground": gname, "depth": depth}
	for k in TRAITS:
		t[k] = float(base.get(k, 0.5))
	# Damp ground near water: wetter, drains worse.
	var near := float(c.get("damp_within", 0.0))
	if near > 0.0 and world.wdist(x, z) < INF:
		var lo := WorldGenerator.STREAM_HALF_WIDTH
		var damp := 1.0 - clampf((world.wdist(x, z) - lo) / maxf(near - lo, 0.1), 0.0, 1.0)
		t["moisture"] += float(c.get("damp_moisture", 0.0)) * damp
		t["drainage"] -= float(c.get("damp_drainage", 0.0)) * damp
	# Hills: poorer, better drained; thin soil poorer still.
	t["nutrients"] -= float(c.get("hill_nutrients", 0.0)) * hill
	t["drainage"] += float(c.get("hill_drainage", 0.0)) * hill
	if depth <= 1:
		t["nutrients"] -= float(c.get("thin_nutrients", 0.0))
	# A floodplain's deep alluvial silt (WorldGenerator.FLOOD_SOIL): the
	# richest ground, laid down by the river's floods.
	if depth >= WorldGenerator.FLOOD_SOIL:
		t["nutrients"] += float(c.get("silt_nutrients", 0.0))
		t["moisture"] += float(c.get("silt_moisture", 0.0))
	# Leaf mould under tree crowns.
	var shade := TallGrass.canopy_at(world, x, z)
	if shade > 0:
		t["nutrients"] += float(c.get("canopy_nutrients", 0.0)) * float(shade) / 255.0
	# A smooth field so neighbouring ground is alike but the land varies.
	var v := float(c.get("variation", 0.0))
	if v > 0.0:
		var f := PlantPlacement.field(x, z, float(c.get("variation_m", 30.0)), 54, world.world_seed)
		t["nutrients"] += (f * 2.0 - 1.0) * v
	for k in TRAITS:
		t[k] = clampf(float(t[k]), 0.0, 1.0)
	t["quality"] = quality_of(t)
	return t


## Base quality 0-1 from nutrients, moisture near the ideal and drainage near
## the ideal, by data/soil.json quality_weights.
static func quality_of(t: Dictionary) -> float:
	var c := cfg()
	var w: Dictionary = c.get("quality_weights", {})
	var wet := 1.0 - absf(float(t.get("moisture", 0.0)) - float(c.get("ideal_moisture", 0.5))) * 2.0
	var dry := 1.0 - absf(float(t.get("drainage", 0.0)) - float(c.get("ideal_drainage", 0.5))) * 2.0
	var q := float(t.get("nutrients", 0.0)) * float(w.get("nutrients", 0.0)) \
		+ clampf(wet, 0.0, 1.0) * float(w.get("moisture", 0.0)) \
		+ clampf(dry, 0.0, 1.0) * float(w.get("drainage", 0.0))
	return clampf(q, 0.0, 1.0)
