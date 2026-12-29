class_name Arsenic
extends RefCounted
## Arsenical copper, the step between plain copper and tin bronze (question
## 332, answered by Block: "soon"; docs/roadmap/arsenical-copper.md). Some
## copper veins hold a grey ore (fahlore) beside the green; melted together in
## the crucible they make copper with a little arsenic in it (question 107901,
## built as the recommended (a)). Numbers in data/metal.json "smelting"
## "arsenic".
##
## Arsenic is a property of the copper, not extra mass: the crucible keeps the
## arsenic of its copper (melted and pooled) as "as_kg", a charge piece its own
## as "as", and a casting or stock piece the share it was poured at as
## "arsenic" on the stack. So lots, moulds and the crucible's size count copper
## and tin only. Tin wins: a bath with enough tin is bronze.
##
## Under a roof the fumes of an arsenical melt make anyone near it ill
## (question 107902, built as the recommended (a)); in the open the garlic
## smell is only a warning.


static func cfg() -> Dictionary:
	return Smelting.cfg().get("arsenic", {})


static func metal() -> String:
	return str(cfg().get("metal", "arsenical_copper"))


## The arsenic a charge item brings (kg a piece); 0 when it isn't arsenic ore.
static func of_item(item_id: String) -> float:
	return float((cfg().get("charge", {}) as Dictionary).get(item_id, 0.0))


## The copper the crucible holds that the arsenic is spread through.
static func _copper_kg(cr: Dictionary) -> float:
	return float(cr.get("cu_kg", 0.0)) + float(cr.get("pool", 0.0))


## The share of arsenic in the crucible's smelted copper (0 to 1).
static func share(cr: Dictionary) -> float:
	var kg := _copper_kg(cr)
	return 0.0 if kg <= 0.0001 else float(cr.get("as_kg", 0.0)) / kg


## Whether this much arsenic makes arsenical copper of it.
static func enough(s: float) -> bool:
	return s + 0.0001 >= float(cfg().get("min", 0.01))


static func add(cr: Dictionary, kg: float) -> void:
	if kg > 0.0:
		cr["as_kg"] = float(cr.get("as_kg", 0.0)) + kg


## A pour or a taking out removed cu kg of copper: its arsenic goes with it.
## Call with the share read before the copper was taken.
static func took(cr: Dictionary, cu: float, s: float) -> void:
	if not cr.has("as_kg"):
		return
	cr["as_kg"] = maxf(0.0, float(cr["as_kg"]) - cu * s)
	if float(cr["as_kg"]) < 0.000001 or _copper_kg(cr) <= 0.001:
		cr.erase("as_kg")


## How far arsenical copper melts below copper.
static func melt_drop(cr: Dictionary) -> float:
	return float(cfg().get("melt_drop_c", 0.0)) * share(cr)


## The cast quality multiplier for this share of arsenic (q_by_arsenic points,
## straight lines between), times the little better it casts than copper.
static func quality_mult(s: float) -> float:
	var pts: Array = cfg().get("q_by_arsenic", [])
	var m := 1.0
	if not pts.is_empty():
		m = float(pts[0][1]) if s <= float(pts[0][0]) else float(pts[pts.size() - 1][1])
		for i in range(1, pts.size()):
			var a: Array = pts[i - 1]
			var b: Array = pts[i]
			if s > float(a[0]) and s <= float(b[0]):
				m = lerpf(float(a[1]), float(b[1]), (s - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001))
	return m * float(cfg().get("q_mult", 1.0))


## The share a stock piece melts back with: what it was poured at, or
## "remelt" for one with none recorded.
static func in_stock(st: Dictionary) -> float:
	if st.has("arsenic"):
		return clampf(float(st["arsenic"]), 0.0, 1.0)
	return float(cfg().get("remelt", 0.03))


## How the mix reads to the player (hidden values must be readable).
static func words(s: float) -> String:
	for m in cfg().get("mix", []):
		if s <= float(m["max"]) + 0.0001:
			return str(m["text"])
	return ""


## "about 4 parts arsenic in 100: a good hard copper".
static func mix_text(s: float) -> String:
	var n := maxi(1, roundi(s * 100.0))
	return "about %d part%s arsenic in 100: %s" % [n, "" if n == 1 else "s", words(s)]


## [copper kg, arsenic kg] the crucible will hold once its charge has melted.
static func _after(cr: Dictionary) -> Array:
	var cu := _copper_kg(cr)
	var ars := float(cr.get("as_kg", 0.0))
	for ch in cr.get("charge", []):
		cu += float(ch.get("cu", 0.0))
		ars += float(ch.get("as", 0.0))
	return [cu, ars]


## Said after loading the crucible, once grey ore is in it: what the mix will be.
static func note(cr: Dictionary) -> String:
	var will := _after(cr)
	if float(will[1]) <= 0.0 or float(will[0]) <= 0.0001:
		return ""
	var tin := float(cr.get("sn_kg", 0.0))
	for ch in cr.get("charge", []):
		tin += float(ch.get("sn", 0.0))
	if tin > 0.0 and tin / (tin + float(will[0])) >= float(Smelting.alloy().get("min_tin", 0.03)):
		return ""   # it will be bronze: the tin's own line says the mix
	var s: float = float(will[1]) / float(will[0])
	return "  With what is in it now, the melt will hold %s." % mix_text(s)


## Whether the crucible's metal or what is loaded in it gives off fumes.
static func fuming(cr: Dictionary) -> bool:
	if float(cr.get("as_kg", 0.0)) > 0.0:
		return true
	for ch in cr.get("charge", []):
		if float(ch.get("as", 0.0)) > 0.0:
			return true
	return false


## Each smelting step of the fire e: a hot arsenical crucible smells of
## garlic, and under a roof the fumes build up until everyone close by has
## breathed enough to fall ill. was_t: the crucible's heat before this step.
static func fumes(a: GameAuthority, e: Dictionary, cr: Dictionary, dt: float, was_t: float) -> Array:
	var out := []
	var f: Dictionary = cfg().get("fumes", {})
	var hot := float(f.get("from_c", 900.0))
	if not fuming(cr) or float(cr["t"]) < hot:
		cr.erase("fume_h")
		return out
	var pos: Vector3 = e["pos"]
	var b := Vector3i(floori(pos.x), floori(pos.y), floori(pos.z))
	var indoors := Shelters.roofed(a.world, b, int(f.get("roof_up", 6)))
	if was_t < hot or not bool(cr.get("smelled", false)):
		cr["smelled"] = true
		out.append(str(f.get("indoor_text" if indoors else "open_text", "")))
	if not indoors:
		cr.erase("fume_h")
		return out
	cr["fume_h"] = float(cr.get("fume_h", 0.0)) + dt
	if float(cr["fume_h"]) < float(f.get("after_h", 0.25)):
		return out
	var near := float(f.get("near_m", 4.0))
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		if not (p.get("pos") is Vector3) or (p["pos"] as Vector3).distance_to(pos) > near:
			continue
		FoodPoisoning.start(p["vitals"], str(f.get("kind", "arsenic")), 1.0)
	return out
