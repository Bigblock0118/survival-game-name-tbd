class_name FishingPole
extends RefCounted
## The fishing pole in the hands (Block, 2026-12-29; docs/design/
## line-fishing.md): a long peeled pole made of jointed lengths, so it bows
## over toward the fish, with the cord lashed at the tip. The same model is held
## in first and third person. Looks only.

const TIP := "PoleTip"
const JOINT := "PoleJoint"
const TILT := -58.0        # leans further forward than other tools, so its tip is in view
const BUTT_M := -0.42
const PARTS := 10
const FIRST_BEND := 2      # the thick end in the hands doesn't give
const STIFF := 0.35        # how much the first joint that gives turns, of the last one's
const MOST_DEG := 110.0    # the whole pole, at the very most
const THICK := 0.019
const THIN := 0.006


## Adds the pole to `t`, grip at its origin, tip up +Y.
static func build(t: Node3D, mat: Callable) -> void:
	t.rotation_degrees = Vector3(TILT, 0, 0)
	var long := float((HandLines.cfg()["pole"] as Dictionary)["tip_m"]) - BUTT_M
	var each := long / PARTS
	var at: Node3D = t
	for i in PARTS:
		var j := Node3D.new()
		j.name = "%s%d" % [JOINT, i]
		j.position.y = BUTT_M if i == 0 else each
		at.add_child(j)
		var r0 := lerpf(THICK, THIN, float(i) / PARTS)
		HeldModels.seg(j, Vector3.ZERO, Vector3(0, each, 0), r0, lerpf(THICK, THIN, float(i + 1) / PARTS), mat.call(HeldModels.BIRCH if i == 0 else HeldModels.PEELED), 4)
		if i in [3, 6]:   # a side twig's scar, dark on the peeled wood
			HeldModels.seg(j, Vector3(0, each * 0.4, 0), Vector3(0, each * 0.4 + 0.02, 0), r0 * 1.12, r0 * 1.12, mat.call(HeldModels.WOOD), 4)
		at = j
	HeldModels.seg(at, Vector3(0, each - 0.05, 0), Vector3(0, each - 0.005, 0), THIN * 1.7, THIN * 1.7, mat.call(HeldModels.CORD), 4)
	var tip := Node3D.new()
	tip.name = TIP
	tip.position.y = each
	at.add_child(tip)


## The pole's tip under `root` (a held model or the hand it is in), or null.
static func tip_of(root: Node) -> Node3D:
	return null if root == null else root.find_child(TIP, true, false) as Node3D


## Bends the pole that ends at `tip` toward `to` (a point in the space the
## pole's own node is in) by `k`: 0 straight, 1 its thin end in line with the cord.
## So a pole held up against a fish bows far more than one pointed at it.
static func bend(tip: Node3D, k: float, to := Vector3(0, -1.0, -6.0)) -> void:
	var joints: Array[Node3D] = []
	var j := tip.get_parent() as Node3D
	while j != null and str(j.name).begins_with(JOINT):
		joints.push_front(j)
		j = j.get_parent() as Node3D
	if joints.size() < PARTS or j == null:
		return
	var way := j.transform.affine_inverse() * to   # j: the pole's root, its length up +Y
	var side := Vector3(way.x, 0, way.z)
	var axis := Vector3.UP.cross(side.normalized()) if side.length() > 0.01 else Vector3.LEFT
	var all := minf(Vector3.UP.angle_to(way), deg_to_rad(MOST_DEG)) * clampf(k, 0.0, 1.0)
	var sum := 0.0
	for i in range(FIRST_BEND, PARTS):
		sum += _give(i)
	for i in range(FIRST_BEND, PARTS):
		joints[i].basis = Basis(axis, all * _give(i) / sum)


## How much joint `i` turns next to the others: the thin end gives most.
static func _give(i: int) -> float:
	return lerpf(STIFF, 1.0, float(i - FIRST_BEND) / (PARTS - 1 - FIRST_BEND))
