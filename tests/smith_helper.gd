extends RefCounted
## For tests: shape hot metal on the anvil the way a player who follows the
## gold outline does (Smithing): the next plain move toward the goal, turned
## with R as it needs, the hammer or chisel in hand. The metal is brought back
## to a good heat whenever it dulls, as a trip to the coals would.
## Not a smoke step (no smoke_ prefix): load it from a test.


## Shape workpiece `wid` to its goal. Returns the last strike's result
## ("shaped" when done), with "blows" and "heats" counted.
static func shape(t, a: GameAuthority, wid: int, hammer := "copper_hammer", most := 200) -> Dictionary:
	var r := {}
	var blows := 0
	var heats := 0
	var lent := Smithing.tongs(a, 1) == ""   # hot metal is turned with tongs
	if lent:
		a.give(1, "tongs", 1)
	for i in most:
		var e := a.entities.get_entity(wid)
		if e.is_empty() or not Smithing.handles(e):
			break
		if Smithing.now_c(a, e) < Smithing.work_c(e) + 60.0:
			Smithing.set_heat(a, e, 1150.0 if Smithing.is_iron(e) else 750.0)
			heats += 1
		var mv := Smithing.next_move(e)
		if mv.is_empty():
			r = {"ok": false, "reason": "no plain move from %s" % str(e.get("shape", []))}
			break
		if int(e.get("post", 0)) != int(mv["post"]):
			r = a.request_craft_orient(1, wid, "turn_fit")
			if not r.get("ok", false):
				break
			continue
		t._hold_last(hammer if str(mv["tool"]) == SmithShape.HAMMER else "copper_chisel")
		t.tick(5000)
		r = a.request_craft_strike(1, wid, int(mv["cell"]))
		blows += 1
		if not r.get("ok", false) or r.get("shaped", false):
			break
	if lent:
		a.take(1, "tongs", 1)
	r["blows"] = blows
	r["heats"] = heats
	return r
