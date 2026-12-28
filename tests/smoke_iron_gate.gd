extends RefCounted
## Smoke checks for "iron needs bronze" (Block, on cards, 2026-12-28; question
## 107101; docs/roadmap/bronze-landmarks.md): hematite, limonite and bog iron
## break only under a bronze or iron pick, cracked by fire or not; a bloom is
## beaten only with a bronze or iron hammer; the trip hammer takes blooms once
## somebody with such a hammer has set it up; no loose iron ore lies on the
## ground; and iron somebody already has still works. Found by itself.

const FORGE := preload("res://tests/smoke_forge.gd")


static func run(t) -> void:
	print("-- Iron needs bronze: the pick, the hammer and no loose lumps (Block, 2026-12-28)")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(520, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the iron gate")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	_pick(t, a, site)
	_bloom(t, a, site)
	_trip(t, a, site)
	_lumps(t)
	for e in a.entities.near(Vector3(site.x + 1.5, site.y + 1, site.z + 1.0), 5.0, "item"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _tool(item: String, metal: String) -> Dictionary:
	var st := Quality.make_stack(item, 1, [{"material": metal, "condition": "work_hardened", "q": 50.0}])
	st["q"] = 50.0
	Durability.init(st)
	return st


static func _hold(a: GameAuthority, st: Variant) -> void:
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = st
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000


static func _data(t) -> void:
	var c := IronGate.cfg()
	var known := true
	for nm in c["ores"]:
		known = known and BlockRegistry.id(str(nm)) > 0 and ToolDefs.action_for(BlockRegistry.id(str(nm))) == "break"
	for m in c["metals"]:
		known = known and str(GameData.material(str(m)).get("category", "")) == "metal"
	t.check(known and not GameData.item(str(c["pick"])).is_empty() and not GameData.item(str(c["hammer"])).is_empty(),
		"the iron gate names blocks that are broken with a pick, and metals and tools that exist")
	t.check(IronGate.is_ore(BlockRegistry.id("hematite_ore_half")) and IronGate.is_ore(BlockRegistry.id("limonite_ore_half")), "half blocks of iron ore count too")
	t.check(not IronGate.is_ore(BlockRegistry.id("copper_ore")) and not IronGate.is_ore(BlockRegistry.id("hematite_ore_rubble"))
		and not IronGate.is_ore(BlockRegistry.id("loose_bog_iron")) and not IronGate.is_ore(VoxelDefs.GRANITE),
		"copper ore, other rock and loose iron ore are not behind it")
	for rid in ["consolidate_bloom", "iron_anvil"]:
		for sg in GameData.recipe(rid)["stages"]:
			if str(sg.get("tool", "")) == "forge":
				t.check(sg.get("tool_metals", []) == c["metals"] and Crafting.tool_word(sg) == IronGate.hammer_word(),
					"%s: \"%s\" asks for a bronze or iron hammer" % [rid, sg["verb"]])
	var bars_free := true
	for rid in ["forge_iron_hammer_head", "forge_iron_pick_head", "forge_iron_sheet"]:
		for sg in GameData.recipe(rid)["stages"]:
			bars_free = bars_free and not sg.has("tool_metals")
	t.check(bars_free, "iron bars somebody already has forge under any metal hammer")


## Each ore against each tool that breaks rock, then the bronze pick to the end.
static func _pick(t, a: GameAuthority, site: Vector3i) -> void:
	var w := a.world
	var b := site + Vector3i(0, 30, 0)
	var was := w.get_block(b.x, b.y, b.z)
	t._clear_inv()
	t._stand(Vector3(b.x + 0.5, b.y + 1.0, b.z + 2.0))
	var mc := b * 2 + Vector3i(0, 1, 1)
	var target := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}
	var ck := GameAuthority.work_key("crack", mc)
	for nm in IronGate.cfg()["ores"]:
		var ore := BlockRegistry.id(str(nm))
		w.set_block(b.x, b.y, b.z, ore)
		for crack in [1.0, 0.15]:
			a.work[ck] = crack
			for st in [Quality.make_stack("hammerstone"), Quality.make_stack("stone_maul"), Quality.make_stack("antler_pick"), _tool("copper_pick", "copper")]:
				_hold(a, st)
				t.tick(5000)
				var r := a.request_swing(1, target)
				t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("bronze pick") and not a.work.has(GameAuthority.work_key("cell", mc)),
					"%s%s is refused to the %s (%s)" % [nm, "" if crack == 1.0 else ", cracked by fire,", ItemDefs.stack_name(st).to_lower(), r.get("reason", "")])
		a.work.erase(ck)
		for metal in IronGate.cfg()["metals"]:
			w.set_block(b.x, b.y, b.z, ore)
			_hold(a, _tool("copper_pick", str(metal)))
			var r2 := {}
			for i in 30:
				t.tick(5000)
				r2 = a.request_swing(1, target)
				if not r2.get("ok", false) or r2.get("completed", false):
					break
			t.check(r2.get("completed", false) and w.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.breaks_to(ore),
				"%s breaks into its loose ore under the %s (%s)" % [nm, ItemDefs.stack_name(_tool("copper_pick", str(metal))).to_lower(), r2.get("reason", "")])
	# What is already loose is still scooped up by hand.
	_hold(a, null)
	t.tick(5000)
	var got := a.request_scoop(1, target)
	t.check(got.get("ok", false), "loose iron ore is still collected by hand (%s)" % got.get("reason", ""))
	w.set_block(b.x, b.y, b.z, was)
	t._clear_inv()


static func _iron_bloom(n := 1) -> Dictionary:
	return Quality.make_stack("iron_bloom", n, [{"material": "wrought_iron", "condition": "cast", "q": 60.0}])


## A copper hammer is refused on the bloom, before anything changes on it; a
## bronze one beats it into a bar.
static func _bloom(t, a: GameAuthority, site: Vector3i) -> void:
	t._stand(Vector3(site.x + 2.0, site.y + 1, site.z + 2.4))
	var ids: Array = FORGE.ready_forge(t, a, site)
	t._clear_inv()
	a.give_stack(1, _iron_bloom())
	t._select("iron_bloom")
	var wid := int(a.request_place(1, "", {"kind": "entity", "id": int(ids[1]), "lay": true}).get("id", -1))
	t.check(wid >= 0 and a.request_craft_choose(1, wid, "consolidate_bloom").get("ok", false), "a bloom is laid on the anvil to be beaten")
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND}, 8)
	var e := a.entities.get_entity(wid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("bronze or iron hammer") and int(e.get("stage", 0)) == 1 and int(e.get("hits", -1)) == 0,
		"a copper hammer can't beat the bloom (%s)" % r.get("reason", ""))
	r = t._work_with(wid, {"forge": "copper_hammer:bronze", "": ToolDefs.HAND})
	t.check(r.get("completed", false) and ItemDefs.stack_name(r.get("output", {})) == "Iron bar", "a bronze hammer beats it into an iron bar (%s)" % r.get("reason", ""))
	if not a.entities.get_entity(wid).is_empty():
		a.entities.remove(wid)
	for id in ids:
		a.entities.remove(int(id))
	t._clear_inv()


## The trip hammer: refused without the hammer, taken with it, and only then
## fed by a chute; iron bars go in as before.
static func _trip(t, a: GameAuthority, site: Vector3i) -> void:
	var ids: Array = FORGE.ready_forge(t, a, site)
	var id := int(a.entities.add({"type": "machine", "kind": "trip_hammer", "pos": Vector3(site.x + 0.5, site.y + 1, site.z + 1.5), "yaw": 0.0, "load": {}, "mid": {},
		"work": 0.0, "done": [], "w": 0.0, "axis": "x", "stack": Quality.make_stack("trip_hammer", 1)}))
	var e := a.entities.get_entity(id)
	t._clear_inv()
	a.give_stack(1, _iron_bloom(2))
	a.give_stack(1, _tool("copper_hammer", "copper"))
	t._select("iron_bloom")
	var r := Machines.add(a, 1, id, e, Inventory.selected_addr(a.inventory(1)))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("bronze or iron hammer") and Machines.loaded(e) == 0,
		"the trip hammer takes no bloom from somebody with only a copper hammer (%s)" % r.get("reason", ""))
	t.check(Chutes.room_for(a, e, _iron_bloom()) == 0, "and a chute can't feed it one")
	var bar := Quality.make_stack("copper_bar", 1, [{"material": "wrought_iron", "condition": "annealed", "q": 55.0}])
	t.check(Chutes.room_for(a, e, bar) > 0, "iron bars still go under it")
	a.give_stack(1, _tool("copper_hammer", "bronze"))
	r = Machines.add(a, 1, id, e, Inventory.selected_addr(a.inventory(1)))
	t.check(r.get("ok", false) and Machines.loaded(e) == 2, "with a bronze hammer carried it takes the blooms (%s)" % r.get("reason", ""))
	e["load"] = {}
	t.check(Chutes.room_for(a, e, _iron_bloom()) > 0, "and from then on a chute can feed it")
	a.entities.remove(id)
	for i in ids:
		a.entities.remove(int(i))
	t._clear_inv()


## Loose iron ore no longer lies on the ground, where a few lumps made a pick
## with no bronze at all; copper ore lumps still do.
static func _lumps(t) -> void:
	var iron := 0
	for e in t.world.generated_entities:
		if e is Dictionary and str(e.get("type", "")) == "item" and str(e.get("item", "")) in ["hematite_ore", "limonite_ore", "bog_iron_ore"]:
			iron += 1
	t.check(iron == 0, "no loose iron ore lies on the first map (%d)" % iron)
