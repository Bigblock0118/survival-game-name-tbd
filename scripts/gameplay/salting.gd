class_name Salting
extends RefCounted
## Salting meat, fish and hides (Block chose salt, 2026-12-22; question
## 2012). Salt in hand, right-clicked at nothing (not the ground, a block or
## a thing), rubs into the first stack that takes it: the off-hand first,
## then every other slot. Raw meat and fish (`food_items`) take
## `food_g_per_kg` grams of salt for each kilogram of the stack and a fresh
## hide or pelt (anything that rots into one of `hides_rot_into`)
## `hide_g_per_kg`; the whole stack is salted at once, using whole portions
## of salt (rounded up). A salted stack carries "salted" and spoils at
## `food_mult` or `hide_mult` wherever it is (Spoilage.advance); it keeps
## the mark when it dries or smokes on a rack (ItemDefs.retype keeps it),
## stays apart from unsalted stacks (Inventory.same_kind) and says
## "(salted)". Numbers in data/survival.json spoilage "salting".
##
## Called through GameAuthority (request_place via PlaceUses), so every
## change still goes through it.

const KEY := "salted"


static func cfg() -> Dictionary:
	return (GameData.survival_cfg("spoilage") as Dictionary).get("salting", {})


static func is_salt(st: Variant) -> bool:
	return st is Dictionary and str((st as Dictionary).get("item", "")) == Salt.SALT_ITEM


## Is this a fresh hide or pelt (it rots into a rotten hide)?
static func is_hide(item_id: String) -> bool:
	var sp: Dictionary = GameData.item(item_id).get("spoil", {})
	return (cfg().get("hides_rot_into", []) as Array).has(str(sp.get("rots_into", "")))


## Cheese has its own approved keeping times (Q2053); salt is the hardening step.
static func is_cheese(item_id: String) -> bool:
	return item_id in (cfg().get("cheese_items", []) as Array)


## Does this item take salt?
static func saltable(item_id: String) -> bool:
	return (cfg().get("food_items", []) as Array).has(item_id) or is_hide(item_id) or item_id == "young_cheese"


static func is_salted(st: Variant) -> bool:
	return st is Dictionary and bool((st as Dictionary).get(KEY, false))


## A stack that takes salt and isn't salted yet.
static func wants_salt(st: Variant) -> bool:
	return st is Dictionary and saltable(str(st["item"])) and not is_salted(st)


## Grams of salt a whole stack needs.
static func grams_for(st: Dictionary) -> float:
	var per := float(cfg().get("hide_g_per_kg" if is_hide(str(st["item"])) else "food_g_per_kg", 60.0))
	return Inventory.unit_weight(str(st["item"])) * float(st.get("count", 1)) * per


## Portions of salt a whole stack needs (at least one).
static func portions_for(st: Dictionary) -> int:
	return maxi(1, ceili(grams_for(st) / Salt.portion_g() - 0.0001))


## The first stack to salt: the off-hand, then every other slot ({} = none).
static func first_unsalted(inv: Dictionary) -> Dictionary:
	var off = Inventory.get_slot(inv, "offhand:0")
	if wants_salt(off):
		return off
	for pair in Inventory.stacks(inv):
		if wants_salt(pair[1]):
			return pair[1]
	return {}


## Portions of salt the player carries.
static func salt_carried(inv: Dictionary) -> int:
	var n := 0
	for pair in Inventory.stacks(inv):
		if is_salt(pair[1]):
			n += int(pair[1]["count"])
	return n


## A right-click with salt at nothing, with something to salt carried.
static func wants_rub(inv: Dictionary, st: Variant, target: Dictionary) -> bool:
	return is_salt(st) and str(target.get("kind", "")) in ["", "none"] and not first_unsalted(inv).is_empty()


static func wants(a: GameAuthority, pid: int, st: Variant, target: Dictionary) -> bool:
	return wants_rub(a.inventory(pid), st, target)


static func use(a: GameAuthority, pid: int, addr: String, _target: Dictionary) -> Dictionary:
	return rub(a, pid, addr)


## Take `n` portions of salt from the player, the held stack first.
static func _take_salt(a: GameAuthority, pid: int, addr: String, n: int) -> void:
	var inv := a.inventory(pid)
	var left := n
	var addrs: Array = [addr]
	for pair in Inventory.stacks(inv):
		if pair[0] != addr and is_salt(pair[1]):
			addrs.append(pair[0])
	for ad in addrs:
		if left <= 0:
			break
		var st = Inventory.get_slot(inv, ad)
		if not is_salt(st):
			continue
		var take := mini(left, int(st["count"]))
		Inventory.remove(inv, ad, take)
		left -= take


## Rub salt into the first stack that takes it.
static func rub(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var held = Inventory.get_slot(inv, addr)
	if not is_salt(held):
		return a._fail(pid, "")
	var st := first_unsalted(inv)
	if st.is_empty():
		return a._fail(pid, "Nothing to salt: carry raw meat, raw fish, young cheese or a fresh hide.")
	var need := portions_for(st)
	var nm := ItemDefs.item_name(str(st["item"])).to_lower()
	if salt_carried(inv) < need:
		return a._fail(pid, "Salting the %s takes %d portion%s of salt (%s); you carry %d." % [
			nm, need, "" if need == 1 else "s", Units.mass(need * Salt.portion_g() / 1000.0, 2), salt_carried(inv)])
	if not a._rate_ok(pid, float(cfg().get("seconds", 2.0))):
		return {"ok": false, "reason": "rate"}
	_take_salt(a, pid, addr, need)
	st[KEY] = true
	a.inventory_changed.emit(pid)
	var keeps := "keeps far longer now" if not is_hide(str(st["item"])) else "won't rot for weeks now; work it when you're ready"
	if is_cheese(str(st["item"])):
		keeps = "can harden on a drying rack now"
	a.feedback.emit(pid, "You rub %d portion%s of salt into the %s: it %s." % [need, "" if need == 1 else "s", nm, keeps])
	return {"ok": true, "action": "salt", "item": st["item"], "used": need}


## The spoiling rate of a stack, times this (1 when it isn't salted).
static func stack_mult(st: Dictionary) -> float:
	if not is_salted(st) or is_cheese(str(st.get("item", ""))):
		return 1.0
	return float(cfg().get("hide_mult" if is_hide(str(st.get("item", ""))) else "food_mult", 1.0))


## Does eating this stack get the salted bonus? Salted food, not cheese
## (salt is its hardening step), as in stack_mult.
static func _bonus_food(st: Variant) -> bool:
	return is_salted(st) and not is_cheese(str((st as Dictionary).get("item", "")))


## How much more filling a portion of this stack is when eaten (Block,
## questions 2016 (b) and 4020 (a); no salt need): eat_kcal_bonus (0.1 = 10%
## more kcal) for a salted stack, 0 otherwise.
static func eat_bonus(st: Variant) -> float:
	if not _bonus_food(st):
		return 0.0
	return maxf(0.0, float(cfg().get("eat_kcal_bonus", 0.0)))


## Health a portion of this stack gives back at once when eaten (Block,
## question 4021 (b): a little health too): eat_heal for a salted stack.
static func eat_heal(st: Variant) -> float:
	if not _bonus_food(st):
		return 0.0
	return maxf(0.0, float(cfg().get("eat_heal", 0.0)))


## A portion put on a fire, in a pot or in an oven keeps its salt when it
## cooks (Block, question 4022 (b)): copy the mark from `from` onto `to`.
static func carry(from: Variant, to: Dictionary) -> void:
	if is_salted(from):
		to[KEY] = true


## The food values one portion of stack `st` gives: `food` (the item's or a
## stew's, Stews.food_of_stack) with its kcal raised by eat_bonus when the
## stack is salted. Returns `food` itself when there is no bonus.
static func meal(st: Variant, food: Dictionary) -> Dictionary:
	var b := eat_bonus(st)
	if b <= 0.0 or food.is_empty():
		return food
	var out := food.duplicate()
	out["kcal"] = float(food.get("kcal", 0.0)) * (1.0 + b)
	return out


## kcal one portion of stack `st` gives when eaten, salt included.
static func kcal_of(st: Dictionary) -> float:
	return float(meal(st, Stews.food_of_stack(st)).get("kcal", 0.0))


## The details line for a salted food stack ("" when not salted food).
static func describe(st: Dictionary) -> String:
	var b := eat_bonus(st)
	if b <= 0.0 or not Survival.is_food(str(st.get("item", ""))):
		return ""
	var heal := eat_heal(st)
	return "Salted: keeps far longer, and is %s more filling (%d kcal a portion)%s" % [Percent.of(b), roundi(kcal_of(st)),
		(" and gives back about %d health" % roundi(heal)) if heal > 0.0 else ""]


## " (salted)" for a salted stack's name, else "".
static func tag(st: Dictionary) -> String:
	return " (salted)" if is_salted(st) else ""


# --- right click (RmbTable) ----------------------------------------------


static func rmb_rub() -> RmbRow:
	# Salt rubbed into meat, fish or a hide (question 2012).
	return RmbRow.make("salt.rub",
		func(c: RmbClick) -> bool: return Salting.wants(c.a, c.pid, c.st, c.target),
		func(c: RmbClick) -> Dictionary: return Salting.use(c.a, c.pid, c.addr, c.target)).sent()
