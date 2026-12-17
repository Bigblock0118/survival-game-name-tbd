class_name CraftLook
extends RefCounted
## How a knapped or carved workpiece looks on the craft panel's grid (asked
## for by Block): the stock drawn in its own material (stone or wood art,
## tinted by the item's colour) as one solid piece with chamfered corners and
## a bevelled rim; knapped edges show flake scars (ripples) and the nodule's
## untouched skin a pale cortex, carved wood shows pale fresh-cut faces and
## the untouched stick its bark; the outline to keep is one dashed line round
## it; struck-off pieces fly off as chips (stone) or shavings (wood). Looks
## only: CraftPanel and the authority decide what a strike does.

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]   # up, right, down, left


## "stone" or "wood": which art and marks a workpiece's stock gets.
static func kind_of(e: Dictionary) -> String:
	var d := EntityViews.ground_detail(str(e["src"]["item"]))
	return "stone" if d == "stone" else "wood"


## The stock's art as a texture (made fresh: the caller keeps it, never in
## Engine metadata, which outlives the renderer).
static func texture(kind: String) -> Texture2D:
	var p := "res://assets/textures/entities/detail_%s.png" % kind
	if not ResourceLoader.exists(p):
		return null
	var r = load(p)   # imported as an Image for the texture array
	if r is Image:
		return ImageTexture.create_from_image(r)
	return r as Texture2D


## The stock's base colour on the grid: the item's colour, a little lighter
## so the neutral art reads.
static func tint(e: Dictionary) -> Color:
	return EntityViews.item_color(e["src"]).lightened(0.12)


## Draw the stock (every '#' cell) seamlessly in its material, then the rim:
## chamfered outer corners, light top and left edges, dark bottom and right
## edges, flake scars or fresh cuts where cells were struck off ('.') and
## cortex or bark where the stock was never worked (' ').
static func draw_stock(ci: CanvasItem, e: Dictionary, cell: float, bg: Color, tex: Texture2D) -> void:
	var w := int(e["w"])
	var h := int(e["h"])
	var kind := kind_of(e)
	var col := tint(e)
	for y in h:
		for x in w:
			if Crafting.cell(e, x, y) != "#":
				continue
			var rect := Rect2(x * cell, y * cell, cell, cell)
			if tex != null:
				# 4 cells per 64 px tile, so the art runs on across cells.
				ci.draw_texture_rect_region(tex, rect, Rect2((x % 4) * 16, (y % 4) * 16, 16, 16), col)
			else:
				ci.draw_rect(rect, col)
	for y in h:
		for x in w:
			if Crafting.cell(e, x, y) != "#":
				continue
			var rect := Rect2(x * cell, y * cell, cell, cell)
			for d in 4:
				var n := Crafting.cell(e, x + DIRS[d].x, y + DIRS[d].y)
				if n == "#":
					continue
				_edge(ci, rect, d, n == ".", kind, col, cell, x * 31 + y * 17 + d)
			_chamfer(ci, e, x, y, rect, cell, bg)


## One open side of a stock cell: the worked face (flake scar or fresh cut)
## or the untouched skin (cortex or bark), then the bevel light or shade.
static func _edge(ci: CanvasItem, rect: Rect2, d: int, worked: bool, kind: String, col: Color, cell: float, salt: int) -> void:
	var mid := rect.get_center() + Vector2(DIRS[d]) * cell * 0.5   # middle of this side
	var inward := -Vector2(DIRS[d])
	var along := Vector2(-inward.y, inward.x)
	if worked and kind == "stone":
		# A flake scar: concentric ripples spreading in from where the flake
		# came off, a darker glassy hollow at its heart.
		var ang := inward.angle()
		ci.draw_circle(mid + inward * cell * 0.08, cell * 0.22, Color(0, 0, 0, 0.16))
		for k in 4:
			var r := cell * (0.16 + 0.11 * k)
			var c := Color(1, 1, 1, 0.20) if k % 2 == 0 else Color(0, 0, 0, 0.22)
			ci.draw_arc(mid, r, ang - 1.25, ang + 1.25, 10, c, 1.5)
	elif worked:
		# Fresh-cut wood: a pale shaved face with a few knife facets.
		var face := Rect2(mid - along * cell * 0.5, Vector2.ZERO).expand(mid + along * cell * 0.5 + inward * cell * 0.24)
		ci.draw_rect(face, col.lightened(0.38))
		for k in 3:
			var t := (float(k) + 0.5 + 0.3 * sin(float(salt + k))) / 3.0 - 0.5
			var a := mid + along * cell * t
			ci.draw_line(a, a + inward * cell * 0.24 + along * cell * 0.08, col.darkened(0.1), 1.0)
	else:
		# Untouched skin: a chalky cortex rind on a nodule, bark on a stick.
		var skin := Color(0.86, 0.82, 0.74, 0.55) if kind == "stone" else col.darkened(0.45)
		var face := Rect2(mid - along * cell * 0.5, Vector2.ZERO).expand(mid + along * cell * 0.5 + inward * cell * 0.14)
		ci.draw_rect(face, skin)
	# Bevel: light falls from the top left.
	var lit := d == 0 or d == 3
	var p0 := mid - along * cell * 0.5 + inward * 1.5
	var p1 := mid + along * cell * 0.5 + inward * 1.5
	ci.draw_line(p0, p1, Color(1, 1, 1, 0.35) if lit else Color(0, 0, 0, 0.45), 3.0)


## Round off an outer corner of the stock where both sides are open.
static func _chamfer(ci: CanvasItem, e: Dictionary, x: int, y: int, rect: Rect2, cell: float, bg: Color) -> void:
	var corners := [[0, 3, rect.position, Vector2(1, 0), Vector2(0, 1)],
		[0, 1, Vector2(rect.end.x, rect.position.y), Vector2(-1, 0), Vector2(0, 1)],
		[2, 1, rect.end, Vector2(-1, 0), Vector2(0, -1)],
		[2, 3, Vector2(rect.position.x, rect.end.y), Vector2(1, 0), Vector2(0, -1)]]
	for c in corners:
		var a: Vector2i = DIRS[int(c[0])]
		var b: Vector2i = DIRS[int(c[1])]
		if Crafting.cell(e, x + a.x, y + a.y) == "#" or Crafting.cell(e, x + b.x, y + b.y) == "#":
			continue
		var p: Vector2 = c[2]
		var s := cell * 0.34
		ci.draw_colored_polygon(PackedVector2Array([p, p + (c[3] as Vector2) * s, p + (c[4] as Vector2) * s]), bg)
		ci.draw_line(p + (c[3] as Vector2) * s, p + (c[4] as Vector2) * s, Color(0, 0, 0, 0.35), 2.0)


## The outline to keep as one dashed gold line round it (each side of a
## keep cell whose neighbour isn't kept), with a soft glow under it.
static func draw_outline(ci: CanvasItem, e: Dictionary, cell: float) -> void:
	var w := int(e["w"])
	var h := int(e["h"])
	for y in h:
		for x in w:
			if Crafting.outline(e, x, y) != "#":
				continue
			for d in 4:
				var nx: int = x + DIRS[d].x
				var ny: int = y + DIRS[d].y
				var inside := nx >= 0 and ny >= 0 and nx < w and ny < h and Crafting.outline(e, nx, ny) == "#"
				if inside:
					continue
				var c := Vector2(x + 0.5, y + 0.5) * cell + Vector2(DIRS[d]) * cell * 0.5
				var along := Vector2(-DIRS[d].y, DIRS[d].x) * cell * 0.5
				ci.draw_line(c - along, c + along, Color(1, 0.85, 0.35, 0.22), 6.0)
				ci.draw_dashed_line(c - along, c + along, Color(1, 0.9, 0.5, 0.95), 2.0, 6.0)


## Chips or shavings thrown off by a strike at a cell: [pos, vel, spin, age,
## life, colour, size]. CraftGrid steps and draws them.
static func make_chips(e: Dictionary, cell_i: int, cell: float) -> Array:
	var w := int(e["w"])
	var x := cell_i % w
	var y := cell_i / w
	var c := Vector2(x + 0.5, y + 0.5) * cell
	var away := Vector2.ZERO   # fly off away from the stock
	for d in DIRS:
		if Crafting.cell(e, x + d.x, y + d.y) != "#":
			away += Vector2(d)
	if away == Vector2.ZERO:
		away = Vector2(0, -1)
	away = away.normalized()
	var out := []
	var col := tint(e)
	var stone := kind_of(e) == "stone"
	for k in 7 if stone else 5:
		var v := away.rotated(randf_range(-0.9, 0.9)) * randf_range(90.0, 240.0)
		out.append([c, v, randf_range(-9.0, 9.0), 0.0, randf_range(0.35, 0.6), col.lightened(randf_range(-0.1, 0.25)), randf_range(3.0, 7.0) if stone else randf_range(5.0, 9.0)])
	return out


## Step chips by dt (a little gravity, slowing); drop the finished ones.
static func step_chips(chips: Array, dt: float) -> Array:
	var keep := []
	for ch in chips:
		ch[3] = float(ch[3]) + dt
		if float(ch[3]) >= float(ch[4]):
			continue
		ch[1] = (ch[1] as Vector2) * (1.0 - 2.5 * dt) + Vector2(0, 420.0) * dt
		ch[0] = (ch[0] as Vector2) + (ch[1] as Vector2) * dt
		keep.append(ch)
	return keep


static func draw_chips(ci: CanvasItem, chips: Array, stone: bool) -> void:
	for ch in chips:
		var p: Vector2 = ch[0]
		var a := float(ch[2]) * float(ch[3])
		var s := float(ch[6])
		var c: Color = ch[5]
		c.a = 1.0 - float(ch[3]) / float(ch[4])
		if stone:   # an angular flake
			var pts := PackedVector2Array([p + Vector2(s, 0).rotated(a), p + Vector2(-s * 0.6, s * 0.5).rotated(a), p + Vector2(-s * 0.4, -s * 0.7).rotated(a)])
			ci.draw_colored_polygon(pts, c)
		else:   # a curled shaving
			ci.draw_arc(p, s * 0.6, a, a + 3.6, 8, c, 2.0)
