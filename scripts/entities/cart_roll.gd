class_name CartRoll
extends Node3D
## Turns a cart's wheels as far as the cart has rolled (CartModels). It reads
## its parent's own position, which is the place in the world whatever the
## screen is centred on (WorldOrigin), so nothing but moving turns them.

var wheels: Array[Node3D] = []
var _was := Vector3.INF


func _process(_dt: float) -> void:
	var p := get_parent() as Node3D
	if p == null or wheels.size() < 2:
		return
	var at := p.position
	if _was.is_finite() and at != _was:
		var fwd := Vector3(sin(p.rotation.y), 0.0, cos(p.rotation.y))
		var rolled := (at - _was).dot(fwd)
		if absf(rolled) < 3.0:   # further is a jump, not rolling
			roll(rolled)
	_was = at


## Roll `metres` forward.
func roll(metres: float) -> void:
	for w in wheels:
		w.rotate(Vector3.RIGHT, metres / CartModels.WHEEL_R)   # about the axle, whichever way it faces
