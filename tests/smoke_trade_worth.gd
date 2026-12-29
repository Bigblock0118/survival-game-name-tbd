extends RefCounted
## What wear and freshness do to a thing's worth in trade, and food spoiling
## in a band's stores (TradeWorth; Block, 2026-12-28).


static func run(t) -> void:
	print("-- Trade: wear, freshness and the bands' own food")
	var a: GameAuthority = t.authority
	_tools(t)
	_food(t)
	_fair(t, a)
	_stores(t, a)
	_data(t)


static func _tool(item: String, share: float) -> Dictionary:
	var st := Quality.make_stack(item, 1)
	st["dur"] = roundi(Durability.max_of(st) * share)
	return st


static func _tools(t) -> void:
	for item in ["stone_knife", "copper_axe"]:
		var whole := Settlements.unit_worth(_tool(item, 1.0))
		var half := Settlements.unit_worth(_tool(item, 0.5))
		var done := Settlements.unit_worth(_tool(item, 0.02))
		t.check(whole > half and half > done and done > 0.0, "%s: worth less the more it is worn (%.2f, %.2f, %.2f)" % [item, whole, half, done])
		var plain := Quality.make_stack(item, 1)
		plain.erase("dur")
		t.check(is_equal_approx(Settlements.unit_worth(plain), whole), "%s: unworn it is worth what it was before" % item)
	t.check(TradeWorth.wear_mult(_tool("copper_axe", 0.02)) > TradeWorth.wear_mult(_tool("stone_knife", 0.02)) * 2.0,
		"a worn out copper axe keeps the worth of its metal")
	t.check(TradeWorth.note(_tool("stone_knife", 0.3)) != "" and TradeWorth.note(_tool("stone_knife", 1.0)) == "", "the trade window says so of a worn one only")


static func _food(t) -> void:
	var last := INF
	var falls := true
	for f in [0.0, 0.5, 1.0, 1.5, 1.95]:
		var st := Quality.make_stack("meat_dried", 1)
		st["spoil"] = f
		var w := Settlements.unit_worth(st)
		falls = falls and w < last and w > 0.0
		last = w
	t.check(falls, "food is worth less the older it is, down to next to nothing")
	var old := Quality.make_stack("meat_dried", 1)
	old["spoil"] = 2.0
	Spoilage.rot(old)
	t.check(Settlements.unit_worth(old) == 0.0, "rotten food is no use to them")
	var going := Quality.make_stack("meat_dried", 1)
	going["spoil"] = 1.4
	t.check(TradeWorth.note(going).contains("spoiling"), "the trade window says when it is spoiling")
	t.check(TradeWorth.mult(Quality.make_stack("salt", 1)) == 1.0, "things that neither wear nor spoil keep their worth")


## Handing a worn tool over and taking it back never earns goodwill.
static func _fair(t, a: GameAuthority) -> void:
	var st := _tool("stone_knife", 0.4)
	var h := a.clock.hours
	var sold := float(Settlements.prices({"stores": []}, [st], [], h)["offer"])
	var back := float(Settlements.prices({"stores": [st.duplicate(true)]}, [], [st], h)["ask"])
	t.check(sold > 0.0 and back >= sold, "a worn knife costs at least what it fetched to buy back (%.2f, %.2f)" % [sold, back])


static func _stores(t, a: GameAuthority) -> void:
	var was := a.clock.hours
	var meat := Quality.make_stack("meat_raw", 4)
	var rec := {"sid": "none", "season": Settlements.season_no(was), "stores": [meat, Quality.make_stack("salt", 3)]}
	t.check(Settlements.catch_up(a, rec) and float(rec["aged_h"]) == was and Spoilage.frac(rec["stores"][0]) == 0.0, "a record from before starts ageing now")
	a.clock.hours = was + 0.4
	t.check(not Settlements.catch_up(a, rec), "nothing moves within the hour")
	var air := Survival.air_c(was + 1.0)
	var fresh := Settlements.held_h(rec, "food")
	a.clock.hours = was + 2.0
	t.check(Settlements.catch_up(a, rec) and Spoilage.frac(rec["stores"][0]) > 0.0, "two hours on their raw meat has aged (air %.0f)" % air)
	t.check(Settlements.held_h(rec, "food") < fresh, "so they hold less food and want more")
	rec["season"] = Settlements.season_no(was + 24.0 * 12.0)
	a.clock.hours = was + 24.0 * 12.0
	Settlements.catch_up(a, rec)
	var left: Array = rec["stores"]
	t.check(left.size() == 1 and str(left[0]["item"]) == "salt", "days on it has rotted and been thrown out, the salt is still there (%s)" % [left])
	rec["season"] = -1
	Settlements.catch_up(a, rec)
	t.check(float(rec["aged_h"]) == a.clock.hours, "a new season's goods start fresh")
	a.clock.hours = was


static func _data(t) -> void:
	var c: Dictionary = Settlements.data()["condition"]
	var keep = c["turning"]
	c["turning"] = 1.5
	var errors: Array[String] = []
	TradeWorth.validate(errors)
	c["turning"] = keep
	t.check(errors.size() == 1 and errors[0].contains("turning"), "a share above 1 is refused at startup (%s)" % [errors])
