extends RefCounted
## Smoke checks for the recipe files (data/recipes/*.json, DataParts) and the
## one check of what a recipe needs (RecipeRequirements; Block, 2026-12-28).
## A found step.

const TMP := "user://smoke_recipe_files/"


static func run(t) -> void:
	print("-- Recipe files by goal, one check of what a recipe needs")
	_live(t)
	_order(t)
	_agree(t)
	_steps(t)


## The game's own files: every recipe is in the file of its goal, and the ones
## from before the split keep their order.
static func _live(t) -> void:
	var errors: Array[String] = []
	var rc := DataParts.read("res://data/recipes.json", errors)
	t.check((rc["recipes"] as Dictionary).is_empty(), "data/recipes.json holds only what recipes share")
	var order: Array = rc["order"]
	DataParts.merge_recipes(rc, errors)
	DataParts.order_recipes(rc, errors)
	t.check(errors.is_empty(), "the recipe files merge with no errors %s" % str(errors))
	t.check((rc["recipes"] as Dictionary).size() >= 500 and (rc["recipes"] as Dictionary).keys().slice(0, order.size()) == order,
		"the older recipes come first, in their old order")
	t.check(order.all(func(id): return GameData.recipes().has(id)), "the game has every one of them")


static func _order(t) -> void:
	DirAccess.make_dir_recursive_absolute(TMP)
	_write("a.json", {"recipes": {"r_two": {"n": 2}, "r_new": {"n": 9}}})
	_write("b.json", {"recipes": {"r_one": {"n": 1}, "r_two": {"n": 3}}})
	var errors: Array[String] = []
	var rc := {"recipes": {}, "order": ["r_one", "r_two", "r_gone"]}
	DataParts.merge_recipes(rc, errors, TMP)
	DataParts.order_recipes(rc, errors)
	t.check((rc["recipes"] as Dictionary).keys() == ["r_one", "r_two", "r_new"], "listed recipes come in their order, a new one after them %s" % str(rc["recipes"].keys()))
	t.check(int(rc["recipes"]["r_two"]["n"]) == 2 and errors.any(func(e: String) -> bool: return e.contains("recipes 'r_two' is defined twice")),
		"a recipe in two files is an error, and the first stays")
	t.check(errors.any(func(e: String) -> bool: return e.contains("'order' names 'r_gone'")) and errors.size() == 2, "so is a line in the order with no recipe %s" % str(errors))
	for f in ["a.json", "b.json"]:
		DirAccess.remove_absolute(TMP + f)
	DirAccess.remove_absolute(TMP)


static func _write(name: String, d: Dictionary) -> void:
	var f := FileAccess.open(TMP + name, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


## The pick list and choosing give the same answer for every recipe on every
## surface it can be laid on, and every refusal has words.
static func _agree(t) -> void:
	var differ := PackedStringArray()
	var silent := PackedStringArray()
	var yes := 0
	for rid in GameData.recipes():
		var item := str(GameData.recipe(rid)["input"])
		for surface in GameData.surfaces():
			var wp := {"src": {"item": item, "count": 1, "q": 50.0, "state": {}}, "surface": surface, "recipe": "", "stage": 0, "hits": 0, "mistakes": 0}
			var can := CraftChoices.choosable(wp, rid)
			var no := RecipeRequirements.stock(rid, wp["src"], str(surface))
			if can != no.is_empty():
				differ.append("%s on %s" % [rid, surface])
			if not no.is_empty() and (str(no["short"]) == "" or str(no["say"]) == "" or Crafting.choose(wp.duplicate(true), rid) != str(no["say"])):
				silent.append("%s on %s" % [rid, surface])
			yes += int(can)
	t.check(differ.is_empty() and yes > 300, "the pick list and choosing agree on every recipe (%d can be made; differ: %s)" % [yes, ", ".join(differ.slice(0, 5))])
	t.check(silent.is_empty(), "every refusal says why, the same in both (%s)" % ", ".join(silent.slice(0, 5)))


## What stops one step: the tool first, then a fire, then the parts.
static func _steps(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	var here: Vector3 = a.players[1]["pos"]
	var far := here + Vector3(0, 300, 0)   # no fire up there
	var sg := {"verb": "Seal it", "tool": "knap", "fire": true, "uses": {"cordage": 2}, "hits": 1, "seconds": 0.5}
	var ground := RecipeRequirements.GROUND
	var no := RecipeRequirements.stage(a, 1, {}, sg, ground, far)
	t.check(str(no.get("code", "")) == "tool" and str(no["say"]).begins_with("Hold ") and str(no["say"]).ends_with(" to seal it."), "no tool: %s" % str(no.get("say", "")))
	no = RecipeRequirements.stage(a, 1, {}, sg, RecipeRequirements.HANDS, far)
	t.check(str(no.get("say", "")).begins_with("You need ") and str(no["say"]).contains(" on you to seal it"), "in the hands any carried tool does: %s" % str(no.get("say", "")))
	a.give(1, "hammerstone", 1)
	no = RecipeRequirements.stage(a, 1, {}, sg, ground, far)
	t.check(str(no.get("code", "")) == "fire", "then a fire: %s" % str(no.get("say", "")))
	no = RecipeRequirements.stage(a, 1, {}, sg, ground, far, ["fire"])
	t.check(str(no.get("code", "")) == "parts" and str(no["say"]) == "You need 2 more cordage to seal it.", "then the parts: %s" % str(no.get("say", "")))
	a.give(1, "cordage", 2)
	t.check(RecipeRequirements.stage_say(a, 1, {}, sg, ground, far, ["fire"]) == "", "and with all of it, nothing stops it")
	t._clear_inv()
