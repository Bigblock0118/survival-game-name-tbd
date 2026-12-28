class_name StoneLooks
extends RefCounted
## Knapped stone drawn in its own stone (2026-12-20: flint, quartzite, quartz,
## basalt and obsidian knap as well as chert, asked for by Block). The tool
## models and icons are drawn in chert; a tool knapped from another stone is
## drawn from the same model with its chert recoloured to that stone's
## colour (data/materials.json look.color), keeping each cell's light and
## shade. Its key is "<item>~<stone>" (VoxelItems.mesh, BlockTextures.icon,
## HeldModels). The raw stones themselves (the knapping stone and its core)
## have their own models instead (the item's by_material look).
## Look only. Main thread.
##
## Metal works the same way (the Bronze Age, 2026-12-23): the copper tool
## models and icons are drawn in copper, and a tool cast in another metal
## (bronze) is keyed "<item>~<metal>" and drawn with its copper recoloured
## along that metal's look ramp (`is_copper`, `COPPER_MID`).

const SEP := "~"
## The chert of the tool models: neutral greys, or (since question 962) the
## same greys times HeldModels.CHERT_RED. A colour is chert when it is one of
## those within TOLERANCE (0-255) and between LUM_MIN and LUM_MAX.
const TOLERANCE := 14.0
const LUM_MIN := 70.0
const LUM_MAX := 225.0
## The middle chert grey the stone's look colour stands for.
const CHERT_MID := Color8(150, 144, 146)
## The middle copper of the copper models (CopperModels "cu") a metal's look
## colour stands for. A colour is copper when it is red-brown enough: red at
## least COPPER_RG times its green and saturated at least COPPER_SAT (wood,
## cord and fireclay are browner and greyer), between LUM_MIN and LUM_MAX.
const COPPER_MID := Color8(193, 117, 68)
const COPPER_RG := 1.4
const COPPER_SAT := 0.5
## The middle bronze of the bronze-made models (CopperModels "bz": the smith's
## tongs, the sickle and the saw): an iron one is drawn with its bronze
## recoloured (the bloomery, 2026-12-27). A colour is bronze when it is
## yellow-brown: red over green between BRONZE_RG and COPPER_RG, green over
## blue, and saturated at least BRONZE_SAT. The sickle and saw have wooden
## handles and cord, which are yellow-brown too, so a colour under
## BRONZE_DEEP_SAT is bronze only when it is as pale as the bright edge
## (red over green under BRONZE_PALE_RG).
const BRONZE_MID := Color(0.72, 0.57, 0.29)
const BRONZE_RG := 1.1
const BRONZE_SAT := 0.35
const BRONZE_DEEP_SAT := 0.55
const BRONZE_PALE_RG := 1.16


## The key item_id is drawn by when knapped from stone: "<item>~<stone>",
## or item_id itself for chert, a stone without a look colour, or an item
## whose first part isn't a cutting edge of stone.
static func key_for(item_id: String, stone: String) -> String:
	if stone == "" or stone == "chert" or not recolours(item_id, stone):
		return item_id
	return item_id + SEP + stone


## True when item_id's model is drawn recoloured for stone.
static func recolours(item_id: String, stone: String) -> bool:
	var md := GameData.material(stone)
	if not (md.get("look", {}) as Dictionary).has("color"):
		return false
	var parts: Array = GameData.item(item_id).get("parts", [])
	if parts.is_empty():
		return false
	match str(md.get("category", "")):
		"stone":
			return ToolDefs.is_edge_role(str((parts[0] as Dictionary).get("role", "")))
		"metal":
			# A copper tool or casting cast in another metal (bronze, iron), or
			# a bronze-made one (the smith's tongs) in iron.
			var made := str((parts[0] as Dictionary).get("default", ""))
			return made in ["copper", "bronze"] and stone != made and stone != "copper"
	return false


## True when material m is a metal drawn by recolouring copper.
static func is_metal(m: String) -> bool:
	return m != "" and m != "copper" and str(GameData.material(m).get("category", "")) == "metal"


## [item id, stone] of a key ("" stone when it has none).
static func split(key: String) -> PackedStringArray:
	var i := key.find(SEP)
	if i < 0:
		return PackedStringArray([key, ""])
	return PackedStringArray([key.substr(0, i), key.substr(i + 1)])


## The stone's look colour (its middle tone).
static func stone_color(stone: String) -> Color:
	var c: Array = (GameData.material(stone).get("look", {}) as Dictionary).get("color", [150, 144, 146])
	return Color8(int(c[0]), int(c[1]), int(c[2]))


## The span of chert brightness (k, a cell's brightness over CHERT_MID's)
## a stone's ramp is spread over: RAMP_LO gets its dark tone, 1.0 about its
## middle and RAMP_HI its light one.
const RAMP_LO := 0.55
const RAMP_HI := 1.35


## The colour a chert cell k times as bright as the middle chert is drawn in
## when knapped from stone: along the stone's look ramp (dark, middle, light;
## flint, 2026-12-22, so its facets read as black glass with grey-brown
## edges), else its look colour k times as bright.
static func tone(stone: String, k: float) -> Color:
	var look: Dictionary = GameData.material(stone).get("look", {})
	var ramp: Array = look.get("ramp", [])
	if ramp.size() == 3:
		var t := clampf((k - RAMP_LO) / (RAMP_HI - RAMP_LO), 0.0, 1.0)
		var lo := _c8(ramp[0])
		var mid := _c8(ramp[1])
		var hi := _c8(ramp[2])
		return lo.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(hi, t * 2.0 - 1.0)
	var s := stone_color(stone)
	return Color(minf(1.0, s.r * k), minf(1.0, s.g * k), minf(1.0, s.b * k))


static func _c8(a: Array) -> Color:
	return Color8(int(a[0]), int(a[1]), int(a[2]))


static func _lum(c: Color) -> float:
	return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255.0


static func _grey(c: Color) -> bool:
	var hi := maxf(c.r, maxf(c.g, c.b)) * 255.0
	var lo := minf(c.r, minf(c.g, c.b)) * 255.0
	return hi - lo <= TOLERANCE


## True when colour c (as drawn, 0-1, at any light) is the models' copper:
## red over green and saturation don't change with a face's light.
static func is_copper(c: Color) -> bool:
	var l := _lum(c)
	if l < 30.0 or l > LUM_MAX or c.g <= 0.0:
		return false
	var hi := maxf(c.r, maxf(c.g, c.b))
	var lo := minf(c.r, minf(c.g, c.b))
	return c.r >= hi and c.r / c.g >= COPPER_RG and (hi - lo) / maxf(hi, 0.001) >= COPPER_SAT


## True when colour c (as drawn, 0-1, at any light) is the models' bronze.
static func is_bronze(c: Color) -> bool:
	var l := _lum(c)
	if l < 30.0 or l > LUM_MAX or c.g <= 0.0 or c.b <= 0.0:
		return false
	var hi := maxf(c.r, maxf(c.g, c.b))
	var lo := minf(c.r, minf(c.g, c.b))
	var rg := c.r / c.g
	var sat := (hi - lo) / maxf(hi, 0.001)
	return c.r >= hi and rg >= BRONZE_RG and rg < COPPER_RG and c.g > c.b and sat >= BRONZE_SAT \
		and (sat >= BRONZE_DEEP_SAT or rg < BRONZE_PALE_RG)


## Bronze colour c in metal: that metal's colour, as much lighter or darker as
## c is than the middle bronze. Anything else is kept.
static func recolour_bronze(c: Color, metal: String) -> Color:
	if not is_metal(metal) or metal == "bronze" or not is_bronze(c):
		return c
	var m := tone(metal, _lum(c) / _lum(BRONZE_MID))
	m.a = c.a
	return m


## Colour c of item_id's model in stone: as recolour, except that a
## bronze-made item's bronze is what turns (iron smith's tongs).
static func recolour_for(item_id: String, c: Color, stone: String) -> Color:
	if str((GameData.item(item_id).get("parts", [{}]) as Array)[0].get("default", "")) == "bronze":
		return recolour_bronze(c, stone)
	return recolour(c, stone)


## True when colour c (as drawn, 0-1) is the models' chert.
static func is_chert(c: Color, light := 1.0) -> bool:
	if light <= 0.0:
		return false
	var u := Color(c.r / light, c.g / light, c.b / light)
	var l := _lum(u)
	if l < LUM_MIN or l > LUM_MAX:
		return false
	var red := HeldModels.CHERT_RED
	return _grey(u) or _grey(Color(u.r / red.r, u.g / red.g, u.b / red.b))


## Chert colour c in stone: the stone's colour, as much lighter or darker
## as c is than the middle chert. Anything else is kept.
static func recolour(c: Color, stone: String) -> Color:
	if Dyes.is_spec(stone):
		return Dyes.recolour(c, stone)   # dyed cloth (Dyes)
	if is_metal(stone):
		if not is_copper(c):
			return c
		var m := tone(stone, _lum(c) / _lum(COPPER_MID))
		m.a = c.a
		return m
	if stone == "" or stone == "chert" or not is_chert(c):
		return c
	var t := tone(stone, _lum(c) / _lum(CHERT_MID))
	t.a = c.a
	return t


## Icon `base` with its chert in stone (BlockTextures.icon keeps it). A lit icon pixel
## is a model colour times its face's light, so a pixel counts as chert
## when it is grey (or chert red) once its brightness is set aside.
static func icon(key: String, base: Texture2D) -> Texture2D:
	if base == null:
		return null
	var stone := split(key)[1]
	if Dyes.is_spec(stone):
		return Dyes.icon(key, base)
	var img := base.get_image()
	if img == null:
		return base
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var metal := is_metal(stone)
	var from_bronze := metal and str((GameData.item(split(key)[0]).get("parts", [{}]) as Array)[0].get("default", "")) == "bronze"
	var mid := _lum((BRONZE_MID if from_bronze else COPPER_MID) if metal else CHERT_MID)
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a < 0.05:
				continue
			if metal:
				if is_bronze(p) if from_bronze else is_copper(p):
					var m := tone(stone, _lum(p) / mid)
					m.a = p.a
					img.set_pixel(x, y, m)
				continue
			# Faces are lit 0.62-1.0 in the icons: try the pixel as lit by each.
			var hit := false
			for light in [1.0, 0.82, 0.62]:
				if is_chert(p, light):
					hit = true
					break
			if not hit:
				continue
			var t := tone(stone, _lum(p) / mid)
			t.a = p.a
			img.set_pixel(x, y, t)
	return ImageTexture.create_from_image(img)
