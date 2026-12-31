class_name PowerHints
extends RefCounted
## Target box lines for shafts, gear boxes, pulleys (DriveTrain) and the
## machines they drive (Machines), and their right-click lines: laying a
## piece, carrying a shaft run on, belting two pulleys, filling a machine.


static func fill_drive(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var ml := DriveTrain.describe(c.authority, e)
	if e.has("greased_until"):
		ml.append("Greased: half friction")
	b.title = ml[0]
	b.info = "  ·  ".join(ml.slice(1))
	if str(e.get("kind", "")) == "clutch":
		b.acts.append(["E", "Throw the clutch out" if DriveTrain.engaged(e) else "Throw the clutch in", true])
		return
	var belted := DriveTrain.belt_other(c.entities, e) > 0
	b.acts.append(["E", "Take the belt off" if belted else "Pick it up", true])


static func fill_machine(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var winch := Winches.is_winch(e)
	var ml: Array
	if winch:
		ml = Winches.describe(e, c.entities.get_entity(int(e.get("hoist", 0))))
	else:
		ml = Machines.describe(e)
	if e.has("greased_until"):
		ml.append("Greased: half friction")
	if float(e.get("w", 0.0)) <= 0.0 and c.authority != null and e.has("id"):
		var net := DriveTrain.net_for(c.authority, int(e["id"]))
		if int(net.get("tier", 3)) < DriveTrain.minimum(e):
			ml.append("Needs a %s drive or better" % DriveTrain.TIERS[DriveTrain.minimum(e)])
		elif net.is_empty() or (net["sources"] as Array).is_empty():
			var why := DriveJoins.why_unjoined(c.authority, e)
			if why != "":
				ml.append("not joined: " + why)
	b.title = ml[0]
	b.info = "  ·  ".join(ml.slice(1))
	if winch:
		b.acts.append(["E", "Throw the lever: send the hook the other way", true])
		return
	var made := not (e.get("done", []) as Array).is_empty()
	var held := not (e.get("load", {}) as Dictionary).is_empty() or not (e.get("mid", {}) as Dictionary).is_empty() or not (e.get("grog", {}) as Dictionary).is_empty()
	held = held or not (e.get("extra", {}) as Dictionary).is_empty() or not (e.get("chisel", {}) as Dictionary).is_empty()   # a lathe's (Lathes)
	if not made and not held and str(e.get("kind", "")) == EdgeRunners.KIND and EdgeRunners.refuse_take(e) != "":
		b.acts.append(["E", "Scoop the oil out of its catch pot first", false])
		return
	b.acts.append(["E", "Take what it made" if made else ("Take it back out" if held else "Pick it up"), true])


## Right-click onto a piece or machine, or a held piece or machine set down.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	var tt := c.entity_type(t)
	if tt == Machines.TYPE and EdgeRunners.scoops(c.entities.get_entity(t["id"]), st):
		return ["RMB", "Scoop the oil out of the catch pot", true]
	if tt in [DriveTrain.TYPE, Machines.TYPE] and DriveTrain.lubricant(st):
		return ["RMB", "Grease the joined run" if tt == DriveTrain.TYPE else "Grease the machine", true]
	if tt == DriveTrain.TYPE:
		var e := c.entities.get_entity(t["id"])
		if DriveTrain.is_belt_item(item):
			if str(e.get("kind", "")) != "pulley":
				return ["RMB", "A belt runs between two pulleys", false]
			var from := int(c.authority.players.get(c.pid, {}).get("belt_from", 0))
			return ["RMB", "Tie the belt round this pulley" if from > 0 and from != int(t["id"]) else "Tie the %s's end round this pulley" % name, DriveTrain.belt_other(c.entities, e) == 0]
		if DriveTrain.is_drive_item(item):
			if DriveParts.goes_on_top(item, e):
				return ["RMB", "Stand the %s on top" % name, true]
			if str(e.get("kind", "")) in DriveParts.UPRIGHT_KINDS or DriveTrain.kind_of_item(item) in DriveParts.UPRIGHT_KINDS:
				return ["RMB", "Only an upright shaft or crown gear stands on top", false]
			return ["RMB", "Carry the run on with the %s" % name, str(e.get("kind", "")) != "gear"]
		return null
	if tt == Machines.TYPE:
		var me := c.entities.get_entity(t["id"])
		var kind := str(me.get("kind", ""))
		if kind == EdgeRunners.KIND:
			if EdgeRunners.is_grog(item):
				return ["RMB", "Put the %s in its grog side" % name, EdgeRunners.grog_room(me) > 0]
			if WaterContainers.holds_water(item) and not EdgeRunners.accepts(item):
				return ["RMB", "Scoop the oil out of the catch pot", EdgeRunners.refuse_draw(me, st) == ""]
		if kind == Lathes.KIND:
			return LatheHints.rmb(me, st, name)
		if kind == FullingMills.KIND:
			if FullingMills.pours(st):
				return ["RMB", "Pour the water into the trough", FullingMills.water(me) < FullingMills.trough_l() - 0.0001]
			if FullingMills.refuse(st) != "":
				return ["RMB", "Only cloth woven from wool felts", false]
		if Machines.accepts(kind, item):
			return ["RMB", "Put the %s in the %s" % [name, Machines.kind_name(kind).to_lower()], Machines.loaded(me) < int(Machines.cfg(kind).get("hopper", 64))]
		return ["RMB", Machines.takes_line(kind), false]
	if DriveTrain.is_drive_item(item):
		return ["RMB", "Lay the %s here" % name, t.get("kind", "") == "voxel"]
	if Machines.is_machine_item(item):
		return ["RMB", "Set the %s down here" % name, t.get("kind", "") == "voxel"]
	return null
