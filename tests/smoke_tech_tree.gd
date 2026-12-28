extends RefCounted
## Smoke checks for the field guide's tech tree (asked for by Kyle,
## 2026-12-24; TechTree, the guide's "Your tech tree" page). Run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- progression aids: tech tree")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved_j = p.get("journal", null)
	var saved_k = p.get("known", null)
	t._clear_inv()
	a.inventory(1)["back"][0] = null
	p["journal"] = []
	p["known"] = {}
	t.check(TechTree.known(a, 1).is_empty() and TechTree.page_text(a, 1).contains("Nothing found yet"),
		"with nothing found the tree says to pick something up")
	var g := TechTree.graph()
	t.check(g["needs"].has("hafted_stone_axe") and not g["needs"].has("reedge_hafted_axe"),
		"the tree holds made recipes, not repairs")
	t.check(not TechTree.revealed({}).has("hafted_stone_axe"), "a recipe is hidden before anything it needs is found")
	# Getting an axe head opens the hafted axe's branch.
	a.give(1, "stone_axe_head", 1)
	t.check(bool(p["known"].get("stone_axe_head", false)), "something landing in the inventory is remembered")
	var kn := TechTree.known(a, 1)
	t.check(TechTree.revealed(kn).has("hafted_stone_axe"), "an axe head opens the hafted stone axe in the tree")
	var miss := TechTree.missing("hafted_stone_axe", kn)
	t.check(not miss.is_empty() and not TechTree.unlocked(kn).has("hafted_stone_axe"),
		"the hafted axe stays locked while its other needs are unknown (%s)" % [miss])
	t.check(TechTree.page_text(a, 1).contains("???") or TechTree.page_text(a, 1).contains("needs "),
		"unknown needs show as ??? or a count")
	# Come across the rest: it unlocks.
	t._clear_inv()
	for id in miss:
		TechTree.learn(a, 1, id)
	kn = TechTree.known(a, 1)
	t.check(kn.has("stone_axe_head"), "things found stay known once dropped")
	t.check(TechTree.unlocked(kn).has("hafted_stone_axe"), "the hafted axe unlocks once everything it needs is found")
	var page := TechTree.page_text(a, 1)
	t.check(page.contains("Unlocked, not made yet") and page.contains("recipe:hafted_stone_axe"),
		"the page lists the unlocked hafted axe with a link to its recipe")
	Journal.made(a, 1, "hafted_stone_axe")
	page = TechTree.page_text(a, 1)
	t.check(page.contains("[b]Made[/b]"), "something made moves under Made")
	# The journal of an older world counts too.
	p["known"] = {}
	t.check(TechTree.known(a, 1).has("hafted_stone_axe"), "what the journal noted as made counts as found")
	# The guide shows the page.
	var gp := GuidePanel.new()
	gp.setup()
	gp.tech_text = func() -> String: return TechTree.page_text(a, 1)
	gp._fill_tree()
	gp.open_page(GuidePanel.TECH)
	t.check(gp.current_page() == GuidePanel.TECH and gp.shown_text().contains("recipes unlocked"), "the field guide shows the tech tree page")
	gp.follow("recipe:hafted_stone_axe")
	t.check(gp.current_page() == "recipe:hafted_stone_axe", "a tree link opens its recipe page")
	gp.free()
	t._clear_inv()
	if saved_j == null:
		p.erase("journal")
	else:
		p["journal"] = saved_j
	if saved_k == null:
		p.erase("known")
	else:
		p["known"] = saved_k
