class_name FishFrameVoxels
extends RefCounted
## The fish drying frame and the beach seine in the blocky voxel style
## (asked for by Kyle, 2026-12-24; docs/design/fish-frames-and-seines.md).
## Every look is built once and shared (VoxelShapes.cached), so a frame full
## of fish is many instances of a few meshes. Look only.

const POLE := [Color8(122, 92, 66), Color8(96, 72, 52), Color8(144, 108, 72)]
const POLE_L := [Color8(150, 118, 84), Color8(132, 102, 72)]
const CORD := [Color8(196, 164, 112), Color8(164, 132, 86)]
const BIRCH := [Color8(226, 218, 200), Color8(226, 218, 200), Color8(110, 102, 94)]
const STONE := [Color8(164, 162, 156), Color8(140, 138, 132), Color8(114, 112, 108)]
## Each fish species as it hangs: length and body depth (half, m), colours
## [back, side, belly, fin, flesh], its markings and shape, and whether it
## is a small fish strung by the gills (Kyle, 2026-12-24: "more models for
## the fish drying"). A species not listed hangs as "trout".
const SPECIES := {
	"trout": {"len": 0.4, "half": 0.05, "cols": [Color8(70, 74, 50), Color8(176, 154, 100), Color8(226, 214, 180), Color8(110, 100, 70), Color8(226, 160, 140)], "marks": "spots"},
	"salmon": {"len": 0.56, "half": 0.062, "cols": [Color8(64, 78, 92), Color8(196, 202, 206), Color8(232, 232, 228), Color8(96, 104, 110), Color8(232, 138, 96)], "marks": "spots_few"},
	"grayling": {"len": 0.38, "half": 0.045, "cols": [Color8(78, 84, 90), Color8(162, 166, 170), Color8(222, 222, 218), Color8(120, 84, 100), Color8(226, 186, 170)], "marks": "sail"},
	"cod": {"len": 0.58, "half": 0.068, "cols": [Color8(104, 96, 66), Color8(170, 160, 118), Color8(226, 222, 204), Color8(120, 110, 80), Color8(236, 228, 214)], "marks": "mottle"},
	"burbot": {"len": 0.46, "half": 0.045, "cols": [Color8(70, 62, 40), Color8(122, 108, 66), Color8(200, 190, 160), Color8(86, 76, 50), Color8(234, 222, 206)], "marks": "mottle"},
	"pike": {"len": 0.62, "half": 0.05, "cols": [Color8(52, 70, 40), Color8(108, 128, 70), Color8(214, 210, 176), Color8(120, 100, 60), Color8(234, 222, 210)], "marks": "bars_light"},
	"perch": {"len": 0.28, "half": 0.05, "cols": [Color8(66, 80, 46), Color8(156, 156, 76), Color8(222, 216, 186), Color8(200, 96, 56), Color8(232, 214, 200)], "marks": "bars_dark"},
	"bream": {"len": 0.4, "half": 0.08, "cols": [Color8(84, 78, 56), Color8(156, 134, 84), Color8(212, 196, 156), Color8(90, 84, 70), Color8(232, 214, 200)], "marks": ""},
	"tench": {"len": 0.38, "half": 0.06, "cols": [Color8(52, 60, 32), Color8(96, 106, 52), Color8(176, 164, 96), Color8(60, 66, 38), Color8(228, 206, 190)], "marks": ""},
	"roach": {"len": 0.22, "half": 0.034, "cols": [Color8(70, 84, 90), Color8(196, 200, 200), Color8(234, 234, 230), Color8(200, 84, 60), Color8(230, 210, 200)], "marks": "", "small": true},
	"herring": {"len": 0.25, "half": 0.03, "cols": [Color8(60, 84, 110), Color8(200, 208, 214), Color8(238, 240, 240), Color8(110, 120, 130), Color8(214, 176, 170)], "marks": "", "small": true},
	"eel": {"len": 0.66, "half": 0.03, "cols": [Color8(44, 42, 28), Color8(78, 74, 46), Color8(160, 150, 104), Color8(70, 66, 40), Color8(230, 220, 206)], "marks": "", "shape": "eel"},
	"flounder": {"len": 0.32, "half": 0.1, "cols": [Color8(110, 92, 62), Color8(132, 112, 76), Color8(236, 234, 226), Color8(100, 84, 58), Color8(236, 230, 220)], "marks": "orange_spots", "shape": "flat"},
}
## How drying, stockfish and smoke change a fish's colours: [tint, share].
const CURES := {
	"dried": [Color8(150, 132, 104), 0.55],
	"stockfish": [Color8(200, 194, 178), 0.7],
	"smoked": [Color8(176, 112, 50), 0.65],
}


static func species_look(species: String) -> Dictionary:
	return SPECIES.get(species, SPECIES["trout"])


static func is_small(species: String) -> bool:
	return bool(species_look(species).get("small", false))


## Frame size: posts this far apart; the bars' heights for a frame of one,
## two or three bars (the small, the standard and the tall fish frame).
const HALF_W := 1.5
const BAR_HEIGHTS := {1: [1.45], 2: [1.85, 1.25], 3: [2.45, 1.85, 1.25]}
const SLOTS_PER_BAR := 10


static func bar_heights(bars: int) -> Array:
	return BAR_HEIGHTS.get(clampi(bars, 1, 3), BAR_HEIGHTS[2])


static func frame(bars: int) -> Mesh:
	return VoxelShapes.cached("fishframe.frame.%d" % bars, _frame.bind(bars))


static func _frame(bars: int) -> Mesh:
	var g := VoxelShapes.new(0.03)
	var hs := bar_heights(bars)
	var top := float(hs[0]) + 0.03
	var half_w := HALF_W if bars > 1 else HALF_W * 0.7
	# Two forked posts set in the ground, each braced by a slanted prop, and
	# the bars lashed across: the top one rests in the forks.
	for side: float in [-half_w, half_w]:
		g.rod(Vector3(side, 0.0, 0.0), Vector3(side, top, 0.0), 0.05 if bars > 1 else 0.04, POLE)
		g.rod(Vector3(side, top - 0.02, 0.0), Vector3(side - 0.07 * signf(side), top + 0.14, 0.0), 0.03, POLE)
		g.rod(Vector3(side, top - 0.02, 0.0), Vector3(side + 0.07 * signf(side), top + 0.12, 0.0), 0.03, POLE)
		g.rod(Vector3(side * 1.12, 0.0, -0.55), Vector3(side, top * 0.8, -0.03), 0.035, POLE)
		if bars == 3:
			g.rod(Vector3(side * 1.12, 0.0, 0.55), Vector3(side, top * 0.8, 0.03), 0.035, POLE)
		for h in hs:
			var c := Vector3(side, float(h), 0.0)
			g.box(c - Vector3(0.07, 0.05, 0.07), c + Vector3(0.07, 0.05, 0.07), CORD)
	for h in hs:
		g.rod(Vector3(-half_w - 0.12, float(h), 0.0), Vector3(half_w + 0.12, float(h), 0.0), 0.035, POLE_L)
	return g.mesh()


## Where hanging slot i (0 up, the top bar first) sits on a frame of `bars`
## bars, as an offset from its middle; slots_per_bar from the frame's data.
static func slot_pos(i: int, bars: int, slots_per_bar: int = SLOTS_PER_BAR) -> Vector3:
	var hs := bar_heights(bars)
	var half_w := HALF_W if bars > 1 else HALF_W * 0.7
	var bar := mini(i / slots_per_bar, hs.size() - 1)
	var slot := i % slots_per_bar
	var step := (half_w * 2.0 - 0.3) / slots_per_bar
	# Every other bar hangs half a slot along, so long fish hang between.
	var off := 0.25 if bar % 2 == 1 else -0.25
	return Vector3(-half_w + 0.15 + step * (slot + 0.5 + off), float(hs[bar]), 0.0)


## One fish of `species`, hanging head down from a bar at y = 0, its side
## facing +z. cure is "" (fresh), "dried", "stockfish" or "smoked"; split
## fish hang opened out flat, pale flesh to the front.
static func fish(species: String, cure: String, split: bool) -> Mesh:
	var sp := species if SPECIES.has(species) else "trout"
	return VoxelShapes.cached("fishframe.fish.%s.%s.%s" % [sp, cure, split], _fish.bind(sp, cure, split))


## A string of small fish tied through the gills, hanging from a bar at y = 0.
static func fish_string(species: String, cure: String, n: int) -> Mesh:
	var sp := species if SPECIES.has(species) else "herring"
	return VoxelShapes.cached("fishframe.string.%s.%s.%d" % [sp, cure, n], _fish_string.bind(sp, cure, n))


static func _cols(sp: String, cure: String) -> Array:
	var base: Array = species_look(sp)["cols"]
	if not CURES.has(cure):
		return base
	var tint: Color = CURES[cure][0]
	var share: float = CURES[cure][1]
	var out := []
	for c: Color in base:
		out.append(c.lerp(tint, share))
	return out


static func _fish(sp: String, cure: String, split: bool) -> Mesh:
	var g := VoxelShapes.new(0.012)
	var d := species_look(sp)
	var s := 0.82 if cure == "stockfish" else (0.92 if cure != "" else 1.0)
	_one_fish(g, d, _cols(sp, cure), Vector3.ZERO, s, split and str(d.get("shape", "")) != "eel", true)
	g.rod(Vector3(0.0, 0.02, -0.03), Vector3(0.0, 0.02, 0.03), 0.01, CORD)
	return g.mesh()


static func _fish_string(sp: String, cure: String, n: int) -> Mesh:
	var g := VoxelShapes.new(0.012)
	var d := species_look(sp)
	var cols := _cols(sp, cure)
	var s := 0.85 if cure == "stockfish" else (0.93 if cure != "" else 1.0)
	# A cord down from the bar, a fish hung head up on it every few
	# centimetres, turned a little each way.
	var length := float(d["len"]) * s
	var step := length * 0.55
	g.rod(Vector3(0.0, 0.02, 0.0), Vector3(0.0, -step * n - 0.02, 0.0), 0.004, CORD)
	for i in n:
		var top := Vector3(0.012 * (1 if i % 2 == 0 else -1), -step * i - 0.01, 0.022 * (1 if i % 2 == 0 else -1))
		_one_fish(g, d, cols, top, s, false, false)
	return g.mesh()


## Draws one fish whose tail (head_down) or head (else) is at `top`.
static func _one_fish(g: VoxelShapes, d: Dictionary, cols: Array, top: Vector3, s: float, split: bool, head_down: bool) -> void:
	var length := float(d["len"]) * s
	var shape := str(d.get("shape", ""))
	var marks := str(d.get("marks", ""))
	var flat := shape == "flat"
	var eel := shape == "eel"
	# Rows of cells run from the tail to the head: down from a tail tied at
	# the bar, or up from a tail at the bottom of a string.
	var bottom := top.y - length
	if not eel:
		var ty := top.y - 0.05 * s if head_down else bottom + 0.05 * s
		var tip_y := top.y - 0.005 if head_down else bottom + 0.005
		for lobe: float in [-1.0, 1.0]:
			g.rod(Vector3(top.x, ty, top.z), Vector3(top.x + 0.035 * lobe * s, tip_y, top.z), 0.005, cols[3])
	var body := length - (0.0 if eel else 0.05 * s)
	var n := maxi(3, ceili(body / g.v))
	var skip := 1 if eel else 5
	var r_top := floori(top.y / g.v)
	var r_bottom := floori(bottom / g.v)
	for i in n:
		var t := float(i) / maxf(n - 1, 1)
		var r := r_top - skip - i if head_down else r_bottom + skip + i
		var y0 := r * g.v
		var y := y0 + g.v
		var prof := float(d["half"]) * s
		if eel:
			prof *= 0.7 + 0.3 * sin(clampf(t / 0.3, 0.0, 1.0) * PI * 0.5)
		elif flat:
			prof *= 0.25 + 0.75 * sin(clampf(t, 0.05, 0.95) * PI)   # a rounded diamond
		else:
			prof *= 0.25 + 0.75 * sin(clampf(t / 0.7, 0.0, 1.0) * PI * 0.5)
			if t > 0.82:
				prof *= lerpf(1.0, 0.7, (t - 0.82) / 0.18)
		var half := prof * (1.6 if split else 1.0)
		var thick := (0.008 if split or flat else maxf(prof * 0.4, 0.008)) * s
		var head := t > 0.82 and not flat and not eel
		var x0 := top.x - half
		var x1 := top.x + half
		if split:
			g.box(Vector3(x0, y0, top.z - thick), Vector3(x1, y, top.z + thick), cols[1])
			if t < 0.9:
				g.box(Vector3(x0 + g.v, y0, top.z + thick - g.v * 0.5), Vector3(x1 - g.v, y, top.z + thick + g.v * 0.5), cols[4])
			continue
		var side: Variant = [cols[1], cols[1], cols[2]]
		if flat:
			side = cols[1]
		g.box(Vector3(x0, y0, top.z - thick), Vector3(x1, y, top.z + thick), cols[0] if head else side)
		if not head and not flat:
			g.box(Vector3(x1 - (x1 - x0) * 0.28, y0, top.z - thick), Vector3(x1 + 0.001, y, top.z + thick), cols[0])
			g.box(Vector3(x0, y0, top.z - thick), Vector3(x0 + g.v, y, top.z + thick), cols[2])
		if flat:
			g.box(Vector3(x0, y0, top.z - thick - g.v * 0.5), Vector3(x1, y, top.z - thick), cols[2])   # white blind side
		_marks(g, marks, cols, i, Vector3(x0, y0, top.z + thick), x1 - x0, t)
	if not split and not flat:
		# An eye each side near the head end.
		var er := int(n * 0.92)
		var ey := ((r_top - skip - er) if head_down else (r_bottom + skip + er)) * g.v + g.v * 0.5
		var thick := maxf(float(d["half"]) * s * 0.4, 0.008) * s
		for z: float in [-1.0, 1.0]:
			g.put(g.at(Vector3(top.x + float(d["half"]) * s * 0.3, ey, top.z + (thick + g.v * 0.5) * z)), Color8(24, 22, 20))
	if marks == "sail" and not split:
		var a := float((r_top - skip - int(n * 0.35)) if head_down else (r_bottom + skip + int(n * 0.35))) * g.v
		var b := float((r_top - skip - int(n * 0.7)) if head_down else (r_bottom + skip + int(n * 0.7))) * g.v
		g.box(Vector3(top.x + float(d["half"]) * s, minf(a, b), top.z - 0.003), Vector3(top.x + float(d["half"]) * s + 0.035, maxf(a, b), top.z + 0.003), cols[3])


## Spots, bars or mottling on the row of cells at `at`, width w across.
static func _marks(g: VoxelShapes, marks: String, cols: Array, row: int, at: Vector3, w: float, t: float) -> void:
	if marks == "" or t > 0.85 or t < 0.1:
		return
	var cells := maxi(1, int(w / g.v))
	for c in cells:
		var h := absi((row * 73856093) ^ (c * 19349663)) % 97
		var p := Vector3(at.x + (c + 0.5) * g.v, at.y + g.v * 0.5, at.z + g.v * 0.5)
		match marks:
			"spots":
				if h < 7:
					g.put(g.at(p), Color8(150, 60, 44) if h < 2 else Color8(46, 40, 32))
			"spots_few":
				if h < 4 and c > cells / 2:
					g.put(g.at(p), Color8(40, 44, 50))
			"mottle":
				if h < 14:
					g.put(g.at(p), (cols[0] as Color).lerp(cols[1], 0.55))
			"orange_spots":
				if h < 7:
					g.put(g.at(p), Color8(206, 110, 50))
			"bars_dark":
				if row % 6 < 2 and c > cells / 4:
					g.put(g.at(p), Color8(46, 52, 30))
			"bars_light":
				if (row + (c / 2)) % 7 == 0:
					g.put(g.at(p), Color8(196, 196, 140))


## A piece of seine between two points, s0 to s1 metres along it: the float
## line at y = 0 with a birch bark float, the mesh hanging below it in
## diamonds down to a foot line with a stone sinker. One piece is SEG long,
## along +x; the view turns and stretches it along the net's curve.
const SEG := 0.5
const DROP := 1.0


static func seine_piece() -> Mesh:
	return VoxelShapes.cached("seine.piece", _seine_piece)


static func _seine_piece() -> Mesh:
	var g := VoxelShapes.new(0.012)
	g.box(Vector3(0.0, -0.006, -0.006), Vector3(SEG, 0.006, 0.006), CORD)
	g.box(Vector3(0.0, -DROP, -0.006), Vector3(SEG, -DROP + 0.012, 0.006), CORD)
	var cols := 4
	var rows := 8
	var w := SEG / cols
	for i in cols:
		for k in rows:
			var x0 := w * i
			var y0 := -DROP * k / rows
			var y1 := -DROP * (k + 1) / rows
			var xa := x0 if k % 2 == 0 else x0 + w
			var xb := x0 + w if k % 2 == 0 else x0
			g.rod(Vector3(xa, y0, 0), Vector3(xb, y1, 0), 0.003, CORD)
			g.rod(Vector3(xb, y0, 0), Vector3(xa, y1, 0), 0.003, CORD)
	g.box(Vector3(SEG * 0.5 - 0.05, -0.02, -0.03), Vector3(SEG * 0.5 + 0.05, 0.04, 0.03), BIRCH)
	g.ball(Vector3(SEG * 0.5, -DROP - 0.02, 0), 0.035, STONE, Vector3(1.3, 0.8, 1.0))
	return g.mesh()


## The staff at each end of a seine (the brail): a pole the net is tied
## along, held upright by the hauler or driven in as the shore stake.
static func seine_staff(staked: bool) -> Mesh:
	return VoxelShapes.cached("seine.staff.%s" % staked, _seine_staff.bind(staked))


static func _seine_staff(staked: bool) -> Mesh:
	var g := VoxelShapes.new(0.02)
	var top := 1.5 if staked else 1.7
	g.rod(Vector3(0.0, -DROP - 0.1, 0.0), Vector3(0.0, top, 0.0), 0.03, POLE, 0.8)
	for y: float in [0.0, -DROP * 0.5, -DROP]:
		g.box(Vector3(-0.04, y - 0.03, -0.04), Vector3(0.04, y + 0.03, 0.04), CORD)
	if staked:
		g.rod(Vector3(0.0, -DROP - 0.1, 0.0), Vector3(0.0, -DROP - 0.35, 0.0), 0.025, POLE, 0.2)
	return g.mesh()


## The seine bundled up, as it lies on the ground or rides on the back.
static func seine_bundle() -> Mesh:
	return VoxelShapes.cached("seine.bundle", _seine_bundle)


static func _seine_bundle() -> Mesh:
	var g := VoxelShapes.new(0.02)
	g.rod(Vector3(-0.45, 0.06, -0.05), Vector3(0.45, 0.06, -0.05), 0.025, POLE)
	g.rod(Vector3(-0.45, 0.06, 0.05), Vector3(0.45, 0.06, 0.05), 0.025, POLE)
	g.ball(Vector3(0.0, 0.12, 0.0), 0.2, CORD, Vector3(1.6, 0.55, 0.8))
	for x: float in [-0.22, 0.0, 0.22]:
		g.box(Vector3(x - 0.04, 0.17, -0.08), Vector3(x + 0.04, 0.22, 0.08), BIRCH)
	for x: float in [-0.12, 0.12]:
		g.ball(Vector3(x, 0.05, 0.13), 0.035, STONE)
	return g.mesh()
