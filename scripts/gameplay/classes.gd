class_name Classes
extends RefCounted
## Classes (trades) chosen on the character creator beside the look (asked
## for by Block, 2026-12-23; the seven classes, their head starts, strengths,
## weakness, clothes and face paint approved by Block, 2026-12-23). Every
## class is playable on its own and none locks a recipe or tool: a class only
## starts two kinds of work higher (Skills) and nudges a few numbers by about
## 10 to 15% (traits), and dresses the player in its own rough tunic and face
## paint. Kept in players[pid]["class"] (saved and sent to co-op clients with
## the player), chosen once per world with the look (PlayerLook.request).
##
## Numbers are in data/classes.json. Each trait is read where its system
## decides (TRAITS lists the readers); 1 means no change.

const PATH := "res://data/classes.json"
const META := "classes_data"
const DEFAULT := "wanderer"

## Trait key -> [what it changes, true when a higher number is better].
const TRAITS := {
	"throw_hit": ["Throws and shots hit", true],   # Hunting._fly
	"notice": ["Animals notice you", false],   # AnimalSenses.alarm_distance (later = smaller)
	"herd_notice": ["Goats, sheep and aurochs take fright", false],   # AnimalSenses.alarm_distance, Herding.herded species
	"hunger": ["You get hungry", false],   # PlayerSurvival (burn_mult)
	"thirst": ["You get thirsty", false],   # PlayerSurvival (drain_mult)
	"forage": ["Picking plants gives", true],   # Gathering._gather
	"poison": ["Food poisoning takes you", false],   # FoodPoisoning.shrugs_off (the vitals' class_poison)
	"tool_wear": ["Tools wear", false],   # GameAuthority._wear_held
	"carry": ["You can carry before slowing", true],   # GameAuthority.load_speed_factor
	"drill": ["Lighting a fire takes", false],   # Fires (strokes)
	"fire_warmth": ["Warmth from a fire", true],   # GameAuthority.warmth_sources["fire"]
	"firing_crack": ["Pots crack in the firing", false],   # Pottery.crack_chance (the piece's crack_mult)
	"melee": ["Melee hits do", true],   # Hunting.land_strike
	"cast_q": ["Castings come out", true],   # Smelting.pour (the cast's quality)
	"pound_speed": ["Work on the threshing floor, crushing stone and quern takes", false],   # Pounding.swing_seconds
}


static func cfg() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				d = j
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


## Every class id, in the creator's order.
static func ids() -> Array:
	return (cfg().get("order", []) as Array).duplicate()


static func spec(id: String) -> Dictionary:
	return (cfg().get("classes", {}) as Dictionary).get(id, {})


static func sanitize(id: Variant) -> String:
	var s := str(id)
	return s if (cfg().get("classes", {}) as Dictionary).has(s) else DEFAULT


## Player dict p's class ("wanderer" when none was chosen).
static func of(p: Dictionary) -> String:
	return sanitize(p.get("class", DEFAULT))


static func name_of(id: String) -> String:
	return str(spec(sanitize(id)).get("name", id.capitalize()))


## Trait `key` of player pid (1 when the class has none, or no such player).
static func mult(a: GameAuthority, pid: int, key: String) -> float:
	if a == null or not a.players.has(pid):
		return 1.0
	return float((spec(of(a.players[pid])).get("traits", {}) as Dictionary).get(key, 1.0))


## Count n with the trait's share more (or less), the part left over given
## by `roll` (0..1): 4 berries at 1.15 give 4, and a fifth 60% of the time.
static func scaled_count(n: int, m: float, roll: float) -> int:
	var f := float(n) * m
	var whole := floori(f)
	return maxi(0, whole + (1 if roll < f - float(whole) else 0))


## The lines the creator shows for class id: head start, strengths, weakness.
static func lines(id: String) -> PackedStringArray:
	var s := spec(sanitize(id))
	var out := PackedStringArray()
	var sk: Array = s.get("skills", [])
	if not sk.is_empty():
		var names := PackedStringArray()
		for k in sk:
			names.append(Skills.kind_name(str(k)))
		out.append("Starts with some skill in %s." % " and ".join(names))
	var tr: Dictionary = s.get("traits", {})
	var weak := PackedStringArray()
	for k in TRAITS:
		if tr.has(k):
			var line := trait_line(str(k), float(tr[k]))
			if line.begins_with("+"):
				out.append(line)
			else:
				weak.append(line)   # strengths first, then the weakness
	out.append_array(weak)
	if out.is_empty():
		out.append("No head start, no strengths and no weaknesses.")
	return out


## "+ Throws and shots hit 10% more often" style, + for a strength, - for a weakness.
static func trait_line(key: String, m: float) -> String:
	var t: Array = TRAITS.get(key, [key, true])
	var pct := roundi(absf(m - 1.0) * 100.0)
	var up := m > 1.0
	var good := up == bool(t[1])
	var how := ""
	match key:
		"throw_hit":
			how = "%d%% more often" if up else "%d%% less often"
		"notice", "herd_notice":
			how = "%d%% later" if not up else "%d%% sooner"
		"hunger", "thirst":
			how = "%d%% faster" if up else "%d%% slower"
		"tool_wear":
			how = "%d%% faster" if up else "%d%% slower"
		"drill":
			how = "%d%% more strokes" if up else "%d%% fewer strokes"
		"firing_crack", "poison":
			how = "%d%% more often" if up else "%d%% less often"
		"melee":
			how = "%d%% more damage" if up else "%d%% less damage"
		"cast_q":
			how = "%d%% better" if up else "%d%% worse"
		"pound_speed":
			how = "%d%% longer" if up else "%d%% less time"
		_:
			how = "%d%% more" if up else "%d%% less"
	return "%s %s %s" % ["+" if good else "-", str(t[0]), how % pct]


## Choose class id for player pid when the look is chosen (PlayerLook.request):
## the head start in its skills, its tunic and its traits that live on the
## vitals. Only once: a class is locked with the look.
static func choose(a: GameAuthority, pid: int, id: String) -> void:
	var p: Dictionary = a.players[pid]
	var cl := sanitize(id)
	p["class"] = cl
	var xp := float(cfg().get("head_start_xp", 100.0))
	for k in (spec(cl).get("skills", []) as Array):
		if Skills.xp(p, str(k)) < xp:
			Skills.add(p, str(k), xp - Skills.xp(p, str(k)))
	refit(a, pid)


## Dress and fit player pid for its class: the class tunic in place of the
## rough fibre tunic (new characters and after death), and the trait the
## vitals carry. Called on choosing and after respawning.
static func refit(a: GameAuthority, pid: int) -> void:
	var p: Dictionary = a.players[pid]
	var cl := of(p)
	var shirt := str(spec(cl).get("shirt", "rough_fibre_tunic"))
	var inv: Dictionary = p["inv"]
	var i := Inventory.WORN_SLOTS.find("shirt")
	var worn: Array = inv.get("worn", [])
	if i >= 0 and i < worn.size() and GameData.has_item(shirt):
		var st = worn[i]
		if st != null and is_starting_shirt(str(st["item"])) and str(st["item"]) != shirt:
			var fresh := Quality.make_stack(shirt)
			fresh["q"] = float((GameData.item(shirt).get("starting", {}) as Dictionary).get("q", 5.0))
			worn[i] = fresh
			a.inventory_changed.emit(pid)
	var v: Dictionary = p.get("vitals", {})
	var pm := mult(a, pid, "poison")
	if pm != 1.0:
		v["class_poison"] = pm
	else:
		v.erase("class_poison")


## A tunic any class starts in (the rough fibre tunic or a class tunic).
static func is_starting_shirt(item_id: String) -> bool:
	return GameData.has_item(item_id) and GameData.item(item_id).has("starting") and str(GameData.item(item_id).get("wear", "")) == "shirt"


## Startup check of data/classes.json.
static func validate(errors: Array[String]) -> void:
	var c := cfg()
	if c.is_empty():
		errors.append("classes: %s missing or not JSON" % PATH)
		return
	var cls: Dictionary = c.get("classes", {})
	for id in c.get("order", []):
		if not cls.has(id):
			errors.append("classes: order names unknown class %s" % id)
	if not cls.has(DEFAULT):
		errors.append("classes: no %s class" % DEFAULT)
	var kinds: Dictionary = Skills.cfg().get("names", {})
	for id in cls:
		var s: Dictionary = cls[id]
		for k in s.get("skills", []):
			if not kinds.has(str(k)):
				errors.append("classes: %s skill %s is not a kind of work" % [id, k])
		for k in (s.get("traits", {}) as Dictionary):
			if not TRAITS.has(k):
				errors.append("classes: %s has unknown trait %s" % [id, k])
		var shirt := str(s.get("shirt", ""))
		if not GameData.has_item(shirt) or str(GameData.item(shirt).get("wear", "")) != "shirt" or not GameData.item(shirt).has("starting"):
			errors.append("classes: %s shirt %s is not a starting tunic" % [id, shirt])
		if not PlayerFace.PAINTS.has(str(s.get("paint", ""))):
			errors.append("classes: %s paint %s has no pattern" % [id, s.get("paint", "")])
