class_name BoatHints
extends RefCounted
## Right-click lines for boats (Kyle, 2026-12-24): rope at a felled log lashes
## it into a raft (Rafts), fat at a hide boat greases its hides (HideBoats).


static func rmb(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	var a := c.authority
	if Rafts.wants(a, item, t):
		var lg := a.entities.get_entity(int(t["id"]))
		var why := Rafts.why_not(lg)
		if why != "":
			return ["RMB", why, false]
		var mid: Vector3 = (lg["pos"] as Vector3) + (lg.get("dir", Vector3.ZERO) as Vector3) * float(lg["length"]) * 0.5
		var raft := Rafts.raft_near(a, mid)
		if raft.is_empty():
			return ["RMB", "Start a raft on this log (two poles and rope)", true]
		return ["RMB", "Lash it onto the raft beside it (%d logs so far)" % int(raft["logs"]), true]
	if HideBoats.wants(a, item, t):
		var e := a.entities.get_entity(int(t["id"]))
		if Canoes.afloat(a.world, e):
			return ["RMB", "Pull it out of the water to grease it", false]
		return ["RMB", "Grease the hides with it", true]
	return null
