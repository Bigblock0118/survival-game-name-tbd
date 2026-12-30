extends RefCounted
## The ingredient groups (data/ingredient_groups.json, IngredientGroups): every
## choice is a real item or a liquid that stands in for one, an "any_of" step loads as "uses" and "alt", and a
## wrong one is refused.


static func run(t) -> void:
	print("-- ingredient groups stand for their choices in recipes")
	var errors: Array[String] = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(IngredientGroups.PATH))
	var groups: Dictionary = file["groups"]
	var unknown := PackedStringArray()
	for g in groups:
		for choice in groups[g]:
			var id := str(choice["item"])
			if not GameData.has_item(id) and not LiquidUses.is_use(id):   # honey is poured, not held
				unknown.append(id)
	t.check(unknown.is_empty(), "every choice in every group is an item or a liquid that stands in (%s)" % ", ".join(unknown))
	var rc := {"recipes": {"probe": {"stages": [{"verb": "Glue it", "any_of": {"glue": 2}}]}}}
	IngredientGroups.expand(rc, groups, errors)
	var stage: Dictionary = rc["recipes"]["probe"]["stages"][0]
	t.check(errors.is_empty() and not stage.has("any_of") and stage["uses"] == {"spruce_pitch": 2}
		and stage["alt"].size() == 3 and stage["alt"][0] == {"uses": {"birch_tar": 2}, "glue": 1.15},
		"a step naming a group loads with its first choice as 'uses' and the rest as 'alt'")
	for bad in [{"any_of": {"nothing_here": 1}}, {"any_of": {"glue": 1}, "uses": {"cordage": 1}}, {"any_of": "glue"}]:
		errors.clear()
		IngredientGroups.expand({"recipes": {"probe": {"stages": [bad.duplicate(true)]}}}, groups, errors)
		t.check(errors.size() == 1, "refused with one reason: %s" % JSON.stringify(bad))
	var axe: Dictionary = GameData.recipe("hafted_stone_axe")
	var offered := 0
	for s in axe["stages"]:
		if s.has("alt"):
			offered += s["alt"].size()
	t.check(offered == 4, "the hafted stone axe still offers three other glues and copper wire (%d)" % offered)
