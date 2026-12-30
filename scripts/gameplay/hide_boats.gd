class_name HideBoats
extends RefCounted
## Hide boats (Kyle, 2026-12-24: a hide-covered boat that carries more and
## handles rougher water), like the Irish currach or the umiak: rawhides
## sewn over a frame of bent rods and greased, made like a sled (recipe
## "hide_boat") and set down by the water. On the water it is a boat like the
## canoe (Canoes, its `boat` block) with three seats.
##
## Upkeep: its hides soak while it lies in the water (`soak_per_h`, 1 =
## soaked through) and dry out on land (`dry_per_h`). Soft hides are named in
## its target line; soaked through it leaks and goes slower (`leak_mult`).
## Right-click it on dry land holding fat to grease it again. Numbers on the
## item's `hide_boat` block. Entity keys: "soak" (0-1) and "soak_t" (the
## game hour it was last worked out).

const ITEM := "hide_boat"


static func cfg() -> Dictionary:
	return GameData.item(ITEM).get("hide_boat", {})


static func is_hide_boat(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "storage" and Canoes.item_of(e) == ITEM


## Bring boat `e`'s soak up to now: wetter for the time it has lain in the
## water, drier for the time out of it (judged by where it is now, so it is
## brought up to date whenever it is used, moved or looked at).
static func update(a: GameAuthority, e: Dictionary) -> float:
	if not is_hide_boat(e):
		return 0.0
	var now: float = a.clock.hours if a.clock != null else 0.0
	var last := float(e.get("soak_t", now))
	var dt := maxf(0.0, now - last)
	e["soak_t"] = now
	var c := cfg()
	var soak := float(e.get("soak", 0.0))
	if dt > 0.0:
		if Canoes.afloat(a.world, e):
			soak = minf(float(c.get("leak_at", 1.0)) + 0.2, soak + float(c.get("soak_per_h", 0.014)) * dt)
		else:
			soak = maxf(0.0, soak - float(c.get("dry_per_h", 0.03)) * dt)
		e["soak"] = soak
	return soak


## Called as the boat moves with its steerer (Canoes.follow): its soak, and
## a warning to all aboard the moment it starts to leak.
static func afloat_tick(a: GameAuthority, e: Dictionary) -> void:
	if not is_hide_boat(e):
		return
	var was := float(e.get("soak", 0.0))
	var now := update(a, e)
	var leak := float(cfg().get("leak_at", 1.0))
	if was < leak and now >= leak:
		for pid in Canoes.aboard(e):
			a.feedback.emit(int(pid), "Water seeps in through the soaked hides. Pull the boat out, let it dry and grease it again.")


## The speed left with soaked hides: 1, or leak_mult once it leaks.
static func leak_mult(e: Dictionary) -> float:
	if not is_hide_boat(e):
		return 1.0
	return float(cfg().get("leak_mult", 0.6)) if float(e.get("soak", 0.0)) >= float(cfg().get("leak_at", 1.0)) else 1.0


## Its part of the target box line ("" for other boats).
static func describe_grease(a: GameAuthority, e: Dictionary) -> String:
	if not is_hide_boat(e):
		return ""
	var soak := update(a, e)
	var c := cfg()
	if soak >= float(c.get("leak_at", 1.0)):
		return ", hides soaked through and leaking: pull it out and grease it"
	if soak >= float(c.get("soft_at", 0.6)):
		return ", hides softening: grease it soon"
	return ", hides greased"


static func _boat_at(a: GameAuthority, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "entity":
		return {}
	var e := a.entities.get_entity(int(target["id"]))
	return e if is_hide_boat(e) else {}


## Does right-clicking `item` at `target` grease a hide boat?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	return (cfg().get("grease_items", []) as Array).has(item) and not _boat_at(a, target).is_empty()


## Grease the hide boat at `target` with one of the fat in `addr`.
static func grease(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var e := _boat_at(a, target)
	if e.is_empty():
		return {"ok": false}
	if Canoes.afloat(a.world, e):
		return a._fail(pid, "Pull it out of the water first: fat won't take on wet hide.")
	if Canoes.manned(a, e):
		return a._fail(pid, "Someone is sitting in it.")
	update(a, e)
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var was := float(e.get("soak", 0.0))
	e["soak"] = 0.0
	a.entities.changed(int(e["id"]))
	a.feedback.emit(pid, "You rub the fat into the seams and over the hide. It will shed water again." if was > 0.05 else "You rub more fat into the hide. It already sheds water well.")
	return {"ok": true, "action": "grease", "id": int(e["id"])}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_grease() -> RmbRow:
	# Fat greases a hide boat's hides (Kyle, 2026-12-24).
	return RmbRow.make("boat.grease",
		func(c: RmbClick) -> bool: return HideBoats.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return HideBoats.grease(c.a, c.pid, c.addr, c.target)).sent()
