extends RefCounted
## Smoke checks for the full-block walls (Block, 2026-12-22, question 2100
## option C, step 5): wattle-and-daub, log and mud-brick blocks made in the
## hands from the parts players already make, mud bricks dried in the open,
## and each block placed like any block, with no facing, holding up what is
## laid on it. Own file; run from smoke_test.gd with `t` = the smoke test and
## `site` a flat grass site.

const BLOCKS := [["wattle_daub_block", "wattle_daub_block"], ["log_block", "log_block"], ["mud_brick_block", "mud_brick_block"]]


static func run(t, site: Vector3i) -> void:
	print("-- full-block walls (wattle-and-daub, log and mud-brick blocks)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the full-block wall tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	_mud_bricks(t)
	_in_the_hands(t, a)
	_placing(t, a, w, site)
	t._clear_inv()
	a.inventory(1)["offhand"][0] = null
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	for rid in ["log_block", "wattle_daub_block", "wet_mud_brick", "mud_brick_block"]:
		t.check(GameData.recipes().has(rid), "recipe %s exists" % rid)
	for item in ["log_block", "wattle_daub_block", "wet_mud_brick", "mud_brick", "mud_brick_block"]:
		t.check(ResourceLoader.exists("res://assets/textures/items/%s.png" % item), "%s has an inventory icon" % item)
	for c in BLOCKS:
		var ty := str(c[1])
		var ss := BlockRegistry.states_of_type(ty)
		# One state per wood (the wood property), and no facing or inset.
		var woods := {}
		for st: int in ss:
			woods[BlockRegistry.property(st, "wood")] = true
		t.check(not ss.is_empty() and woods.size() == ss.size(), "%s is one block state per wood, with no facing or inset" % ty)
		if not ss.is_empty():
			var s: int = ss[0]
			t.check(VoxelDefs.is_shape(s) and VoxelDefs.seals(s) and VoxelDefs.drops(s) == str(c[0]),
				"a %s closes its block and comes back as itself" % ty)
	var uses := func(rid: String) -> Dictionary:
		var out := {str(GameData.recipe(rid)["input"]): 1}
		for sg in Crafting.stages(GameData.recipe(rid)):
			for k in sg.get("uses", {}):
				out[k] = int(out.get(k, 0)) + int(sg["uses"][k])
		return out
	t.check(uses.call("log_block") == {"wall_log": 2}, "a log block is 2 wall logs (%s)" % str(uses.call("log_block")))
	t.check(uses.call("wattle_daub_block") == {"wattle_panel": 2, "daub": 4}, "a wattle-and-daub block is 2 panels and 4 daub (%s)" % str(uses.call("wattle_daub_block")))
	t.check(uses.call("mud_brick_block") == {"mud_brick": 4}, "a mud-brick block is 4 mud bricks (%s)" % str(uses.call("mud_brick_block")))
	var mb: Dictionary = uses.call("wet_mud_brick")
	t.check(mb.has("clay") and mb.has("sand") and mb.has("cut_grass") and int(GameData.recipe("wet_mud_brick")["count"]) == 2,
		"mud bricks are clay, sand and chopped grass, two a batch")


static func _mud_bricks(t) -> void:
	t.check(Pottery.is_greenware("wet_mud_brick") and not Pottery.fires("wet_mud_brick") and Pottery.fires("unfired_pot"),
		"a wet mud brick dries like unfired clay but never goes into a fire")
	var st := Quality.make_stack("wet_mud_brick", 2)
	Pottery.dry_stack(st, 10.0)
	t.check(str(st["item"]) == "wet_mud_brick" and Pottery.dryness(st) > 0.2 and Pottery.dryness(st) < 0.5, "a wet mud brick dries over game hours")
	Pottery.dry_stack(st, 40.0)
	t.check(str(st["item"]) == "mud_brick" and int(st["count"]) == 2 and not st.has("dry"), "dry, it is a mud brick (%s)" % str(st.get("item", "")))
	t.check(not Pottery.dry_stack(st, 5.0), "a dried mud brick dries no further")


## Each block is made in the hands (hold R): the stock in one hand, a part in
## the other.
static func _in_the_hands(t, a: GameAuthority) -> void:
	var cases := [["log_block", ["wall_log", 1], ["wall_log", 1]],
		["wattle_daub_block", ["wattle_panel", 2], ["daub", 4]],
		["mud_brick_block", ["mud_brick", 1], ["mud_brick", 3]]]
	var inv := a.inventory(1)
	for c in cases:
		t._clear_inv()
		inv["hotbar"][0] = Quality.make_stack(str(c[1][0]), int(c[1][1]))
		inv["sel"] = 0
		inv["offhand"][0] = Quality.make_stack(str(c[2][0]), int(c[2][1]))
		t.check(HandAssembly.match_recipe(a, 1) == str(c[0]), "%s in one hand and %s in the other make a %s (%s)"
			% [c[1][0], c[2][0], c[0], HandAssembly.match_recipe(a, 1)])
		var r := {}
		for i in 16:
			t.tick(5000)
			r = a.request_hand_work(1)
			if r.get("completed", false):
				break
		t.check(r.get("completed", false) and a.count_item(1, str(c[0])) == 1 and a.count_item(1, str(c[1][0])) == 0
			and a.count_item(1, str(c[2][0])) == 0 and inv["offhand"][0] == null,
			"worked in the hands into a %s, every part used (%s)" % [c[0], str(r.get("why", r.get("reason", "")))])
	inv["offhand"][0] = null
	t._clear_inv()


static func _placing(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var x := 0
	for c in BLOCKS:
		t._clear_inv()
		var b := site + Vector3i(x, 1, 0)
		x += 2
		for y in range(b.y, b.y + 4):
			w.set_block(b.x, y, b.z, VoxelDefs.AIR)
		t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
		t.tick(5000)
		a.give(1, str(c[0]), 2)
		var r := a.request_place(1, t._addr_of(str(c[0])), t._top_target(b - Vector3i(0, 1, 0)))
		var s := w.get_block(b.x, b.y, b.z)
		t.check(r.get("ok", false) and BlockRegistry.type_name(s) == str(c[1]), "a %s goes down in one click (%s)" % [c[0], str(r.get("reason", ""))])
		t.tick(5000)
		r = a.request_place(1, t._addr_of(str(c[0])), t._top_target(b))
		t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(b.x, b.y + 1, b.z)) == str(c[1]),
			"a second %s stacks on the first (%s)" % [c[0], str(r.get("reason", ""))])
		t.check(Roofs.is_wall_top(w.get_block(b.x, b.y + 1, b.z)), "a %s holds a roof laid on it" % c[0])
		t.check(VoxelDefs.insulation(s) > VoxelDefs.insulation(BlockRegistry.state_of("wattle_wall", {"facing": "north"})),
			"a %s keeps more heat in than a bare wattle panel" % c[0])
		t.tick(5000)
		r = Shapes.take_down(a, 1, (b + Vector3i(0, 1, 0)) * 2)
		t.check(r.get("ok", false) and t._have(str(c[0])) == 1 and w.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR, "a %s comes down whole" % c[0])
		t.tick(5000)
		Shapes.take_down(a, 1, b * 2)
		t._clear_inv()
