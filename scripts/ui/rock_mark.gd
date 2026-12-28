class_name RockMark
extends RefCounted
## The work spot on solid rock while a hard cobble is held: where the blow that
## shapes a hammerstone lands, marked like the spots on a piece worked by hand
## (Block, 2026-12-28; docs/design/craft-cues.md). Drawn into the aim highlight,
## only with Tip help on (question 114402).

const HALF := 0.085    # m, half the square
const BAR := 0.009     # m, half a bar's width
const OUT := 0.006     # m off the face


static func wanted(a: GameAuthority, pid: int, target: Dictionary) -> bool:
	return StepGuide.helping() and StoneStriking.wants(a, pid, target) and StoneStriking.kind(Inventory.held(a.inventory(pid))) == "hard"


## As a surface of its own in `im` (the highlight's lines are ended first).
static func draw(im: ImmediateMesh, a: GameAuthority, pid: int, target: Dictionary) -> void:
	if not wanted(a, pid, target):
		return
	var n := Vector3(target["normal"]).normalized()
	var mid := (Vector3(target["micro"]) + Vector3.ONE * 0.5) * 0.5 + n * (0.25 + OUT)
	var u := n.cross(Vector3.FORWARD if absf(n.y) > 0.9 else Vector3.UP).normalized()
	var v := n.cross(u).normalized()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		_bar(im, mid + v * (HALF * s), u * (HALF + BAR), v * BAR)
		_bar(im, mid + u * (HALF * s), v * (HALF - BAR), u * BAR)
	_bar(im, mid, u * BAR * 1.8, v * BAR * 1.8)   # the point to hit
	im.surface_end()


## A flat rectangle at `at` reaching `along` and `across` either way, seen from both sides.
static func _bar(im: ImmediateMesh, at: Vector3, along: Vector3, across: Vector3) -> void:
	var q := [at - along - across, at + along - across, at + along + across, at - along + across]
	for i in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		im.surface_set_color(HandMoveModels.GOLD)
		im.surface_add_vertex(q[i])
