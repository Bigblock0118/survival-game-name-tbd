class_name DriveViews
extends RefCounted
## How shafts, gear boxes, pulleys, rope belts and powered machines
## (DriveTrain, Machines) are drawn: blocky voxel parts from
## tools/items/power_art.py (assets/models/power_models.json), one shared mesh
## per part (VoxelShapes.cached), built behind the loading screen. Kept cheap
## the same way as the mills (MillViews; Block worried about frame cost,
## 2026-12-21):
## - only the moving part of a piece moves (a shaft, a cog, a pulley's wheel,
##   the cams and stamps, the drum, the jack's whirls), turned or lifted by
##   the graphics card (SpinParts), and moving parts cast no shadow;
## - a piece's speed comes from its drive network's power (DriveTrain.nets on
##   the replicated entities, so clients see the same), worked out again
##   every RATE_S seconds, not every frame, and sent to its parts only when
##   it changed; a machine's from its own "w".
## One per EntityViews; main thread.

const FILE := "res://assets/models/power_models.json"
## Automation's parts, merged in: step 2's drive parts (tools/items/drive_parts_art.py)
## the grindstones (tools/items/grindstone_art.py), the fans (tools/items/forge_art.py), the powered winch (tools/items/water_mill_art.py),
## the edge runner (tools/items/edge_runner_art.py), the lathes (tools/items/lathe_art.py), the fulling mill (tools/items/fulling_art.py)
## and the water lifter (tools/items/noria_art.py).
const FILES_PARTS := ["res://assets/models/power_models_drive_parts.json", "res://assets/models/power_models_grindstone.json", "res://assets/models/power_models_fans.json", "res://assets/models/power_models_winch.json", "res://assets/models/power_models_edge_runner.json", "res://assets/models/power_models_lathe.json", "res://assets/models/power_models_fulling.json", "res://assets/models/power_models_noria.json"]
const META := "survival_power_models"
const RATE_S := 0.5
## How high a stamp is lifted before it drops, metres.
const STAMP_LIFT := 0.2
## How far a saw's sash travels, top to bottom (power_art.py's SAW_STROKE).
const SAW_STROKE := 0.15
## How far a mill bellows' top board rises and falls (power_art.py's BELLOWS_STROKE).
const BELLOWS_STROKE := 0.16
## How far a trip hammer's helve rocks, radians (power_art.py's TRIP_LIFT;
## below 0 lifts the head).
const TRIP_ROCK := -0.22
## A clutch's lever leans this far (radians) either way, and its sliding
## half stands back this far from the driving half's dogs when thrown out
## (power_art.py's LEVER_TILT and COLLAR_OUT).
const LEVER_TILT := 0.24
const COLLAR_OUT := 0.2
## Seconds a throw takes to slide the clutch's half and swing its lever
## (Block, 2026-12-21: "make it connect and disconnect clearly").
const THROW_S := 0.5
## Belt speed of things riding a conveyor or elevator, its length a second
## at full speed (they stand still while it gets no power).
const RIDE_PER_S := 0.6
## How far a full-bin trip's lever turns when its store fills, radians
## (drive_parts_art.py's TRIP_TIP).
const TRIP_TIP := 0.07
## How fast a walked treadwheel turns, radians a second (about a walking pace
## on its treads).
const TREAD_RAD_S := 0.6
## How fast a grindstone's stone turns while someone grinds on it, radians a
## second (a treadle about one turn a second).
const GRIND_RAD_S := 6.0
## How fast a fan's crank turns while someone cranks it, radians a second.
const CRANK_RAD_S := 6.0
## An edge runner's arm goes round this share of its drive shaft's speed (the
## crown wheel gears it down).
const EDGE_ARM_SHARE := 0.25
## Machines drawn by the way they face, not by their shaft's line.
const FACING := ["rope_walk", "bellows", "fan", "conveyor", "elevator", "noria"]

var _pieces := {}   # id -> {"parts": [SpinParts state], "rate": float, "kind": String, "type": String}
var _nets := {}     # DriveTrain.nets cache for the views
var _rate_t := 0.0
var _aligned := false # every joined run's parts stand at one angle (_align)
var _ends_ver := -1   # the drive pieces' version the machines' ends were last looked at
var _epoch := 0.0   # SpinParts.epoch() the parts are anchored to
var _throws := {}   # clutch id -> its record, while its lever is swinging
var _rides := {}    # conveyor or elevator id -> its record, while things ride on it
var _ents: EntityManager   # the entities drawn, for a machine's side belt (DriveJoins)


static func _parts() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
		var d = JSON.parse_string(f) if f != "" else null
		var out: Dictionary = d if d is Dictionary else {}
		for fp: String in FILES_PARTS:
			var f2 := FileAccess.get_file_as_string(fp) if FileAccess.file_exists(fp) else ""
			var d2 = JSON.parse_string(f2) if f2 != "" else null
			if not d2 is Dictionary:
				continue
			for k in d2:
				if k == "_pivots":
					var pv: Dictionary = out.get("_pivots", {})
					pv.merge(d2[k] as Dictionary)
					out["_pivots"] = pv
				elif not String(k).begins_with("_"):
					out[k] = d2[k]
		Engine.set_meta(META, out)
	return Engine.get_meta(META)


static func has_part(key: String) -> bool:
	return _parts().has(key)


## The shared mesh of part `key` (see power_models.json), or null.
static func part_mesh(key: String) -> Mesh:
	if not has_part(key):
		return null
	return VoxelShapes.cached("power." + key, func() -> Mesh: return _build(key))


static func _build(key: String) -> Mesh:
	var d: Dictionary = _parts()[key]
	var v := float(d.get("v", 0.1))
	var oa: Array = d.get("o", [0, 0, 0])
	var tone := {}
	for c in d.get("c", []):
		var col := Color8(int(c[3]), int(c[4]), int(c[5]))
		tone[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = VoxelItems.seen(col)
	return VoxelItems.grid_mesh(tone, v, Vector3(float(oa[0]), float(oa[1]), float(oa[2])), false, "", true, 0.0, ModelWear.USED)


static func prewarm() -> void:
	for key in _parts():
		if not String(key).begins_with("_"):
			part_mesh(String(key))


## Where a moving part's pivot sits on its piece.
static func pivot(key: String) -> Vector3:
	var p: Array = (_parts().get("_pivots", {}) as Dictionary).get(key, [0, 0, 0])
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


static func _node(key: String, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = part_mesh(key)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A moving part of `key` at `at` on its piece, turning on `axis` (or lifted
## `lift` metres, a stamp); its state goes into `rec`'s parts.
static func _mover(rec: Dictionary, key: String, at: Vector3, axis: Vector3, lift := 0.0, off := 0.0, rock := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = key.replace(".", "_")
	n.position = at
	var s := SpinParts.part(key, part_mesh(key), axis, lift, off, rock)
	n.add_child(s["node"])
	(rec["parts"] as Array).append(s)
	return n


## The part-name suffix of a metal piece's turning part (".copper"), or "".
static func _metal(e: Dictionary) -> String:
	var it := str((e.get("stack", {}) as Dictionary).get("item", ""))
	var key: String = {"gear": "gear.cog", "pulley": "pulley.wheel", "clutch": "clutch.rod"}.get(str(e.get("kind", "")), "shaft")
	var suffix := "." + it.get_slice("_", 0)
	return suffix if DriveTrain.tier(it) > 0 and has_part(key + suffix) else ""


## Set a piece's speed, sending it to its parts only when it changed.
static func _set_rate(rec: Dictionary, rate: float) -> void:
	if is_equal_approx(float(rec["rate"]), rate):
		return
	rec["rate"] = rate
	for s in rec["parts"]:
		SpinParts.set_rate(s, rate)


## How fast moving parts turn, radians a second, at `w` watts.
static func rate_of_w(w: float) -> float:
	if w <= 0.0:
		return 0.0
	var c := Mills.cfg()
	var lo := float(c.get("min_spin_rad_s", 0.35))
	var hi := float(c.get("spin_rad_s", 2.2)) * 2.0   # shafts are geared up from the wheel
	return lo + (hi - lo) * sqrt(clampf(w / maxf(1.0, float(c.get("max_w", 2500.0))), 0.0, 1.0))


## How fast a machine's parts turn: by the power reaching it, or by hand.
static func machine_rate(e: Dictionary) -> float:
	var w := float(e.get("w", 0.0))
	return CRANK_RAD_S if w <= 0.0 and bool(e.get("cranked", false)) else rate_of_w(w)


## The axis a part along a frame's own X turns about, so that it goes round the
## same way as the shafts lying along that line (Block, 2026-12-28: "The shaft
## spins opposite to the blower"). A shaft always turns about world +X or +Z; a
## blower or grindstone faces what it works, so its own X may point the other way.
static func _along(frame: Node3D) -> Vector3:
	return Vector3.RIGHT if frame.basis.x.x + frame.basis.x.z >= 0.0 else Vector3.LEFT


## How far the frame of piece or machine `e` is turned: by its yaw, or a quarter
## turn when its shaft lies along world Z.
static func turn_of(e: Dictionary) -> float:
	if Grindstones.is_grindstone(e) or str(e.get("kind", "")) in FACING:
		return float(e.get("yaw", 0.0))
	return -PI * 0.5 if str(e.get("axis", "x")) == "z" else 0.0


## Draw piece or machine `e` under `root` (placed at e["pos"]).
func build(e: Dictionary, root: Node3D) -> void:
	var id := int(e["id"])
	_rides.erase(id)   # drawn again: the old riding things go with the old nodes
	var rec := {"parts": [], "rate": 0.0, "kind": str(e.get("kind", "")), "type": str(e["type"])}
	var frame := Node3D.new()
	frame.name = "frame"
	root.add_child(frame)
	if Treadwheels.is_tread(e):
		# The treadwheel (Block, question 100805 (a)): only the wheel turns,
		# at a walking pace while someone walks it.
		frame.rotation.y = turn_of(e)
		frame.add_child(_node("tread.frame", true))
		frame.add_child(_mover(rec, "tread.wheel", pivot("tread.wheel"), Vector3.RIGHT))
		_set_rate(rec, TREAD_RAD_S if float(e.get("w", 0.0)) > 0.0 else 0.0)
	elif Grindstones.is_grindstone(e):
		# The grindstones (automation step 3): the stone turns while someone
		# grinds on it; the powered one's stub pulley with it.
		frame.rotation.y = turn_of(e)
		var gk := "grind.powered" if Grindstones.powered(e) else "grind.treadle"
		frame.add_child(_node(gk + ".frame", true))
		frame.add_child(_mover(rec, gk + ".wheel", pivot(gk + ".wheel"), _along(frame)))
		if Grindstones.powered(e):
			rec["line"] = {"parts": [], "rate": 0.0}   # its pulley turns with the drive, loose until someone grinds
			frame.add_child(_mover(rec["line"], "grind.powered.stub", pivot("grind.powered.stub"), _along(frame)))
		_set_rate(rec, GRIND_RAD_S if float(e.get("w", 0.0)) > 0.0 else 0.0)
	elif DriveTrain.is_drive(e):
		frame.rotation.y = turn_of(e)   # local X along world Z
		match str(e.get("kind", "")):
			"upright":
				# An upright shaft turns about its own length (question 100806 (a)).
				frame.add_child(_node("upright.frame", true))
				frame.add_child(_mover(rec, "upright.rod", pivot("upright.rod"), Vector3.UP))
			"crown":
				# The crown wheel turns flat on the upright; the lantern under it on the level shaft.
				frame.add_child(_node("crown.frame", true))
				frame.add_child(_mover(rec, "crown.wheel", pivot("crown.wheel"), Vector3.UP))
				frame.add_child(_mover(rec, "crown.pinion", pivot("crown.pinion"), Vector3.RIGHT))
			"flywheel":
				frame.add_child(_node("bearings", true))
				frame.add_child(_mover(rec, "shaft", pivot("shaft"), Vector3.RIGHT))
				frame.add_child(_mover(rec, "flywheel.wheel", pivot("flywheel.wheel"), Vector3.RIGHT))
			"trip":
				# A clutch whose sliding half a weighted lever works: the
				# lever runs out to the board under the store (to local +Z,
				# or mirrored to -Z), and tips when the store fills.
				var tt := 0.0 if DriveTrain.engaged(e) else 1.0
				var tdrive := {"parts": [], "rate": 0.0}
				var tdriven := {"parts": [], "rate": 0.0}
				var tframe := _node("bintrip.frame", true)
				frame.add_child(tframe)
				frame.add_child(_mover(tdrive, "clutch.rod", pivot("clutch.rod"), Vector3.RIGHT))
				frame.add_child(_mover(tdriven, "clutch.shaft", pivot("clutch.shaft"), Vector3.RIGHT))
				var tcollar := _mover(tdriven, "clutch.collar", pivot("clutch.collar"), Vector3.RIGHT)
				frame.add_child(tcollar)
				var tlever := Node3D.new()
				tlever.name = "lever"
				tlever.add_child(_node("bintrip.lever", true))
				frame.add_child(tlever)
				var b: Array = e.get("board", [0, 1])
				var local_side := int(b[1]) if str(e.get("axis", "x")) == "x" else -int(b[0])   # frame turned -90 degrees for z
				if local_side < 0:
					tframe.scale.z = -1.0
				rec["sides"] = [tdrive, tdriven]
				rec["parts"] = (tdrive["parts"] as Array) + (tdriven["parts"] as Array)
				rec.merge({"collar": tcollar, "lever": tlever, "t": tt, "to": tt, "trip": true, "side": local_side})
				_pose(rec)
			"gear":
				frame.add_child(_node("gear.frame", true))
				frame.add_child(_mover(rec, "gear.cog" + _metal(e), pivot("gear.cog"), Vector3.UP))
			"clutch":
				# Thrown in, the sliding half's dogs sit between the driving
				# half's and both shafts turn together; thrown out, the lever
				# pulls it back, a gap opens between them and each side turns
				# with its own run (the far one stands). A throw slides it
				# over THROW_S (update).
				var t := 0.0 if DriveTrain.engaged(e) else 1.0
				var drive := {"parts": [], "rate": 0.0}
				var driven := {"parts": [], "rate": 0.0}
				frame.add_child(_node("clutch.frame", true))
				var cu := _metal(e)
				frame.add_child(_mover(drive, "clutch.rod" + cu, pivot("clutch.rod"), Vector3.RIGHT))
				frame.add_child(_mover(driven, "clutch.shaft" + cu, pivot("clutch.shaft"), Vector3.RIGHT))
				var collar := _mover(driven, "clutch.collar" + cu, pivot("clutch.collar"), Vector3.RIGHT)
				frame.add_child(collar)
				var lever := Node3D.new()
				lever.name = "lever"
				lever.add_child(_node("clutch.lever", true))
				frame.add_child(lever)
				rec["sides"] = [drive, driven]
				rec["parts"] = (drive["parts"] as Array) + (driven["parts"] as Array)
				rec.merge({"collar": collar, "lever": lever, "t": t, "to": t})
				_pose(rec)
			"pulley":
				frame.add_child(_node("bearings", true))
				frame.add_child(_mover(rec, "pulley.wheel" + _metal(e), pivot("pulley.wheel"), Vector3.RIGHT))
				if e.has("belt_stack") and e.has("belt_to"):
					_belt(root, e)
			_:
				frame.add_child(_node("bearings", true))
				frame.add_child(_mover(rec, "shaft" + _metal(e), pivot("shaft"), Vector3.RIGHT))
	else:
		frame.rotation.y = turn_of(e)
		match str(e.get("kind", "")):
			"stamp_mill":
				frame.add_child(_node("stamp.frame", true))
				frame.add_child(_mover(rec, "stamp.cams", pivot("stamp.cams"), Vector3.RIGHT))
				# Each cam lifts its stamp through part of a half turn, then lets it drop.
				for k in 3:
					frame.add_child(_mover(rec, "stamp.stem", pivot("stamp.stem") + Vector3(-0.3 + 0.3 * k, 0, 0), Vector3.RIGHT, STAMP_LIFT, float(k) * TAU / 3.0))
			"saw":
				# The crank turns and works the sash and its blade up and
				# down; timber waiting in it lies on the carriage, half sawn.
				frame.add_child(_node("saw.frame", true))
				frame.add_child(_mover(rec, "saw.crank", pivot("saw.crank"), Vector3.RIGHT))
				frame.add_child(_mover(rec, "saw.sash", pivot("saw.sash"), Vector3.RIGHT, -SAW_STROKE))
				rec["loaded"] = Machines.loaded(e) > 0
				if bool(rec["loaded"]):
					var lg := _node("saw.log", true)
					lg.position = pivot("saw.log")
					frame.add_child(lg)
			"bellows":
				# The cams lift each top board in turn, half a turn apart,
				# and its weight presses it down again.
				frame.add_child(_node("bellows.frame", true))
				frame.add_child(_mover(rec, "bellows.cams", pivot("bellows.cams"), _along(frame)))
				for k in 2:
					frame.add_child(_mover(rec, "bellows.top", pivot("bellows.top") + Vector3(-0.22 + 0.44 * k, 0, 0), Vector3.RIGHT, -BELLOWS_STROKE, float(k) * PI))
			"fan":
				# The wooden or iron fan (Block, question 99805 (b)): its crank
				# and pulley turn while it is cranked by hand or belted.
				var it := str((e.get("stack", {}) as Dictionary).get("item", "fan_blower"))
				var body := Node3D.new()   # turned over left to right when its shaft comes in on the crank's side (_join_ends)
				body.name = "body"
				frame.add_child(body)
				body.add_child(_node(it + ".frame", true))
				for part: String in [it + ".crank", it + ".pulley"]:
					body.add_child(_mover(rec, part, pivot(part), _along(frame)))
			"conveyor", "elevator":
				# The belt conveyor and bucket elevator as they stand
				# (automation, Block, 2026-12-28; tools/items/chute_art.py),
				# and while they hold something a few of it riding on the
				# belt or in the buckets (question 100802 (a)).
				var cm := MeshInstance3D.new()
				var cit := str((e.get("stack", {}) as Dictionary).get("item", ""))
				cm.mesh = VoxelItems.mesh(cit) if VoxelItems.has_model(cit) else null
				frame.add_child(cm)
				rec["loaded"] = Machines.loaded(e) > 0
				if bool(rec["loaded"]):
					var nodes := _riding(frame, e)
					if not nodes.is_empty():
						rec["ride"] = {"nodes": nodes, "t": 0.0, "up": str(e.get("kind", "")) == "elevator"}
						_rides[int(e["id"])] = rec
			"trip_hammer":
				# The cams press the helve's tail down twice a turn, lifting
				# the head, and let it fall on the anvil.
				frame.add_child(_node("trip.frame", true))
				frame.add_child(_mover(rec, "trip.cams", pivot("trip.cams"), Vector3.RIGHT))
				frame.add_child(_mover(rec, "trip.helve", pivot("trip.helve"), Vector3.RIGHT, 0.0, 0.0, TRIP_ROCK))
			"winch":
				# The powered winch (automation step 3, slice 2): its drum
				# turns while it winds the hoist's hook up.
				frame.add_child(_node("winch.frame", true))
				frame.add_child(_mover(rec, "winch.drum", pivot("winch.drum"), Vector3.RIGHT))
			EdgeRunners.KIND:
				# The edge runner (automation step 3, slice 4): its level shaft
				# turns with the drive, and while it works the arm takes the
				# stone round the bed, slower; what lies on the bed and oil in
				# the catch pot are drawn too (EdgeRunners.look).
				frame.add_child(_node("edge.frame", true))
				rec["slow"] = {"parts": [], "rate": 0.0}
				frame.add_child(_mover(rec["slow"], "edge.arm", pivot("edge.arm"), Vector3.UP))
				rec["line"] = {"parts": [], "rate": 0.0}
				frame.add_child(_mover(rec["line"], "edge.shaft", pivot("edge.shaft"), Vector3.RIGHT))
				var lk := EdgeRunners.look(e)
				rec["look"] = lk
				var bed_k := lk.get_slice("+", 0)
				if bed_k != "":
					frame.add_child(_node("edge.load." + bed_k, true))
				if lk.ends_with("+oil"):
					var oil := _node("edge.oil", false)
					oil.position = pivot("edge.oil")
					frame.add_child(oil)
			FullingMills.KIND:
				# The fulling mill (automation slice 6; FullingViews).
				FullingViews.build(frame, rec, e)
			Norias.KIND:
				# The water lifter (automation slice 7; NoriaViews).
				NoriaViews.build(frame, rec, e)
			Lathes.KIND:
				# The powered lathe (automation slice 5; LatheViews).
				LatheViews.build(frame, rec, e)
				_rides[int(e["id"])] = rec   # its slide rest moves while it turns
			"thresher":
				frame.add_child(_node("thresher.case", true))
				frame.add_child(_mover(rec, "thresher.drum", pivot("thresher.drum"), Vector3.RIGHT))
			"rope_walk":
				frame.add_child(_node("jack.frame", true))
				frame.add_child(_mover(rec, "jack.whirls", pivot("jack.whirls"), Vector3.BACK))
				var walk := float(e.get("walk", 0.0))
				if walk > 0.0 and not (e.get("load", {}) as Dictionary).is_empty():
					# Strands walked out along the walk while it lays, and the top at their end.
					var lay := minf(walk, float(Machines.lays_at_once(walk)) * float(Machines.cfg("rope_walk").get("rope_m", 4.0)))
					for dx in [-0.05, 0.0, 0.05]:
						var r := _node("rope", true)
						r.position = pivot("jack.whirls") + Vector3(dx, 0, 0.35)
						r.scale = Vector3(1, 1, maxf(0.1, lay - 0.35))
						frame.add_child(r)
					var top := _node("walk.top", true)
					top.position = Vector3(0, 0, lay)
					frame.add_child(top)
		if not rec.has("line"):
			rec["line"] = {"parts": [], "rate": 0.0}   # what joins it to its shaft, turning with the shaft
		if DriveJoins.turns(e) and _ents != null:
			_side_belts(frame, rec["line"], e)
		rec["frame"] = frame
		if _ents != null:
			_join_ends(rec, e, DriveTrain.nets(_ents, _nets)["cell"])
		_turn(rec, e)
	_pieces[id] = rec
	_aligned = false
	_rate_t = RATE_S   # work the speeds out again next frame


## What a machine drawn by its look shows now (rec["look"]).
static func _look_of(e: Dictionary) -> String:
	if FullingMills.is_fulling(e):
		return FullingMills.look(e)
	if Norias.is_noria(e):
		return Norias.look(e)
	return EdgeRunners.look(e)


## A clutch's sliding half and lever at its throw t (0 in, 1 out).
static func _pose(rec: Dictionary) -> void:
	var t := float(rec["t"])
	(rec["collar"] as Node3D).position = pivot("clutch.collar") + Vector3(COLLAR_OUT * t, 0, 0)
	if rec.has("trip"):
		# The full-bin trip's lever tips about X at its pin as the store fills.
		var side := float(rec.get("side", 1))
		var pv := pivot("bintrip.lever")
		(rec["lever"] as Node3D).position = Vector3(pv.x, pv.y, pv.z * side)
		(rec["lever"] as Node3D).scale = Vector3(1, 1, side)
		(rec["lever"] as Node3D).rotation.x = TRIP_TIP * t * side
		return
	(rec["lever"] as Node3D).position = pivot("clutch.lever")
	(rec["lever"] as Node3D).rotation.z = lerpf(LEVER_TILT, -LEVER_TILT, t)


## How far through its throw clutch `id` is drawn (0 in, 1 out), or -1.
func throw_of(id: int) -> float:
	return float((_pieces[id] as Dictionary)["t"]) if _pieces.has(id) and (_pieces[id] as Dictionary).has("t") else -1.0


## The rope belt from a pulley's wheel to the other's: two strands, top and
## bottom of the wheels, one shared rope mesh stretched to length.
func _belt(root: Node3D, e: Dictionary) -> void:
	var here := DriveTrain.belt_wheel(e)
	var there: Vector3 = e["belt_to"]
	var r := 0.3
	for dy in [r, -r]:
		var a := here + Vector3(0, dy, 0)
		var b := there + Vector3(0, dy, 0)
		var len := a.distance_to(b)
		if len < 0.01:
			continue
		var n := _node(belt_part(e), true)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var basis := Basis.looking_at(-(b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
		n.transform = Transform3D(basis.scaled(Vector3(1, 1, len)), a - (e["pos"] as Vector3))
		root.add_child(n)


## The speeds of machine `e`: what joins it to a shaft turns as that shaft
## does, and so do its own parts while it works. A blower's axle is the
## shaft's own, so it turns whenever the shaft does; the others stand idle
## with the belt's pulley running loose on their axle.
func _turn(rec: Dictionary, e: Dictionary) -> void:
	var line := 0.0
	if _ents != null:
		line = _net_rate(_ents, DriveTrain.nets(_ents, _nets), int(e["id"]))
	if rec.has("line"):
		_set_rate(rec["line"], line)
	if Grindstones.is_grindstone(e):
		return   # the stone goes by whoever grinds on it
	var works := float(e.get("w", 0.0)) > 0.0 or str(e.get("kind", "")) == "fan"
	var own := line if works and line > 0.0 else machine_rate(e)
	if own == line and not is_equal_approx(float(rec["rate"]), own):
		_aligned = false   # it joins in with its shaft: at the shaft's angle
	_set_rate(rec, own)
	if rec.has("slow"):
		_set_rate(rec["slow"], own * EDGE_ARM_SHARE if works else 0.0)


## The part each machine's own shaft is drawn with, where a side belt's
## pulley goes on it.
const SHAFT_PARTS := {"stamp_mill": "stamp.cams", "saw": "saw.crank", "trip_hammer": "trip.cams", "thresher": "thresher.drum"}
const SIDE_PULLEY := Vector3(0.12, 0.5, 0.5)   # the pulley part shrunk: a short, small wheel on each shaft
const SIDE_AT := 0.42   # how far along the shaft from the middle they sit


## The short belt from each shaft beside machine `e`'s side lying the same
## way (DriveJoins side belt): a small pulley on the drive shaft and one on
## the machine's own shaft at the same end, turning with the shaft, and the belt's
## two strands between them. In the machine's frame (local X along its shaft).
func _side_belts(frame: Node3D, rec: Dictionary, e: Dictionary) -> void:
	var n := DriveTrain.nets(_ents, _nets)
	var sides := DriveJoins.side_of(_ents, n["cell"], e)
	if sides.is_empty():
		return
	var own := pivot(str(SHAFT_PARTS.get(str(e.get("kind", "")), "shaft")))
	var here := Vector3(SIDE_AT, own.y, own.z)
	var c := DriveTrain.cell_of(e)
	for sid in sides:
		var se := _ents.get_entity(int(sid))
		var dc := DriveTrain.cell_of(se) - c
		# World step across the shaft into the frame's local z (the frame is
		# turned -90 degrees about Y when the machine's shaft runs along z).
		var lz := float(dc.z) if str(e.get("axis", "x")) == "x" else -float(dc.x)
		var there := Vector3(SIDE_AT, pivot("shaft").y, lz)
		_short_belt(frame, rec, _along(frame), here, there, "side_belt_%d" % int(sid))


## A small pulley at `here` and one at `there`, turning as `rec` does, and the
## two strands of the short belt between them.
static func _short_belt(root: Node3D, rec: Dictionary, axis: Vector3, here: Vector3, there: Vector3, called: String) -> void:
	for at in [here, there]:
		var w := _mover(rec, "pulley.wheel", at, axis)
		w.scale = SIDE_PULLEY
		root.add_child(w)
	var r := 0.3 * SIDE_PULLEY.y * 0.85   # the wheel's rim (the part's wheel is about 0.3 m round)
	var along := (there - here).normalized()
	var off := Vector3(0, -along.z, along.y) * r   # across the belt's run, in the wheels' plane
	for sgn in [1.0, -1.0]:
		var a: Vector3 = here + off * sgn
		var b: Vector3 = there + off * sgn
		var strand := _node("belt.leather" if has_part("belt.leather") else "rope", true)
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var basis := Basis.looking_at(-(b - a).normalized(), off.normalized())   # the strap lies flat on the wheels
		strand.transform = Transform3D(basis.scaled(Vector3(1, 1, a.distance_to(b))), a)
		strand.name = "%s_%d" % [called, 0 if sgn > 0.0 else 1]   # names must differ, or Godot renames the second
		root.add_child(strand)


## Machines whose own axle lies off the line of the shaft at their end: a
## short belt runs from the shaft's end to it (Block, 2026-12-28, on the
## forging video: "The shaft needs a visual connection"). A fan's axle is in
## line, so the shaft runs on into it.
const OFF_LINE := {"stamp_mill": "stamp.cams", "trip_hammer": "trip.cams", "thresher": "thresher.drum", "bellows": "bellows.cams"}
const LINE_Y := 0.5       # the height every shaft lies at
const FAN_TO := {"fan_blower": 0.26, "iron_fan": 0.22}   # where the shaft meets the fan's pulley, and passes its other side
const FAN_THROUGH := 0.05


## Draws what joins machine `e` to the drive at each end of its shaft, again
## only when what is there changed (process looks when the drive pieces did).
func _join_ends(rec: Dictionary, e: Dictionary, cell: Dictionary) -> void:
	var kind := str(e.get("kind", ""))
	if not (OFF_LINE.has(kind) or kind == "fan"):
		return
	var frame: Node3D = rec["frame"]
	var c := DriveTrain.cell_of(e)
	var joined := {}   # -1 and 1 (the frame's own x) -> the metal of the shaft there
	for sx in [-1, 1]:
		var v := frame.basis * Vector3(sx, 0, 0)
		var d := Vector2i(roundi(v.x), roundi(v.z))
		var ne := _ents.get_entity(int(cell.get(c + Vector3i(d.x, 0, d.y), 0)))
		if ne.is_empty() or not DriveTrain.ports(e).has(d) or str(ne.get("kind", "")) == kind and Machines.is_machine(ne):
			continue   # two of a kind in line meet axle to axle
		var parted := str(ne.get("kind", "")) in ["clutch", "trip"] and DriveTrain.is_drive(ne)   # thrown out it still lies there
		if (DriveTrain.axis_dirs(str(ne.get("axis", "x"))) if parted else DriveTrain.ports(ne)).has(-d):
			joined[sx] = _metal(ne) if DriveTrain.is_drive(ne) and str(ne.get("kind", "")) == "shaft" else ""
	if str(joined) == str(rec.get("ends", {})):
		return
	rec["ends"] = joined
	var line: Dictionary = rec["line"]
	var old: Node = frame.get_node_or_null("ends")
	if old != null:
		frame.remove_child(old)
		old.queue_free()
		line["parts"] = (line["parts"] as Array).slice(0, int(line["own_parts"]))
	line["own_parts"] = (line["parts"] as Array).size()
	var root := Node3D.new()
	root.name = "ends"
	frame.add_child(root)
	if kind == "fan":
		var it := str((e.get("stack", {}) as Dictionary).get("item", "fan_blower"))
		var body: Node3D = frame.get_node("body")
		var flip := joined.has(-1) and not joined.has(1)
		body.scale.x = -1.0 if flip else 1.0
		for ch in body.get_children():
			if str(ch.name).ends_with("_crank"):
				(ch as Node3D).visible = joined.size() < 2   # a shaft on both sides: no room for the crank
		for sx: int in joined:
			_stub(root, line, str(joined[sx]), _along(frame), float(sx) * (float(FAN_TO.get(it, 0.26)) if sx == 1 or flip else FAN_THROUGH), float(sx) * 0.5)
	else:
		var own := pivot(str(OFF_LINE[kind]))
		for sx: int in joined:
			_stub(root, line, str(joined[sx]), _along(frame), float(sx) * (SIDE_AT - 0.08), float(sx) * 0.5)
			_short_belt(root, line, _along(frame), Vector3(float(sx) * SIDE_AT, LINE_Y, 0.0), Vector3(float(sx) * SIDE_AT, own.y, own.z), "end_belt_%d" % (sx + 1))
	for k in range(int(line["own_parts"]), (line["parts"] as Array).size()):
		SpinParts.set_rate(line["parts"][k], float(line["rate"]))


## A length of shaft along a machine's own x from `x0` to `x1`, turning about `axis` as `rec` does.
static func _stub(root: Node3D, rec: Dictionary, metal: String, axis: Vector3, x0: float, x1: float) -> void:
	var s := _mover(rec, "shaft" + metal, Vector3((x0 + x1) * 0.5, LINE_Y, 0.0), axis)
	s.scale.x = absf(x1 - x0)
	root.add_child(s)


## The part a pulley's belt is drawn with: a leather belt's flat strap, or the rope.
static func belt_part(e: Dictionary) -> String:
	var it := str((e.get("belt_stack", {}) as Dictionary).get("item", "rope"))
	return "belt.leather" if it == "leather_drive_belt" and has_part("belt.leather") else "rope"


## A changed piece whose node is still right (a machine's power moved): take
## the new speed and keep the node. False when it needs drawing again.
## A few of what a belt conveyor or bucket elevator holds, riding along its
## belt (the conveyor) or up its buckets (the elevator), in the frame turned
## to the way it carries (+z).
static func _riding(frame: Node3D, e: Dictionary) -> Array:
	var out := []
	var it := str((e.get("load", {}) as Dictionary).get("item", ""))
	if it == "" or not VoxelItems.has_model(it):
		return out
	for k in mini(3, Machines.loaded(e)):
		var m := MeshInstance3D.new()
		m.mesh = VoxelItems.mesh(it)
		m.scale = Vector3.ONE * 0.6
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.add_child(m)
		out.append(m)
	_ride_place(out, 0.0, str(e.get("kind", "")) == "elevator")
	return out


## Where the riding things are at belt phase `t` (0..1): spread a third of the
## belt apart, along the conveyor's top or up the elevator's buckets.
static func _ride_place(nodes: Array, t: float, up: bool) -> void:
	for k in nodes.size():
		var f := fposmod(t + float(k) / 3.0, 1.0)
		(nodes[k] as Node3D).position = Vector3(0, 0.6 + 1.4 * f, 0.18) if up else Vector3(0, 0.45, -0.42 + 0.84 * f)


func update(e: Dictionary) -> bool:
	var id := int(e["id"])
	if not _pieces.has(id) or Machines.is_machine(e) and str(e.get("kind", "")) == "rope_walk":
		return false   # a rope walk's strands come and go with its load
	if Treadwheels.is_tread(e):
		_set_rate(_pieces[id], TREAD_RAD_S if float(e.get("w", 0.0)) > 0.0 else 0.0)
		return true
	if Grindstones.is_grindstone(e):
		_rate_t = RATE_S
		_set_rate(_pieces[id], GRIND_RAD_S if float(e.get("w", 0.0)) > 0.0 else 0.0)
		return true
	if (_pieces[id] as Dictionary).has("loaded") and bool(_pieces[id]["loaded"]) != (Machines.loaded(e) > 0):
		return false   # timber put on the saw's carriage or all sawn
	if (_pieces[id] as Dictionary).has("look") and str(_pieces[id]["look"]) != _look_of(e):
		return false   # something else on the edge runner's bed, or oil in its pot; water or cloth in a fulling mill's trough; a water lifter lifting
	if (_pieces[id] as Dictionary).has("lathe_look") and not LatheViews.update(_pieces[id], e):
		return false   # blanks, a chisel or turned pieces put in or taken out of the lathe
	if DriveTrain.is_drive(e):
		var rec: Dictionary = _pieces[id]
		if rec.has("sides"):
			# A clutch thrown: slide it over to the new side (process).
			rec["to"] = 0.0 if DriveTrain.engaged(e) else 1.0
			_throws[id] = rec
			_rate_t = RATE_S
			return true
		return false   # a belt tied or taken off: drawn again
	_turn(_pieces[id], e)
	return true


func forget(id: int) -> void:
	_pieces.erase(id)
	_throws.erase(id)
	_rides.erase(id)


func clear() -> void:
	_pieces.clear()
	_nets.clear()
	_throws.clear()
	_rides.clear()


func is_empty() -> bool:
	return _pieces.is_empty()


## A shaft's, gear's or machine's look, for EntityViews through the registry
## (Systems, question 1603): built by the EntityViews' own DriveViews.
static func mesh_for(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	var dv := ev.system_view(DriveViews) as DriveViews
	dv._ents = ev.entities
	dv.build(e, root)
	return null


## A changed machine: true when only its speed changed (update).
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	return (ev.system_view(DriveViews) as DriveViews).update(e)


## Every RATE_S work out each shaft's speed from its network's power and
## send the ones that changed to their parts (the graphics card turns them
## by the shader clock set here first). Every system view takes the same
## arguments; nothing here depends on the camera any more.
func process(delta: float, ents: EntityManager, _cam_pos: Vector3, _has_cam: bool) -> void:
	SpinParts.tick()   # the shader clock the turning parts go by (cheap; MillViews sets it too)
	var ep := SpinParts.epoch()
	if ep != _epoch:
		_epoch = ep
		for id in _pieces:
			for s in (_pieces[id] as Dictionary)["parts"]:
				SpinParts.rebase(s)
			for s in ((_pieces[id] as Dictionary).get("line", {}) as Dictionary).get("parts", []):
				SpinParts.rebase(s)
			for s in ((_pieces[id] as Dictionary).get("slow", {}) as Dictionary).get("parts", []):
				SpinParts.rebase(s)
	for id in _rides:
		var rr: Dictionary = _rides[id]
		if rr.has("slide"):
			LatheViews.slide(rr, delta)
		elif float(rr["rate"]) > 0.0:
			var rd: Dictionary = rr["ride"]
			rd["t"] = fposmod(float(rd["t"]) + delta * RIDE_PER_S, 1.0)
			_ride_place(rd["nodes"], float(rd["t"]), bool(rd["up"]))
	if not _throws.is_empty():
		for id in _throws.keys():
			var tr: Dictionary = _throws[id]
			tr["t"] = move_toward(float(tr["t"]), float(tr["to"]), delta / THROW_S)
			_pose(tr)
			if is_equal_approx(float(tr["t"]), float(tr["to"])):
				_throws.erase(id)
	_rate_t += delta
	if _rate_t >= RATE_S and ents != null:
		_rate_t = 0.0
		var n := DriveTrain.nets(ents, _nets)
		var moved := int(n["ver"]) != _ends_ver   # drive pieces laid, taken up or changed
		_ends_ver = int(n["ver"])
		for id in _pieces:
			var rec: Dictionary = _pieces[id]
			if rec.has("line"):
				var me := ents.get_entity(id)
				if not me.is_empty():
					_ents = ents
					if moved and rec.has("frame"):
						_join_ends(rec, me, n["cell"])
					_turn(rec, me)
				continue
			if rec["type"] != DriveTrain.TYPE or not (n["net_of"] as Dictionary).has(id):
				continue
			if rec.has("sides"):
				_clutch_rates(ents, n, id, rec)
				continue
			_set_rate(rec, _net_rate(ents, n, id))
		if moved or not _aligned:
			_aligned = true
			_align(n)


## Every part that turns with a joined run stands at one angle, so a square
## shaft runs straight on through its joints whenever its pieces were laid.
## Only after something was drawn, laid or taken up: they keep step from then.
func _align(n: Dictionary) -> void:
	var lead := {}   # [network, speed] -> the part the others follow (a treadwheel turns slower than its shaft)
	for id in _pieces:
		var net := int((n["net_of"] as Dictionary).get(id, -1))
		if net < 0:
			continue
		var rec: Dictionary = _pieces[id]
		var groups: Array = rec["sides"] if rec.has("sides") else [rec, rec.get("line", {})]
		for g: Dictionary in groups:
			for s: Dictionary in g.get("parts", []):
				var key := Vector2(net, float(s["rate"]))
				if lead.has(key):
					SpinParts.follow(s, lead[key])
				else:
					lead[key] = s


## How fast the parts of piece `id`'s network turn.
static func _net_rate(ents: EntityManager, n: Dictionary, id: int) -> float:
	if not (n["net_of"] as Dictionary).has(id):
		return 0.0
	var net: Dictionary = (n["nets"] as Array)[int(n["net_of"][id])]
	return rate_of_w(DriveTrain.power_now(ents, net) if not (net["sources"] as Array).is_empty() else 0.0)


## A clutch's two sides: thrown in, both at its network's speed; thrown out,
## each at the speed of the run joined at its own end (the driving half at
## the piece's -X end, the driven shaft and sliding half at +X; a half
## against a mill turns with its wheel), so the side cut off from the mill
## stands while the other turns on.
static func _clutch_rates(ents: EntityManager, n: Dictionary, id: int, rec: Dictionary) -> void:
	var e := ents.get_entity(id)
	var sides: Array = rec["sides"]
	if e.is_empty() or DriveTrain.engaged(e):
		var r := _net_rate(ents, n, id)
		for sd in sides:
			_set_rate(sd, r)
		return
	var step := Vector2i(1, 0) if str(e.get("axis", "x")) == "x" else Vector2i(0, 1)
	var c := DriveTrain.cell_of(e)
	for k in 2:
		var d := -step if k == 0 else step
		var nid := int((n["cell"] as Dictionary).get(c + Vector3i(d.x, 0, d.y), 0))
		var ne := ents.get_entity(nid) if nid > 0 else {}
		var r := 0.0
		if not ne.is_empty() and DriveTrain.ports(ne).has(-d):
			# Against a mill its half turns with the wheel, grinding or not.
			r = rate_of_w(float(ne.get("w", 0.0))) if Mills.is_mill(ne) else _net_rate(ents, n, nid)
		_set_rate(sides[k], r)
