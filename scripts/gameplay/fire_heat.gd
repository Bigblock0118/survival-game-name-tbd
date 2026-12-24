class_name FireHeat
## A fire's own heat in degrees, readable two ways (Block, question 3535:
## both): its colour and shimmer in the world (FireMeshes, fire_flame and
## heat_shimmer shaders) and a number in the target box, through Units.
## Numbers in data/fire.json "fire_heat".
##
## Kindling, fuel and embers read the heat a crucible moves toward in that
## fire (Smelting.target_c: wood, charcoal share, a lined pit, the bellows),
## so the fire's number and the metal's never disagree. Tinder and banked
## embers have their own numbers.
##
## The host keeps the heat on the fire as `heat_c`, rounded to round_c
## (step_all, through `note`): the views and co-op clients read that, and
## the fire is redrawn and sent only when it changes. A fire that isn't lit
## has no `heat_c`.


static func cfg() -> Dictionary:
	return Fires.cfg()["fire_heat"]


## Whether this fire has a heat of its own (lit: tinder to embers).
static func hot(e: Dictionary) -> bool:
	return str(e.get("stage", "")) in Fires.LIT and not FireSpread.is_wild(e)


## Degrees C of the fire now, or the air's (Smelting ambient_c) when it
## isn't lit. `a` may be null (no bellows then).
static func temp_c(a: GameAuthority, e: Dictionary) -> float:
	var amb := float(Smelting.cfg()["ambient_c"])
	if not hot(e):
		return amb
	var c := cfg()
	match str(e["stage"]):
		"tinder":
			return float(c["tinder_c"])
		"embers":
			if Fires.banked(e):
				return float(c["banked_c"])
	return Smelting.target_c(a, e)


## The heat rounded as it is shown and kept (round_c).
static func rounded(t: float) -> float:
	var r := maxf(1.0, float(cfg()["round_c"]))
	return roundf(t / r) * r


## The heat kept on the fire (heat_c); a fire lit since its last step reads
## it from its stage (no bellows).
static func shown_c(e: Dictionary) -> float:
	return float(e["heat_c"]) if e.has("heat_c") else rounded(temp_c(null, e))


## Keeps `heat_c` on the fire up to date; true when what it shows changed
## (so the fire is redrawn and sent). A fire that isn't lit drops it.
static func note(a: GameAuthority, e: Dictionary) -> bool:
	if not hot(e):
		if e.has("heat_c"):
			e.erase("heat_c")
			return true
		return false
	var t := rounded(temp_c(a, e))
	# What the views showed before: heat_c, or the stage's heat for a fire
	# that has none yet (shown_c); a first note that matches it changes nothing.
	var same := is_equal_approx(shown_c(e), t)
	e["heat_c"] = t
	return not same


## The colour words for a heat, as the crucible's (metal.json glow).
static func colour_words(t: float) -> String:
	return Smelting.glow(t)


## "about 900 °C, glowing bright orange": the number and the colour.
static func words(t: float) -> String:
	return "about %s, %s" % [Units.temp(rounded(t), 0), colour_words(t)]


## The target box line for a lit fire, or "".
static func describe(e: Dictionary) -> String:
	if not hot(e):
		return ""
	var what := "Embers" if str(e["stage"]) == "embers" else "Flames"
	if Fires.banked(e):
		what = "Under the ash"
	return "%s: %s." % [what, words(shown_c(e))]


## 0 at look_c.cool_c and below, 1 at hot_c and above, on a curve that puts
## wood_c (an ordinary wood fire, drawn as before) at 0.5. The flame shader
## takes this as its `heat`.
static func look(t: float) -> float:
	var lc: Dictionary = cfg()["look_c"]
	var cool := float(lc["cool_c"])
	var wood := float(lc["wood_c"])
	var hi := float(lc["hot_c"])
	if t <= wood:
		return 0.5 * clampf((t - cool) / maxf(1.0, wood - cool), 0.0, 1.0)
	return 0.5 + 0.5 * clampf((t - wood) / maxf(1.0, hi - wood), 0.0, 1.0)


## How strong the heat shimmer over a fire this hot is, 0-1.
static func shimmer(t: float) -> float:
	var s: Dictionary = cfg()["shimmer"]
	var lo := float(s["min_c"])
	if t < lo:
		return 0.0
	return clampf((t - lo) / maxf(1.0, float(s["full_c"]) - lo), 0.15, 1.0)


## The colour of a fire's light at this heat: deep orange-red from embers,
## the old firelight from a wood fire, paler and whiter from a hot one.
static func light_colour(t: float) -> Color:
	var k := look(t)
	var wood := Color(1.0, 0.62, 0.3)
	if k <= 0.5:
		return Color(1.0, 0.38, 0.14).lerp(wood, k * 2.0)
	return wood.lerp(Color(1.0, 0.86, 0.66), (k - 0.5) * 2.0)
