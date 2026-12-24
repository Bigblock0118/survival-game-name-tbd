class_name SeaBlooms
extends RefCounted
## Sea food that poisons you (asked for by Kyle, 2026-12-24: "can we add
## stuff you can eat in the ocean that is poison").
##
## Shellfish poisoning in a bloom: in late spring and summer, some stretches
## of the coast have a bloom of tiny algae in the water for a few days at a
## time. The shellfish that filter the water there (mussels, oysters,
## scallops, clams, and whelks that eat them) take its poison in, and
## neither cooking nor boiling takes it out (paralytic shellfish poisoning;
## the old rule is to eat mussels only in months with an R in them). Nothing
## shows on the shellfish: a gathering from a plant species with "blooms"
## (data/plants.json) where the coast is in a bloom marks its food stacks
## with the share of poison (KEY), which averages by count when stacks
## merge (Inventory._merge), stays through cooking and into a stew, and
## starts a "shellfish_toxin" course (FoodPoisoning) when eaten.
##
## Blooms are a pure function of place and game hour (no state, nothing
## ticks): each square of square_m on the coast blooms in a spell of
## spell_days with chance `chance`, only in `months` (data/survival.json
## "sea_blooms").
##
## Also here: an item's "poison" that isn't a mushroom's (acid weed), eaten
## straight, starts its course too.

const KEY := "bloom"
const SALT := 5131


static func cfg() -> Dictionary:
	return Survival.cfg("sea_blooms")


## Is the coast at `pos` in a bloom at game hour `h`?
static func blooming(pos: Vector3, h: float) -> bool:
	var c := cfg()
	if c.is_empty() or not _in_months(c["months"], Calendar.month(h)):
		return false
	var sq := float(c["square_m"])
	var spell := int(floor(Calendar.days_since_spring(h) / float(c["spell_days"])))
	var sx := int(floor(pos.x / sq))
	var sz := int(floor(pos.z / sq))
	return WorldGenerator.hash3(sx, sz, spell, SALT) < float(c["chance"])


static func _in_months(r: Array, m: int) -> bool:
	var a := int(r[0])
	var b := int(r[1])
	return (m >= a and m <= b) if a <= b else (m >= a or m <= b)


## The share of poison in one portion of stack `st` (0 when clean).
static func share_of(st: Variant) -> float:
	return float((st as Dictionary).get(KEY, 0.0)) if st is Dictionary else 0.0


## Gathering from plant entity `e`: mark the food stack `st` it gives when
## the plant takes up a bloom and the coast is in one now.
static func on_gather(e: Dictionary, st: Dictionary, h: float) -> void:
	if not bool(GameData.plant(str(e.get("species", ""))).get("blooms", false)):
		return
	if not Survival.is_food(str(st.get("item", ""))):
		return
	if blooming(e.get("pos", Vector3.ZERO), h):
		st[KEY] = 1.0


## Cooking, boiling or roasting `from` into `to` keeps the poison.
static func carry(from: Variant, to: Dictionary) -> void:
	var s := share_of(from)
	if s > 0.0:
		to[KEY] = s


## Merging n units of `src` into `dst` (count `have` before): the poison
## averages by count, like freshness, so a clean stack mixed with a bloom's
## is less poisonous a portion and still can't be told apart.
static func merge(dst: Dictionary, src: Dictionary, have: int, n: int) -> void:
	if not dst.has(KEY) and not src.has(KEY):
		return
	var s := (share_of(dst) * have + share_of(src) * n) / float(maxi(1, have + n))
	if s > 0.0:
		dst[KEY] = s
	else:
		dst.erase(KEY)


## A stew's poison from one pot entry `f`: kind -> dose (empty when clean).
static func stew_poison(f: Dictionary) -> Dictionary:
	var s := share_of(f)
	if s <= 0.0:
		return {}
	return {"shellfish_toxin": s * float(cfg()["dose"])}


## After a portion of `st` (item `item_id`) is eaten: a bloom's poison, or
## an item's own poison that isn't a mushroom's (acid weed), starts its
## course. Returns the extra message ("" when nothing shows yet).
static func after_eating(v: Dictionary, st: Dictionary, item_id: String) -> String:
	var s := share_of(st)
	if s > 0.0:
		FoodPoisoning.start(v, "shellfish_toxin", s * float(cfg()["dose"]), item_id)
	var d := GameData.item(item_id)
	var p: Dictionary = d.get("poison", {})
	if not p.is_empty() and not d.has("mushroom"):
		FoodPoisoning.start(v, str(p["kind"]), float(p["dose"]), item_id)
		return "  " + str(p.get("text", "")) if str(p.get("text", "")) != "" else ""
	return ""


## Checks for data/survival.json "sea_blooms" (GameData's validation).
static func validate(c: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if (c.get("months", []) as Array).size() != 2:
		errors.append("survival.json sea_blooms: needs months [from, to]")
	for k in ["square_m", "spell_days", "dose"]:
		if float(c.get(k, 0.0)) <= 0.0:
			errors.append("survival.json sea_blooms: %s must be above 0" % k)
	var ch := float(c.get("chance", -1.0))
	if ch < 0.0 or ch > 1.0:
		errors.append("survival.json sea_blooms: chance must be in [0, 1]")
	return errors
