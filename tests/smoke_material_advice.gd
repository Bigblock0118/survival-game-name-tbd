extends RefCounted
## Which materials work best for which tools (asked for by Block, 2026-12-23):
## every tool part ranks only the materials it can really be made of, the
## field guide item pages list each part, the "Choosing materials" page has
## the table, the inventory details say how stock and tools rank, and the
## knapping and carving list says how good the stone or wood in front of you is.
## Own file so parallel branches don't collide in smoke_test.gd.


static func _plain(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(s, "", true)


static func _mats(r: Array) -> Array:
	var out := []
	for e in r:
		out.append(str(e["mat"]))
	return out


static func run(t) -> void:
	print("-- Material advice: best materials for each tool part")
	# A knapped head can be any knapping stone and nothing else.
	var head := MaterialAdvice.ranked("hafted_stone_axe", 0)
	var stones := _mats(head)
	stones.sort()
	var want: Array = (GameData.item("chert_nodule")["by_material"] as Dictionary).keys()
	want.sort()
	t.check(stones == want, "a stone axe head ranks exactly the knapping stones (got %s)" % [stones])
	t.check(str(head[0]["mat"]) == "flint", "flint ranks best for a stone axe head")
	for i in head.size() - 1:
		t.check(float(head[i]["q"]) >= float(head[i + 1]["q"]), "head ranking is best first (%s)" % head[i]["mat"])
	# The ranking matches what Quality really gives a part of that material.
	for e in head:
		t.check(absf(float(e["q"]) - Quality.suitability(str(e["mat"]), "sound", "cutting_edge")) < 0.01, "%s scores as Quality does" % e["mat"])
	# Edge life follows the tool's real durability factor.
	var obs: Dictionary = head[MaterialAdvice.rank_of(head, "obsidian") - 1]
	var obs_axe := Quality.make_stack("hafted_stone_axe", 1, [{"material": "obsidian", "condition": "sound"}])
	t.check(absf(float(obs["edge"]) - ToolDefs.edge_mult(obs_axe)) < 0.001, "obsidian's edge life matches the axe's durability factor")
	# Hafts are woods, bindings only the fibres cordage is really made from.
	var haft := _mats(MaterialAdvice.ranked("hafted_stone_axe", 1))
	t.check(haft.size() == 8 and haft[0] == "yew", "a haft ranks the 8 woods, yew first (got %s)" % [haft])
	var bind := _mats(MaterialAdvice.ranked("hafted_stone_axe", 2))
	t.check(bind.has("sinew") and bind.has("nettle") and not bind.has("sphagnum") and not bind.has("mullein"), "bindings list cordage fibres, not moss or tinder (got %s)" % [bind])
	# A cast copper head is always copper: no stone list.
	t.check(not MaterialAdvice.is_choice(MaterialAdvice.ranked("copper_axe", 0)), "a copper axe head offers no choice of material")
	t.check(not _plain(GuideBook._item_text("copper_axe")).contains("Flint"), "the copper axe's page lists no stones")
	# Hammerstones come in the cobble stones only.
	var ham := _mats(MaterialAdvice.ranked("hammerstone", 0))
	t.check(ham.has("granite") and not ham.has("mussel_shell") and not ham.has("obsidian"), "hammerstones rank cobble stones only (got %s)" % [ham])
	# Guide pages: a multi-part tool lists every part, and says where to read more.
	var page := _plain(GuideBook._item_text("hafted_stone_axe"))
	t.check(page.contains("Best materials") and page.contains("Head:") and page.contains("Haft:") and page.contains("Binding:"), "the hafted axe's page lists the best materials for every part")
	t.check(page.contains("Edge lasts"), "the hafted axe's page gives edge life")
	var hand := _plain(GuideBook._item_text("stone_hand_axe"))
	t.check(hand.contains("tops out at quality 70"), "the hand axe's page says the stage ceiling evens out the best stones")
	t.check(GuideBook.exists("entry:materials"), "the field guide has a Choosing materials page")
	var table := _plain(GuideBook.expand("{auto:materials}"))
	for role in ["Cutting edge", "Haft", "Binding", "Bow limb", "Striking stone"]:
		t.check(table.contains(role), "the materials table ranks %s" % role)
	# Inventory details: stock says what it is good for and how it ranks.
	var yew := "\n".join(MaterialAdvice.describe(Quality.make_stack("stick", 1, [{"material": "yew", "condition": "seasoned"}])))
	t.check(yew.contains("haft") and yew.contains("the best of 8 woods"), "a yew stick says it is the best wood for hafts (got %s)" % yew)
	var basalt := "\n".join(MaterialAdvice.describe(Quality.make_stack("chert_nodule", 1, [{"material": "basalt", "condition": "sound"}])))
	t.check(basalt.contains("cutting edge") and basalt.contains("flint is best"), "a basalt knapping stone says flint is the best edge (got %s)" % basalt)
	var axe := "\n".join(MaterialAdvice.describe(Quality.make_stack("hafted_stone_axe", 1)))
	t.check(axe.contains("Haft: birch") and axe.contains("yew is best"), "a birch-hafted axe says yew is the best haft (got %s)" % axe)
	var plain_id := ""
	for id in GameData.items():
		if (GameData.item(id).get("parts", []) as Array).is_empty():
			plain_id = id
			break
	t.check(MaterialAdvice.describe(Quality.make_stack(plain_id, 1)).is_empty(), "an item without parts says nothing about materials (%s)" % plain_id)
	# The knapping list: how good this stone is for the picked piece.
	var line := MaterialAdvice.pick_line("hand_axe", Quality.make_stack("chert_nodule", 1, [{"material": "basalt", "condition": "sound"}]))
	t.check(line.begins_with("This basalt:") and line.contains("flint is best"), "the knapping list says how a basalt hand axe ranks (got %s)" % line)
	t.check(MaterialAdvice.pick_line("hand_axe", Quality.make_stack("chert_nodule", 1, [{"material": "flint", "condition": "sound"}])).contains("the best of"), "the knapping list says flint is the best stone")
