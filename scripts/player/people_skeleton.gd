class_name PeopleSkeleton
extends Skeleton3D
## A person's skeleton (PeopleRig). The joints under PlayerModel's root (hips,
## torso, elbows, ...) stay the thing that is posed: motions, stances, held
## tools, belts and packs all use them. Each frame, after everything else has
## moved them, the bones take over the joints' turns; a person standing still
## costs only the comparison.
##
## Cloth over the legs hangs on five bones more (DRAPES), turned here from the
## hips: the front of a skirt goes up with a raised thigh but hangs while the
## leg is behind, its back is pushed out by a leg behind but hangs while the
## thigh is raised, and "back", a cloak's one sheet, goes with whichever leg
## is further behind. So a leg never comes through what hangs over it, and a
## person who sits keeps their skirt down behind them.

const DRAPES := ["front_l", "front_r", "back_l", "back_r", "back"]
## How much of a leg's turn away from it the cloth still takes.
const KEEP := 0.15
## The turn (radians either side of straight down) over which it changes over.
const EASE := 0.15

## The joint for each bone, in bone order, then the DRAPES.
var joints: Array[Node3D] = []
## Every bone's pose against its parent as last set.
var poses: Array[Transform3D] = []
var _hips: Array[int] = []


func _init() -> void:
	process_priority = 1000   # after the views that pose people


func _enter_tree() -> void:
	poses.clear()   # bones set outside the tree aren't refreshed: set them again
	follow()


## The layers let go of their looks before they go themselves: a look nobody
## else wears would otherwise be gone while its layer is still being drawn,
## which the engine reports as an error for each one.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n in get_children():
			var mi := n as MeshInstance3D
			for i in (mi.get_surface_override_material_count() if mi != null else 0):
				mi.set_surface_override_material(i, null)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		follow()


## Puts the bones where the joints are now. Called by hand for a body that is
## measured or drawn outside the running tree.
func follow() -> void:
	var fresh := poses.size() != get_bone_count()
	if fresh:
		poses.resize(get_bone_count())
		_hips = [find_bone("hip_l"), find_bone("hip_r")]
	var legs := fresh
	for i in joints.size():
		var t := joints[i].transform
		if fresh or t != poses[i]:
			poses[i] = t
			set_bone_pose(i, t)
			legs = legs or i in _hips
	if legs:
		_drape()


func _drape() -> void:
	var first := joints.size()
	var pitch: Array[float] = [0.0, 0.0]
	for s in 2:
		var q := joints[_hips[s]].quaternion
		var down := q * Vector3.DOWN
		pitch[s] = atan2(down.z, -down.y)
		var raised := smoothstep(-EASE, EASE, pitch[s])
		# Only the swing forward and back is shared out: a leg turned out to
		# the side takes both halves of the cloth with it.
		var aside := Quaternion(Vector3.RIGHT, pitch[s]) * q
		_turn(first + s, Quaternion(Vector3.RIGHT, -pitch[s] * lerpf(KEEP, 1.0, raised)) * aside)
		_turn(first + 2 + s, Quaternion(Vector3.RIGHT, -pitch[s] * lerpf(1.0, KEEP, raised)) * aside)
	_turn(first + 4, poses[first + 2].basis.get_rotation_quaternion().slerp(
		poses[first + 3].basis.get_rotation_quaternion(), smoothstep(-EASE, EASE, pitch[0] - pitch[1])))


func _turn(bone: int, q: Quaternion) -> void:
	poses[bone] = Transform3D(Basis(q), get_bone_rest(bone).origin)
	set_bone_pose(bone, poses[bone])
