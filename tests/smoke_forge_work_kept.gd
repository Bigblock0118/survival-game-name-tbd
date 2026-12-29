extends RefCounted
## Smoke checks for the second fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): nothing forged or made only on an anvil
## can be joined in the hands instead, and hammered, burnt or cracked metal
## comes back as it is (the item forge_work), never as the fresh bar and never
## as nothing. Found by itself.

const FORGE := preload("res://tests/smoke_forge.gd")
const SMITH := preload("res://tests/smoke_smithing.gd")
const MADE_AT_A_STATION := ["iron_anvil", "iron_saw", "bronze_saw", "smith_tongs", "iron_fan", "cart_wheels"]


static func run(t) -> void:
	print("-- forging can't be skipped")
	_hands(t)
	var site: Vector3i = t._find_flat_site(520, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site to forge at")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 2.0, site.y + 1, site.z + 2.0))
	var ids: Array = FORGE.ready_forge(t, a, site)
	_by_the_forge(t, a)
	_struck(t, a, ids[1])
	_burnt(t, a, ids[1])
	_hot(t, a, ids[1])
	SMITH._sweep(a, site)
	a.entities.remove(ids[0])
	a.entities.remove(ids[1])
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## Every recipe the hands can do, by its own data.
static func _hands(t) -> void:
	var wrong := PackedStringArray()
	var n := 0
	for rid in GameData.recipes():
		var r := GameData.recipe(rid)
		if not HandAssembly.suits(r):
			continue
		n += 1
		var on: Dictionary = r.get("surfaces", {})
		var bad := not HandAssembly.staged(r) and not on.has("ground") and not on.has("wood")
		for sg in Crafting.stages(r).slice(HandAssembly.hands_from(r) if HandAssembly.staged(r) else 0):
			bad = bad or str(sg.get("tool", "")) == "forge" or sg.has("tool_metals")
		if bad or not Smithing.recipe_cfg(rid).is_empty():
			wrong.append(rid)
	t.check(wrong.is_empty() and n > 100, "none of the %d recipes joined in the hands is forged or made only at a station (%s)" % [n, ", ".join(wrong)])
	t.check(MADE_AT_A_STATION.all(func(rid: String) -> bool: return not GameData.recipe(rid).is_empty() and not HandAssembly.suits(GameData.recipe(rid))),
		"an iron anvil, a saw, a smith's tongs, an iron fan and tyred wheels are made at the anvil")
	t.check(HandAssembly.suits(GameData.recipe("copper_knife")) and HandAssembly.suits(GameData.recipe("copper_tongs")),
		"a cast blade is still hafted in the hands")


## The way round there was: a bloom in each hand, beside a hot forge.
static func _by_the_forge(t, a: GameAuthority) -> void:
	t._clear_inv()
	var bloom := FORGE._iron("iron_bloom")
	a.give_stack(1, bloom.duplicate(true))
	t._select("iron_bloom")
	a.inventory(1)["offhand"][0] = bloom.duplicate(true)
	for i in 5:
		a.give_stack(1, bloom.duplicate(true))
	a.give(1, "timber", 4)
	a.give(1, "copper_hammer", 1)
	t._select("iron_bloom")
	t.tick(2000)
	var r := a.request_hand_work(1)
	t.check(not r.get("ok", false) and HandAssembly.match_recipe(a, 1) == "" and a.count_item(1, "iron_anvil") == 0, "two blooms in the hands don't make an anvil (%s)" % r.get("reason", ""))
	a.inventory(1)["offhand"][0] = null
	t._clear_inv()


static func _take_back(t, a: GameAuthority, wid: int) -> Dictionary:
	t.tick(2000)
	return a.request_craft_take_back(1, wid)


static func _bars(a: GameAuthority) -> int:
	return a.count_item(1, "copper_bar")


## One blow in, then taken back from the pick list, and laid down again.
static func _struck(t, a: GameAuthority, anvil: int) -> void:
	t._clear_inv()
	var wid := SMITH._lay(t, a, anvil, FORGE._iron("copper_bar"), "forge_iron_knife_blade")
	var e := a.entities.get_entity(wid)
	t.check(CraftInWorld._take_label(e) == "Pick it back up", "an untouched bar is picked back up")
	Smithing.set_heat(a, e, 1150.0)
	a.give(1, "copper_hammer", 1)
	t._hold_last("copper_hammer")
	for i in 4:
		t.tick(5000)
		a.request_craft_strike(1, wid, SmithShape.cell(0, SmithShape.TIP))
	var shape: Array = SmithShape.copy(e["shape"])
	t.check(Smithing.worked(e) and CraftInWorld._take_label(e) == "Lift it as it is"
		and CraftInWorld.row_detail(e, {"id": CraftInWorld.TAKE})[0].contains("as it is now"), "a struck one is lifted as it is, and the list says so")
	var r := _take_back(t, a, wid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("tongs") and not a.entities.get_entity(wid).is_empty(), "hot, it still needs tongs (%s)" % r.get("reason", ""))
	Smithing.set_heat(a, e, 20.0)
	r = _take_back(t, a, wid)
	var st = Inventory.held(a.inventory(1))
	t.check(r.get("ok", false) and _bars(a) == 0 and st != null and str(st["item"]) == Smithing.PIECE and st["smith"]["wp"]["shape"] == shape,
		"taken back it is the worked piece, not a fresh bar (%s)" % r.get("reason", ""))
	if st == null or not (st as Dictionary).has("smith"):
		return
	r = a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true})
	e = a.entities.get_entity(int(r.get("id", -1)))
	t.check(r.get("ok", false) and str(e.get("recipe", "")) == "forge_iron_knife_blade" and e.get("shape", []) == shape and Inventory.held(a.inventory(1)) != st,
		"laid down again the work goes on where it was (%s)" % r.get("reason", ""))
	a.entities.remove(int(e.get("id", -1)))


## Burnt in the fire before a blow was struck, or cracked by cold blows.
static func _burnt(t, a: GameAuthority, anvil: int) -> void:
	for k: String in ["burnt", "cold_flaws"]:
		t._clear_inv()
		var wid := SMITH._lay(t, a, anvil, FORGE._iron("copper_bar"))
		var e := a.entities.get_entity(wid)
		e[k] = 2
		var r := _take_back(t, a, wid)
		var st = Inventory.held(a.inventory(1))
		t.check(r.get("ok", false) and _bars(a) == 0 and st != null and str(st["item"]) == Smithing.PIECE and int(st["smith"]["wp"].get(k, 0)) == 2,
			"a bar with \"%s\" marks keeps them when it is picked up (%s)" % [k, r.get("reason", "")])
		var before := Crafting.make_workpiece(FORGE._iron("copper_bar"), Vector3.ZERO, "stone_anvil")
		t.check(not Smithing.worked(before), "a fresh one has none")


## Nothing done to it but heated: never into the pack while it glows.
static func _hot(t, a: GameAuthority, anvil: int) -> void:
	t._clear_inv()
	var wid := SMITH._lay(t, a, anvil, FORGE._iron("copper_bar"))
	var e := a.entities.get_entity(wid)
	Smithing.set_heat(a, e, 900.0)
	var r := _take_back(t, a, wid)
	t.check(not r.get("ok", false) and _bars(a) == 0, "a glowing bar isn't pocketed from the list (%s)" % r.get("reason", ""))
	Smithing.set_heat(a, e, 20.0)
	r = _take_back(t, a, wid)
	t.check(r.get("ok", false) and _bars(a) == 1, "cold and untouched it is just a bar again (%s)" % r.get("reason", ""))
