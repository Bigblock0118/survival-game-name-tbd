extends RefCounted
## Smoke checks for lightning strikes (Block, 2026-12-18; Lightning): a strike
## hits the tallest block or object more than 4 m above the ground near where
## it comes down, sets it alight when it can burn, goes into the ground when
## nothing is that tall, and the strikes are the same for everyone (clock and
## seed). Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Lightning: strikes on anything tall, fire on what burns")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var gc: Dictionary = Lightning.cfg()
	a.remove_meta(Lightning.FIRE_HOUR_KEY)
	var saved_attract := float(gc["attract_m"])
	gc["attract_m"] = 2.0   # only the spot under test
	var x := site.x + 2
	var z := site.z + 1
	var g := int(Lightning.ground_y(w, x, z))
	var px := float(x) + 0.5
	var pz := float(z) + 0.5
	t.check(g == site.y + 1, "the ground under a strike is the top of the generated surface")

	t.check(Lightning.target(w, a.entities, px, pz).is_empty(), "a strike with nothing tall about goes into the ground")

	# A granite pillar exactly 4 m tall is not over 4 m: nothing is hit.
	var granite := BlockRegistry.id("granite")
	for y in range(g, g + 4):
		w.set_block(x, y, z, granite)
	t.check(Lightning.target(w, a.entities, px, pz).is_empty(), "something exactly 4 m tall isn't hit (Block: over 4 m)")

	# One block more: it is, but stone doesn't burn.
	w.set_block(x, g + 4, z, granite)
	var hit := Lightning.target(w, a.entities, px, pz)
	t.check(str(hit.get("kind", "")) == "block" and hit.get("at") == Vector3i(x, g + 4, z),
		"a strike hits a block standing more than 4 m above the ground")
	var res := Lightning.strike(a, px, pz)
	t.check(int(res["fire"]) == -1 and not res["hit"].is_empty(), "a stone pillar is hit but doesn't catch fire")

	# A wooden post on top is the tallest thing there, and it burns.
	w.set_block(x, g + 5, z, BlockRegistry.state_of("post"))
	res = Lightning.strike(a, px + 1.2, pz)   # off to one side: the tallest thing near still takes it
	var fe := a.entities.get_entity(int(res["fire"]))
	t.check(not fe.is_empty() and FireSpread.is_wild(fe) and str(fe["wild"]) == "block" and fe["at"] == Vector3i(x, g + 5, z),
		"a wooden post on top of the pillar is hit and catches fire")
	var again := Lightning.strike(a, px, pz)
	t.check(int(again["fire"]) == -1, "a second strike on something already burning starts no second fire")
	_clear(a, w, x, z, g)

	# Trees: a tall one is hit and burns, a short one isn't.
	var tall := TreeLogic.make_tree("pine", Vector3(px, g, pz), 12.0, 0.3)
	var tid := a.entities.add(tall, false)
	res = Lightning.strike(a, px, pz)
	fe = a.entities.get_entity(int(res["fire"]))
	t.check(str(res["hit"].get("kind", "")) == "tree" and not fe.is_empty() and str(fe["wild"]) == "tree" and int(fe["target"]) == tid,
		"a tall pine is hit and catches fire as a burning tree")
	_clear(a, w, x, z, g)
	a.entities.remove(tid)
	var short := TreeLogic.make_tree("birch", Vector3(px, g, pz), 3.5, 0.2)
	var sid := a.entities.add(short, false)
	t.check(Lightning.target(w, a.entities, px, pz).is_empty(), "a sapling under 4 m isn't hit")
	a.entities.remove(sid)

	# A player is never a target: one standing on a tall pillar leaves the pillar hit.
	for y in range(g, g + 6):
		w.set_block(x, y, z, granite)
	var saved_pos: Vector3 = a.players[1]["pos"]
	var hp := float(a.players[1]["vitals"]["health"])
	a.players[1]["pos"] = Vector3(px, g + 6, pz)
	res = Lightning.strike(a, px, pz)
	t.check(str(res["hit"].get("kind", "")) == "block" and float(a.players[1]["vitals"]["health"]) == hp,
		"a player on top of a tall pillar isn't hit or hurt (Block: never players)")
	a.players[1]["pos"] = saved_pos
	for y in range(g, g + 6):
		w.set_block(x, y, z, VoxelDefs.AIR)
	gc["attract_m"] = saved_attract

	# The strikes come from the clock and seed: none in a fixed climate, some
	# in a held thunderstorm, the same every time they are worked out.
	t.check(Lightning.strikes_near(w, Vector3(px, g, pz), 2000.0, 6000).is_empty(), "no ground strikes in a fixed climate")
	Climate.set_fixed(false)
	Climate.set_weather_override("storm")
	var found := {}
	var n := 0
	var m0 := floori(a.clock.hours * 60.0)
	for m in range(m0, m0 + 60):
		for s in Lightning.strikes_near(w, Vector3(px, g, pz), float(gc["reach_m"]), m):
			n += 1
			if found.is_empty():
				found = s
				found["m"] = m
	t.check(n >= 3, "a thunderstorm brings ground strikes near the player often (%d in a game hour; Block, question 550)" % n)
	if not found.is_empty():
		var s2 := Lightning.strike_in(w, found["cell"], int(found["m"]))
		t.check(is_equal_approx(float(s2["x"]), float(found["x"])) and is_equal_approx(float(s2["t"]), float(found["t"])),
			"a ground strike comes out the same every time (co-op players agree)")
	# The authority handles each minute once, after it is over.
	var saved_h: float = a.clock.hours
	a.remove_meta("lightning_minute")
	Lightning.step_all(a)
	var first := int(a.get_meta("lightning_minute", -1))
	a.clock.hours += 0.5
	Lightning.step_all(a)
	t.check(first == m0 - 1 and int(a.get_meta("lightning_minute", -1)) == floori(a.clock.hours * 60.0) - 1,
		"the authority works through each whole minute of strikes once")
	a.clock.hours = saved_h
	a.remove_meta("lightning_minute")
	_clear(a, w, x, z, g)
	Climate.set_weather_override("clear")
	var calm := 0
	for m in range(m0, m0 + 60):
		calm += Lightning.strikes_near(w, Vector3(px, g, pz), float(gc["reach_m"]), m).size()
	t.check(calm == 0, "clear weather brings no strikes")
	Climate.set_weather_override("")
	Climate.set_fixed(true)


## Block, questions 550 and 551: strikes start a fire only now and then (a
## share of them, at most one fire a game hour), and a strike with nothing
## tall to hit lights dry tall grass where no rain is falling.
static func run_fires(t, site: Vector3i) -> void:
	print("-- Lightning: at most one fire a game hour, dry grass catches")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var gc: Dictionary = Lightning.cfg()
	var saved_attract := float(gc["attract_m"])
	gc["attract_m"] = 2.0
	a.remove_meta(Lightning.FIRE_HOUR_KEY)
	var x := site.x + 2
	var z := site.z + 1
	var g := int(Lightning.ground_y(w, x, z))
	var p1 := Vector3(float(x) + 0.5, g, float(z) + 0.5)
	var p2 := p1 + Vector3(8.0, 0.0, 0.0)
	var t1 := a.entities.add(TreeLogic.make_tree("pine", p1, 12.0, 0.3), false)
	var t2 := a.entities.add(TreeLogic.make_tree("pine", Vector3(p2.x, Lightning.ground_y(w, floori(p2.x), floori(p2.z)), p2.z), 12.0, 0.3), false)
	var share := float(gc["fire_share"])
	var r := Lightning.strike(a, p1.x, p1.z, share + 0.01)
	t.check(str(r["hit"].get("kind", "")) == "tree" and int(r["fire"]) == -1,
		"a strike whose roll is over fire_share hits the tree but starts no fire (seen, not burning)")
	r = Lightning.strike(a, p1.x, p1.z, 0.0)
	t.check(int(r["fire"]) >= 0, "a strike under fire_share sets the tall tree alight")
	r = Lightning.strike(a, p2.x, p2.z, 0.0)
	t.check(str(r["hit"].get("kind", "")) == "tree" and int(r["fire"]) == -1,
		"a second fire-starting strike in the same game hour starts no fire (at most one an hour)")
	var saved_h: float = a.clock.hours
	a.clock.hours = floorf(saved_h) + 1.2
	r = Lightning.strike(a, p2.x, p2.z, 0.0)
	t.check(int(r["fire"]) >= 0, "in the next game hour a strike can start a fire again")
	a.clock.hours = saved_h
	_clear(a, w, x, z, g)
	a.entities.remove(t1)
	a.entities.remove(t2)

	# Dry tall grass where a strike with nothing tall to hit lands.
	var spot := Vector2i(-99999, 0)
	for dz in range(-24, 25):
		for dx in range(-24, 25):
			if spot.x != -99999:
				break
			var gx := site.x + dx
			var gz := site.z + dz
			if not Lightning.grass_candidate(a, float(gx) + 0.5, float(gz) + 0.5).is_empty() \
					and Lightning.target(w, a.entities, float(gx) + 0.5, float(gz) + 0.5).is_empty():
				spot = Vector2i(gx, gz)
	t.check(spot.x != -99999, "the test ground has a stand of dry tall grass in the open")
	if spot.x != -99999:
		var sx := float(spot.x) + 0.5
		var sz := float(spot.y) + 0.5
		r = Lightning.strike(a, sx, sz, 0.0)
		var fe := a.entities.get_entity(int(r["fire"]))
		t.check(bool(r.get("grass", false)) and not fe.is_empty() and str(fe.get("wild", "")) == "grass",
			"a strike with nothing tall about sets the dry tall grass where it lands alight (Block, question 551)")
		_clear(a, w, x, z, g)
		Climate.set_fixed(false)
		Climate.set_weather_override("storm")
		t.check(Lightning.grass_candidate(a, sx, sz).is_empty(), "grass under falling rain doesn't catch from a strike")
		r = Lightning.strike(a, sx, sz, 0.0)
		t.check(int(r["fire"]) == -1, "a strike into rain-soaked grass starts no fire")
		Climate.set_weather_override("")
		Climate.set_fixed(true)
	gc["attract_m"] = saved_attract
	a.remove_meta(Lightning.FIRE_HOUR_KEY)


static func _clear(a: GameAuthority, w: VoxelWorld, x: int, z: int, g: int) -> void:
	a.remove_meta(Lightning.FIRE_HOUR_KEY)
	for f in a.entities.typed("fire"):
		if FireSpread.is_wild(f):
			a.entities.remove(int(f["id"]))
	for y in range(g, g + 8):
		w.set_block(x, y, z, VoxelDefs.AIR)
