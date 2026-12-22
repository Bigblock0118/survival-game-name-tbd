class_name MapSigns
extends RefCounted
## The small signs drawn on maps (asked for by Block, 2026-12-20): a camp, a
## fire, water, game, a cave and so on, as pixel pictures from data/maps.json
## ("signs"). A player marks them on a map by hand with a name (Maps.add_sign);
## the marks a map records itself (your fires, storage, traps) draw with the
## same signs. # is the map's ink, o its accent, . is bare; a pale outline
## round each sign keeps it readable on any surface.


static func all() -> Dictionary:
	return GameData.maps_cfg("signs")


static func has(id: String) -> bool:
	return all().has(id)


static func ids() -> Array:
	return all().keys()


## A sign only a map marks by itself (auto_signs: where you fell), not
## offered on the map screen.
static func auto_only(id: String) -> bool:
	return bool(all().get(id, {}).get("auto_only", false))


static func sign_name(id: String) -> String:
	return str(all().get(id, {}).get("name", id.capitalize()))


static func rows(id: String) -> Array:
	return all().get(id, {}).get("px", [])


## Draw sign `id` centred on `at`, each pixel `ps` across.
static func draw(ci: CanvasItem, id: String, at: Vector2, ps: float, ink: Color, accent: Color, halo: Color) -> void:
	var rs := rows(id)
	if rs.is_empty():
		return
	var w := str(rs[0]).length()
	var top_left := (at - Vector2(w, rs.size()) * ps * 0.5).round()
	for pass_i in 2:
		for y in rs.size():
			var row := str(rs[y])
			for x in row.length():
				var ch := row[x]
				if ch == ".":
					continue
				var p := top_left + Vector2(x, y) * ps
				if pass_i == 0:
					ci.draw_rect(Rect2(p - Vector2.ONE * ps, Vector2.ONE * ps * 3.0), halo)
				else:
					ci.draw_rect(Rect2(p, Vector2.ONE * ps), accent if ch == "o" else ink)


## The sign as a small texture (buttons on the map screen).
static func texture(id: String, ps: int, ink: Color, accent: Color, halo: Color) -> ImageTexture:
	var rs := rows(id)
	var w := 11
	var h := 11
	var img := Image.create((w + 2) * ps, (h + 2) * ps, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if rs.is_empty():
		return ImageTexture.create_from_image(img)
	var oy := (h - rs.size()) / 2
	for pass_i in 2:
		for y in rs.size():
			var row := str(rs[y])
			for x in row.length():
				var ch := row[x]
				if ch == ".":
					continue
				var px := (x + 1) * ps
				var py := (y + 1 + oy) * ps
				if pass_i == 0:
					img.fill_rect(Rect2i(px - ps, py - ps, ps * 3, ps * 3), halo)
				else:
					img.fill_rect(Rect2i(px, py, ps, ps), accent if ch == "o" else ink)
	return ImageTexture.create_from_image(img)
