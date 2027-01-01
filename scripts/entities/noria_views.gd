class_name NoriaViews
extends RefCounted
## How the water lifter (Machines kind "noria", Norias) is drawn, for
## DriveViews: its A-frames, bearings and trough from tools/items/noria_art.py,
## turned so its spout lies toward the entity's "out" (DriveViews.FACING),
## and the wheel of clay pots turning on its axle while it lifts, rising on
## the side away from its trough and tipping into it over the top. Water runs
## along the trough and falls from the spout while it lifts (Norias.look).
## Looks only; main thread.


## The water lifter's parts under `frame`; its state in `rec`.
## One whose spout points along world +X or +Z is drawn mirrored across its x
## and turned round (Norias.plan_at's "mirror"), so its wheel turns the same way
## as the shaft that drives it and its pots still tip into the catch box.
static func build(frame: Node3D, rec: Dictionary, e: Dictionary) -> void:
	var at := frame
	if bool(e.get("mirror", false)):
		at = Node3D.new()
		at.name = "noria_mirror"
		at.scale = Vector3(-1.0, 1.0, 1.0)
		frame.add_child(at)
	at.add_child(DriveViews._node("noria.frame", true))
	at.add_child(DriveViews._mover(rec, "noria.wheel", DriveViews.pivot("noria.wheel"), Vector3.LEFT))
	var lk := Norias.look(e)
	rec["look"] = lk
	if lk != "":
		at.add_child(DriveViews._node("noria.water", false))
