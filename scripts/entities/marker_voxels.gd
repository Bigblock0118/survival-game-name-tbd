class_name MarkerVoxels
extends RefCounted
## Trail markers in the blocky voxel style (asked for by Block, 2026-12-22:
## "simple, easy to do ways to mark trails for ease of returning home and
## traveling"): a cairn of stacked stones, a marker stick with a tie at its
## top, and a blaze cut through a tree's bark. Each look is built once and
## shared (VoxelShapes.cached). The model's forward is +Z: a cairn's pointer
## stone and a stick's lean point that way, so a marker turned by its facing
## points along the trail.

## Cell sizes: stones are chunky, a stick and its tie finer.
const STONE_CELL := 0.04
const STICK_CELL := 0.025
const BLAZE_CELL := 0.02

## Stone colours by rock (as the rubble icons), each a few shades so a stone
## reads speckled.
const ROCK := {
	"granite": [Color8(164, 162, 156), Color8(152, 150, 144), Color8(170, 167, 160), Color8(140, 138, 132)],
	"limestone": [Color8(206, 200, 184), Color8(196, 190, 174), Color8(212, 206, 192), Color8(186, 180, 164)],
	"sandstone": [Color8(196, 164, 114), Color8(214, 184, 134), Color8(178, 146, 100)],
	"basalt": [Color8(84, 84, 86), Color8(70, 70, 72), Color8(98, 98, 100)],
	"shale": [Color8(108, 110, 114), Color8(92, 94, 98), Color8(124, 126, 130)],
	"slate": [Color8(80, 86, 98), Color8(70, 76, 88), Color8(90, 96, 108)],
}
const STICK := [Color8(150, 112, 74), Color8(132, 98, 66), Color8(164, 124, 84)]
const STICK_END := Color8(204, 172, 128)
## Ties: a twist of cut grass, a strip of birch bark, a rag of cloth.
const TIE := {
	"grass": [Color8(196, 182, 112), Color8(176, 164, 96), Color8(212, 196, 128)],
	"bark": [Color8(232, 226, 210), Color8(232, 226, 210), Color8(72, 66, 62)],
	"cloth": [Color8(200, 190, 160), Color8(188, 178, 148)],
}
## A fresh blaze is bright sapwood; an old one weathers grey.
const BLAZE_FRESH := [Color8(240, 226, 182), Color8(232, 216, 170), Color8(246, 234, 194)]
const BLAZE_OLD := [Color8(132, 124, 110), Color8(120, 112, 100), Color8(142, 134, 120)]
## The cut edge of the bark round it.
const BLAZE_RIM := [Color8(112, 82, 58), Color8(96, 70, 50)]

## Stone sizes up a cairn, bottom first (x across, y up, z along), metres.
const STONES := [
	Vector3(0.46, 0.20, 0.40), Vector3(0.38, 0.18, 0.32), Vector3(0.30, 0.16, 0.26),
	Vector3(0.24, 0.14, 0.20), Vector3(0.18, 0.12, 0.16), Vector3(0.14, 0.10, 0.12),
]
## The pointer stone laid on top: long along +Z.
const POINTER := Vector3(0.12, 0.09, 0.36)


## A cairn of `stones` stones of `rock`, with a long stone laid on top
## pointing +Z when `pointer`. Height is the sum of the stones (about
## 0.3 m for 2, 0.8 m for 5).
static func cairn(stones: int, rock: String, pointer: bool) -> Mesh:
	var key := "cairn:%d:%s:%s" % [stones, rock, pointer]
	return VoxelShapes.cached(key, func() -> Mesh: return _cairn(stones, rock, pointer))


static func cairn_height(stones: int, pointer: bool) -> float:
	var h := 0.0
	for i in clampi(stones, 0, STONES.size()):
		h += (STONES[i] as Vector3).y * 0.92
	if pointer:
		h += POINTER.y
	return h


static func _cairn(stones: int, rock: String, pointer: bool) -> Mesh:
	var g := VoxelShapes.new(STONE_CELL)
	var col: Array = ROCK.get(rock, ROCK["granite"])
	var y := 0.0
	var n := clampi(stones, 1, STONES.size())
	for i in n:
		var s: Vector3 = STONES[i]
		# Each stone a little off the one below and turned, as stacked by hand.
		var off := Vector3(sin(i * 2.3) * 0.03, 0.0, cos(i * 1.7) * 0.03)
		# Rounded lumps (a squashed ball), so it reads as stones, not bricks.
		var r := s.x * 0.5
		g.ball(off + Vector3(0, y + s.y * 0.5, 0), r, col, Vector3(1.0, s.y / s.x, s.z / s.x))
		y += s.y * 0.92
	if pointer:
		var pr := POINTER.z * 0.5
		g.ball(Vector3(0, y + POINTER.y * 0.4, 0.08), pr, col, Vector3(POINTER.x / POINTER.z, POINTER.y / POINTER.z, 1.0))
	return g.mesh()


## A marker stick pushed into the ground, leaning toward +Z, with `tie`
## ("grass", "bark", "cloth" or "") at its top; `dye` tints a cloth tie.
static func stick(tie: String, dye: Color = Color(0, 0, 0, 0)) -> Mesh:
	var key := "marker_stick:%s:%s" % [tie, dye.to_html()]
	return VoxelShapes.cached(key, func() -> Mesh: return _stick(tie, dye))


## The stick's lean from upright, radians, and its length above ground.
const LEAN := 0.16
const STICK_LEN := 1.3


static func stick_top() -> Vector3:
	return Vector3(0, cos(LEAN), sin(LEAN)) * STICK_LEN


static func _stick(tie: String, dye: Color) -> Mesh:
	var g := VoxelShapes.new(STICK_CELL)
	var top := stick_top()
	g.rod(Vector3.ZERO, top, 0.022, STICK, 0.8)
	g.box(top - Vector3(0.012, 0.0, 0.012), top + Vector3(0.012, 0.02, 0.012), STICK_END)
	var at := top - top.normalized() * 0.12
	match tie:
		"grass":
			var col: Array = TIE["grass"]
			# A twist wrapped round the stick, its loose ends hanging.
			g.ring(at, top.normalized(), 0.04, 0.018, col)
			# A knot of grass whose loose ends hang and splay.
			g.ball(at + Vector3(0.03, 0.0, 0.0), 0.035, col)
			g.rod(at + Vector3(0.04, 0, 0), at + Vector3(0.10, -0.34, 0.02), 0.018, col, 0.5)
			g.rod(at + Vector3(0.03, 0, 0.02), at + Vector3(0.0, -0.30, 0.07), 0.016, col, 0.5)
			g.rod(at + Vector3(0.03, 0, -0.02), at + Vector3(0.05, -0.26, -0.07), 0.016, col, 0.5)
		"bark":
			var col2: Array = TIE["bark"]
			g.ring(at, top.normalized(), 0.032, 0.012, col2)
			g.box(at + Vector3(0.01, -0.34, -0.01), at + Vector3(0.06, 0.0, 0.01), col2)
		"cloth":
			var col3: Array = TIE["cloth"]
			if dye.a > 0.0:
				col3 = [dye, dye.darkened(0.12), dye.lightened(0.06)]
			g.ring(at, top.normalized(), 0.032, 0.012, col3)
			# A rag hanging off to one side, wider at its end.
			g.box(at + Vector3(0.01, -0.30, -0.012), at + Vector3(0.10, 0.0, 0.012), col3)
			g.box(at + Vector3(0.10, -0.36, -0.012), at + Vector3(0.14, -0.10, 0.012), col3)
	return g.mesh()


## A blaze on a trunk of radius r: the slab of bark and wood cut off the
## trunk's +Z side leaves a flat pale face, drawn as the cells of the trunk's
## outer shell in front of that face (so it sits on the bark however round
## the trunk is), the bark's cut edge darker round it. The mesh's origin is
## on the trunk's axis at the blaze's middle. `age` 0 is fresh, 1 fully
## weathered (TrailMarkers.blaze_age); looks are shared per radius step and
## age step.
static func blaze(r: float, age: float) -> Mesh:
	var step := clampi(roundi(age * 3.0), 0, 3)
	var rk := clampi(roundi(r / BLAZE_CELL), 2, 40)
	return VoxelShapes.cached("blaze:%d:%d" % [rk, step], func() -> Mesh: return _blaze(rk * BLAZE_CELL, step / 3.0))


const BLAZE_W := 0.14
const BLAZE_H := 0.26
## How far the face stands proud of the drawn bark, so it isn't lost in it.
const BLAZE_PROUD := 0.012


static func _blaze(r: float, age: float) -> Mesh:
	var g := VoxelShapes.new(BLAZE_CELL)
	var wood: Array = []
	for i in (BLAZE_FRESH as Array).size():
		wood.append((BLAZE_FRESH[i] as Color).lerp(BLAZE_OLD[i], age))
	var w := minf(BLAZE_W * 0.5, r * 0.8)
	var h := BLAZE_H * 0.5
	var outer := r + BLAZE_PROUD
	# The face: as deep into the trunk as its width cuts the round.
	var face := maxf(r - sqrt(maxf(0.0, r * r - w * w)), BLAZE_CELL) + BLAZE_CELL * 0.5
	var rim := BLAZE_CELL * 1.5
	var k0 := g.at(Vector3(-w - rim, -h - rim, r - face - BLAZE_CELL))
	var k1 := g.at(Vector3(w + rim, h + rim, outer))
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for z in range(k0.z, k1.z + 1):
				var k := Vector3i(x, y, z)
				var p := g.centre(k)
				var d := Vector2(p.x, p.z).length()
				if d > outer or d < r - face - BLAZE_CELL * 0.5:
					continue
				if absf(p.x) <= w and absf(p.y) <= h:
					if p.z >= r - face:
						g.put(k, wood)
				elif absf(p.x) <= w + rim and absf(p.y) <= h + rim and d > r - BLAZE_CELL:
					g.put(k, BLAZE_RIM)
	return g.mesh()
