class_name PeopleSkeleton
extends Skeleton3D
## A person's skeleton (PeopleRig). The joints under PlayerModel's root (hips,
## torso, elbows, ...) stay the thing that is posed: motions, stances, held
## tools, belts and packs all use them. Each frame, after everything else has
## moved them, the bones take over the joints' turns; a person standing still
## costs only the comparison.

## The joint for each bone, in bone order.
var joints: Array[Node3D] = []
var _last: Array[Transform3D] = []


func _init() -> void:
	process_priority = 1000   # after the views that pose people


func _ready() -> void:
	follow()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		follow()


## Puts the bones where the joints are now. Called by hand for a body that is
## measured or drawn outside the running tree.
func follow() -> void:
	if _last.size() != joints.size():
		_last.resize(joints.size())
		_last.fill(Transform3D(Basis(), Vector3.INF))
	for i in joints.size():
		var t := joints[i].transform
		if t != _last[i]:
			_last[i] = t
			set_bone_pose(i, t)
