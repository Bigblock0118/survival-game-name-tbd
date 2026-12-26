class_name WildFoods
extends RefCounted
## Wild animal foods gathered by hand (M4.1 wild animals, decided by Block):
## the shellfish, snails and nests are plant-like patches in data/plants.json
## (gathered by Gathering); this helper adds what plants don't have. Raw
## shellfish and snails can make you ill (an item's "raw_risk"); eating a
## honeycomb leaves its wax ("eat_leaves"); beetle grubs live in dead fallen
## logs ("in_logs" on beetle_grubs). Called through the authority.

const GRUB_SALT := 97


## Called after a portion is eaten: the extra message (or "").
static func after_eating(a: GameAuthority, pid: int, v: Dictionary, item_id: String) -> String:
	var d := GameData.item(item_id)
	var msg := ""
	if d.has("raw_risk"):
		# It may make you ill some hours later (food poisoning, question 2024).
		FoodPoisoning.start_raw_risk(v, item_id)
	var po: Dictionary = d.get("poison", {})
	if not po.is_empty() and not d.has("mushroom"):
		# Poisonous food that isn't a mushroom (acid weed, seal liver): its course starts.
		FoodPoisoning.start(v, str(po["kind"]), float(po["dose"]), item_id)
	if float(d.get("heal", 0.0)) > 0.0:
		Survival.hurt(v, -float(d["heal"]))
		msg += "  It soothes you (health %d)." % roundi(Survival.health(v))
	var left: String = d.get("eat_leaves", "")
	if left != "":
		var st := Quality.make_stack(left)
		if a.give_stack(pid, st) <= 0:
			a._spawn_item(st, a.players[pid]["pos"])
		msg += "  You keep the %s." % ItemDefs.item_name(left).to_lower()
	return msg


# --- grubs in dead fallen logs ------------------------------------------------------

static func grub_cfg() -> Dictionary:
	return GameData.item("beetle_grubs").get("in_logs", {})


## Grubs in this log now: untouched dead logs get a stable count from their
## entity id. Picked-out logs keep 0 (it takes beetles years to move in).
static func grubs_left(e: Dictionary) -> int:
	if e.get("type", "") != "log":
		return 0
	if e.has("grubs"):
		return int(e["grubs"])
	var c := grub_cfg()
	var cond: String = e.get("condition", "")
	var chance := 0.0
	if cond == "punky":
		chance = float(c["chance_punky"])
	elif cond == "deadwood":
		chance = float(c["chance_deadwood"])
	var h := WorldGenerator.hash3(int(e.get("id", 0)), GRUB_SALT, 0, 0)
	if h >= chance:
		return 0
	return 1 + int(h / chance * float(c["max"])) % int(c["max"])


## E on a dead log with grubs: break the soft wood open and pick them all out.
static func gather_grubs(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var n := grubs_left(e)
	if n <= 0:
		return a._fail(pid, "")
	var got := a.give_stack(pid, Quality.make_stack("beetle_grubs", n))
	if got <= 0:
		return a._fail(pid, a._room_for(pid, "beetle_grubs"))
	e["grubs"] = n - got
	a.entities.changed(id)
	a.feedback.emit(pid, "You break open the rotten wood and pick out %d beetle grubs%s. Safe raw, better roasted; good bait later." % [got, " (no room for the rest)" if got < n else ""])
	return {"ok": true, "action": "gather_grubs", "count": got}
