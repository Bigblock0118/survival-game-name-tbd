extends RefCounted
## Smoke checks for the updraft kiln (asked for by Block, 2026-12-22; Kiln):
## built brick by brick on a cold fire pit and sealed with fireclay, it
## fires pots hotter with fewer cracks than a pit, burns limestone into
## quicklime only in a hot fire, gives its firing back once cool, and comes
## down again into its bricks. Own file; run from smoke_test.gd with `t` =
## the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Updraft kiln (Block, 2026-12-22)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the kiln")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.8))
	var fid := _fire(t, site)
	_build(t, a, fid)
	_fire_pots(t, a, fid)
	_burn_lime(t, a, fid)
	_light(t, a, fid)
	_take_down(t, a, fid)
	_look(t)
	if not a.entities.get_entity(fid).is_empty():
		a.entities.remove(fid)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _fire(t, site: Vector3i) -> int:
	var base := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	var e := Fires.make_fire(base)
	return t.entities.add(e)


static func _click(t, a: GameAuthority, item: String, fid: int) -> Dictionary:
	t._select(item)
	return a.request_place(1, "", {"kind": "entity", "id": fid})


static func _build(t, a: GameAuthority, fid: int) -> void:
	var c := Kiln.cfg()
	var e := a.entities.get_entity(fid)
	t.check(Kiln.wants("fireclay_brick", e) and not Kiln.wants("unfired_pot", e) and not Kiln.wants("fireclay", e),
		"a cold pit takes fireclay bricks for a kiln, nothing else yet")
	e["stage"] = "embers"
	a.give(1, "fireclay_brick", int(c["bricks"]))
	var r := _click(t, a, "fireclay_brick", fid)
	t.check(not r.get("ok", false) and not Kiln.built(e), "no kiln goes up round a hot pit")
	e["stage"] = "out"
	var n := 0
	for i in int(c["bricks"]):
		r = _click(t, a, "fireclay_brick", fid)
		if r.get("ok", false):
			n += 1
	t.check(n == int(c["bricks"]) and Kiln.walls_done(e) and Kiln.stage(e) == 4 and a.count_item(1, "fireclay_brick") == 0,
		"%d bricks raise the firebox, floor, chamber and dome (%d laid, stage %d)" % [int(c["bricks"]), n, Kiln.stage(e)])
	t.check(EntityManager.aabb_of(e).size.y > 1.2, "the kiln's box stands over a metre tall")
	a.give(1, "unfired_pot", 1)
	r = _click(t, a, "unfired_pot", fid)
	t.check(not r.get("ok", false) or r.get("action", "") != "set_kiln", "an unsealed kiln can't be loaded")
	t._clear_inv()
	a.give(1, "fireclay", int(c["seal"]))
	for i in int(c["seal"]):
		_click(t, a, "fireclay", fid)
	t.check(Kiln.complete(e) and a.count_item(1, "fireclay") == 0, "fireclay daubed into the joints seals it, ready to fire")
	t.check(Kiln.describe(e).contains("empty"), "inspecting it says the chamber is empty")


static func _dry_pot() -> Dictionary:
	var st := Quality.make_stack("unfired_pot")
	st["dry"] = 1.0
	st["temper_grog"] = true
	return st


static func _fire_pots(t, a: GameAuthority, fid: int) -> void:
	var c := Kiln.cfg()
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	for i in 3:
		a.give_stack(1, _dry_pot())
	var loaded := 0
	for i in 3:
		if _click(t, a, "unfired_pot", fid).get("action", "") == "set_kiln":
			loaded += 1
	t.check(loaded == 3 and Kiln.chamber(e).size() == 3, "three dry pots go in the chamber")
	# The kiln's chamber fires hotter, and cracks fewer, than a pit on the same wood.
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"]) * 0.5   # damp wood: a pit fires soft
	t.check(Pottery.firing_kind(Pottery.heat_level(e)) == "soft" and Pottery.firing_kind(Kiln.level(e)) != "soft",
		"damp wood that fires a pit soft still fires the kiln properly")
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var p0: Dictionary = Kiln.chamber(e)[0]
	p0["dry_at"] = 1.0
	t.check(Kiln.crack_chance(p0) < Pottery.crack_chance(p0) * 0.5, "pots crack far less in the kiln (%.3f vs %.3f in a pit)" % [Kiln.crack_chance(p0), Pottery.crack_chance(p0)])
	t.check(Kiln.burn_mult(e) > 1.0, "the kiln's draught burns its fuel faster")
	# Fire it.
	e["stage"] = "fuel"
	var h := 0.0
	while h < float(c["fire_hours"]) + 0.5:
		Kiln.step(e, 0.25)
		h += 0.25
	var fired := 0
	for p in Kiln.chamber(e):
		if str(p.get("fired", "")) != "":
			fired += 1
	t.check(fired == 3, "after %s of fire the pots have had their firing" % Fires.game_time(float(c["fire_hours"])))
	t.check(_click(t, a, "unfired_pot", fid).get("action", "") != "set_kiln", "nothing goes in a burning kiln")
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(not r.get("ok", false) and Kiln.chamber(e).size() == 3, "a burning kiln won't give its pots up")
	e["stage"] = "out"
	Kiln.step(e, 0.5)
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(not r.get("ok", false), "a kiln still cooling keeps them in")
	Kiln.step(e, float(c["cool_hours"]))
	var got := 0
	for i in 3:
		r = a.request_interact(1, {"kind": "entity", "id": fid})
		if r.get("action", "") == "take_kiln":
			got += 1
	var pots := a.count_item(1, "clay_pot") + a.count_item(1, "potsherd")
	t.check(got == 3 and Kiln.chamber(e).is_empty() and pots >= 3, "once cool, E takes the fired pots out (%d, %d)" % [got, pots])
	var hard := false
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "clay_pot" and bool(pair[1].get("fire_hard", false)):
			hard = true
	t.check(hard or a.count_item(1, "clay_pot") == 0, "the kiln fires pots hard on ordinary seasoned wood")
	t.check(int(Kiln.of(e).get("fired_n", 0)) >= 1, "the kiln counts its firings (it shows soot)")


static func _burn_lime(t, a: GameAuthority, fid: int) -> void:
	var c := Kiln.cfg()
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	a.give(1, "limestone_rubble", 4)
	for i in 4:
		_click(t, a, "limestone_rubble", fid)
	t.check(Kiln.chamber(e).size() == 4 and bool(Kiln.chamber(e)[0].get("lime", false)), "limestone stacks in the chamber")
	# Too cool: green wood never burns lime.
	e["stage"] = "fuel"
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"]) * 0.4
	Kiln.step(e, float(c["lime_hours"]) + 1.0)
	t.check(str(Kiln.chamber(e)[0].get("fired", "")) == "" and Kiln.describe(e).contains("too cool"), "a cool fire doesn't burn limestone, and says so")
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"]) * 1.0
	var h := 0.0
	while h < float(c["lime_hours"]) + 0.5:
		Kiln.step(e, 0.5)
		h += 0.5
	t.check(str(Kiln.chamber(e)[0].get("fired", "")) == "lime", "a good fire burns it to quicklime in %s" % Fires.game_time(float(c["lime_hours"])))
	e["stage"] = "out"
	Kiln.step(e, float(c["cool_hours"]) + 0.1)
	for i in 4:
		a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(a.count_item(1, "quicklime") == 4 and Kiln.chamber(e).is_empty(), "4 limestone give 4 quicklime (%d)" % a.count_item(1, "quicklime"))
	t.check(GameData.item("quicklime").get("weight", 1.0) < GameData.item("limestone_rubble").get("weight", 0.0) * 0.7,
		"quicklime weighs far less than the limestone it came from")


## Lighting the firebox the way a player does (Block couldn't light one,
## 2026-12-24, question 4310): the target box says to lay tinder first, tinder
## and sticks right-clicked on, a fire drill held on it; then rain falling on a
## sealed kiln doesn't put its fire out, as it does an open fire's.
static func _light(t, a: GameAuthority, fid: int) -> void:
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	var box := HintBox.new()
	FireHints.fill(_ctx(t, "fire_drill"), e, box)
	var said := ""
	for act in box.acts:
		if str(act[0]) == "Hold LMB":
			said = str(act[1])
	t.check(said.contains("tinder in the firebox"), "holding a drill at a cold kiln, the box says to lay tinder in the firebox first (%s)" % said)
	for item in ["tinder_bundle", "stick", "stick", "stick", "firewood"]:
		a.give(1, item, 1)
		_click(t, a, item, fid)
	t.check(str(e["stage"]) == "laid" and (e["lay"] as Array).size() == 4, "tinder, sticks and wood go into the firebox (%s, %d)" % [e["stage"], (e["lay"] as Array).size()])
	var r := {}
	for i in 80:
		r = t._swing("fire_drill", {"kind": "entity", "id": fid})
		if r.get("lit", false) or not r.get("ok", false):
			break
	t.check(r.get("lit", false) and str(e["stage"]) in Fires.BURNING, "a fire drill held on the kiln lights its firebox (%s)" % r.get("reason", e["stage"]))
	var saved_h: float = a.clock.hours
	Climate.set_fixed(false)
	Climate.set_weather_override("rain")
	var open_f := Fires.make_fire((e["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0))
	open_f["stage"] = "kindling"
	t.check(Weather.falls_on_fire(a, open_f) and not Weather.falls_on_fire(a, e), "rain falls on an open fire but not into a sealed kiln")
	for i in 4:
		Weather.rain_on_fire(a, e, 0.25)
		Weather.rain_on_fire(a, open_f, 0.25)
	t.check(str(e["stage"]) in Fires.BURNING and str(open_f["stage"]) == "out",
		"an hour of rain puts out an open fire but not the kiln's (%s, %s)" % [e["stage"], open_f["stage"]])
	Climate.set_weather_override("")
	Climate.set_fixed(true)
	a.clock.hours = saved_h
	for k in ["lay", "cook"]:
		e[k] = []
	e["tinder"] = {}
	e["stage"] = "out"
	e["stage_h"] = 0.0
	e["burn_h"] = 0.0
	e["heat_v"] = 0.0


static func _ctx(t, tool: String) -> HintCtx:
	var c := HintCtx.new()
	c.authority = t.authority
	c.entities = t.authority.entities
	c.world = t.authority.world
	c.clock = t.authority.clock
	c.pid = 1
	c.tool = tool
	c.tool_q = 50.0
	return c


static func _take_down(t, a: GameAuthority, fid: int) -> void:
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	t.check(TakeUp.holds(e) and TakeUp.label(e).contains("kiln"), "hold E offers to take the kiln down")
	var r: Dictionary = a.request_take_up(1, {"kind": "entity", "id": fid})
	t.check(r.get("ok", false) and not Kiln.built(a.entities.get_entity(fid)) and a.count_item(1, "fireclay_brick") == int(Kiln.cfg()["bricks"]),
		"taking it down gives every brick back (%d)" % a.count_item(1, "fireclay_brick"))


static func _look(t) -> void:
	var e := Fires.make_fire(Vector3.ZERO)
	e["kiln"] = {"bricks": 1, "seal": 0, "chamber": [], "fired_n": 0}
	var m1 = KilnModels.node(e)
	e["kiln"]["bricks"] = int(Kiln.cfg()["bricks"])
	e["kiln"]["seal"] = int(Kiln.cfg()["seal"])
	var m4 = KilnModels.node(e)
	t.check(m1 != null and m4 != null and m4.mesh.get_aabb().size.y > m1.mesh.get_aabb().size.y + 0.8,
		"the kiln's model rises with the bricks (%.2f m to %.2f m)" % [m1.mesh.get_aabb().size.y if m1 != null else 0.0, m4.mesh.get_aabb().size.y if m4 != null else 0.0])
	var m4b = KilnModels.node(e)
	t.check(m4b != null and m4b.mesh == m4.mesh, "kilns share one mesh per look")
	for m in [m1, m4, m4b]:
		if m != null:
			m.free()
