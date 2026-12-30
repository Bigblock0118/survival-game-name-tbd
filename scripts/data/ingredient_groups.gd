class_name IngredientGroups
## The choices several recipe steps share (data/ingredient_groups.json;
## docs/design/ingredient-groups.md). A step writes "any_of": {"glue": 1} and
## GameData turns it into the "uses" and "alt" it stands for as it loads, so
## nothing else reads the groups.

const PATH := "res://data/ingredient_groups.json"


## Expand every "any_of" in the parsed recipes with `groups` ({name: [{item,
## and what that choice carries}]}).
static func expand(rc: Dictionary, groups: Dictionary, errors: Array[String]) -> void:
	var recipes: Dictionary = rc.get("recipes", {})
	for id in recipes:
		if typeof(recipes[id]) != TYPE_DICTIONARY:
			continue
		for stage in recipes[id].get("stages", []):
			if typeof(stage) == TYPE_DICTIONARY and stage.has("any_of"):
				_expand_stage(stage, groups, "data/recipes: %s" % id, errors)


static func _expand_stage(stage: Dictionary, groups: Dictionary, where: String, errors: Array[String]) -> void:
	var want = stage["any_of"]
	if typeof(want) != TYPE_DICTIONARY or (want as Dictionary).size() != 1:
		errors.append("%s: 'any_of' names one group and how many, such as {\"glue\": 1}" % where)
		return
	var group: String = (want as Dictionary).keys()[0]
	var choices = groups.get(group)
	if typeof(choices) != TYPE_ARRAY or (choices as Array).size() < 2:
		errors.append("%s: no ingredient group '%s' with two or more choices" % [where, group])
		return
	if stage.has("uses") or stage.has("alt"):
		errors.append("%s: a step has 'any_of' or its own 'uses' and 'alt', not both" % where)
		return
	var n = want[group]
	var alts := []
	for i in (choices as Array).size():
		var choice: Dictionary = (choices as Array)[i]
		var row := choice.duplicate(true)
		row.erase("item")
		row["uses"] = {str(choice.get("item", "")): n}
		if i == 0:
			if row.size() > 1:
				errors.append("data/ingredient_groups.json: the first choice of '%s' is the plain one and carries no flag or bonus" % group)
			stage["uses"] = row["uses"]
		else:
			alts.append(row)
	stage["alt"] = alts
	stage.erase("any_of")
