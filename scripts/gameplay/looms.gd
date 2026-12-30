class_name Looms
extends RefCounted
## The warp-weighted loom (question 332; Block's choice of loom is question
## 571, first draft). The loom is placed storage (`warp_loom`, container rack
## "loom": it keeps spare spun thread) standing with its front toward whoever
## set it up. Right-click spun thread onto it and the thread is laid as a
## weaving workpiece on the "loom" surface in front of it (Workpieces), whose
## only recipe there is woven cloth: rows of over and under, like every other
## weave, but worked on the loom's own upright web, aimed on its face
## (HandWorkModels.on_loom; Block, 2026-12-21, question 1001). The workpiece
## keeps the loom's facing ("loom_yaw") for that. Thread can't be woven
## anywhere else.
##
## While cloth is on the loom, the loom entity keeps "web": {"share" (0-1, how
## much is woven), "mat" (the thread's material)} for its look (RackModels);
## sync() keeps it in step with the workpiece, and the workpiece keeps "loom"
## (the loom's id). E on a loom with cloth on it opens the weave.

const SURFACE := "loom"
const FRONT_M := 0.32   ## the workpiece lies this far in front of the uprights


static func is_loom(e: Dictionary) -> bool:
	return e.get("type", "") == "storage" and Storage.rack_of(e) == "loom"


## True when `item` is woven only on a loom (spun thread).
static func loom_only(item_id: String) -> bool:
	var rids: Array = GameData.recipes_for_input(item_id)
	if rids.is_empty():
		return false
	for rid in rids:
		var s: Dictionary = GameData.recipe(rid).get("surfaces", {})
		if not (s.size() == 1 and s.has(SURFACE)):
			return false
	return true


static func front(e: Dictionary) -> Vector3:
	var yaw := float(e.get("yaw", 0.0))
	return Vector3(sin(yaw), 0.0, cos(yaw))


## The weaving workpiece on loom `loom_id`, or {} (its id under "id").
static func web_piece(a: GameAuthority, loom_id: int) -> Dictionary:
	for wp in a.entities.of_type("workpiece"):
		if int(wp.get("loom", -1)) == loom_id:
			return wp
	return {}


## Where a workpiece lies on the loom aimed at: {"pos", "surface", "where",
## "loom"} or {"error"}.
static func spot(a: GameAuthority, loom_id: int, e: Dictionary) -> Dictionary:
	if not web_piece(a, loom_id).is_empty():
		return {"error": "There's already cloth on this loom: press E on it to go on weaving."}
	return {"pos": (e["pos"] as Vector3) + front(e) * FRONT_M, "surface": SURFACE, "where": "on the loom", "loom": loom_id, "loom_yaw": float(e.get("yaw", 0.0))}


## True when something `item` makes is woven on a loom (spun thread's cloth;
## thread also plies into twine anywhere since question 1491).
static func woven_on_loom(item_id: String) -> bool:
	for rid in GameData.recipes_for_input(item_id):
		if (GameData.recipe(rid).get("surfaces", {}) as Dictionary).has(SURFACE):
			return true
	return false


## Right click: spun thread onto an empty loom warps it (onto one already
## weaving, it is kept there as spare thread).
static func wants(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity" or not woven_on_loom(item_id):
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return is_loom(e) and web_piece(a, int(target["id"])).is_empty()   # a warped loom keeps spare thread instead


## Right click with thread onto a loom: lay it as the cloth's workpiece.
static func warp(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var res := Workpieces.place(a, pid, addr, target)
	if res.get("ok", false):
		sync(a, int(target["id"]))
	return res


## E on a loom: the cloth on it, if any ({} to open the loom's storage).
static func interact(a: GameAuthority, loom_id: int) -> Dictionary:
	var wp := web_piece(a, loom_id)
	if wp.is_empty():
		return {}
	return {"ok": true, "action": "workpiece", "id": int(wp["id"])}


## Keep the loom's "web" (look only) in step with its workpiece.
static func sync(a: GameAuthority, loom_id: int) -> void:
	var e := a.entities.get_entity(loom_id)
	if e.is_empty():
		return
	var wp := web_piece(a, loom_id)
	var had := e.has("web")
	if wp.is_empty():
		e.erase("web")
		if had:
			a.entities.changed(loom_id)
		return
	var parts: Array = (wp["src"].get("state", {}) as Dictionary).get("parts", [])
	var web := {"share": snappedf(Weaving.progress(wp) if not Crafting.recipe_of(wp).is_empty() else 0.0, 0.01),
		"mat": "nettle" if parts.is_empty() else str(parts[0]["material"]),
		"up": wp.has("loom_yaw")}   # the web is drawn by the workpiece itself, stood on the warp
	if web != e.get("web", {}):
		e["web"] = web
		a.entities.changed(loom_id)


## Only the warp was removed from inventory. The other seven threads
## are taken at completion, and spare thread belongs to the storage rack.
static func unwarp(a: GameAuthority, pid: int, loom_id: int) -> void:
	var wp := web_piece(a, loom_id)
	if wp.is_empty():
		return
	a.entities.remove(int(wp["id"]))
	var dropped := Workpieces._give_or_drop(a, pid, wp["src"], wp["pos"])
	a.feedback.emit(pid, "The warp thread fell at your feet." if dropped >= 0 else "You unwind the warp thread.")
	Ownership.tell_owner(a, wp, pid, "unwound the warp you put on the loom.")


## A workpiece was taken away or finished: clear its loom's look.
static func on_removed(a: GameAuthority, wp: Dictionary) -> void:
	if wp.has("loom"):
		sync(a, int(wp["loom"]))


# --- right click (RmbTable) ----------------------------------------------


static func rmb_warp() -> RmbRow:
	# Spun thread onto a loom.
	return RmbRow.make("loom.warp",
		func(c: RmbClick) -> bool: return Looms.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Looms.warp(c.a, c.pid, c.addr, c.target))
