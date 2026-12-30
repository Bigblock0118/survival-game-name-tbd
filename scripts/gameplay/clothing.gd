class_name Clothing
extends RefCounted
## Basic hide and fur clothing (M4.1, decided by Block): each worn piece lowers
## the temperature you need to stay comfortable through Survival.comfort_c.
## An item's "wear" names its slot (Block's nine slots, GameData.WEAR_SLOTS)
## and "clothing" holds its numbers:
##   comfort_c  degrees less warmth needed at quality 100 (less at lower quality)
##   wet_keep   share of that warmth untreated fur keeps when soaked (Block:
##              wet fur keeps you less warm)
##   stuffed_c  extra degrees when stuffed with grass (Block's grass uses);
##              stuffed with down instead (stack flag "down", M4.1 leftovers)
##              it gives tuning("down_mult") times as much but keeps only tuning("down_wet_keep")
##              of it when soaked; with raw wool (flag "wool", Q333) it
##              gives tuning("wool_mult") as much and keeps tuning("wool_wet_keep") wet (wool
##              stays warm when wet)
## A stack marked "treated" (fur treated with fat or beeswax, M4.1 batch 5)
## keeps treated_keep of its warmth when wet instead. The worn area itself
## (the equipment screen) is built by the HUD thread and passes the worn
## stacks here. First-draft numbers.


static func tuning(key: String) -> float:
	return float(GameData.survival_cfg("equipment")[key])


static func is_clothing(item_id: String) -> bool:
	return GameData.item(item_id).has("clothing")


static func slot_of(item_id: String) -> String:
	return str(GameData.item(item_id).get("wear", ""))


## A worn stack's clothing numbers, with its main part's material applied
## ("by_material": {material: {"comfort_mult", "wet_keep", "rain_shed"}}: cloth
## garments are warmer and stay warm wet in wool, question 332).
static func numbers(st: Dictionary) -> Dictionary:
	var d: Dictionary = GameData.item(st.get("item", "")).get("clothing", {})
	if not d.has("by_material"):
		return d
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	var mat := "" if parts.is_empty() else str(parts[0].get("material", ""))
	var over: Dictionary = (d["by_material"] as Dictionary).get(mat, {})
	if over.is_empty():
		return d
	var out := d.duplicate()
	out["comfort_c"] = float(d.get("comfort_c", 0.0)) * float(over.get("comfort_mult", 1.0))
	for k in ["wet_keep", "rain_shed"]:
		if over.has(k):
			out[k] = float(over[k])
	return out


## Degrees of warmth one worn stack gives (>= 0), with wetness 0-100.
static func warmth(st: Dictionary, wet: float) -> float:
	var d: Dictionary = numbers(st)
	if d.is_empty():
		return 0.0
	var c := float(d.get("comfort_c", 0.0))
	var keep := tuning("treated_keep") if bool(st.get("treated", false)) else float(d.get("wet_keep", 1.0))
	var stuff := 0.0
	var stuff_keep := keep
	if bool(st.get("down", false)):
		stuff = float(d.get("stuffed_c", 0.0)) * tuning("down_mult")
		stuff_keep = tuning("down_wet_keep")
	elif bool(st.get("wool", false)):
		stuff = float(d.get("stuffed_c", 0.0)) * tuning("wool_mult")
		stuff_keep = tuning("wool_wet_keep")
	elif bool(st.get("stuffed", false)):
		stuff = float(d.get("stuffed_c", 0.0))
	var q := float(st.get("q", 50.0))
	if q < 0.0:
		q = 50.0
	var m := lerpf(tuning("q_floor"), 1.0, clampf(q, 0.0, 100.0) / 100.0) * condition_mult(st)
	var w := clampf(maxf(wet, float(st.get("wet", 0.0))), 0.0, 100.0) / 100.0
	return m * (c * lerpf(1.0, keep, w) + stuff * lerpf(1.0, stuff_keep, w))


## The shift (<= 0) to add to the comfort temperature for these worn stacks.
## One piece counts per slot (the first one listed).
static func comfort_shift(worn: Array, wet: float) -> float:
	var used := {}
	var total := 0.0
	for st in worn:
		if st == null or not (st is Dictionary):
			continue
		var slot := slot_of(st.get("item", ""))
		if slot == "" or used.has(slot):
			continue
		used[slot] = true
		total += warmth(st, wet)
	return -total


## Worn condition (Block, Q57): clothing with a "durability" (game hours of
## wear at quality 50, GearWear) loses warmth as it wears thin, down to
## tuning("worn_out_keep") of it just before it falls apart.


static func condition_mult(st: Dictionary) -> float:
	var f := Durability.fraction(st)
	if f < 0.0:
		return 1.0
	return lerpf(tuning("worn_out_keep"), 1.0, f)


## Mobility (Block, Q57): the movement speed multiplier (<= 1) from worn
## clothing; each piece's clothing.mobility (default 1) multiplies in.
static func mobility(worn: Array) -> float:
	var used := {}
	var m := 1.0
	for st in worn:
		if st == null or not (st is Dictionary):
			continue
		var slot := slot_of(st.get("item", ""))
		if slot == "" or used.has(slot):
			continue
		used[slot] = true
		var d: Dictionary = GameData.item(st.get("item", "")).get("clothing", {})
		m *= clampf(float(d.get("mobility", 1.0)), 0.5, 1.0)
	return m


## The material of each worn piece's main part (slot -> material id), so the
## player model shows a beaver-fur cloak as beaver (PlayerModel worn["mats"]).
static func worn_materials(inv: Dictionary) -> Dictionary:
	var out := {}
	var worn: Array = inv.get("worn", [])
	for i in worn.size():
		var st = worn[i]
		if st == null or not (st is Dictionary):
			continue
		var parts: Array = (st as Dictionary).get("state", {}).get("parts", [])
		if not parts.is_empty():
			var mat := str(parts[0].get("material", ""))
			if st.has("dye") and Dyes.dyeable(str(st.get("item", ""))):
				mat += "~%s%s:%s" % [Dyes.SPEC, str(st["dye"]), str(st.get("dye_how", "dyed"))]   # dyed cloth (PlayerModel.cloth_look)
			out[Inventory.WORN_SLOTS[i]] = mat
	return out


# --- wet fur and leather (M4.1 leftovers; Block's rule in "Wet fur") ---------------

## Fur and leather garments keep their own wetness ("wet" on the stack).
static func holds_wet(item_id: String) -> bool:
	var d := GameData.item(item_id)
	return d.has("clothing") and not d.has("starting") and float(d["clothing"].get("wet_keep", 1.0)) < 1.0


static func _wcfg(k: String, dflt: float) -> float:
	return float(Survival.cfg("wetness").get(k, dflt))


## Step player pid's garments by `hours`: worn ones soak with the player and
## dry at a share of the player's drying rate (felt: air + warmth sources);
## carried ones dry slowly in the pack.
static func step_wet(a: GameAuthority, pid: int, hours: float, felt: float) -> void:
	if hours <= 0.0:
		return
	var inv := a.inventory(pid)
	var pw := float(a.vitals(pid).get("wet", 0.0))
	var dry_rate := _wcfg("dry_base_per_hour", 6.0) + _wcfg("dry_per_c_hour", 0.8) * maxf(0.0, felt)
	for st in Inventory.worn_stacks(inv):
		if st == null or not (st is Dictionary) or not holds_wet(str(st["item"])):
			continue
		var gw := float(st.get("wet", 0.0))
		if pw > gw:
			gw = pw   # soaked with you
		else:
			gw = maxf(pw, gw - dry_rate * _wcfg("garment_worn_mult", 0.5) * hours)
		_set_wet(st, gw)
	for pair in Inventory.stacks(inv):
		var cs: Dictionary = pair[1]
		if holds_wet(str(cs["item"])) and float(cs.get("wet", 0.0)) > 0.0:
			_set_wet(cs, float(cs["wet"]) - _wcfg("garment_packed_per_hour", 2.0) * hours)


## Garments hung on a drying rack dry fast, faster with a fire beside it.
static func rack_dry(e: Dictionary, hours: float, fire: bool) -> bool:
	return dry_hung(e["stacks"], hours, fire)


## Hung garments (a drying rack's stacks, a clothes rack's contents) dry by
## `hours`, faster with a fire beside them. True if any came dry.
static func dry_hung(stacks: Array, hours: float, fire: bool) -> bool:
	var changed := false
	for st in stacks:
		if holds_wet(str(st["item"])) and float(st.get("wet", 0.0)) > 0.0:
			var rate := _wcfg("garment_rack_per_hour", 12.0) * (_wcfg("garment_rack_fire_mult", 3.0) if fire else 1.0)
			_set_wet(st, float(st["wet"]) - rate * hours)
			changed = changed or not st.has("wet")
	return changed


static func _set_wet(st: Dictionary, w: float) -> void:
	if w <= 0.05:
		st.erase("wet")
	else:
		st["wet"] = minf(100.0, w)


## Detail lines for a piece of clothing (inventory panel), wet 0-100.
static func describe(st: Dictionary, wet: float) -> PackedStringArray:
	var out := PackedStringArray()
	if not is_clothing(str(st.get("item", ""))):
		return out
	out.append("Worn in the %s slot: warmth %s now" % [slot_of(str(st["item"])), Units.temp_diff(warmth(st, wet), 1, true)])
	var mob := mobility([st])
	if mob < 0.999:
		out.append("Mobility %s (slows you a little)" % Percent.of(mob))
	if Durability.fraction(st) >= 0.0 and Durability.fraction(st) < 0.999:
		out.append("Worn thin: keeps %s of its warmth" % Percent.of(condition_mult(st)))
	var best := Mending.max_cond(st)
	if best < 0.999:
		out.append("Best condition: %s (lowered by mending)" % Percent.of(best))
	if float(st.get("wet", 0.0)) > 0.0:
		out.append("Wet (%d%%): hang it on a drying rack by a fire to dry it fastest" % int(round(float(st["wet"]))))
	return out


# --- fur treatment (M4.1 batch 5; question 9, Block: wax and oils from
# rendered fat and beeswax) ---------------------------------------------------

static func is_treatment(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("fur_treatment", false))


## Fur or leather clothing that loses warmth when wet and isn't treated yet.
## Rain capes (their own `rain_shed`) already shed rain: fat does nothing for
## grass or bark.
static func treatable(st: Variant) -> bool:
	if st == null or not (st is Dictionary) or not is_clothing(str(st.get("item", ""))):
		return false
	var d := GameData.item(st["item"])
	if (d["clothing"] as Dictionary).has("rain_shed"):
		return false
	var parts: Array = d.get("parts", [])
	if not parts.is_empty() and str(parts[0].get("role", "")) == "yarn":
		return false   # woven cloth: fat is for fur and leather
	return not d.has("starting") and float(d["clothing"].get("wet_keep", 1.0)) < tuning("treated_keep") and not bool(st.get("treated", false))


## The first untreated fur piece worn, else carried ({} = none).
static func untreated(inv: Dictionary) -> Dictionary:
	for st in Inventory.worn_stacks(inv):
		if treatable(st):
			return st
	for pair in Inventory.stacks(inv):
		if treatable(pair[1]):
			return pair[1]
	return {}


## Does a right-click with fat or wax mean treating fur? Yes when aiming at
## nothing (not the ground, a block or a thing, so wax still baits a hive)
## and an untreated fur piece is worn or carried.
static func wants_treat(inv: Dictionary, item_id: String, target: Dictionary) -> bool:
	return is_treatment(item_id) and str(target.get("kind", "")) in ["", "none"] and not untreated(inv).is_empty()


## Rub one rendered fat or beeswax (the selected stack) into the first
## untreated fur piece: wet, it keeps treated_keep of its warmth.
static func treat(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var held = Inventory.get_slot(inv, addr)
	if held == null or not is_treatment(held["item"]):
		return a._fail(pid, "")
	var st := untreated(inv)
	if st.is_empty():
		return a._fail(pid, "Nothing to treat: fat or beeswax treats fur and leather clothing to shed water.")
	var with := ItemDefs.item_name(held["item"]).to_lower()
	Inventory.remove(inv, addr, 1)
	st["treated"] = true
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You warm the %s and rub it into the %s: it sheds water now, and keeps you warmer when wet." % [with, ItemDefs.item_name(st["item"]).to_lower()])
	return {"ok": true, "action": "treat", "item": st["item"]}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_treat() -> RmbRow:
	return RmbRow.make("clothing.treat",
		func(c: RmbClick) -> bool: return Clothing.wants_treat(c.a.inventory(c.pid), c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Clothing.treat(c.a, c.pid, c.addr)).sent()
