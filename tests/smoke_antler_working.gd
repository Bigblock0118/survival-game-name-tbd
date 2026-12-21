extends RefCounted
## Smoke checks for antler and bone working (Block's "bone and antler working",
## placed 2026-12-16; built 2026-12-21): the burin, the groove-and-splinter
## technique (antler blanks), bone fishhooks and the bone hook and line, and
## barbed points from a blank. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const TOOLS := {"knap": "hammerstone", "": "hand", "carve": "chert_flake", "groove": "burin"}


static func run(t, site: Vector3i) -> void:
	print("-- Antler working: burin, groove and splinter, bone fishhooks, barbed points")
	_data(t)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for antler working")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # a flat stone to work on
	# The burin is struck from a flake.
	var burin := _make(t, a, site, "chert_flake", "burin", [])
	t.check(str(burin.get("item", "")) == "burin" and int(burin.get("count", 1)) == 1, "a burin is knapped from a sharp flake")
	if burin.is_empty():
		_finish(t, a, site, was, saved_pos)
		return
	# Groove and splinter: an antler gives 3 blanks (and a tine) when a burin is carried.
	var blanks := _make(t, a, site, "antler", "antler_blanks", [burin])
	t.check(str(blanks.get("item", "")) == "antler_blank" and int(blanks.get("count", 0)) == 3 and _material(blanks) == "antler",
		"grooved and splintered with a burin, an antler gives 3 antler blanks (%s x%s, %s)" % [blanks.get("item", "-"), blanks.get("count", "-"), _material(blanks)])
	var hooks := _make(t, a, site, "antler_blank", "antler_fishhooks", [burin])
	t.check(str(hooks.get("item", "")) == "bone_fishhook" and int(hooks.get("count", 0)) == 2 and _material(hooks) == "antler",
		"an antler blank is carved into 2 fishhooks, still antler (%s x%s, %s)" % [hooks.get("item", "-"), hooks.get("count", "-"), _material(hooks)])
	var bhooks := _make(t, a, site, "bone_splinter", "bone_fishhooks", [burin])
	t.check(str(bhooks.get("item", "")) == "bone_fishhook" and int(bhooks.get("count", 0)) == 2 and _material(bhooks) == "bone",
		"a bone splinter is carved into 2 fishhooks too (%s x%s, %s)" % [bhooks.get("item", "-"), bhooks.get("count", "-"), _material(bhooks)])
	var barbs := _make(t, a, site, "antler_blank", "antler_barbs", [burin])
	t.check(str(barbs.get("item", "")) == "barbed_point" and int(barbs.get("count", 0)) == 2, "an antler blank gives 2 barbed points (%s x%s)" % [barbs.get("item", "-"), barbs.get("count", "-")])
	# Antler awls and needles (Q1311 answered: clearly better): the same items, made from an antler blank.
	var aawl := _make(t, a, site, "antler_blank", "antler_awl", [burin])
	t.check(str(aawl.get("item", "")) == "antler_awl" and _material(aawl) == "antler",
		"an antler blank is whittled into an antler awl (%s, %s)" % [aawl.get("item", "-"), _material(aawl)])
	var aneedle := _make(t, a, site, "antler_blank", "antler_needle", [burin])
	t.check(str(aneedle.get("item", "")) == "antler_needle" and _material(aneedle) == "antler",
		"an antler blank is ground and eyed into an antler needle (%s, %s)" % [aneedle.get("item", "-"), _material(aneedle)])
	var line := _make(t, a, site, "cordage", "bone_hook_line", [bhooks])
	t.check(str(line.get("item", "")) == "bone_hook_line", "a hook tied to cordage is a bone hook and line (%s)" % line.get("item", "-"))
	# Without a burin the grooving stage can't be worked.
	t._clear_inv()
	a.give(1, "antler", 1)
	t._select("antler")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, "antler_blanks")
	t.check(cr.get("ok", false), "antler_blanks can be chosen on a laid antler (%s)" % cr.get("reason", ""))
	t._hold_last("chert_flake")
	var sw := a.request_swing(1, t._fire_at(wid))
	t.check(not sw.get("ok", false) or not sw.get("completed", false), "a plain flake can't groove an antler")
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	_finish(t, a, site, was, saved_pos)


static func _finish(t, a: GameAuthority, site: Vector3i, was: int, saved_pos: Vector3) -> void:
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	for rid in ["burin", "antler_blanks", "bone_fishhooks", "antler_fishhooks", "bone_hook_line", "antler_barbs", "antler_awl", "antler_needle", "bone_awl", "bone_needle"]:
		t.check(not GameData.recipe(rid).is_empty(), "recipe %s exists" % rid)
	# The splinter route stays; the antler route makes the same items from an antler blank.
	t.check(str(GameData.recipe("antler_awl").get("input", "")) == "antler_blank" and str(GameData.recipe("bone_awl").get("input", "")) == "bone_splinter",
		"an awl is made from a bone splinter or from an antler blank")
	var sa := float(ToolDefs.tool_data("antler_awl")["stitch"]["speed"])
	var sn := float(ToolDefs.tool_data("antler_needle")["stitch"]["speed"])
	t.check(sa > float(ToolDefs.tool_data("bone_awl")["stitch"]["speed"]) and sn > float(ToolDefs.tool_data("bone_needle")["stitch"]["speed"]),
		"an antler awl and needle stitch faster than bone ones (awl %.2f against %.2f, needle %.2f against %.2f)" % [sa, float(ToolDefs.tool_data("bone_awl")["stitch"]["speed"]), sn, float(ToolDefs.tool_data("bone_needle")["stitch"]["speed"])])
	t.check(GameData.item("antler_awl").get("parts", [{}])[0].get("default", "") == "antler" and GameData.item("antler_needle").get("parts", [{}])[0].get("default", "") == "antler",
		"antler awls and needles are antler by default")
	var aq := Quality.make_stack("bone_awl", 1, [{"material": "antler", "condition": "sound"}])
	var bq := Quality.make_stack("bone_awl", 1, [{"material": "bone", "condition": "sound"}])
	var an := Quality.make_stack("bone_needle", 1, [{"material": "antler", "condition": "sound"}])
	var bn := Quality.make_stack("bone_needle", 1, [{"material": "bone", "condition": "sound"}])
	t.check(float(aq["q"]) > float(bq["q"]) and float(an["q"]) > float(bn["q"]),
		"an antler awl and needle are better quality than bone ones (awl %.1f against %.1f, needle %.1f against %.1f)" % [aq["q"], bq["q"], an["q"], bn["q"]])
	t.check(Durability.max_of(aq) > Durability.max_of(bq) and Durability.max_of(an) > Durability.max_of(bn),
		"an antler awl and needle last longer than bone ones (awl %d against %d, needle %d against %d)" % [Durability.max_of(aq), Durability.max_of(bq), Durability.max_of(an), Durability.max_of(bn)])
	t.check(ToolDefs.is_tool_item("burin") and ToolDefs.tool_data("burin").has("groove") and not ToolDefs.tool_data("chert_flake").has("groove"),
		"a burin grooves; a plain flake doesn't")
	var groove := {"tool": "groove"}
	t.check(Crafting.tool_ok(groove, "burin") and not Crafting.tool_ok(groove, "chert_flake") and Crafting.tool_word(groove) == "a burin",
		"a grooving step asks for a burin")
	t.check(Skills.kind_of(groove) == "carve", "grooving is the Carving skill")
	var tr: Dictionary = Traps.cfg().get("bone_hook_line", {})
	var gl: Dictionary = Traps.cfg().get("gorge_line", {})
	var cu: Dictionary = Traps.cfg().get("copper_hook_line", {})
	var bt := float(tr.get("catch", {}).get("trout", 0.0))
	t.check(bool(tr.get("water", false)) and bt > float(gl.get("catch", {}).get("trout", 0.0)) and bt < float(cu.get("catch", {}).get("trout", 0.0)),
		"a bone hook and line is a water trap between a gorge and a copper hook")
	for it in ["burin", "antler_blank", "bone_fishhook", "bone_hook_line"]:
		t.check(BlockTextures.icon(it) != null, "%s has an icon" % it)
		t.check(VoxelItems.has_model(it) and VoxelItems.mesh(it) != null, "%s lies on the ground as a voxel model" % it)


static func _material(st: Dictionary) -> String:
	for p in st.get("state", {}).get("parts", []):
		if str(p.get("role", "")) == "bone_tool":
			return str(p.get("material", ""))
	return ""


## Lay `item`, choose `recipe` and work it through carrying `kept` (the
## stacks the stages need in hand, such as the burin); returns the stack made.
static func _make(t, a: GameAuthority, site: Vector3i, item: String, recipe: String, kept: Array) -> Dictionary:
	t._clear_inv()
	a.give(1, item, 1)
	a.give(1, "hammerstone", 1)
	for st in kept:
		a.give_stack(1, (st as Dictionary).duplicate(true))
	if recipe == "bone_hook_line":
		a.give(1, "cordage", 1)
	t._select(item)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, recipe)
	t.check(cr.get("ok", false), "%s chosen on the stone (%s %s)" % [recipe, pr.get("reason", ""), cr.get("reason", "")])
	var r: Dictionary = t._work_with(wid, TOOLS)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	t.check(r.get("completed", false), "%s worked to the end (%s)" % [recipe, r.get("reason", "")])
	var st: Dictionary = r.get("output", {})
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))
	return st
