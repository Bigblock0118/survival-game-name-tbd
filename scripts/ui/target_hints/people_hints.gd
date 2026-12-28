class_name PeopleHints
extends RefCounted
## Target box lines for one of a band's people (Settlements): who they are,
## their band and how it feels about you, and E to trade.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "%s, %s" % [str(e.get("name", "")), str(e.get("role", ""))]
	var rec := Settlements.record_of_person(c.authority, e)
	if not rec.is_empty():
		b.info = "%s  ·  %s" % [str(rec.get("name", "")), Settlements.standing_words(rec, c.pid)]
	if SettlementRaids.is_raider(e):
		b.info = "%s  ·  Raider" % str(rec.get("name", "Band"))
	elif SettlementRaids.is_fleeing(e):
		b.info = "%s  ·  Fleeing" % str(rec.get("name", "Band"))
	elif SettlementRaids.is_hostile(e):
		b.info = "%s  ·  Fighting" % str(rec.get("name", "Band"))
	else:
		b.acts.append(["E", "Order or mend a copper tool, or trade" if Smithies.is_smith(e) else "Trade", true])
