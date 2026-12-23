extends RefCounted
## Copper path polish (asked for by Block, 2026-12-18): crushed ore, picked
## ore and fireclay lie on the ground as voxel models like the rest of the
## path; item pages and the craft panel say what an item leads to when its
## uses are out in the world (smelting, washing, casting, firing, grinding,
## furnaces); "Best materials" lists only materials the item can really be.
## Own file so parallel branches don't collide in smoke_test.gd.


static func _plain(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(s, "", true)


static func run(t) -> void:
	print("-- Copper path polish: ground models, Leads to lines, best materials")
	for id in ["crushed_ore", "picked_ore", "fireclay"]:
		t.check(VoxelItems.has_model(id) and not VoxelItems.boxes(id).is_empty(), "%s lies on the ground as a voxel model" % id)
	# Leads to: every copper path item used outside recipes says where it goes.
	var want := {"crushed_ore": "malachite grains", "picked_ore": "copper", "malachite_grains": "copper", "native_copper": "copper",
		"copper_cake": "copper", "charcoal": "molten copper", "crucible": "molten copper", "axe_mould": "cast copper flat axe head",
		"unfired_crucible": "fireclay crucible", "leather_bellows": "a hotter fire", "furnace_lining": "a bowl furnace",
		"tuyere": "a stronger blast", "furnace_shaft": "a shaft furnace"}
	for id in want:
		var names := []
		for u in WorldUses.leads(id):
			names.append(str(u["name"]))
		t.check(names.has(want[id]), "%s leads to %s (got %s)" % [id, want[id], names])
		var page := _plain(GuideBook._item_text(id))
		t.check(page.contains("Leads to:"), "%s's guide page has a Leads to line" % id)
	t.check(WorldUses.leads("stick").is_empty(), "a plain stick has no world uses listed")
	# Every clay mould and every metal mould names its cast.
	for id in GameData.items():
		if Smelting.is_mould(id):
			var casts := str(GameData.item(id)["mould"]["casts"])
			t.check(_plain(WorldUses.sentence(id)).contains(ItemDefs.item_name(casts).to_lower()), "%s's Leads to names its cast %s" % [id, casts])
	# Crushed ore's Leads to line names the washed grains (crushing moved to the
	# crushing stone, question 1485, so there is no crush recipe any more).
	t.check(_plain(WorldUses.sentence("crushed_ore")).contains("malachite grains"), "crushed ore's Leads to names malachite grains")
	# The inventory details show the same line.
	t.check(_plain("\n".join(ItemUses.describe("picked_ore", "#000000"))).contains("Smelted to copper"), "picked ore's inventory details say it is smelted")
	# Best materials: a cast head is always copper, a stone mould always sandstone,
	# a crucible always clay, so none of them lists others.
	for id in ["cast_axe_head", "cast_pick_head", "crucible", "unfired_crucible", "furnace_lining"]:
		t.check(not GuideBook._item_text(id).contains("Best materials"), "%s lists no odd best materials" % id)
	# A flat axe mould is carved sandstone or pit-fired clay (question 652), so
	# since the 2026-12-23 best materials pass it ranks just those two.
	var mould := MaterialAdvice.ranked("axe_mould", 0)
	var mould_mats := []
	for e in mould:
		mould_mats.append(str(e["mat"]))
	mould_mats.sort()
	t.check(mould_mats == ["clay", "sandstone"], "the axe mould ranks only clay and sandstone (got %s)" % [mould_mats])
	var stick := _plain(GuideBook._item_text("stick"))
	t.check(stick.contains("Best materials") and stick.contains("Oak"), "a stick still lists the woods to look for")
	t.check(not _plain(GuideBook._item_text("unfired_pot")).contains("Soil"), "a clay pot doesn't list soil as a material")
	t.check(GuideBook.tool_uses("copper_tongs") != "", "copper tongs say what they do")
