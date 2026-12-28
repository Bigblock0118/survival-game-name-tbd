class_name HaftMoveModels
extends RefCounted
## Looks for shafts and hafts with glue in them (HandMoves; plan approved by
## Block, 2026-12-28): the feathers of an arrow or a dart, and a sickle's
## groove, the pitch run into it and the flakes pressed in. HandMoveModels
## draws the rod itself and asks here for these parts of it. Looks only:
## nothing here reads or changes game state.

const LOOKS := ["fletch", "groove", "fill", "flakes"]
const FEATHERS := Vector2(0.05, 0.24)   # shares of the shaft its feathers take
const EDGE := Vector2(0.4, 0.94)        # and a haft its groove
const VANE_M := 0.034


## Each place's share along the rod, or [] for a look that isn't one of these.
static func along(look: String, n: int) -> Array:
	var out := []
	if not LOOKS.has(look):
		return out
	for k in n:
		out.append(lerpf(FEATHERS.x, FEATHERS.y, 0.5) if look == "fletch" else lerpf(EDGE.x, EDGE.y, (k + 0.5) / n))
	return out


## How far beside the rod's middle a place lies.
static func aside(look: String, k: int) -> float:
	return (0.03 if k % 2 == 0 else -0.03) if look == "fletch" else 0.0


## What a stage's done places add to the rod's slices ("vanes", "groove",
## "flake").
static func apply(rod: Dictionary, look: String, did: Array, n: int, loose: Array, col: Color) -> void:
	var slices: Array = rod["slices"]
	for s: Dictionary in slices:
		var f := float(s["f"])
		if look == "fletch":
			if f >= FEATHERS.x and f <= FEATHERS.y:
				s["vanes"] = [did.has(0), did.size() >= n, col]
			continue
		if f < EDGE.x or f > EDGE.y:
			continue
		var k := clampi(floori((f - EDGE.x) / (EDGE.y - EDGE.x) * n), 0, n - 1)
		if not did.has(k):
			continue
		match look:
			"groove":
				s["groove"] = Color(0, 0, 0, 0)
			"fill":
				s["groove"] = col if not loose.has(k) else col.lightened(0.25)
			"flakes":
				var mid := absf((f - EDGE.x) / (EDGE.y - EDGE.x) * n - k - 0.5)
				s["flake"] = [col, 0.036 * (1.0 - mid * 0.7)]


## Draws them on one slice of the rod, from x0 to x1 (z: its middle).
static func draw(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, s: Dictionary, x0: float, x1: float, r0: float, z: float, k: int) -> void:
	var top := r0 + float(s["r"])
	if s.has("vanes"):
		var c := HandMoveModels._tone(s["vanes"][2])
		if k % 2 == 1:
			c = c.darkened(0.14)
		for side in 2:
			if bool(s["vanes"][side]):
				var a := z if side == 0 else z - VANE_M
				HandMoveModels._put(verts, norms, cols, x0, x1, r0 - 0.002, r0 + 0.003, a, a + VANE_M, c)
	if s.has("groove"):
		var g: Color = s["groove"]
		var c := HandMoveModels._tone(WorkpieceModels.FRESH_WOOD[1]).darkened(0.55) if g.a == 0.0 else HandMoveModels._tone(g).darkened(0.25 if k % 3 != 0 else 0.0)
		HandMoveModels._put(verts, norms, cols, x0, x1, top - 0.004, top + (0.001 if g.a == 0.0 else 0.005), z - 0.006, z + 0.006, c)
	if s.has("flake"):
		var c := HandMoveModels._tone(s["flake"][0])
		HandMoveModels._put(verts, norms, cols, x0, x1, top, top + float(s["flake"][1]), z - 0.0035, z + 0.0035, c if k % 2 == 0 else c.lightened(0.14))
