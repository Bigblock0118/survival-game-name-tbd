extends RefCounted
## Smoke checks for the held hands at farm and herd work (FarmHands, MilkViews,
## the co-op side of request_farm_work) and for what the automatic review of
## pull request 1341 found: marks that were never drawn, a squeeze left open, seed
## that was eaten while it was sown. Found by tests/step_finder.gd.

const Farm := preload("res://tests/smoke_farm_work.gd")


static func run(t) -> void:
	print("-- Held hands at farm and herd work")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(300, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the hands")
	if site == Vector3i(-1, -1, -1):
		return
	var pd: Dictionary = a.players[1]
	var was := {"pos": pd["pos"], "h": a.clock.hours, "frozen": a.survival_frozen, "wild": a.wildlife, "vitals": pd["vitals"], "skill": (pd.get("skills", {}) as Dictionary).duplicate(), "blocks": Farm._level(a, site)}
	a.survival_frozen = true
	a.wildlife = false
	pd["skills"] = {}
	t._clear_inv()
	t._put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var p := Player.new()
	p.setup(a, t.world, t.entities)
	t.get_root().add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	p.input_enabled = true
	p.position = pd["pos"]
	_marks(t, a, p, site)
	_seed_or_food(t, a, p, site)
	_squeeze_ends(t, a, p, site)
	_refused(t, a, p)
	p.free()
	_seen_by_others(t, a, site)
	_wire(t, a)
	_sheaf(t, a, site)
	_crops_back(t, a, site)
	for e: Dictionary in a.entities.within_xz(Vector3(site) + Vector3(0.5, 1, 0.5), Farm.R + 2.0, ["plant", "item", "animal"]):
		a.entities.remove(int(e["id"]))
	for b: Vector3i in was["blocks"]:
		a.world.set_block(b.x, b.y, b.z, was["blocks"][b])
	pd["skills"] = was["skill"]
	pd["vitals"] = was["vitals"]
	pd.erase(HandMilking.KEY)
	a.clock.hours = was["h"]
	a.survival_frozen = was["frozen"]
	a.wildlife = was["wild"]
	t._clear_inv()
	a.update_player_position(1, was["pos"])


static func _plot(a: GameAuthority, b: Vector3i, k := 0) -> Dictionary:
	a.world.set_block(b.x, b.y, b.z, Farming.tilled_id())
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i.UP, "distance": 1.5,
		"position": SeedCast.spot(b, k), FarmHands.PATCH: k}


static func _sheep(a: GameAuthority, s: Vector3i) -> Dictionary:
	for i in 24:   # to a day of the moult
		if Husbandry.wool_cfg("sheep")["seasons"].has(Calendar.season(a.clock.hours)):
			break
		a.clock.hours += 24.0 * 7.0
	var e := Farm._kept(a, "sheep", Vector3(s.x + 1.5, s.y + 1, s.z + 0.5))
	e["wool_h"] = a.clock.hours - 24.0 * 80.0
	return e


static func _marks(t, a: GameAuthority, p: Player, s: Vector3i) -> void:
	var hours := a.clock.hours
	a.give(1, "einkorn_grain", 6)
	t._select("einkorn_grain")
	p.target = _plot(a, s)
	p._draw_highlight()
	t.check(_marked(p) == 4, "with seed in hand the four patches of a plot are marked (%d)" % _marked(p))
	Farm._cast(a, s, 0)
	p._draw_highlight()
	t.check(_marked(p) == 3, "a patch that has its seed loses its mark (%d)" % _marked(p))
	for k in [1, 2, 3]:
		Farm._cast(a, s, k)
	p._draw_highlight()
	t.check(_marked(p) == 0, "a sown plot has only its outline (%d)" % _marked(p))
	a.entities.remove(int(SeedCast.crop_at(a, s)["id"]))
	t._clear_inv()
	var e := _sheep(a, s)
	p.target = {"kind": "entity", "id": int(e["id"]), "distance": 1.4, "position": e["pos"], "normal": Vector3i.UP, FarmHands.TUFT: 1, "bare": false}
	p._draw_highlight()
	var all := _marked(p)
	e[WoolPluck.KEY] = WoolPluck.open(e).filter(func(k: int) -> bool: return (p.eye_position() - WoolTufts.place(e) * WoolTufts.spot(k)).dot(WoolTufts.place(e).basis * WoolTufts.out(k)) > 0.0).slice(0, 2)
	p._draw_highlight()
	t.check(all >= 6 and _marked(p) == all - 2, "the loose tufts on this side of a sheep are marked, and a plucked one no more (%d, then %d)" % [all, _marked(p)])
	p.target = {}
	a.entities.remove(int(e["id"]))
	a.clock.hours = hours


## How many squares the highlight draws: 2 layers of 4 strips of 12 corners each.
static func _marked(p: Player) -> int:
	var n := 0
	for i in p._hl_mesh.get_surface_count():
		var d: Dictionary = RenderingServer.mesh_get_surface(p._hl_mesh.get_rid(), i)
		if int(d["primitive"]) == RenderingServer.PRIMITIVE_TRIANGLES:
			n += int(d["vertex_count"])
	return n / 96


## A leek or a pea is food and seed: over a plot it is cast, elsewhere eaten.
static func _seed_or_food(t, a: GameAuthority, p: Player, s: Vector3i) -> void:
	var item := ""
	for id: String in GameData.items():
		if Farming.sows(id) != "" and Survival.is_food(id):
			item = id
			break
	t.check(item != "", "some food can be sown (%s)" % item)
	if item == "":
		return
	a.players[1]["vitals"] = Survival.new_vitals()
	a.players[1]["vitals"]["stomach"] = 0.0
	a.players[1]["vitals"]["kcal"] = 1000.0
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack(item, 8)
	p.target = _plot(a, s)
	p._place()
	p.eat_hold.advance(p, true, 0.1)
	t.check(not p.eat_hold._on, "right click with %s over a bare plot sows and does not eat it" % item)
	for k in 4:
		Farm._cast(a, s, k)
	var n := Inventory.count_item(inv, item)
	p._place()
	for i in 12:
		p.eat_hold.advance(p, true, 0.05)
	t.check(Inventory.count_item(inv, item) == n - 1 or n == 0, "over a plot that is sown it can be eaten as anywhere else")
	p.eat_hold = EatHold.new()
	a.entities.remove(int(SeedCast.crop_at(a, s)["id"]))
	p.target = {}
	t._clear_inv()


static func _goat(t, a: GameAuthority, s: Vector3i) -> Dictionary:
	var goat := Farm._kept(a, "goat", Vector3(s.x + 1.5, s.y + 1, s.z + 0.5))
	goat["birth_h"] = a.clock.hours - 48.0
	goat["milk_l"] = 1.0
	a.give(1, "bark_container", 1)
	t._select("bark_container")
	return goat


## A squeeze never stays closed: a panel, a load or a rejoin opens the hand.
static func _squeeze_ends(t, a: GameAuthority, p: Player, s: Vector3i) -> void:
	var goat := _goat(t, a, s)
	var at := {"kind": "entity", "id": int(goat["id"])}
	var pd: Dictionary = a.players[1]
	a.request_farm_work(1, "squeeze", at)
	p.farm.squeezed = 0.3
	p.input_enabled = false
	p.farm.step(p, Inventory.held(a.inventory(1)), 0.02)
	p.input_enabled = true
	t.check(p.farm.squeezed < 0.0 and not (pd[HandMilking.KEY] as Dictionary).has("at") and float(goat["milk_l"]) == 1.0 and HerdCalm.fret(a, goat) == 0.0,
		"a panel opened in the middle of a squeeze takes the hand off, with no harm done")
	a.request_farm_work(1, "squeeze", at)
	LoadReset.restart_clocks(pd)
	t.check(not pd.has(HandMilking.KEY), "a squeeze isn't still going after a load or a rejoin")
	p.farm.squeezed = 0.3
	p.forget()
	t.check(p.farm.squeezed < 0.0, "nor in the player's own hand")
	a.entities.remove(int(goat["id"]))
	t._clear_inv()


## A joined player hears "pending" first; the host's refusal ends the hold.
static func _refused(t, a: GameAuthority, p: Player) -> void:
	var f := p.farm
	f.answered(p, "sow", {"ok": false, "reason": "rate"})
	t.check(not f._shut, "asked too soon, the hold goes on")
	f.answered(p, "sow", {"ok": false, "reason": "You need 2 grains."})
	t.check(f._shut, "refused for good by the host, sowing stops until right click is let go")
	f._shut = false
	f.squeezed = 0.2
	f.answered(p, "squeeze", {"ok": false, "reason": "The goat is restless."})
	t.check(f._shut and f.squeezed < 0.0, "and a refused squeeze opens the hand")
	p._cooldown = 0.0
	f.answered(p, "pluck", {"ok": false, "reason": "No room."})
	t.check(p._cooldown >= FarmHands.REFUSED_S, "a refused pluck waits before it asks again")
	p._cooldown = 0.0
	p.farm = FarmHands.new()


static func _seen_by_others(t, a: GameAuthority, s: Vector3i) -> void:
	var goat := _goat(t, a, s)
	var id := int(goat["id"])
	var me := Player.new()
	me.player_id = 1
	var views := MilkViews.new()
	views.setup(a, me)
	a.add_player(2, a.players[1]["pos"])
	a.inventory(2)["hotbar"][0] = Quality.make_stack("bark_container", 1)
	a.inventory(2)["sel"] = 0
	t.check(a.request_farm_work(2, "squeeze", {"kind": "entity", "id": id}).get("ok", false), "another player closes a hand on the goat")
	views.look(goat["pos"])
	t.check(views.milker(id) == 2 and views.get_child_count() == 1, "their vessel stands under it from the first squeeze")
	me.player_id = 2   # a joined player learns their id later
	a.request_farm_work(1, "squeeze", {"kind": "entity", "id": id})
	t.check(views.milker(id) == 2, "a joined player's own squeeze is the one they see")
	views.free()
	me.free()
	# On their body: the milking motion, and no reach when the hand opens.
	var remote := RemotePlayers.new()
	t.get_root().add_child(remote)
	var inv := Inventory.create()
	var pd := {"pos": Vector3.ZERO, "name": "Test"}
	var st := remote._refresh_body({}, 2, pd, inv, "male", PlayerLook.of(pd), "a")
	remote.act(2, "request_farm_work", {"ok": true, "action": "squeeze"})
	var on := str(st.get("motion", ""))
	st["motion_t"] = 0.4
	for r: Dictionary in [{"ok": true, "action": "milk"}, {"ok": true, "action": "squeeze_off"}, {"ok": false, "reason": ""}]:
		remote.act(2, "request_farm_work", r)
	t.check(on == "milk" and str(st["motion"]) == "milk" and is_equal_approx(float(st["motion_t"]), 0.4), "letting go carries their squeeze on: it doesn't start a new motion")
	remote.act(2, "request_farm_work", {"ok": true, "action": "pluck"})
	t.check(str(st["motion"]) == "pluck", "other work still shows")
	remote.free()
	a.players.erase(2)
	a.players[1].erase(HandMilking.KEY)
	a.entities.remove(id)
	t._clear_inv()


static func _wire(t, a: GameAuthority) -> void:
	var at: Vector3 = a.players[1]["pos"]
	var mc := Vector3i((at * 2.0).floor())
	var good := {"kind": "voxel", "micro": mc, "normal": Vector3i.UP, "position": at, "patch": 1}
	var far := good.merged({"micro": mc + Vector3i(4000, 0, 0)}, true)
	t.check(ReplicaAuthority.args_ok("request_farm_work", ["sow", good]) and RequestCheck.near("request_farm_work", ["sow", good], at), "a joined player's cast gets through")
	t.check(not RequestCheck.near("request_farm_work", ["sow", far], at), "one at a plot far away is refused before the land there is read")
	t.check(not ReplicaAuthority.args_ok("request_farm_work", ["sow", {"kind": "voxel"}]) and not ReplicaAuthority.args_ok("request_farm_work", ["pluck", {"kind": "entity"}])
		and not ReplicaAuthority.args_ok("request_farm_work", ["sow", good.merged({"patch": "x"}, true)]), "and so is one that names no place or no animal")
	t.check(ReplicaAuthority.args_ok("request_farm_work", ["pluck", {"kind": "entity", "id": 5, "spot": 2, "over": true, "position": at, "normal": Vector3i.UP}])
		and ReplicaAuthority.args_ok("request_farm_work", ["stop", {}]) and ReplicaAuthority.args_ok("request_farm_work", ["let_go", {"kind": "entity", "id": 5, "tuft": 1, "bare": false}]), "a pluck and a broken off squeeze get through")


static func _sheaf(t, a: GameAuthority, s: Vector3i) -> void:
	# The same weather gives the same sheaf, watched or not.
	var fixed: bool = Climate.is_fixed()
	var weather := Climate.weather_override()
	var hours := a.clock.hours
	Climate.set_fixed(false)
	Climate.set_weather_override("")
	var at := Vector3(s.x + 0.5, s.y + 1, s.z - 1.5)
	var off := 0.0
	var wet := 0
	for day in 24:
		var h0 := hours + day * 30.0
		var there := {"type": "item", "item": "einkorn_sheaf", "pos": at}
		var away := there.duplicate()
		for i in 30:
			a.clock.hours = h0 + i + 1.0
			if Sheaves.step(a, there, 1.0):
				break
		a.clock.hours = h0 + 30.0
		wet += 1 if Weather.wet_share(a.world, at, h0, h0 + 30.0) > 0.05 else 0
		Sheaves.step(a, away, 30.0)
		off = maxf(off, absf(float(there.get("cure", 48.0)) - float(away.get("cure", 48.0))))
	a.clock.hours = hours
	Climate.set_weather_override(weather)
	Climate.set_fixed(fixed)
	t.check(wet > 0 and off < 0.01, "a sheaf dries the same whether you stay or come back later (%d wet spells, at most %.2f hours apart)" % [wet, off])
	var id := a._spawn_item(Quality.make_stack("einkorn_sheaf", 1), at)
	a.entities.get_entity(id)["cure"] = 24.0
	var c := HintCtx.new()
	c.authority = a
	c.world = a.world
	c.entities = a.entities
	c.pid = 1
	c.tool = ToolDefs.HAND
	c.target = {"kind": "entity", "id": id}
	var box := HintBox.new()
	ItemHints.fill(c, a.entities.get_entity(id), box)
	t.check(box.info.contains("50% dry"), "looking at a sheaf on the ground tells how dry it is (%s)" % box.info)
	a.entities.remove(id)
	t.check(CraftOrder.item_step("einkorn_sheaf_dry") > CraftOrder.item_step("einkorn_sheaf"), "the tech tree knows a dry sheaf comes from a green one")
	# Bound in the hands, it keeps the ears' seed line too.
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	for where: String in ["hotbar", "offhand"]:
		var ears := Quality.make_stack("einkorn_ears", 1 if where == "hotbar" else 7)
		Domestication.set_line(ears, 3)
		inv[where][0] = ears
	var r := {}
	for i in 20:
		t.tick(5000)
		r = a.request_hand_work(1)
		if r.get("completed", false):
			break
	t.check(r.get("completed", false) and Domestication.line_of(r.get("output", {})) == 3, "a sheaf bound in the hands keeps the ears' seed line (%s)" % str(r))
	t._clear_inv()


static func _crops_back(t, a: GameAuthority, s: Vector3i) -> void:
	_plot(a, s)
	var e := Gathering.make_plant("nettle", Vector3(s.x + 0.5, s.y + 1.0, s.z + 0.5))
	e.merge({"crop": true, "g": 0.0, "g_h": a.clock.hours, "cast": [0, 1, 2, 3], "cast_h": a.clock.hours}, true)
	t.check(SeedCast.unsprouted(e), "a crop just cast is only seed")
	e["trampled"] = true
	t.check(not SeedCast.unsprouted(e), "a crop trodden back to the ground isn't seed again")
