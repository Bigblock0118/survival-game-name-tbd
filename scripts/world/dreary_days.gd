class_name DrearyDays
extends RefCounted
## How dreary a day looks (Block, 2026-12-28: some days "a dreary overcast fall
## or winter day", "it shouldnt always be that dark"). Follows the cloud and
## the season; the numbers are `data/lighting.json` "dreary". Look only.
## WorldLighting applies it (its `dreary`) through the shader global `dreary`
## (dreary.gdshaderinc), which the shaders of everything but the things below
## read, and the sky and fog colours (SkyLight.state).

## `keep` values for dreary_keep in the shader.
const DRAINED := 0.0
const NOT_GREENS := 0.5
const KEPT := 1.0
const NO_LOOK := Vector4(1.0, 1.0, 1.0, 0.0)
const METALS := ["copper", "bronze", "tin"]
const NOT_METAL := ["ore", "sand", "stone", "mould"]


static func cfg() -> Dictionary:
	return GameData.lighting()["dreary"]


## 0 (as drawn) to 1 (the full dreary look) for a cloud cover of 0-1 at a game
## time: nothing up to `from_cloud`, all of it from `full_cloud`, times the
## season's share.
static func strength(cloud: float, hours: float) -> float:
	var c := cfg()
	return smoothstep(float(c["from_cloud"]), float(c["full_cloud"]), cloud) * season_share(hours)


## The season's share, spring to winter in `seasons`, each held at its middle
## and blended between, so no day turns dreary at a season's stroke.
static func season_share(hours: float) -> float:
	var shares: Array = cfg()["seasons"]
	var at := float(Calendar.season_index(hours)) + Calendar.season_frac(hours) - 0.5
	var i := floori(at)
	return lerpf(float(shares[posmod(i, 4)]), float(shares[posmod(i + 1, 4)]), smoothstep(0.0, 1.0, at - i))


## The shader global for a strength.
static func look(amount: float) -> Vector4:
	var c: Array = cfg()["cast"]
	var a := clampf(amount, 0.0, 1.0)
	return Vector4(lerpf(1.0, float(c[0]), a), lerpf(1.0, float(c[1]), a), lerpf(1.0, float(c[2]), a), float(cfg()["drain"]) * a)


## A colour of the sky or haze with the look on it.
static func tone(c: Color, amount: float) -> Color:
	var v := look(amount)
	var l := c.get_luminance()
	return Color(lerpf(c.r, l, v.w) * v.x, lerpf(c.g, l, v.w) * v.y, lerpf(c.b, l, v.w) * v.z, c.a)


## What a voxel model keeps of its colour: food and fresh metal all of it, a
## plant in fruit or ripe all but its greens, a fire's embers all of it
## (Block: "flames, embers, blood, ripe food and fresh metal"). `key` is an
## item id, "<item>~<material>" or a scene key with its part ("...#Ember bed").
static func keep_of(key: String) -> float:
	if key.begins_with("plant."):
		return NOT_GREENS if key.contains("_fruiting") or key.contains("_ripe") else DRAINED
	if key.begins_with("fire."):
		return KEPT if key.ends_with("#Ember bed") else DRAINED
	var sp := StoneLooks.split(key)
	var d := GameData.item(sp[0])
	if StoneLooks.is_metal(sp[1]) or str(d.get("category", "")) == "food":
		return KEPT
	for part: Dictionary in d.get("parts", []):
		if str(GameData.material(str(part.get("default", ""))).get("category", "")) == "metal":
			return KEPT
	var words := sp[0].split("_")
	for w: String in NOT_METAL:
		if w in words:
			return DRAINED
	for m: String in METALS:
		if m in words:
			return KEPT
	return DRAINED


## GameData's checks of lighting.json's numbers for it.
static func validate(lt: Dictionary, errors: Array[String]) -> void:
	if not lt["fog"].has("sky_affect_night"):
		errors.append("lighting.json fog: missing 'sky_affect_night'")
	var dr: Dictionary = lt["dreary"]
	if float(dr.get("full_cloud", 0.0)) <= float(dr.get("from_cloud", 1.0)):
		errors.append("lighting.json dreary: full_cloud must be above from_cloud")
	if not (dr.get("seasons") is Array and (dr["seasons"] as Array).size() == 4):
		errors.append("lighting.json dreary: seasons must be 4 numbers, spring to winter")
	if not (dr.get("cast") is Array and (dr["cast"] as Array).size() == 3):
		errors.append("lighting.json dreary: cast must be 3 numbers")
	for k: String in ["drain", "brightness", "contrast"]:
		if not dr.has(k):
			errors.append("lighting.json dreary: missing '%s'" % k)
