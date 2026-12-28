class_name PeopleHints
extends RefCounted
## Target box lines for one of a band's people (Settlements): who they are,
## their band and how it feels about you, and E to trade.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "%s, %s" % [str(e.get("name", "")), str(e.get("role", ""))]
	var rec := Settlements.record_of_person(c.authority, e)
	if not rec.is_empty():
		b.info = "%s  ·  %s" % [str(rec.get("name", "")), Settlements.standing_words(rec, c.pid)]
	if Fighters.in_fight(e):
		b.info = "%s  ·  %s" % [str(b.info), Fighters.state_words(e)] if b.info != "" else Fighters.state_words(e)
		b.acts.append(["LMB", "Strike", true])
		return
	b.acts.append(["E", "Order or mend a copper tool, or trade" if Smithies.is_smith(e) else "Trade", true])
