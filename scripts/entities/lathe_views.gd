class_name LatheViews
extends RefCounted
## How the powered lathe (Machines kind "lathe", Lathes) is drawn, for
## DriveViews: its bed, rack and tray from tools/items/lathe_art.py, the level
## shaft under it turning with the drive, the spindle and the blank between
## the centres turning while it works, and the slide rest going to and fro
## along the work. Blanks wait in the rack, a chisel is in the slide rest and
## turned pieces lie in the tray while it holds them (Lathes.look); each new
## piece rolls down from the rack to the centres (docs/design/lathes.md).
## Looks only; main thread.

const SLIDE_M := 0.14      ## how far the slide rest goes either side of the middle
const SLIDE_PER_S := 0.5   ## its trips a second, there and back
const ROLL_S := 0.6        ## a new blank rolling down from the rack
const ROLL_FROM := Vector3(0.0, 0.3, -0.38)   ## where it starts, from the centres


## The lathe's parts under `frame` (turned as the machine stands); its state in `rec`.
static func build(frame: Node3D, rec: Dictionary, e: Dictionary) -> void:
	frame.add_child(DriveViews._node("lathe.frame", true))
	rec["line"] = {"parts": [], "rate": 0.0}
	frame.add_child(DriveViews._mover(rec["line"], "lathe.shaft", DriveViews.pivot("lathe.shaft"), Vector3.RIGHT))
	frame.add_child(DriveViews._mover(rec, "lathe.spindle", DriveViews.pivot("lathe.spindle"), Vector3.RIGHT))
	var slide := Node3D.new()
	slide.name = "lathe_slide"
	frame.add_child(slide)
	var carriage := DriveViews._node("lathe.carriage", true)
	slide.add_child(carriage)
	var lk := Lathes.look(e)
	rec["lathe_look"] = lk
	rec["turned"] = int(e.get("turned", 0))
	if lk.contains("c"):
		slide.add_child(DriveViews._node("lathe.chisel", false))
	if lk.contains("b"):
		frame.add_child(DriveViews._node("lathe.blanks", true))
		var work := DriveViews._mover(rec, "lathe.work", DriveViews.pivot("lathe.work"), Vector3.RIGHT)
		frame.add_child(work)
		rec["work"] = work
	if lk.contains("m"):
		frame.add_child(DriveViews._node("lathe.made", true))
	rec["slide"] = {"node": slide, "t": 0.0, "roll": -1.0}


## A lathe that changed: false when it must be drawn again (something else in
## its rack, slide rest or tray). A new piece started rolls its blank down.
static func update(rec: Dictionary, e: Dictionary) -> bool:
	if str(rec["lathe_look"]) != Lathes.look(e):
		return false
	var n := int(e.get("turned", 0))
	if n != int(rec.get("turned", 0)):
		rec["turned"] = n
		(rec["slide"] as Dictionary)["roll"] = 0.0
	return true


## Once a frame for a lathe: the slide rest moves while it turns; a new
## blank rolls from the rack to the centres.
static func slide(rec: Dictionary, delta: float) -> void:
	var s: Dictionary = rec["slide"]
	if float(rec["rate"]) > 0.0 and is_instance_valid(s["node"]):
		s["t"] = fposmod(float(s["t"]) + delta * SLIDE_PER_S, 1.0)
		(s["node"] as Node3D).position.x = sin(float(s["t"]) * TAU) * SLIDE_M
	if float(s["roll"]) >= 0.0 and rec.has("work") and is_instance_valid(rec["work"]):
		s["roll"] = float(s["roll"]) + delta
		var k := minf(1.0, float(s["roll"]) / ROLL_S)
		(rec["work"] as Node3D).position = DriveViews.pivot("lathe.work") + ROLL_FROM * (1.0 - k * k)
		if k >= 1.0:
			s["roll"] = -1.0
