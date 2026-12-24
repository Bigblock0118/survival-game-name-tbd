extends RefCounted
## Smoke check for data-only mods (`Mods`; Block, 2026-12-24;
## docs/design/mods.md): a mods folder with a good mod and several broken
## ones. The good one's item, recipe, guide page and icon load; each broken
## one is left out whole with its reason, and the game's own data is
## untouched; the mods count in the co-op data fingerprint. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.

const DIR := "user://smoke_mods/"


static func run(t) -> void:
	print("-- data-only mods (Mods)")
	var plain_items := GameData.items().size()
	var keep_rule = TallGrass.cfg().get("clear_to_place", true)   # the setup's, which a reload reads back in
	var plain_print := _print()
	_clear(DIR)
	_good(DIR + "a_good/")
	_write(DIR + "b_clash/items.json", {"items": {"stick": {"name": "Another stick", "category": "bulk", "material": "soil", "weight": 1, "stack": 1}}})
	DirAccess.make_dir_recursive_absolute(DIR + "c_broken")
	var f := FileAccess.open(DIR + "c_broken/recipes.json", FileAccess.WRITE)
	f.store_string("{\"recipes\": {")
	f.close()
	_write(DIR + "d_bad_recipe/recipes.json", {"recipes": {"smoke_mod_nothing": {"name": "Makes nothing", "input": "stick",
		"output": "smoke_mod_no_such_item", "count": 1, "kind": "steps", "verb": "Wave it", "tool": "", "hits": 1, "seconds": 0.5,
		"surfaces": {"stone": 1.0, "wood": 1.0, "ground": 1.0}, "parts": [{"from": "input"}]}}})
	_write(DIR + "e_twice/items.json", {"items": {"smoke_mod_hook": {"name": "Hook again", "category": "bulk", "material": "soil", "weight": 1, "stack": 1}}})
	_write(DIR + "f_icon/items.json", {"items": {"smoke_mod_other": {"name": "Other", "category": "bulk", "material": "soil", "weight": 1, "stack": 1}}})
	_write(DIR + "f_icon/textures.json", {"items": {"stick": "icons/stick"}})
	DirAccess.make_dir_recursive_absolute(DIR + "_off")
	_write(DIR + "_off/items.json", {"items": {"smoke_mod_off": {"name": "Off", "category": "bulk", "material": "soil", "weight": 1, "stack": 1}}})
	Mods.use_root(DIR)
	t.check(Mods.found() == (["a_good", "b_clash", "c_broken", "d_bad_recipe", "e_twice", "f_icon"] as Array[String]),
		"mods: every mod folder is found, in name order; one starting with _ is off (%s)" % str(Mods.found()))
	GameData.reload_data()
	BlockTextures.reload_textures()
	CoopBuild.forget()
	var warned: Array[String] = t.script_errors.take()
	t.check(warned.size() == 5 and warned.all(func(w: String) -> bool: return w.contains("GameData: Mod ")),
		"mods: each mod left out is a warning in the log (%d)" % warned.size())
	t.check(Mods.loaded() == (["a_good"] as Array[String]), "mods: only the good mod is loaded (%s)" % str(Mods.loaded()))
	t.check(GameData.errors().is_empty(), "mods: mods left out leave no game data errors %s" % str(GameData.errors()))
	var sk := Mods.skipped()
	t.check(_says(sk, "b_clash", "items 'stick' is defined twice (also in data/items.json)"),
		"mods: an item id the game has leaves the mod out (%s)" % str(sk.get("b_clash")))
	t.check(_says(sk, "c_broken", "mods/c_broken/recipes.json line"), "mods: a file that doesn't parse leaves the mod out (%s)" % str(sk.get("c_broken")))
	t.check(_says(sk, "d_bad_recipe", "recipe smoke_mod_nothing: unknown input or output item"),
		"mods: a recipe the game's checks refuse leaves the mod out, with the check's words (%s)" % str(sk.get("d_bad_recipe")))
	t.check(_says(sk, "e_twice", "items 'smoke_mod_hook' is defined twice (also in mods/a_good/items.json)"),
		"mods: an id an earlier mod defined leaves the later mod out (%s)" % str(sk.get("e_twice")))
	t.check(_says(sk, "f_icon", "isn't one of this mod's items"), "mods: an icon for an item that isn't the mod's own leaves it out (%s)" % str(sk.get("f_icon")))
	t.check(not GameData.has_item("smoke_mod_other") and String(GameData.items()["stick"]["name"]) == "Stick",
		"mods: nothing of a mod left out goes in, and the game's own item is unchanged")
	t.check(GameData.has_item("smoke_mod_hook") and GameData.items().size() == plain_items + 1,
		"mods: the good mod's item is in, and only it (%d of %d)" % [GameData.items().size(), plain_items + 1])
	t.check(GameData.recipe("smoke_mod_hook_from_stick").get("output", "") == "smoke_mod_hook" and GameData.recipes_making("smoke_mod_hook").size() == 1,
		"mods: the good mod's recipe is in and makes its item")
	t.check(_page(GameData.guide_chapters(), "start", "smoke_mod_page") and _chapter(GameData.guide_chapters(), "smoke_mod_chapter"),
		"mods: the good mod's pages join a chapter the game has and start a new one")
	var tex := BlockTextures.icon("smoke_mod_hook")
	t.check(tex != null and tex.get_width() == 64, "mods: the good mod's icon is drawn from its own picture")
	t.check(not BlockTextures.errors().any(func(e: String) -> bool: return e.contains("smoke_mod")), "mods: the mod's icon gives no texture errors %s" % str(BlockTextures.errors()))
	var problems := Mods.problems()
	t.check(problems.size() == 5 and problems[0].begins_with("Mod b_clash left out: "),
		"mods: each mod left out gets one line with its shown name and why (%s)" % str(problems))
	t.check(Mods.status_line().begins_with("Mods: Smoke good mod\nMod b_clash left out"), "mods: the start screen's lines name the mods loaded and those left out")
	# Co-op: the mods count in the data fingerprint.
	var with_mod := _print()
	t.check(with_mod != plain_print and with_mod.length() == 8, "mods: a loaded mod changes the co-op data fingerprint (%s, %s without)" % [with_mod, plain_print])
	CoopBuild.forget()
	t.check(_print() == with_mod, "mods: the same mods give the same fingerprint")
	_write(DIR + "a_good/guide.json", _guide("A changed page."))
	CoopBuild.forget()
	var changed := _print()
	t.check(changed != with_mod, "mods: a change in a loaded mod's file changes the fingerprint")
	var host := {"commit": "abc1234", "data": "1a2b3c4d", "mods": ["a_good"]}
	var why := CoopBuild.refusal(NetSession.PROTOCOL, SaveSystem.VERSION, {"commit": "", "data": "deadbeef"}, host)
	t.check(why.contains("Mods: the host has a_good, you have none"), "mods: a join refused for other mods names both sides' mods (%s)" % why)
	t.check(CoopBuild.info()["mods"] == Mods.loaded(), "mods: the build a player sends names its mods")
	# Saves note their mods and warn when they change (Block, question 82603).
	t.check(SaveSystem.snapshot(t.world, t.entities, t.authority, t.clock)["mods"] == ["a_good"], "mods: a save notes the mods it was made with")
	t.check(Mods.save_note(["a_good"]) == "", "mods: a save made with the same mods loads with no warning")
	var gone := Mods.save_note(["a_good", "z_gone"])
	t.check(gone.contains("made with z_gone, which is not loaded now") and not gone.contains("a_good"), "mods: a save made with a mod that's gone warns, naming it (%s)" % gone)
	var added := Mods.save_note([])
	t.check(added.contains("a_good is loaded now but wasn't"), "mods: a mod added since the save is named too (%s)" % added)
	t.check(ItemDefs.item_name("smoke_mod_gone") == "smoke_mod_gone" and Quality.make_stack("smoke_mod_gone")["item"] == "smoke_mod_gone",
		"mods: a stack of an item from a mod that's gone still makes and shows by its id")
	# Back to no mods: the game's own data again.
	Mods.use_root("user://smoke_no_mods")
	GameData.reload_data()
	BlockTextures.reload_textures()
	CoopBuild.forget()
	TallGrass.cfg()["clear_to_place"] = keep_rule   # as the setup left it
	t.check(Mods.loaded().is_empty() and Mods.skipped().is_empty() and Mods.status_line() == "" and GameData.items().size() == plain_items
		and not GameData.has_item("smoke_mod_hook") and _print() == plain_print and _print() == CoopBuild.data_print_of(CoopBuild.DATA_DIR),
		"mods: with no mods the data and fingerprint are the game's own")
	_clear(DIR)


static func _print() -> String:
	return CoopBuild.data_print()


## A mod with one item, a recipe making it, two guide pages and an icon.
static func _good(dir: String) -> void:
	_write(dir + "mod.json", {"name": "Smoke good mod", "version": "1"})
	_write(dir + "items.json", {"_about": "a test mod", "items": {"smoke_mod_hook": {"name": "Smoke hook", "category": "bulk",
		"material": "soil", "weight": 0.1, "stack": 8}}})
	_write(dir + "recipes.json", {"recipes": {"smoke_mod_hook_from_stick": {"name": "Smoke hook", "input": "stick",
		"output": "smoke_mod_hook", "count": 1, "kind": "steps", "verb": "Bend it", "tool": "", "hits": 1, "seconds": 0.5,
		"surfaces": {"stone": 1.0, "wood": 1.0, "ground": 1.0}, "parts": []}}})
	_write(dir + "guide.json", _guide("A page from a mod."))
	_write(dir + "textures.json", {"items": {"smoke_mod_hook": "icons/hook"}})
	DirAccess.make_dir_recursive_absolute(dir + "icons")
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.4, 0.2))
	img.save_png(dir + "icons/hook.png")
	var other := FileAccess.open(dir + "readme.txt", FileAccess.WRITE)
	other.store_string("a note")
	other.close()


static func _guide(text: String) -> Dictionary:
	return {"chapters": [{"id": "start", "entries": [{"id": "smoke_mod_page", "title": "Smoke page", "text": [text]}]},
		{"id": "smoke_mod_chapter", "title": "Smoke chapter", "entries": [{"id": "smoke_mod_page_2", "title": "Smoke page 2", "text": ["Two."]}]}]}


static func _says(sk: Dictionary, mod: String, text: String) -> bool:
	for e in (sk.get(mod, []) as Array):
		if String(e).contains(text):
			return true
	return false


static func _chapter(chapters: Array, id: String) -> bool:
	for ch in chapters:
		if String(ch.get("id", "")) == id:
			return true
	return false


static func _page(chapters: Array, chapter: String, id: String) -> bool:
	for ch in chapters:
		if String(ch.get("id", "")) != chapter:
			continue
		for e in (ch.get("entries", []) as Array):
			if String(e.get("id", "")) == id:
				return true
	return false


static func _write(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t", false, true))
	f.close()


static func _clear(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_clear(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
