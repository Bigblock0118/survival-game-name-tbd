extends SceneTree
## Original, deterministic 64x64 player material tiles. Generates new art,
## not a recolour of the old tiles. Default output is a review directory
## under user://; -- --out=/absolute/path writes to a specific directory.
## The generator writes to a review directory by default, never over the
## runtime assets unless an explicit output path is supplied.

const SIZE := 64
const KINDS := ["skin", "hair", "fibre", "hide", "fur", "cord"]
const SOURCE := "res://assets/textures/entities/"


func _initialize() -> void:
	var output := ProjectSettings.globalize_path("user://player_texture_review")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(output)
	# Raw tiles are enlarged by nearest neighbour for an honest art review.
	var preview := Image.create(6 * 134 + 6, 266, false, Image.FORMAT_RGB8)
	preview.fill(Color("#252620"))
	for i in KINDS.size():
		var kind: String = KINDS[i]
		var tile := _tile(kind)
		assert(tile.save_png(output.path_join("player_" + kind + ".png")) == OK)
		var old := load(SOURCE + "player_" + kind + ".png") as Image
		old = old.duplicate() as Image
		old.convert(Image.FORMAT_RGB8)
		old.resize(128, 128, Image.INTERPOLATE_NEAREST)
		tile.resize(128, 128, Image.INTERPOLATE_NEAREST)
		preview.blit_rect(old, Rect2i(0, 0, 128, 128), Vector2i(6 + i * 134, 3))
		preview.blit_rect(tile, Rect2i(0, 0, 128, 128), Vector2i(6 + i * 134, 135))
	assert(preview.save_png(output.path_join("player-textures-before-after.png")) == OK)
	print("Generated player tiles and raw before/after texture preview: ", output)
	quit()


func _hash(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 1446647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n ^ (n >> 16)) / 2147483647.0 * 2.0 - 1.0


## Periodic value noise: sampling on a wrapped grid has no texture seam.
func _noise(x: float, y: float, nx: int, ny: int, seed: int) -> float:
	var fx := x * nx / SIZE
	var fy := y * ny / SIZE
	var ix := floori(fx)
	var iy := floori(fy)
	var u := smoothstep(0.0, 1.0, fx - ix)
	var v := smoothstep(0.0, 1.0, fy - iy)
	var a := _hash(posmod(ix, nx), posmod(iy, ny), seed)
	var b := _hash(posmod(ix + 1, nx), posmod(iy, ny), seed)
	var c := _hash(posmod(ix, nx), posmod(iy + 1, ny), seed)
	var d := _hash(posmod(ix + 1, nx), posmod(iy + 1, ny), seed)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


func _tone(base: Color, value: float) -> Color:
	# All material noise is albedo variation, not a baked light direction.
	return Color(clampf(base.r + value, 0.0, 1.0), clampf(base.g + value, 0.0, 1.0), clampf(base.b + value, 0.0, 1.0))


func _tile(kind: String) -> Image:
	var im := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var broad := _noise(x, y, 5, 5, 3)
			var fine := _hash(x, y, 11)
			var col := Color.WHITE
			match kind:
				"skin":
					# Subtle natural mottling, not speckles: face and hands
					# share one tile, so do not bake eyes, cheeks or knuckles.
					var blush := _noise(x, y, 3, 4, 7)
					col = _tone(Color(0.80 + blush * 0.025, 0.615 + blush * 0.012, 0.475), snappedf(broad * 0.045, 0.013) + fine * 0.019)
				"hair":
					# Dark chestnut locks with varied strand widths and lengths.
					var flow := _noise(x, y, 4, 4, 21) * 2.0
					var lock := _noise(x + flow, y, 16, 4, 17)
					var strand := _noise(x + flow, y, 32, 8, 29)
					col = _tone(Color("#39291d"), snappedf(lock * 0.085 + strand * 0.055, 0.018) + fine * 0.014)
				"fibre":
					# Plain weave, with warp and weft alternating over and under.
					# Tiny slubs add the irregularity of hand-spun plant fibre.
					var warp := (floori(x / 2.0) + floori(y / 2.0)) % 2 == 0
					var ridges := (x % 2) if warp else (y % 2)
					var slub := _noise(x, y, 10 if warp else 24, 24 if warp else 10, 39)
					col = _tone(Color("#97876a"), broad * 0.042 + (0.035 if ridges == 0 else -0.045) + slub * 0.043 + fine * 0.009)
				"hide":
					# Supple tanned hide: broad warm patches, fine pores and
					# occasional creases; no repeated dark chunky noise.
					var grain := _noise(x, y, 13, 12, 51)
					var crease := absf(_noise(x, y, 7, 8, 52))
					col = _tone(Color("#765238"), snappedf(broad * 0.055 + grain * 0.032, 0.016) + fine * 0.024 - (0.028 if crease < 0.06 else 0.0))
				"fur":
					# Neutral grey-brown clumps, tinted per hide by PlayerModel.
					# Guard hairs are grouped so the pelt reads at body scale.
					var flow := _noise(x, y, 4, 5, 60) * 2.5
					var clump := _noise(x + flow, y, 14, 9, 61)
					var hairs := _noise(x + flow, y, 32, 12, 63)
					col = _tone(Color("#a29b8d"), snappedf(clump * 0.17 + hairs * 0.09 + broad * 0.027, 0.035) + fine * 0.023)
				"cord":
					# Alternating diagonals suggest a two-ply twisted cord.
					var stripe := (x + floori(y / 2.0)) % 4
					col = _tone(Color("#a99370"), (0.04 if stripe < 2 else -0.05) + broad * 0.025 + fine * 0.012)
			im.set_pixel(x, y, col)
	return im
