class_name FullingViews
extends RefCounted
## How the fulling mill (Machines kind "fulling", FullingMills) is drawn, for
## DriveViews: its frame and trough from tools/items/fulling_art.py, the level
## drive shaft through it turning with the drive, and while it works the two
## stocks lifted by the shaft's tappets in turn and dropped, each twice a
## turn, the second a quarter turn after the first. Water stands in the
## trough while it holds some, and woven cloth lies in it while it is beaten,
## fulled cloth once it is done (FullingMills.look). Looks only; main thread.

const STOCK_X := [-0.2, 0.2]   ## where the two stocks hang along the beam
const STOCK_ROCK := 0.55       ## how far back each stock is lifted, radians


## The fulling mill's parts under `frame` (turned as the machine stands); its state in `rec`.
static func build(frame: Node3D, rec: Dictionary, e: Dictionary) -> void:
	frame.add_child(DriveViews._node("fulling.frame", true))
	rec["line"] = {"parts": [], "rate": 0.0}
	frame.add_child(DriveViews._mover(rec["line"], "fulling.shaft", DriveViews.pivot("fulling.shaft"), Vector3.RIGHT))
	for k in STOCK_X.size():
		var at := DriveViews.pivot("fulling.stock") + Vector3(float(STOCK_X[k]), 0, 0)
		var n := DriveViews._mover(rec, "fulling.stock", at, Vector3.RIGHT, 0.0, PI * k, STOCK_ROCK)
		n.name = "fulling_stock_%d" % k   # two of one part: each its own name
		frame.add_child(n)
	var lk := FullingMills.look(e)
	rec["look"] = lk
	if lk.begins_with("w"):
		frame.add_child(DriveViews._node("fulling.water", false))
	var cl := lk.get_slice("+", 1)
	if cl != "":
		frame.add_child(DriveViews._node("fulling.cloth." + cl, false))
