class_name OvershotViews
extends RefCounted
## How the big water mill's overshot wheel (OvershotWheels) is drawn, inside
## MillViews: blocky voxel parts from tools/items/water_mill_art.py
## (assets/models/mill_models_overshot.json), one shared mesh each.
## - "overshot.house": the wheel's pit, the flume's last length over the
##   wheel with the water pouring off it, the wheelhouse with its gearing
##   and the shaft's stub, all about the wheel's foot (the part's origin),
##   the dam toward -z and the house toward +x.
## - "overshot.wheel": the wheel about its hub, turned by the graphics card
##   (SpinParts) as fast as the power at it; it casts no shadow.
## - "overshot.flume", "overshot.leg", "overshot.gate": the flume a block at
##   a time from the wheel to the dam, stepping up to the pool, on trestles
##   down to the ground under it, and the spill gate at the dam's face.
## A house on the wheel's left is the same model mirrored. Main thread.


## Build wheel `e`'s nodes under `root` (placed at e["pos"]); returns the
## wheel's SpinParts state.
static func build(e: Dictionary, root: Node3D) -> Dictionary:
	var oc := OvershotWheels.cfg()
	var frame := Node3D.new()
	frame.name = "frame"
	var at: Vector3 = e.get("at", e["pos"])
	frame.position = at - (e["pos"] as Vector3)
	frame.rotation.y = float(e.get("yaw", 0.0))
	if bool(e.get("mirror", false)):
		frame.scale = Vector3(-1.0, 1.0, 1.0)
	frame.add_child(MillViews.part_node("overshot.house", true))
	var hub := float(oc.get("hub_m", 2.3))
	var wheel := Node3D.new()
	wheel.name = "wheel"
	wheel.position = Vector3(0.0, hub, 0.0)
	var spin := SpinParts.part("overshot.wheel", MillViews.part_mesh("overshot.wheel"), Vector3.RIGHT)
	wheel.add_child(spin["node"])
	frame.add_child(wheel)
	var fl: Array = e.get("flume", [3, at.y + OvershotWheels.need_head_m()])
	var k := int(fl[0])
	var high := float(fl[1]) - at.y - 0.15
	var low := hub + float(oc.get("radius_m", 2.0)) + float(oc.get("flume_m", 0.25))
	var legs: Array = e.get("legs", [])
	for j in range(3, k):
		var y := lerpf(low, maxf(low, high), float(j - 2) / float(maxi(1, k - 2)))
		var seg := MillViews.part_node("overshot.flume", true)
		seg.position = Vector3(0.0, y, -float(j))
		frame.add_child(seg)
		var foot := float(legs[j - 3]) if j - 3 < legs.size() else 0.0
		if y - 0.16 - foot > 0.05:
			var leg := MillViews.part_node("overshot.leg", true)
			leg.position = Vector3(0.0, foot, -float(j))
			leg.scale = Vector3(1.0, y - 0.16 - foot, 1.0)
			frame.add_child(leg)
	var gate := MillViews.part_node("overshot.gate", true)
	gate.position = Vector3(0.0, maxf(low, high), -float(k) + 0.5)
	frame.add_child(gate)
	root.add_child(frame)
	return spin
