extends RefCounted
## Smoke checks for M5 PR 6, lighting (torches and fat lamps, Lights). Kept in
## their own file so parallel branches don't collide at the end of
## smoke_test.gd; run from there with `t` = the smoke test (check, authority,
## entities and its helpers).


static func run(t, site: Vector3i) -> void:
	print("-- lighting: torches and fat lamps (M5 PR 6)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the lighting tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	# The three torches, weak to strong, and the lamp, from their recipes.
	var made := {}
	for rid in ["bark_torch", "pitch_torch", "pitch_torch_fibre", "tallow_torch", "fat_lamp"]:
		var r := GameData.recipe(rid)
		made[rid] = Crafting.output_stack({"src": Quality.make_stack(str(r["input"])), "recipe": rid, "taken": {}, "surface": "stone"}, {}, "hammerstone", 50.0)
	t.check(made["bark_torch"].get("item", "") == "bark_torch" and made["pitch_torch"].get("item", "") == "pitch_torch"
		and made["pitch_torch_fibre"].get("item", "") == "pitch_torch" and made["tallow_torch"].get("item", "") == "tallow_torch"
		and made["fat_lamp"].get("item", "") == "fat_lamp", "bark, pitch and tallow torches and the fat lamp are crafted from their recipes")
	var hb := float(Lights.cfg("bark_torch")["burn_h"])
	var hp := float(Lights.cfg("pitch_torch")["burn_h"])
	var ht := float(Lights.cfg("tallow_torch")["burn_h"])
	t.check(hb >= 1.0 and hb < hp and hp < ht and ht <= 3.0, "torches burn 1 to 3 game hours, weak to strong (Block, Q15)")
	t.check(float(Lights.cfg("fat_lamp")["range_m"]) < float(Lights.cfg("bark_torch")["range_m"]), "a fat lamp lights less far than a torch")
	t.check(HeldModels.has_model("bark_torch") and HeldModels.has_model("fat_lamp") and BlockTextures.icon("tallow_torch") != null,
		"torches and the lamp have held models and icons")

	# Lighting a torch at a fire.
	var fire := Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 2.5))
	fire["stage"] = "fuel"
	fire["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var fid := ents.add(fire, true)
	a.give(1, "bark_torch", 1)
	var addr := "hotbar:0"
	if t._addr_of("bark_torch") != addr:
		a.request_move(1, t._addr_of("bark_torch"), addr)
	a.request_select(1, 0)
	var st = Inventory.get_slot(a.inventory(1), addr)
	t.check(not Lights.is_lit(a, st) and absf(Lights.hours_left(a, st) - hb) < 0.001, "a new torch is unlit with its full burn time")
	var ft := {"kind": "entity", "id": fid}
	t.check(Lights.wants(a, "bark_torch", ft), "a torch aimed at a fire belongs to Lights")
	var r := a.request_place(1, addr, ft)
	st = Inventory.get_slot(a.inventory(1), addr)
	t.check(r.get("ok", false) and Lights.is_lit(a, st) and not Lights.glow(a, st).is_empty(), "right-clicking a torch onto a burning fire lights it")
	t.check(ents.get_entity(fid)["stage"] == "fuel", "lighting a torch takes nothing from the fire")
	t.check(not Lights.held_glow(a, 1).is_empty(), "a lit torch held in the hand shines")
	# It burns down by game time; C snuffs it and keeps the rest.
	a.clock.hours += 0.25
	t.check(absf(Lights.hours_left(a, st) - (hb - 0.25)) < 0.001, "a lit torch counts down by game time")
	r = a.request_snuff(1)
	st = Inventory.get_slot(a.inventory(1), addr)
	t.check(r.get("ok", false) and not Lights.is_lit(a, st), "C snuffs the held torch")
	a.clock.hours += 1.0
	t.check(absf(Lights.hours_left(a, st) - (hb - 0.25)) < 0.001, "a snuffed torch keeps what was left")
	r = a.request_place(1, addr, ft)
	t.check(r.get("ok", false) and Lights.is_lit(a, Inventory.get_slot(a.inventory(1), addr)), "a snuffed torch relights at a fire")
	# The off-hand: a torch there lights the way while the hand works.
	r = a.request_offhand_swap(1)
	st = Inventory.get_slot(a.inventory(1), "offhand:0")
	t.check(r.get("ok", false) and Lights.is_lit(a, st) and not Lights.held_glow(a, 1).is_empty(), "a lit torch in the off-hand shines too")
	# Under water every carried light goes out.
	Lights.douse(a, 1)
	t.check(not Lights.is_lit(a, Inventory.get_slot(a.inventory(1), "offhand:0")) and Lights.hours_left(a, Inventory.get_slot(a.inventory(1), "offhand:0")) > 0.0,
		"going under water puts the torch out, keeping what was left")
	a.request_offhand_swap(1)
	addr = t._addr_of("bark_torch")
	a.request_place(1, addr, ft)
	# A lit torch lights laid tinder.
	var laid := Fires.make_fire(Vector3(site.x + 3.5, site.y + 1, site.z + 2.5))
	laid["tinder"] = Quality.make_stack("tinder_bundle")
	var lid := ents.add(laid, true)
	r = a.request_place(1, addr, {"kind": "entity", "id": lid})
	t.check(r.get("ok", false) and r.get("action", "") == "torch_light" and str(ents.get_entity(lid)["stage"]) == "tinder", "a lit torch lights laid tinder")
	# Pushed into the ground it keeps burning; E takes it back, still lit.
	r = a.request_place(1, addr, t._top_target(Vector3i(site.x + 1, site.y, site.z + 4)))
	var pid_l := int(r.get("id", -1))
	var placed := ents.get_entity(pid_l)
	t.check(r.get("ok", false) and placed.get("type", "") == "light" and bool(placed["stack"].get("lit", false))
		and not Lights.glow_of(placed["stack"]).is_empty(), "a lit torch pushed into the ground keeps burning")
	# Another torch lights from it.
	a.give(1, "tallow_torch", 1)
	var ta: String = t._addr_of("tallow_torch")
	r = a.request_place(1, ta, {"kind": "entity", "id": pid_l})
	t.check(r.get("ok", false) and Lights.is_lit(a, Inventory.get_slot(a.inventory(1), ta)), "a torch lights from one set in the ground")
	r = a.request_interact(1, {"kind": "entity", "id": pid_l})
	t.check(r.get("ok", false) and ents.get_entity(pid_l).is_empty() and Lights.is_lit(a, Inventory.get_slot(a.inventory(1), t._addr_of("bark_torch"))),
		"E takes a torch out of the ground, still lit")
	# Burning down: a torch burns away in the curing pass.
	a.clock.hours += ht + 0.1
	Lights.burn_out(a)
	t.check(a.count_item(1, "bark_torch") == 0 and a.count_item(1, "tallow_torch") == 0, "torches that have burned down are gone")

	# The fat lamp: set down, filled with fat, lit from a torch.
	a.give(1, "fat_lamp", 1)
	r = a.request_place(1, t._addr_of("fat_lamp"), t._top_target(Vector3i(site.x + 3, site.y, site.z + 4)))
	var lamp_id := int(r.get("id", -1))
	var lamp := ents.get_entity(lamp_id)
	t.check(r.get("ok", false) and lamp.get("type", "") == "light" and Lights.hours_left(a, lamp["stack"]) == 0.0, "a new fat lamp is set down empty")
	var lt := {"kind": "entity", "id": lamp_id}
	a.give(1, "pitch_torch", 1)
	var pa: String = t._addr_of("pitch_torch")
	a.request_place(1, pa, ft)
	r = a.request_place(1, pa, lt)
	t.check(not r.get("ok", false), "an empty lamp won't light")
	a.give(1, "tallow", 3)
	t.check(Lights.wants(a, "tallow", lt), "tallow aimed at a lamp fills it (not eaten)")
	var fuel_h := float(Lights.cfg("fat_lamp")["fuel_h"])
	r = a.request_place(1, t._addr_of("tallow"), lt)
	r = a.request_place(1, t._addr_of("tallow"), lt)
	t.check(r.get("ok", false) and absf(Lights.hours_left(a, lamp["stack"]) - 2.0 * fuel_h) < 0.001 and a.count_item(1, "tallow") == 1, "each piece of fat adds its hours of light")
	r = a.request_place(1, t._addr_of("tallow"), lt)
	t.check(not r.get("ok", false) and a.count_item(1, "tallow") == 1, "a full lamp takes no more fat")
	r = a.request_place(1, pa, lt)
	t.check(r.get("ok", false) and Lights.is_lit(a, ents.get_entity(lamp_id)["stack"]), "a lit torch lights the lamp")
	a.clock.hours += 2.0 * fuel_h + 0.1
	Lights.burn_out(a)
	lamp = ents.get_entity(lamp_id)
	t.check(not lamp.is_empty() and not bool(lamp["stack"].get("lit", false)), "a lamp that runs dry goes out and stays a lamp")
	ents.remove(lamp_id)

	# Clay and rubble: a plain right click places them; Shift lays them to craft.
	t._clear_inv()
	a.give(1, "limestone_rubble", 2)
	var cell_t: Dictionary = t._top_target(Vector3i(site.x + 5, site.y, site.z + 1))
	t.check(not Workpieces.wants("limestone_rubble", cell_t) and Workpieces.wants("limestone_rubble", {"lay": true}) and Workpieces.wants("stick", {}),
		"rubble with recipes is placed on a plain click and laid to craft with Shift")
	ents.remove(fid)
	ents.remove(lid)
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
