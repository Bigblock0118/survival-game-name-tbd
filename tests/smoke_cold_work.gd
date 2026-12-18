extends RefCounted
## Smoke checks for cold-hammering native copper (Block, question 289: awls,
## fishhooks, beads and small blades hammered from native copper before
## smelting; over-hammering makes copper brittle until it is annealed in a
## fire, which is its own action: question 654). Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.

const TOOLS := {"hammer": "hammerstone", "": "hand", "carve": "chert_flake"}


static func run(t, site: Vector3i) -> void:
	print("-- Cold-hammering native copper (Q289)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for cold-hammering")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # an anvil stone to hammer on
	_data(t)
	var awl := _make(t, a, site, "native_copper", "copper_awl", 1, false)
	t.check(not awl.is_empty() and _cond(awl) == "work_hardened" and int(awl.get("work", -1)) == 9,
		"an awl hammered from a nugget comes out work-hardened, 9 blows (%s, %s)" % [_cond(awl), awl.get("work", "-")])
	var blade := _make(t, a, site, "native_copper", "copper_blade", 2, false)
	t.check(_cond(blade) == "work_hardened" and int(blade.get("work", 0)) == 9,
		"a small blade from two nuggets comes out work-hardened, 9 blows (%s, %s)" % [_cond(blade), blade.get("work", "-")])
	_reedge(t, a, site, blade)
	var hooks := _make(t, a, site, "native_copper", "copper_fishhooks", 1, true)
	t.check(str(hooks.get("item", "")) == "copper_fishhook" and int(hooks.get("count", 0)) == 2, "1 native copper makes 2 fishhooks")
	var beads := _make(t, a, site, "native_copper", "copper_beads", 1, true)
	t.check(str(beads.get("item", "")) == "copper_bead" and int(beads.get("count", 0)) == 3, "1 native copper makes 3 beads")
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	for rid in ["copper_awl", "copper_fishhooks", "copper_beads", "copper_blade", "reedge_copper_blade", "repoint_copper_awl", "copper_hook_line"]:
		t.check(not GameData.recipe(rid).is_empty(), "recipe %s exists" % rid)
	t.check(Skills.kind_of(GameData.recipe("copper_blade")) == "hammer" and Skills.kind_name("hammer") == "Metalworking", "cold-hammering is the Metalworking skill")
	t.check(ColdWork.condition_for(0, false) == "native" and ColdWork.condition_for(1, true) == "annealed"
		and ColdWork.condition_for(5, true) == "work_hardened" and ColdWork.condition_for(10, true) == "brittle",
		"blows since the last anneal give soft, work-hardened or brittle copper")
	var soft := Quality.suitability("copper", "native", "cutting_edge")
	var hard := Quality.suitability("copper", "work_hardened", "cutting_edge")
	var brit := Quality.suitability("copper", "brittle", "cutting_edge")
	t.check(hard > soft and hard > brit and soft > 0.0, "copper takes a cutting edge best work-hardened (native %.0f, hardened %.0f, brittle %.0f)" % [soft, hard, brit])
	t.check(Quality.suitability("copper", "work_hardened", "bone_tool") > Quality.suitability("bone", "sound", "bone_tool"), "a hardened copper awl beats a bone one")
	t.check(ToolDefs.is_tool_item("copper_blade") and ToolDefs.tool_data("copper_blade").has("butcher") and ToolDefs.tool_data("copper_awl").has("stitch"),
		"the copper blade cuts and butchers; the awl stitches")
	t.check(ToolDefs.tool_data("hammerstone").has("hammer"), "a hammerstone hammers copper")
	var tr: Dictionary = Traps.cfg().get("copper_hook_line", {})
	var gl: Dictionary = Traps.cfg().get("gorge_line", {})
	t.check(bool(tr.get("water", false)) and float(tr.get("catch", {}).get("trout", 0.0)) > float(gl.get("catch", {}).get("trout", 0.0)),
		"a copper hook and line is a water trap that catches more than a gorge")
	for it in ["copper_awl", "copper_blade", "copper_bead", "copper_fishhook", "copper_hook_line"]:
		t.check(BlockTextures.icon(it) != null, "%s has an icon" % it)


static func _cond(st: Dictionary) -> String:
	for p in st.get("state", {}).get("parts", []):
		if str(p.get("material", "")) == "copper":
			return str(p.get("condition", ""))
	return ""


static func _fire(t, site: Vector3i) -> int:
	var base := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	return t.entities.add({"type": "fire", "pos": base, "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 6.0, "heat_v": 0.0, "ash": 0.0, "drill": 0})


## Lay `n` of `item`, choose `recipe` and work it through; returns the stack made.
static func _make(t, a: GameAuthority, site: Vector3i, item: String, recipe: String, n: int, with_fire: bool) -> Dictionary:
	t._clear_inv()
	a.give(1, item, n)
	a.give(1, "hammerstone", 1)
	return _work(t, a, site, item, recipe, with_fire)


static func _work(t, a: GameAuthority, site: Vector3i, item: String, recipe: String, with_fire: bool) -> Dictionary:
	var fid := _fire(t, site) if with_fire else -1
	t._select(item)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, recipe)
	t.check(cr.get("ok", false), "%s chosen on the stone (%s %s)" % [recipe, pr.get("reason", ""), cr.get("reason", "")])
	var tools := {"hammer": "hammerstone", "": ToolDefs.HAND, "carve": "chert_flake"}
	var r: Dictionary = t._work_with(wid, tools)
	if fid >= 0:
		t.entities.remove(fid)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	t.check(r.get("completed", false), "%s worked to the end (%s)" % [recipe, r.get("reason", "")])
	var st: Dictionary = r.get("output", {})
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))
	return st


## Re-edging: each re-edge adds blows until the edge goes brittle; annealing
## is its own action (Block, question 654): right-click the piece onto a
## burning fire, which clears the count and leaves it soft.
static func _reedge(t, a: GameAuthority, site: Vector3i, blade: Dictionary) -> void:
	if blade.is_empty():
		return
	var st := blade.duplicate(true)
	st["dur"] = 10
	var q0 := float(st["q"])
	t._clear_inv()
	a.give_stack(1, st)
	var once := _work(t, a, site, "copper_blade", "reedge_copper_blade", false)
	t.check(_cond(once) == "brittle" and int(once.get("work", 0)) == 12 and int(once.get("dur", 0)) > 10 and float(once.get("q", 0.0)) < q0,
		"re-edged without annealing first, the hammered blade goes brittle and loses quality (%s, %s)" % [_cond(once), once.get("work", "-")])
	if once.is_empty():
		return
	t.check(ColdWork.wants_anneal("copper_blade", {"type": "fire"}) and ColdWork.wants_anneal("cast_axe_head", {"type": "fire"}) and not ColdWork.wants_anneal("stick", {"type": "fire"}),
		"copper pieces and tools can be annealed in a fire")
	var fid := _fire(t, site)
	var e := a.entities.get_entity(fid)
	once["dur"] = 10
	t._clear_inv()
	a.give_stack(1, once)
	e["stage"] = "out"
	t._select("copper_blade")
	var r := a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(not r.get("ok", false), "a cold fire can't anneal copper")
	e["stage"] = "fuel"
	t.tick(3000)
	r = a.request_place(1, "", {"kind": "entity", "id": fid})
	var ann = Inventory.get_slot(a.inventory(1), t._addr_of("copper_blade"))
	t.check(r.get("action", "") == "anneal" and ann != null and _cond(ann) == "annealed" and not (ann as Dictionary).has("work"),
		"right-clicked onto a burning fire, the blade is annealed: soft, its hammer count cleared (%s)" % r.get("reason", ""))
	t.entities.remove(fid)
	var again := _work(t, a, site, "copper_blade", "reedge_copper_blade", false)
	t.check(_cond(again) == "work_hardened" and int(again.get("work", 0)) == 3, "annealed, then re-edged, it is work-hardened again (%s, %s)" % [_cond(again), again.get("work", "-")])
