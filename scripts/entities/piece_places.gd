class_name PiecePlaces
## Where the marks of a piece worked by hand lie (PieceMoveModels): along a
## rim, spread over its pieces or over what comes off, and which columns
## belong to which mark. Cells are Vector2i columns, places are in metres.


static func mid(c: Vector2i, v: float) -> Vector2:
	return Vector2(c.x + 0.5, c.y + 0.5) * v


static func rim(cells: Dictionary) -> Array:
	return cells.keys().filter(func(c: Vector2i) -> bool: return HideMoveModels._is_edge(cells, c))


## Columns in the order one goes round them: from the left, on to the nearest.
static func path(cells: Array) -> Array:
	var left := cells.duplicate()
	left.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	var out := []
	var at := Vector2i(-999, 0)
	while not left.is_empty():
		var best := 0
		for k in left.size():
			if (left[k] - at).length_squared() < (left[best] - at).length_squared():
				best = k
		at = left[best]
		out.append(at)
		left.remove_at(best)
	return out


static func spread(way: Array, n: int, v: float) -> Array:
	var out := []
	for k in n:
		out.append(mid(way[clampi(floori((k + 0.5) / n * way.size()), 0, way.size() - 1)], v) if not way.is_empty() else Vector2.ZERO)
	return out


## The places of a shape made of several pieces: as many on each.
static func each(to: Dictionary, n: int, v: float) -> Array:
	var pieces := HideMoveModels._pieces(to)
	pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.keys()[0] as Vector2i).x < (b.keys()[0] as Vector2i).x)
	var out := []
	for k in pieces.size():
		var here := roundi(float(n) * (k + 1) / pieces.size()) - out.size()
		out.append_array(HideMoveModels._face(pieces[k], v, here)[0] if here > 0 else [])
	return out


static func nearest(cells: Array, pts: Array, v: float) -> Dictionary:
	var out := {}
	for c: Vector2i in cells:
		out[c] = HideMoveModels._nearest(pts, mid(c, v))
	return out


## Do two places in a row lie on top of each other?
static func tight(pts: Array) -> bool:
	for k in range(1, pts.size()):
		if (pts[k] as Vector2).distance_to(pts[k - 1]) < 0.022:
			return true
	return false


## Places as far from each other as they can be, each on one of the cells:
## for a cut too short to hold them all.
static func scatter(cells: Array, n: int, v: float) -> Array:
	var out := []
	if cells.is_empty():
		return out
	var gap := PackedFloat32Array()
	gap.resize(cells.size())
	gap.fill(INF)
	var at := 0
	for k in n:
		out.append(mid(cells[at], v))
		var far := 0
		for c in cells.size():
			gap[c] = minf(gap[c], Vector2(cells[c]).distance_squared_to(Vector2(cells[at])))
			if gap[c] > gap[far]:
				far = c
		at = far
	var box := Rect2(out[0], Vector2.ZERO)
	for p: Vector2 in out:
		box = box.expand(p)
	var side := box.size.x >= box.size.y
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x if side else a.y > b.y)
	return out
