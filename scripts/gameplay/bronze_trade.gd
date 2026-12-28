class_name BronzeTrade
extends RefCounted
## Bronze as the trade good that makes villages grow (Block, 2026-12-28;
## docs/roadmap/tin-expedition.md, docs/design/settlements.md). Things cast in
## bronze share their item ids with the copper ones, so what a thing is worth
## to a band goes by what it is made of too: data/trade.json "materials".
## The bronze players bring a band adds up on its record (`bronze_h`, hours of
## work). A band fed through the winter stops growing at growth.max_people on
## food alone; with bronze in hand it goes on, one person for each `person_h`
## hours of it, and past max_people it is a village, with more shelters
## (SettlementGrowth.on_season_advance asks `cap` and `spend`).
## Numbers in data/trade.json "materials" and "growth" "bronze". Host only.


static func cfg() -> Dictionary:
	return SettlementGrowth.cfg().get("bronze", {})


## What the people make of a stack's material: {"kind", "mult"}, or {} where
## it counts as its item does.
static func material(st: Dictionary) -> Dictionary:
	return Settlements.cfg("materials").get(ItemDefs.stone_of(st), {})


static func validate(errors: Array[String]) -> void:
	var kinds: Dictionary = Settlements.cfg("needs").get("kinds", {})
	var mats := Settlements.cfg("materials")
	for m in mats:
		var d: Dictionary = mats[m]
		if GameData.material(str(m)).is_empty() or not kinds.has(str(d.get("kind", ""))) or float(d.get("mult", 0.0)) <= 0.0:
			errors.append("trade.json materials: '%s' needs a known material, a kind from needs.kinds and a mult above 0" % m)
	var c := cfg()
	if not c.is_empty() and (float(c.get("person_h", 0.0)) <= 0.0 or int(c.get("max_people", 0)) <= int(SettlementGrowth.cfg().get("max_people", 0)) or not kinds.has(str(c.get("kind", "")))):
		errors.append("trade.json growth bronze: needs a kind, person_h above 0 and max_people above growth's own")


## Hours of bronze work in `stacks`.
static func hours_in(stacks: Array) -> float:
	var kind := str(cfg().get("kind", "bronze"))
	var h := 0.0
	for st in stacks:
		if Settlements.kind_of_stack(st) == kind:
			h += Settlements.unit_worth(st) * int(st["count"])
	return h


## A trade with band `rec`: the bronze it gained adds to what it holds toward
## growing, and bronze bought back comes off again.
static func record(rec: Dictionary, give: Array, take: Array) -> void:
	var d := hours_in(give) - hours_in(take)
	if d != 0.0:
		rec["bronze_h"] = maxf(0.0, float(rec.get("bronze_h", 0.0)) + d)


static func _next_h() -> float:
	return float(cfg().get("person_h", 30.0))


## Whether band `rec`, `n` strong, can grow past `max_people` on the bronze it has.
static func can_grow(rec: Dictionary, n: int) -> bool:
	return not cfg().is_empty() and n < int(cfg().get("max_people", 0)) and float(rec.get("bronze_h", 0.0)) >= _next_h()


## Use up one new person's worth of bronze.
static func spend(rec: Dictionary) -> void:
	rec["bronze_h"] = maxf(0.0, float(rec.get("bronze_h", 0.0)) - _next_h())


static func is_village(rec: Dictionary) -> bool:
	return (rec.get("people", []) as Array).size() > int(SettlementGrowth.cfg().get("max_people", 8))


## Extra shelters a band may raise: more once it is a village.
static func max_shelters(rec: Dictionary) -> int:
	var c := SettlementGrowth.cfg()
	return int(cfg().get("max_extra_shelters", 0)) if is_village(rec) else int(c.get("max_extra_shelters", 2))


## What a band's people say when food alone won't make them more: at
## max_people, or a village with room left, and short of the bronze for the
## next person ("" otherwise).
static func wish(rec: Dictionary) -> String:
	var n := (rec.get("people", []) as Array).size()
	var c := cfg()
	if c.is_empty() or n < int(SettlementGrowth.cfg().get("max_people", 8)) or n >= int(c.get("max_people", 0)):
		return ""
	return str(c.get("thanks" if can_grow(rec, n) else "wish", ""))
