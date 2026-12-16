class_name Clothing
extends RefCounted
## Basic hide and fur clothing (M4.1, decided by Block): each worn piece lowers
## the temperature you need to stay comfortable through Survival.comfort_c.
## An item's "wear" names its slot (Block's nine slots, GameData.WEAR_SLOTS)
## and "clothing" holds its numbers:
##   comfort_c  degrees less warmth needed at quality 100 (less at lower quality)
##   wet_keep   share of that warmth untreated fur keeps when soaked (Block:
##              wet fur keeps you less warm)
##   stuffed_c  extra degrees when stuffed with grass (Block's grass uses)
## A stack marked "treated" (fur treated with fat or beeswax, M4.1 batch 5)
## keeps treated_keep of its warmth when wet instead. The worn area itself
## (the equipment screen) is built by the HUD thread and passes the worn
## stacks here. First-draft numbers.

const Q_FLOOR := 0.6        ## share of the warmth a quality-0 piece still gives
const TREATED_KEEP := 0.8


static func is_clothing(item_id: String) -> bool:
	return GameData.item(item_id).has("clothing")


static func slot_of(item_id: String) -> String:
	return str(GameData.item(item_id).get("wear", ""))


## Degrees of warmth one worn stack gives (>= 0), with wetness 0-100.
static func warmth(st: Dictionary, wet: float) -> float:
	var d: Dictionary = GameData.item(st.get("item", "")).get("clothing", {})
	if d.is_empty():
		return 0.0
	var c := float(d.get("comfort_c", 0.0))
	if bool(st.get("stuffed", false)):
		c += float(d.get("stuffed_c", 0.0))
	var q := float(st.get("q", 50.0))
	if q < 0.0:
		q = 50.0
	c *= lerpf(Q_FLOOR, 1.0, clampf(q, 0.0, 100.0) / 100.0)
	c *= condition_mult(st)
	var keep := TREATED_KEEP if bool(st.get("treated", false)) else float(d.get("wet_keep", 1.0))
	return c * lerpf(1.0, keep, clampf(wet, 0.0, 100.0) / 100.0)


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
## WORN_OUT_KEEP of it just before it falls apart.
const WORN_OUT_KEEP := 0.5


static func condition_mult(st: Dictionary) -> float:
	var f := Durability.fraction(st)
	if f < 0.0:
		return 1.0
	return lerpf(WORN_OUT_KEEP, 1.0, f)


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


## Detail lines for a piece of clothing (inventory panel), wet 0-100.
static func describe(st: Dictionary, wet: float) -> PackedStringArray:
	var out := PackedStringArray()
	if not is_clothing(str(st.get("item", ""))):
		return out
	out.append("Worn in the %s slot: warmth %s now" % [slot_of(str(st["item"])), Units.temp_diff(warmth(st, wet), 1, true)])
	var mob := mobility([st])
	if mob < 0.999:
		out.append("Mobility x%.2f (slows you a little)" % mob)
	if Durability.fraction(st) >= 0.0 and Durability.fraction(st) < 0.999:
		out.append("Worn thin: keeps x%.2f of its warmth" % condition_mult(st))
	return out
