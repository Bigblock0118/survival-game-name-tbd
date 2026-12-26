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
	var want: Array = (GameData.recipe("axe_head")["stones"] as Array).duplicate()   # limestone cobbles don't knap, granite does, roughly (Block, 2026-12-26)
	want.sort()
	t.check(stones == want, "a stone axe head ranks exactly the stones that knap (got %s)" % [stones])
	# Chopping heads count toughness (Block, question 3130): quartzite and
	# basalt beat flint and chert for an axe, flint stays best for a blade.
	t.check(str(head[0]["mat"]) == "quartzite" and str(head[1]["mat"]) == "basalt", "quartzite then basalt rank best for a stone axe head (got %s)" % [_mats(head)])
	t.check(MaterialAdvice.rank_of(head, "flint") > 2 and MaterialAdvice.rank_of(head, "obsidian") == head.size(), "flint ranks below them for an axe, obsidian last")
	var blade := MaterialAdvice.ranked("stone_knife", 0)
	t.check(str(blade[0]["mat"]) == "flint", "flint still ranks best for a knife's blade")
	for id in ["stone_hand_axe", "hafted_stone_axe", "hafted_stone_adze", "stone_axe_head", "ground_adze_head", "copper_axe"]:
		t.check(str((GameData.item(id)["parts"] as Array)[0]["role"]) == "chopping_edge", "%s's head is a chopping edge" % id)
	var tough := Quality.make_stack("hafted_stone_axe", 1, [{"material": "quartzite", "condition": "sound"}])
	var chert_axe := Quality.make_stack("hafted_stone_axe", 1)
	t.check(ToolDefs.edge_mult(tough) > 1.2 and absf(ToolDefs.edge_mult(chert_axe) - 1.0) < 0.001, "a quartzite axe head outlasts chert's, which stays the measure")
	t.check(Durability.max_of(tough) > Durability.max_of(chert_axe), "a quartzite axe lasts more uses than a chert one")
	# An axe saved before the role changed still finds its edge.
	var old_axe := Quality.make_stack("hafted_stone_axe", 1, [{"material": "obsidian", "condition": "sound"}])
	old_axe["state"]["parts"][0]["role"] = "cutting_edge"
	t.check(ToolDefs.edge_material(old_axe) == "obsidian", "an axe saved with a cutting-edge head still wears by its stone")
	# Special uses by rule (Block, question 3445): ash ranks with yew for bow limbs and shafts.
	var ash_limb := Quality.suitability("ash", "seasoned", "bow_limb")
	var yew_limb := Quality.suitability("yew", "seasoned", "bow_limb")
	var oak_limb := Quality.suitability("oak", "seasoned", "bow_limb")
	var ash_shaft := Quality.suitability("ash", "seasoned", "shaft")
	var yew_shaft := Quality.suitability("yew", "seasoned", "shaft")
	t.check(ash_limb >= yew_limb and ash_shaft >= yew_shaft and ash_limb > oak_limb, "ash ranks with yew for a bow limb and a spear shaft (ash %.1f, yew %.1f, oak %.1f)" % [ash_limb, yew_limb, oak_limb])
	t.check(GameData.role("haft").get("special", {}).is_empty() and GameData.role("bow_limb").get("special", {}).has("ash"), "ash's special use is listed only for bow limbs and shafts, not hafts")
	t.check(Crafting.edge_category("copper_axe") == "metal" and StoneLooks.recolours("stone_hand_axe", "flint"), "chopping heads still count as edges for metal recipes and stone looks")
	for i in head.size() - 1:
		t.check(float(head[i]["q"]) >= float(head[i + 1]["q"]), "head ranking is best first (%s)" % head[i]["mat"])
	# The ranking matches what Quality really gives a part of that material.
	for e in head:
		t.check(absf(float(e["q"]) - Quality.suitability(str(e["mat"]), "sound", "chopping_edge")) < 0.01, "%s scores as Quality does" % e["mat"])
	# Edge life follows the tool's real durability factor.
	var obs: Dictionary = head[MaterialAdvice.rank_of(head, "obsidian") - 1]
	var obs_axe := Quality.make_stack("hafted_stone_axe", 1, [{"material": "obsidian", "condition": "sound"}])
	t.check(absf(float(obs["edge"]) - ToolDefs.edge_mult(obs_axe)) < 0.001, "obsidian's edge life matches the axe's durability factor")
	# Hafts are woods, bindings only the fibres cordage is really made from.
	var haft := _mats(MaterialAdvice.ranked("hafted_stone_axe", 1))
	t.check(haft.size() == 17 and haft[0] == "yew", "a haft ranks the 17 woods, yew first (got %s)" % [haft])
	var bind := _mats(MaterialAdvice.ranked("hafted_stone_axe", 2))
	t.check(bind.has("sinew") and bind.has("nettle") and not bind.has("sphagnum") and not bind.has("mullein"), "bindings list cordage fibres, not moss or tinder (got %s)" % [bind])
	# A cast copper head is always copper: no stone list.
	t.check(not MaterialAdvice.is_choice(MaterialAdvice.ranked("copper_axe", 0)), "a copper axe head offers no choice of material")
	t.check(not _plain(GuideBook._item_text("copper_axe")).contains("Flint"), "the copper axe's page lists no stones")
	# Hammerstones come in the cobble stones only.
	var ham := _mats(MaterialAdvice.ranked("hammerstone", 0))
	t.check(ham.has("granite") and not ham.has("mussel_shell") and not ham.has("obsidian") and not ham.has("limestone"),
		"hammerstones rank the hard cobble stones only, not limestone (Block, 2026-12-25; got %s)" % [ham])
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
	t.check(yew.contains("haft") and yew.contains("the best of 17 woods"), "a yew stick says it is the best wood for hafts (got %s)" % yew)
	var basalt := "\n".join(MaterialAdvice.describe(Quality.make_stack("chert_nodule", 1, [{"material": "basalt", "condition": "sound"}])))
	t.check(basalt.contains("chopping edge") and basalt.contains("quartzite is best") and basalt.contains("flint is best"), "a basalt knapping stone ranks for axes and blades (got %s)" % basalt)
	var axe := "\n".join(MaterialAdvice.describe(Quality.make_stack("hafted_stone_axe", 1)))
	t.check(axe.contains("Haft: birch") and axe.contains("yew is best"), "a birch-hafted axe says yew is the best haft (got %s)" % axe)
	var plain_id := ""
	for id in GameData.items():
		if (GameData.item(id).get("parts", []) as Array).is_empty():
			plain_id = id
			break
	t.check(MaterialAdvice.describe(Quality.make_stack(plain_id, 1)).is_empty(), "an item without parts says nothing about materials (%s)" % plain_id)
	# The knapping list: how good this stone is for the picked piece.
	var line := MaterialAdvice.pick_line("hand_axe", Quality.make_stack("chert_nodule", 1, [{"material": "flint", "condition": "sound"}]))
	t.check(line.begins_with("This flint:") and line.contains("quartzite is best"), "the knapping list says a flint hand axe isn't the best (got %s)" % line)
	t.check(MaterialAdvice.pick_line("hand_axe", Quality.make_stack("chert_nodule", 1, [{"material": "quartzite", "condition": "sound"}])).contains("the best of"), "the knapping list says quartzite is the best stone for a hand axe")
	# The crosshair box's one line (Block, question 3131).
	t.check(MaterialAdvice.tree_line("yew").begins_with("Yew: the best wood for"), "looking at a yew says it is the best wood (got %s)" % MaterialAdvice.tree_line("yew"))
	t.check(MaterialAdvice.tree_line("birch").contains("yew is best"), "looking at a birch names the better wood (got %s)" % MaterialAdvice.tree_line("birch"))
	var q_line := MaterialAdvice.stock_line(Quality.make_stack("chert_nodule", 1, [{"material": "quartzite", "condition": "sound"}]))
	t.check(q_line == "Quartzite: the best stone for axes", "a quartzite stone on the ground says it is the best for axes (got %s)" % q_line)
	# Warmed behind the loading screen: the first look while playing builds nothing (the Low walk check's 340 ms frame, 2026-12-23).
	Engine.remove_meta(MaterialAdvice.CACHE)
	MaterialAdvice.warm()
	var warm_cache: Dictionary = Engine.get_meta(MaterialAdvice.CACHE)
	t.check(warm_cache.has("targets") or warm_cache.has("roles"), "warm() builds the role tables")
	t.check(warm_cache.has("tree|yew") and warm_cache["tree|yew"] == MaterialAdvice.tree_line("yew"), "warm() has every wood's crosshair line ready")
	var qstack := Quality.make_stack("chert_nodule", 1, [{"material": "quartzite", "condition": "sound"}])
	MaterialAdvice.stock_line(qstack)
	var keys_before: int = (Engine.get_meta(MaterialAdvice.CACHE) as Dictionary).size()
	MaterialAdvice.stock_line(qstack)
	MaterialAdvice.tree_line("birch")
	t.check((Engine.get_meta(MaterialAdvice.CACHE) as Dictionary).size() == keys_before, "a second look at the same stone or a wood adds nothing to the cache")
	t.check(MaterialAdvice.stock_line(Quality.make_stack("chert_nodule", 1, [{"material": "obsidian", "condition": "sound"}])).contains("of 7 stones"), "obsidian ranks among the knapping stones only")
	t.check(MaterialAdvice.stock_line(Quality.make_stack("stone_hand_axe", 1)) == "", "a finished tool on the ground gets no stock line")
