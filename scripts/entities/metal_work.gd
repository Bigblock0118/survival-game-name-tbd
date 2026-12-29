class_name MetalWork
extends RefCounted
## Copper and bronze worked cold, place by place (HandMoves slice 4; plan
## approved by Block, 2026-12-28): what a stage of PieceMoveModels changes when
## the piece is hammered out into another shape, thinned along its edge,
## rubbed bright, set on its haft, glued or bound. Looks only.

const OPS := ["reshape", "thin", "bright", "coat", "holes", "wind"]
const TAG := 200   # columns put in by a stage, not by the stock


## The stage's places and which columns belong to each: [pts, own].
static func lay_out(out: Dictionary, n: int) -> Array:
	var v: float = out["v"]
	var lk: Dictionary = out["lk"]
	var start: Dictionary = out["start"]
	var pts := PieceForms.along(lk.get("at", []), n)
	var mine := []
	match str(out["op"]):
		"reshape":
			out["to"] = _target(out)
			for c: Vector2i in start:
				if not (out["to"] as Dictionary).has(c):
					mine.append(c)
			for c: Vector2i in out["to"]:
				if not start.has(c) or start[c] != out["to"][c]:
					mine.append(c)
		"wind":
			out["bands"] = {}
			for k in PieceForms.parts(str(lk["form"])).size():
				PieceMoveModels._put_part(out["bands"], str(lk["form"]), k, out, k)
			pts = []
			for cells: Dictionary in PieceForms.cells(str(lk["form"]), v):
				var sum := Vector2.ZERO
				for c: Vector2i in cells:
					sum += PiecePlaces.mid(c, v)
				pts.append(sum / maxi(1, cells.size()))
			mine = (out["bands"] as Dictionary).keys()
		"holes":
			var holes := PieceForms.points(lk["holes"])
			for c: Vector2i in start:
				for h in holes:
					if PiecePlaces.mid(c, v).distance_to(h * 0.01) < v * 0.8:
						mine.append(c)
						break
		_:
			for c: Vector2i in start:
				if PieceForms.off_lines(lk["at"], PiecePlaces.mid(c, v)) <= float(lk.get("w", 4.0)) * 0.005:
					mine.append(c)
	return [pts, PiecePlaces.nearest(mine, pts, v)]


## The piece as the stage leaves it: its form in place of all of it, or of
## only the parts it takes ("takes", counted in the form it started from).
static func _target(out: Dictionary) -> Dictionary:
	var lk: Dictionary = out["lk"]
	var to := {}
	if lk.has("takes"):
		var gone: Array = lk["takes"]
		for c: Vector2i in out["start"]:
			if not gone.any(func(t) -> bool: return int(t) == int(out["start"][c][2])):
				to[c] = out["start"][c]
	if lk.has("form"):
		for k in PieceForms.parts(str(lk["form"])).size():
			PieceMoveModels._put_part(to, str(lk["form"]), k, out, TAG + k)
	return to


static func apply(field: Dictionary, plan: Dictionary, did: Array, loose: Array, now: bool) -> void:
	var own: Dictionary = plan["own"]
	var op := str(plan["op"])
	for c: Vector2i in own:
		var k := int(own[c])
		if did.has(k):
			_done(field, plan, op, c, loose.has(k))
		elif now and field.has(c):
			_waiting(field, plan, op, c)


static func _done(field: Dictionary, plan: Dictionary, op: String, c: Vector2i, loose: bool) -> void:
	var lk: Dictionary = plan["lk"]
	if op == "reshape":
		if not (plan["to"] as Dictionary).has(c):
			field.erase(c)
			return
		var t: Array = plan["to"][c]
		field[c] = [(t[0] as Color).darkened(0.16), float(t[1]) * 1.3, t[2]] if loose else t
		return
	if op == "wind":
		if not loose or posmod(c.x + c.y, 3) != 0:
			var b: Array = plan["bands"][c]
			field[c] = [(b[0] as Color).darkened(0.12), float(b[1]) + 0.006, b[2]] if loose else b
		return
	if not field.has(c):
		return
	var s: Array = field[c]
	var col: Color = s[0]
	var h := float(s[1])
	match op:
		"thin":
			field[c] = [col.darkened(0.1), h * 0.85, s[2]] if loose else [col.lightened(0.14 if posmod(c.x * 2 + c.y, 5) != 0 else 0.05), maxf(0.006, h * 0.5), s[2]]
		"bright":
			if loose:
				_waiting(field, plan, op, c)
			else:
				var much := 0.34 if str(lk["move"]) == "rub" else 0.12
				field[c] = [col.lightened(much + (0.14 if posmod(c.x + c.y * 2, 6) == 0 else 0.0)), h, s[2]]
		"coat":
			var pitch := PieceMoveModels._base(lk, plan["src"])
			field[c] = s if loose and posmod(c.x + c.y, 2) == 0 else [pitch.lightened(0.1 if posmod(c.x, 3) == 0 else 0.0), h + 0.004, s[2]]
		"holes":
			field[c] = [PieceWork.HOLE, 0.004, s[2]]


## What still has to be worked: a blunt or dull place, wood to cut away.
static func _waiting(field: Dictionary, plan: Dictionary, op: String, c: Vector2i) -> void:
	var s: Array = field[c]
	var dark := 0.0
	match op:
		"thin":
			dark = 0.3 if PieceMoveModels._rand(c, 25) < 0.6 else 0.18
		"bright":
			dark = 0.2 if PieceMoveModels._rand(c, 27) < 0.5 else 0.1
		"holes":
			dark = 0.35
	if dark > 0.0:
		field[c] = [(s[0] as Color).darkened(dark), s[1], s[2]]


## What the worked piece is drawn in: a piece of metal in that metal's own
## colour, the same for a bar, a lump and a hafted tool's head (paler here,
## since the piece's mesh draws a colour darker than the finished item's does).
static func src_color(st: Dictionary) -> Color:
	var parts: Array = st.get("state", {}).get("parts", [])
	var m := "" if parts.is_empty() else str((parts[0] as Dictionary).get("material", ""))
	if m == "copper":
		return StoneLooks.COPPER_MID.linear_to_srgb()
	return StoneLooks.tone(m, 1.0).linear_to_srgb() if StoneLooks.is_metal(m) else EntityViews.item_color(st)
