class_name GuideBlockPicture
extends RefCounted
## One picture for the open page. The guide uses the default canvas material.
const SIZE := 112


static func for_page(page: String) -> Texture2D:
	if not page.begins_with("block:"):
		return null
	var state := BlockRegistry.state_of(page.trim_prefix("block:"))
	if state < 0:
		return null
	if VoxelDefs.is_shape(state):
		var item := str(BlockRegistry.tables()["drops"][state])
		if item != "":
			var icon := BlockTextures.icon(item)
			if icon != null:
				return icon
	return ImageTexture.create_from_image(cube(state))


## Project a square tile onto the top diamond and two shaded side faces.
## Sample the first variant, without copying the world's texture array.
static func cube(state: int) -> Image:
	var top := BlockTextures.face_image(state, 0)
	var side := BlockTextures.face_image(state, 1)
	var upper := VoxelDefs.color(state)
	var lower := VoxelDefs.color(VoxelDefs.side_as_table()[state])
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var half := SIZE * 0.5
	for x in SIZE:
		var dx := (x + 0.5) / half - 1.0
		var edge := 1.0 - absf(dx)
		var shade := 0.68 if dx > 0 else 0.86
		for y in SIZE:
			var dy := (y + 0.5) / half - 0.5
			if dy < -edge * 0.5 or dy >= 1.0 + edge * 0.5:
				continue
			var color: Color
			if dy < edge * 0.5:
				color = _sample(top, upper, 0.5 + dy + dx * 0.5, 0.5 + dy - dx * 0.5)
			else:
				color = _sample(side, lower, dx if dx > 0 else dx + 1.0, dy - edge * 0.5)
				color = color.darkened(1.0 - shade)
			image.set_pixel(x, y, color)
	return image


static func _sample(tile: Image, fallback: Color, u: float, v: float) -> Color:
	if tile == null:
		return fallback
	var n := tile.get_width()
	return Color(tile.get_pixel(clampi(int(u * n), 0, n - 1), clampi(int(v * n), 0, n - 1)), 1.0)   # a block picture's alpha is its height
