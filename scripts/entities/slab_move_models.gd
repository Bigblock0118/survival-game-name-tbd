class_name SlabMoveModels
extends RefCounted
## Pitch, tar and paint worked on a flat stone, one gold place at a time as
## clay is (ClayForm; plan approved by Block, 2026-12-28): lumps of resin
## pushed to the fire's side until they shine, bark rolled up tight, tar
## scraped off strip by strip, and paint ground out in wider and wider rounds.
## ClayMoveModels asks here for the looks below and for the stone under a
## heap folded together on it. Looks only: nothing here reads or changes game
## state.
##
## A stage is laid out with the fire on the +z side and then turned by quarter
## turns to where the fire really is ("warm" on the workpiece).

const LOOKS := ["melt", "roll_up", "scrape_tar", "grind"]
const V := ClayMoveModels.V
const STONE_H := 0.03      # m: how thick the flat stone is
const HALF := Vector2i(14, 10)   # columns: half the stone
const HEAP_R := 0.13       # m: the most a heap on the stone spreads
const ROUND_IN := 0.055    # m: the first round of grinding, and the last
const ROUND_OUT := 0.165
const STONE := [Color8(140, 138, 132), Color8(152, 150, 144), Color8(130, 128, 124), Color8(146, 142, 134)]
const EMBER := [Color8(226, 96, 32), Color8(74, 62, 58), Color8(176, 58, 24), Color8(60, 52, 50), Color8(120, 112, 106)]
const TAR := [Color8(34, 26, 22), Color8(44, 34, 28), Color8(28, 22, 20)]
const TAR_SHEEN := Color8(92, 78, 66)
const SHINE := [Color8(212, 158, 84), Color8(222, 172, 98), Color8(202, 146, 72)]
const GLINT := Color8(255, 238, 190)
const SCORCH := [Color8(52, 34, 24), Color8(66, 44, 30), Color8(38, 28, 24)]
const FAT := [Color8(240, 226, 178), Color8(224, 204, 146)]


## A craft worked on a flat stone.
static func on_stone(e: Dictionary) -> bool:
	return str(HandMoves.craft(str(e.get("recipe", ""))).get("clay", "")) == "slab"


## A named colour and the shades beside it, as a palette.
static func tones(hex: String) -> Array:
	var c := Color.html(hex)
	return [c, c.darkened(0.07), c.lightened(0.06)]


static func _pick(pal: Array, c: Vector2i, seed := 0) -> Color:
	return ClayMoveModels._pick(pal, c, seed)


## The flat stone, its corners worn off.
static func stone() -> Dictionary:
	var out := {}
	for x in range(-HALF.x, HALF.x):
		for z in range(-HALF.y, HALF.y):
			var c := Vector2i(x, z)
			var over := maxf(0.0, absf(x + 0.5) - HALF.x + 4.0) + maxf(0.0, absf(z + 0.5) - HALF.y + 4.0)
			if over < 5.6 + ClayMoveModels._rand(c, 61):
				out[c] = [_pick(STONE, Vector2i(floori(x / 2.0), z), 9), STONE_H - (0.006 if over > 4.4 else 0.0), 0.0]
	return out


## A heap lying on the stone: everything of `field` that high up.
static func under(field: Dictionary, warm: int) -> Dictionary:
	var out := _turn(_bed(), warm)
	for c: Vector2i in field:
		var s: Array = field[c]
		out[c] = [s[0], float(s[1]) + STONE_H, float(s[2])]
	return out


## The stone with a few embers raked up against its warm side.
static func _bed() -> Dictionary:
	var out := stone()
	for x in range(-10, 10):
		for z in range(HALF.y + 1, HALF.y + 4):
			var c := Vector2i(x, z)
			if ClayMoveModels._rand(c, 63) < 0.72:
				out[c] = [_pick(EMBER, c, 3), 0.012 + 0.02 * ClayMoveModels._rand(c, 65), 0.0]
	return out


static func _turn(cells: Dictionary, warm: int) -> Dictionary:
	if warm == 0:
		return cells
	var out := {}
	for c: Vector2i in cells:
		out[ClayMoveModels._turned(c, warm)] = cells[c]
	return out


# --- the plan of a stage --------------------------------------------------

## Fills in ClayMoveModels._plan for one of LOOKS: "base", "pieces", "raw".
static func plan(out: Dictionary, e: Dictionary, n: int, warm: int) -> void:
	match str(out["look"]):
		"melt":
			_plan_melt(out, e, n)
		"roll_up":
			_plan_rolls(out, e, n)
		"scrape_tar":
			_plan_tar(out, n)
		"grind":
			_plan_grind(out, e, n)
	if warm == 0:
		return
	out["base"] = _turn(out["base"], warm)
	for k in (out["raw"] as Dictionary):
		out["raw"][k] = _turn(out["raw"][k], warm)
	for p: Dictionary in out["pieces"]:
		for part in ["cells", "to", "left"]:
			if p.has(part):
				p[part] = _turn(p[part], warm)
		if int(p["along"]) >= 0 and warm % 2 == 1:
			p["along"] = 1 - int(p["along"])


static func _round_at(mid: Vector2, r: float) -> Dictionary:
	var out := {}
	for x in range(floori(mid.x - r), ceili(mid.x + r)):
		for z in range(floori(mid.y - r), ceili(mid.y + r)):
			if (Vector2(x + 0.5, z + 0.5) - mid).length() < r:
				out[Vector2i(x, z)] = "#"
	return out


## Lumps on the cold side, and where each lies once it is pushed to the warm.
static func _plan_melt(out: Dictionary, e: Dictionary, n: int) -> void:
	out["base"] = _bed()
	var own := ClayMoveModels._palette(str(e["src"]["item"]))
	for k in n:
		var x := lerpf(-9.0, 9.0, 0.5 if n == 1 else k / float(n - 1))
		var from := Vector2(x, -5.0 + (k % 2))
		var p := ClayMoveModels._piece(_round_at(from, 2.7), STONE_H, STONE_H + 0.05)
		p["to"] = _round_at(Vector2(x, 5.0), 3.3)
		out["pieces"].append(p)
		var raw := {}
		for c: Vector2i in p["cells"]:
			var d := (Vector2(c) + Vector2(0.5, 0.5) - from).length() / 2.7
			raw[c] = [_pick(own, c, k).darkened(0.12), STONE_H + maxf(0.014, 0.052 * sqrt(1.0 - d * d) - 0.008 * ClayMoveModels._rand(c, k)), 0.0]
		out["raw"][k] = raw


## Sheets of bark lying flat, each to be rolled up.
static func _plan_rolls(out: Dictionary, e: Dictionary, n: int) -> void:
	var pal := ClayMoveModels._palette(str(e["src"]["item"]))
	out["pal"] = pal
	for k in n:
		var z0 := roundi((k - n * 0.5) * 7.0)
		var cells := {}
		var raw := {}
		for x in range(-11, 11):
			for z in range(z0, z0 + 6):
				var c := Vector2i(x, z)
				cells[c] = "#"
				raw[c] = [_pick(pal, Vector2i(floori(x / 4.0), z), k), 0.012 + (0.006 if (x + k) % 5 == 0 else 0.0), 0.0]
		var p := ClayMoveModels._piece(cells, 0.0, 0.016)
		p["mid"] = z0 + 3
		out["pieces"].append(p)
		out["raw"][k] = raw


## The cold stone black with tar, the burnt rolls glowing beside it.
static func _plan_tar(out: Dictionary, n: int) -> void:
	out["pal"] = TAR
	var base := stone()
	for x in range(-11, 11):
		for z in range(HALF.y + 1, HALF.y + 4):
			var c := Vector2i(x, z)
			base[c] = [_pick(EMBER, Vector2i(floori(x / 2.0), z), 5), 0.05 if z == HALF.y + 2 else 0.032, 0.0]
	out["base"] = base
	for k in n:
		var cells := {}
		var raw := {}
		for z in range(roundi(lerpf(-HALF.y, HALF.y, k / float(n))), roundi(lerpf(-HALF.y, HALF.y, (k + 1) / float(n)))):
			for x in range(-10, 11):
				var c := Vector2i(x, z)
				cells[c] = "#"
				raw[c] = [TAR_SHEEN if ClayMoveModels._rand(c, 67) < 0.1 else _pick(TAR, c), STONE_H + 0.006 + 0.004 * ClayMoveModels._rand(c, 69), 0.0]
		var p := ClayMoveModels._piece(cells, STONE_H, STONE_H + 0.01, 0)
		var heap := {}   # what the strip leaves at the stone's edge
		for c: Vector2i in cells:
			if c.x < -7:
				heap[c + Vector2i(-HALF.x + 9, 0)] = [TAR_SHEEN if ClayMoveModels._rand(c, 71) < 0.15 else _pick(TAR, c), 0.034 + 0.022 * ClayMoveModels._rand(c, 73), 0.0]
		p["left"] = heap
		out["pieces"].append(p)
		out["raw"][k] = raw


## Powder and fat in a heap, ground together in rounds from the middle out.
static func _plan_grind(out: Dictionary, e: Dictionary, n: int) -> void:
	out["base"] = stone()
	var own := ClayMoveModels._palette(str(e["src"]["item"]))
	var was := 0.0
	for k in n:
		var r := lerpf(ROUND_IN, ROUND_OUT, 0.0 if n == 1 else k / float(n - 1))
		var cells := {}
		var raw := {}
		for c: Vector2i in _round_at(Vector2.ZERO, r / V):
			var d := ClayMoveModels._mid(c).length()
			if d < was:
				continue
			cells[c] = "#"
			var fat := ClayMoveModels._rand(Vector2i(floori(c.x / 2.0), floori(c.y / 2.0)), 75) < 0.4
			raw[c] = [_pick(FAT if fat else own, c), STONE_H + 0.012 + (0.02 if fat else 0.012) * ClayMoveModels._rand(c, 77) + 0.02 * maxf(0.0, 1.0 - d / ROUND_OUT), 0.0]
		var p := ClayMoveModels._piece(cells, STONE_H, STONE_H + 0.02)
		p["r"] = r
		out["pieces"].append(p)
		out["raw"][k] = raw
		was = r


# --- the look -------------------------------------------------------------

## Piece `k` once it is worked, `off` columns wide of the gold line.
static func lay(field: Dictionary, plan: Dictionary, k: int, off: int) -> void:
	var p: Dictionary = plan["pieces"][k]
	match str(plan["look"]):
		"melt":
			for c: Vector2i in p["to"]:
				field[c] = [GLINT if ClayMoveModels._rand(c, 79 + k) < 0.12 else _pick(SHINE, c, k), STONE_H + 0.014, 0.0]
		"roll_up":
			for c: Vector2i in p["cells"]:
				var t := ClayMoveModels._turned(c, -int(plan["warm"]))
				var d := absi(t.y * 2 + 1 - int(p["mid"]) * 2)
				if d > 3:
					continue
				var end := absi(t.x * 2 + 1) > 19
				field[c] = [ClayMoveModels.PORE if end and d == 1 else _pick(plan["pal"], Vector2i(floori(t.x / 3.0), t.y), k).darkened(0.0 if d == 1 else 0.18), 0.062 if d == 1 else 0.044, 0.0]
		"scrape_tar":
			field.merge(p["left"], true)
			for c: Vector2i in p["cells"]:   # short of the line, or past it: tar stays at both ends
				var t := ClayMoveModels._turned(c, -int(plan["warm"]))
				if minf(t.x + 10.0, 10.0 - t.x) < absi(off) * 1.5:
					field[c] = plan["raw"][k][c]
		"grind":
			for c: Vector2i in p["cells"]:
				if off != 0 and ClayMoveModels._rand(Vector2i(floori(c.x / 3.0), c.y), 81) < 0.35:
					field[c] = [_pick(FAT, c), STONE_H + 0.014, 0.0]
					continue
				var swirl := posmod(roundi(ClayMoveModels._mid(c).angle() * 3.0 + ClayMoveModels._mid(c).length() * 60.0), 5) == 0
				field[c] = [(plan["pal"][0] as Color).darkened(0.12) if swirl else _pick(plan["pal"], c), STONE_H + (0.014 if swirl else 0.01), 0.0]


## Lumps worked again after they shone.
static func scorch(field: Dictionary, plan: Dictionary, thin: Array) -> void:
	for k in thin:
		if int(k) < (plan["pieces"] as Array).size() and (plan["pieces"][int(k)] as Dictionary).has("to"):
			for c: Vector2i in plan["pieces"][int(k)]["to"]:
				field[c] = [_pick(SCORCH, c, int(k)), STONE_H + 0.01 + 0.008 * ClayMoveModels._rand(c, 83), 0.0]


## The shining lump under a look line (on the stone, in columns), or -1.
static func shining_at(plan: Dictionary, done: int, at: Vector2) -> int:
	for k in done:
		if ((plan["pieces"][k] as Dictionary).get("to", {}) as Dictionary).has(Vector2i(at.floor())):
			return k
	return -1
