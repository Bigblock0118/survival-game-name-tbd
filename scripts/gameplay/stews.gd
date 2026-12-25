class_name Stews
extends RefCounted
## One-pot stews (Vintage Story and TerraFirmaCraft comparison, question 330;
## Block's choices questions 2000-2002; first draft). Static helpers that
## Boiling calls; numbers in data/fire.json "stew".
##
## Two or more different foods boiled together in a fired clay pot become one
## stew once every one of them is done: the boiled portions in the pot's
## "food" list are replaced by as many portions of `stew` (cfg item), each
## carrying "meal" (its share of the parts' food values added up, plus
## `bonus` more energy for the kinds in it, already scaled by each part's
## worth), "parts" (the
## boiled item ids, for its name) and "thick". Kinds are counted by what a food
## boils into, so fat and marrow both rendering to tallow stay one kind.
##
## Meal or flour (thickeners) thickens it: the stew takes up to
## thicken_l_per_portion litres of the pot's liquid into each portion, with
## that share of any broth's energy and hydration for the water. A thin stew
## leaves its broth in the pot to sip (FoodLiquids).
##
## While a pot is still making a stew (some parts boiled, some not), E doesn't
## take the boiled parts out one by one (`take_refusal`). Food added to a pot
## that already holds stew joins it once it has boiled. The portions are
## ordinary pot entries, so they spoil in the pot like boiled food
## (Spoilage.step_entries) and come out through Spoilage.entry_stack, which
## keeps their KEYS.

## Stack keys a stew portion carries (Spoilage.entry_stack copies them).
const KEYS := ["meal", "parts", "thick", "poison"]
## The bowl a carried portion is ladled into (its whole stack; question 2004).
const BOWL := "bowl"
const GROUP_KEYS := ["kcal", "protein", "fat", "carbs", "greens", "water", "bulk"]


static func cfg() -> Dictionary:
	return GameData.fire_cfg().get("stew", {})


static func item_id() -> String:
	return str(cfg().get("item", "stew"))


static func is_stew(st: Dictionary) -> bool:
	return str(st.get("item", "")) == item_id() and st.has("meal")


## Can a stew be made in this pot stack? Fired clay pots only, unless any_pot.
static func pot_ok(pot_stack: Dictionary) -> bool:
	return bool(cfg().get("any_pot", false)) or Boiling.fireproof(pot_stack)


static func thickens(raw_item: String) -> bool:
	return raw_item in (cfg().get("thickeners", []) as Array)


## Does this raw food go into a stew? Its boiled form must be food, and it
## must not be leaching (acorns: boiling only leaches them).
static func goes_in(raw_item: String) -> bool:
	var d := GameData.item(raw_item)
	if not d.has("boils_into") or d.has("leaches_into"):
		return false
	return Survival.is_food(str(d["boils_into"]))


## What a pot entry counts as for kinds: a stew portion counts each of its
## parts, a boiled or boiling food what it boils into.
static func _kinds_of(f: Dictionary, into: Dictionary) -> void:
	if str(f.get("item", "")) == item_id() and f.has("meal"):
		for p in f.get("parts", []):
			into[str(p)] = true
		return
	var raw := str(f.get("raw", f.get("item", "")))
	if bool(f.get("boiled", false)):
		into[str(f["item"])] = true
	elif goes_in(raw):
		into[str(GameData.item(raw)["boils_into"])] = true


static func kinds(food: Array) -> int:
	var k := {}
	for f in food:
		_kinds_of(f, k)
	return k.size()


## Will this pot make a stew of what is in it? (Some of it may still be boiling.)
static func making(pot: Dictionary) -> bool:
	var food: Array = pot.get("food", [])
	if food.size() < 2 or not pot_ok(pot["stack"]):
		return false
	for f in food:
		var raw := str(f.get("raw", f.get("item", "")))
		if not (str(f.get("item", "")) == item_id() and f.has("meal")) and not goes_in(raw):
			return false   # something that isn't a stew food (hide glue...) keeps the pot plain
	return kinds(food) >= int(cfg().get("min_kinds", 2))


## Why E can't take boiled food out of this pot yet, or "".
static func take_refusal(e: Dictionary) -> String:
	if not Boiling.has_pot(e) or not making(e["pot"]):
		return ""
	var waiting := PackedStringArray()
	for f in e["pot"]["food"]:
		if not bool(f.get("boiled", false)):
			waiting.append(ItemDefs.item_name(str(f["item"])).to_lower())
	if waiting.is_empty():
		return ""
	return "The stew isn't done: the %s %s still cooking." % [", ".join(waiting), "is" if waiting.size() == 1 else "are"]


## After a boiling step: when everything in a stew pot is done, join it into
## stew portions. Returns event texts.
static func settle(pot: Dictionary) -> Array:
	var out := []
	if not making(pot):
		return out
	var food: Array = pot["food"]
	var fresh := 0
	for f in food:
		if not bool(f.get("boiled", false)):
			return out
		if not (str(f["item"]) == item_id() and f.has("meal")):
			fresh += 1
	if fresh == 0:
		return out
	var total := {}
	for k in GROUP_KEYS:
		total[k] = 0.0   # kcal here is the parts' own, before the bonus
	var extra := 0.0   # broth energy taken in by thickening (no bonus on it)
	var parts := {}
	var thick := false
	var poison := {}   # kind -> dose in the whole pot: a death cap poisons the stew (FoodPoisoning)
	for f in food:
		if str(f["item"]) == item_id() and f.has("meal"):
			for pk in (f.get("poison", {}) as Dictionary):
				poison[pk] = float(poison.get(pk, 0.0)) + float(f["poison"][pk])   # an earlier portion's share
		else:
			var pd: Dictionary = GameData.item(str(f["item"])).get("poison", {})
			if not pd.is_empty():
				poison[str(pd["kind"])] = float(poison.get(str(pd["kind"]), 0.0)) + float(pd["dose"])
			var bp := SeaBlooms.stew_poison(f)   # shellfish from a bloom poison the pot too
			for pk in bp:
				poison[pk] = float(poison.get(pk, 0.0)) + float(bp[pk])
		if str(f["item"]) == item_id() and f.has("meal"):
			for k in GROUP_KEYS:
				total[k] += float((f["meal"] as Dictionary).get(k, 0.0))
			total["kcal"] += float(f.get("part_kcal", 0.0)) - float((f["meal"] as Dictionary).get("kcal", 0.0))
			extra += float(f.get("broth_kcal", 0.0))
			for p in f.get("parts", []):
				parts[str(p)] = true
			thick = thick or bool(f.get("thick", false))
			continue
		var fd := Survival.food_of(str(f["item"]))
		var worth := _worth(f)
		for k in GROUP_KEYS:
			var v := float(fd.get(k, 0.0))
			if k in ["kcal", "protein", "fat", "carbs", "greens"]:
				v *= worth
			total[k] += v
		parts[str(f["item"])] = true
		thick = thick or thickens(str(f.get("raw", "")))
	var n := food.size()
	if thick:
		extra += _thicken(pot, n, total)
	var part_kcal := float(total["kcal"])
	total["kcal"] = part_kcal * (1.0 + bonus(parts.size())) + extra
	var meal := {}
	for k in GROUP_KEYS:
		meal[k] = snappedf(float(total[k]) / float(n), 0.01)
	var share := {}
	for pk in poison:
		share[pk] = float(poison[pk]) / float(n)
	var names: Array = parts.keys()
	names.sort()
	var entries := []
	for i in n:
		entries.append({"item": item_id(), "done_h": 0.0, "boiled": true, "meal": meal.duplicate(), "parts": names.duplicate(), "thick": thick,
			"part_kcal": part_kcal / float(n), "broth_kcal": extra / float(n)})   # kept in the pot so food added later re-reckons the bonus
		if not share.is_empty():
			entries[i]["poison"] = share.duplicate()
	pot["food"] = entries
	out.append("The pot has come together as %s: press E on the fire to ladle it out (%d portion%s)." % [
		describe_kind(thick, names).to_lower(), n, "" if n == 1 else "s"])
	return out


## A boiled entry's worth (0-1): lower when it was boiled from spoiled food.
static func _worth(f: Dictionary) -> float:
	return float(f["q"]) / 100.0 if f.has("q") else 1.0


## Extra energy for a stew of `kinds` different foods (Block, question 2001):
## kcal_bonus_per_kind for each kind past the first, up to kcal_bonus_max.
static func bonus(kinds: int) -> float:
	var c := cfg()
	return clampf(float(c.get("kcal_bonus_per_kind", 0.1)) * float(maxi(0, kinds - 1)), 0.0, float(c.get("kcal_bonus_max", 0.3)))


## Thickening takes some of the pot's liquid into the stew: hydration for
## the water, and returns the share of a broth's energy it took.
static func _thicken(pot: Dictionary, n: int, total: Dictionary) -> float:
	var st: Dictionary = pot["stack"]
	var have := Liquids.amount(st)
	if have <= 0.0001:
		return 0.0
	var take := minf(have, float(cfg().get("thicken_l_per_portion", 0.2)) * float(n))
	var share := take / have
	var got := 0.0
	if Liquids.kind(st) == FoodLiquids.BROTH:
		var bk := float(st.get("broth_kcal", 0.0))
		got = bk * share
		st["broth_kcal"] = bk * (1.0 - share)
	total["water"] += take * float(cfg().get("water_per_l", 40.0))
	var left := maxf(0.0, have - take)
	st["water_l"] = left
	if left <= 0.0001:
		Liquids.empty(st)   # all taken up: the pot holds only stew now
		st["water_l"] = 0.0
	return got


# --- stacks --------------------------------------------------------------------

## The food values of one portion of this stack: a stew's own "meal", else the
## item's (Survival.food_of).
static func food_of_stack(st: Dictionary) -> Dictionary:
	if is_stew(st):
		return st["meal"]
	return Survival.food_of(str(st.get("item", "")))


## After eating a portion of stack `st`: a poisonous part (a death cap, a
## false morel) poisons whoever eats the stew, by that portion's share of it.
static func after_eating(v: Dictionary, st: Dictionary) -> void:
	if not is_stew(st):
		return
	var p: Dictionary = st.get("poison", {})
	for pk in p:
		FoodPoisoning.start(v, str(pk), float(p[pk]), item_id())


## Stew stacks merge only when made in the same pot run (same values). A
## portion in its own bowl never stacks: one bowl, one slot (question 2004).
static func same(a: Dictionary, b: Dictionary) -> bool:
	if a.has(BOWL) or b.has(BOWL):
		return false
	if not a.has("meal") and not b.has("meal"):
		return true
	return str(a.get("meal", {})) == str(b.get("meal", {})) and str(a.get("parts", [])) == str(b.get("parts", []))


## Copy a pot entry's stew keys onto the stack taken out (Spoilage.entry_stack).
static func carry(entry: Dictionary, st: Dictionary) -> void:
	for k in KEYS:
		if entry.has(k):
			st[k] = entry[k].duplicate() if entry[k] is Dictionary or entry[k] is Array else entry[k]


## "Thick stew of boiled fish and wild leek": what a stew is made of, in the
## words of its parts (their boiled names with "Boiled " dropped).
static func describe_kind(thick: bool, parts: Array) -> String:
	var names := PackedStringArray()
	for p in parts:
		var nm := ItemDefs.item_name(str(p))
		if nm.begins_with("Boiled "):
			nm = nm.substr(7)
		names.append(nm.to_lower())
	var head := "Thick stew" if thick else "Stew"
	if names.is_empty():
		return head
	if names.size() == 1:
		return "%s of %s" % [head, names[0]]
	return "%s of %s and %s" % [head, ", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


## A stew stack's name ("Thick stew of fish and wild leek"); "" for anything else.
static func stack_name(st: Dictionary) -> String:
	if not is_stew(st):
		return ""
	return describe_kind(bool(st.get("thick", false)), st.get("parts", []))


# --- keeping hot and bowls (Block, 2026-12-22, questions 2003 and 2004) ---------

## Stew in a lidded fired clay pot on a fire that still heats it (flames or
## embers) is kept hot: it spoils at kept_hot_mult instead of by the air and
## the fire's warmth, so it keeps a few days longer (question 2003).
static func kept_hot(fire: Dictionary) -> bool:
	if not Boiling.has_pot(fire) or not (fire["pot"] as Dictionary).has("lid"):
		return false
	return Boiling.fireproof(fire["pot"]["stack"]) and str(fire.get("stage", "")) in ["kindling", "fuel", "embers"]


## Spoil rate for a pot entry on `fire`, or -1 to use the usual temperature rate.
static func keep_mult(fire: Dictionary, entry: Dictionary) -> float:
	if fire.is_empty() or not is_stew(entry) or not kept_hot(fire):
		return -1.0
	return float(cfg().get("kept_hot_mult", 0.25))


## " The lid keeps the stew hot." for the fire's pot line, or "".
static func hot_note(fire: Dictionary) -> String:
	if not kept_hot(fire):
		return ""
	for f in fire["pot"]["food"]:
		if is_stew(f):
			return "  The lid keeps the stew hot: it keeps for days."
	return ""


static func in_bowl(st: Variant) -> bool:
	return st is Dictionary and (st as Dictionary).has(BOWL)


## Where in this inventory an empty bowl is carried, or "" (not in an open store).
static func _free_bowl(inv: Dictionary) -> String:
	for pair in Inventory.stacks(inv):
		if Inventory.area_of(pair[0]) != "store" and Bowls.is_bowl(str(pair[1]["item"])):
			return str(pair[0])
	return ""


## Why E can't ladle the stew out of this pot, or "": each portion carried
## needs a bowl (question 2004).
static func bowl_refusal(a: GameAuthority, pid: int, food: Array) -> String:
	for f in food:
		if bool(f.get("boiled", false)) and is_stew(f):
			if _free_bowl(a.inventory(pid)) == "":
				return "Each portion of stew needs a bowl to carry it: bring a wooden, bark or clay bowl and ladle it in."
			return ""
	return ""


## Take one boiled entry out of a pot: a stew portion goes into a carried
## bowl, which it takes the place of; anything else to the inventory as before.
## Returns how many were taken (0 or 1).
static func give(a: GameAuthority, pid: int, entry: Dictionary) -> int:
	var st := Spoilage.entry_stack(entry)
	if not is_stew(st):
		return a.give_stack(pid, st)
	var inv := a.inventory(pid)
	var addr := _free_bowl(inv)
	if addr == "":
		return 0
	var bowl: Dictionary = (Inventory.get_slot(inv, addr) as Dictionary).duplicate(true)
	st["count"] = 1
	st[BOWL] = bowl
	Inventory._put(inv, addr, st)
	a.inventory_changed.emit(pid)
	return 1


## After eating the portion in `st` (already taken out of slot `addr`): its
## bowl comes back empty into the same slot, or the inventory, or the ground.
static func return_bowl(a: GameAuthority, pid: int, addr: String, st: Dictionary) -> void:
	if not in_bowl(st):
		return
	var bowl: Dictionary = (st[BOWL] as Dictionary).duplicate(true)
	var inv := a.inventory(pid)
	if Inventory.get_slot(inv, addr) == null:
		Inventory._put(inv, addr, bowl)
	elif a.give_stack(pid, bowl) == 0:
		var at: Vector3 = a.players[pid]["pos"]
		a._spawn_item(bowl, Vector3(at.x, a.world.ground_height_at(at.x, at.z, at.y + 1.0) if a.world != null else at.y, at.z))
	a.inventory_changed.emit(pid)


## A portion in a bowl that rots is tipped out: the stack becomes its bowl
## again (Spoilage.rot), keeping any entity keys (type, pos) of a dropped one.
static func tip_out(st: Dictionary) -> bool:
	if not in_bowl(st):
		return false
	var bowl: Dictionary = st[BOWL]
	for k in KEYS + [BOWL, "spoil", "q", "state", "count"]:
		st.erase(k)
	for k in bowl:
		st[k] = bowl[k]
	return true


## " (in a wooden bowl)" for a portion carried in its bowl (Inventory.label).
static func tag(st: Dictionary) -> String:
	if not in_bowl(st):
		return ""
	return " (in a %s)" % ItemDefs.item_name(str(st[BOWL]["item"])).to_lower()


## A bowl's weight on top of the stew in it (Inventory.stack_weight).
static func bowl_weight(st: Dictionary) -> float:
	return Inventory.stack_weight(st[BOWL]) if in_bowl(st) else 0.0
