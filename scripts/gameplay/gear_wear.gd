class_name GearWear
extends RefCounted
## Wear on what a player wears, stepped with the survival meters
## (PlayerSurvival.step_all). First-draft numbers.
##
## Clothing (Block, Q57): a worn piece with a "durability" in data/items.json
## loses that many game hours of wear at quality 50 (Durability scales it by
## quality). Work and walking wear it faster, and so does being wet. A worn
## piece keeps less warmth as it wears thin (Clothing.condition_mult) and
## falls apart at 0. The rough fibre starting clothes have no durability and
## never wear out.
##
## Back containers (Block, Q44): a worn basket or frame with a "durability"
## wears the same way, faster the fuller it is; grass baskets go first, then
## bark, then hide (when hide bags come), and the wooden pack frame lasts
## longest. When one breaks, everything in it spills on the ground at your
## feet. Placed storage doesn't wear. Pouches hung on the belt wear the
## same way and spill when they break.

const ACTIVE_MULT := 1.0     ## extra wear at full activity (1 = twice as fast)
const WET_MULT := 0.5        ## extra clothing wear when soaked
const FULL_MULT := 1.0       ## extra container wear when every slot is used


## Wear everything player pid wears by `hours` game hours at `activity` (0-1).
static func step(a: GameAuthority, pid: int, hours: float, activity: float) -> void:
	if hours <= 0.0:
		return
	var inv := a.inventory(pid)
	var wet := float(a.vitals(pid).get("wet", 0.0))
	var changed := false
	var worn: Array = inv.get("worn", [])
	for i in worn.size():
		var st = worn[i]
		if st == null or not Durability.has_durability(str(st["item"])):
			continue
		if not (st as Dictionary).has("dur"):
			Durability.init(st)
		var cost := hours * (1.0 + ACTIVE_MULT * activity) * (1.0 + WET_MULT * clampf(wet, 0.0, 100.0) / 100.0)
		if Durability.wear(st, cost):
			worn[i] = null
			changed = true
			a.feedback.emit(pid, "Your %s has worn through and falls apart." % _name(st))
			if (st as Dictionary).has("hangs"):
				spill(a, pid, {"item": st["item"], "contents": st["hangs"]}, true)
	# Pouches on the belt (Block, Q45) wear like a back container: bark and
	# grass ones soon, leather far later; a broken pouch spills its contents.
	var h := Belt.hangs(inv)
	for i in h.size():
		var pst = h[i]
		if pst == null or not Belt.is_pouch(str(pst["item"])) or not Durability.has_durability(str(pst["item"])):
			continue
		if not (pst as Dictionary).has("dur"):
			Durability.init(pst)
		if Durability.wear(pst, hours * (1.0 + ACTIVE_MULT * 0.5 * activity) * (1.0 + FULL_MULT * fill(pst))):
			h[i] = null
			changed = true
			spill(a, pid, pst)
	var back = Inventory.get_slot(inv, "back:0")
	if back != null and Durability.has_durability(str(back["item"])):
		if not (back as Dictionary).has("dur"):
			Durability.init(back)
		var cost := hours * (1.0 + ACTIVE_MULT * 0.5 * activity) * (1.0 + FULL_MULT * fill(back))
		if Durability.wear(back, cost):
			spill(a, pid, back)
			inv["back"][0] = null
			changed = true
	if changed:
		a.inventory_changed.emit(pid)


## Share of a container's slots in use (0-1).
static func fill(st: Dictionary) -> float:
	var c: Array = st.get("contents", [])
	if c.is_empty():
		return 0.0
	var used := 0
	for x in c:
		if x != null:
			used += 1
	return float(used) / float(c.size())


## A container broke on player pid's back: its contents land around them.
static func spill(a: GameAuthority, pid: int, back: Dictionary, quiet := false) -> void:
	var at: Vector3 = a.players[pid]["pos"]
	var k := 0
	for x in back.get("contents", []):
		if x == null:
			continue
		var pos := at + Vector3(cos(k * 1.3) * 0.5, 0.0, sin(k * 1.3) * 0.5)
		pos.y = a.world.ground_height_at(pos.x, pos.z, at.y + 1.0)
		a._spawn_item(x, pos)
		k += 1
	if quiet:
		return
	var tail := " and everything in it spills on the ground" if k > 0 else ""
	a.feedback.emit(pid, "Your %s breaks%s." % [_name(back), tail])


static func _name(st: Dictionary) -> String:
	return str(GameData.item(str(st["item"])).get("name", st["item"])).to_lower()
