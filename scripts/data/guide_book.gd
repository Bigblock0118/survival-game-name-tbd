class_name GuideBook
extends RefCounted
## The field guide's pages, built from the game data (static, no UI).
## Written chapters come from data/guide.json; the "Recipes" and "Materials
## and tools" chapters are generated, one page per recipe and per item, so new
## recipes and items appear without anyone writing a page.
## Page ids: "entry:ID", "recipe:ID", "item:ID". Text is BBCode; links use
## [url=PAGE_ID]...[/url].

const RECIPES_CHAPTER := "Recipes"
const INDEX_META := "guide_search_index"       # the search index (`_index`)
const INDEX_JOB := "guide_search_index_job"    # one being built a little at a time (`index_some`)
const CONTROLS_CHAPTER := "Controls"
const UNIT_KINDS := ["c", "dc", "m", "cm"]
## Pictures that show a mechanic: {img:NAME} in an entry's text draws
## res://assets/guide/NAME.png across the page.
const IMAGE_DIR := "res://assets/guide/"
const IMAGE_WIDTH := 600
const TOKEN := "\\{(\\w+):(\\w+)(?:\\|([^}]*))?\\}"
const ITEMS_CHAPTER := "Materials and tools"
## The tabs over the list (Block, 2026-12-25: "We need 3-4 chapter tabs, such
## as guides, mechanics, blocks and items"), when data/guide_layout.json has none.
const TABS := [{"id": "guides", "title": "Guides"}, {"id": "mechanics", "title": "Mechanics"},
	{"id": "blocks", "title": "Blocks"}, {"id": "items", "title": "Items"}]
const BLOCKS_GROUP := "Blocks"
const OTHER_BLOCKS := "Other blocks"
## Words for how hard a block is to break or dig (toughness up to each number).
const HARDNESS := [[1.0, "soft and quick to work"], [2.0, "firm"], [4.0, "hard and slow to break"], [99.0, "very hard, the slowest to break"]]
const CATEGORY_ORDER := ["material", "part", "tool", "ammo", "container", "clothing", "food", "waste", "bulk", "block"]
const CATEGORY_NAMES := {"material": "Raw material", "part": "Part", "tool": "Tool", "ammo": "Ammunition", "container": "Container", "clothing": "Clothing",
	"food": "Food", "waste": "Waste", "bulk": "Loose material", "block": "Block"}
const TOOL_VERBS := {"loosen": "loosens soil", "break": "breaks rock", "scoop": "scoops loose material",
	"cut": "cuts out whole blocks", "chop": "fells trees and cuts logs", "knap": "knaps stone",
	"carve": "carves wood", "strip": "peels bark", "ignite": "lights fires", "tongs": "lifts a hot crucible to pour it"}
## How to use each tool action, for the HUD's held-item line.
const HUD_HOW := {"loosen": "hold left click on soil to loosen it", "break": "hold left click on rock to break it",
	"scoop": "hold left click on loose ground to scoop it up", "cut": "hold left click to cut out a whole block",
	"chop": "hold left click on a tree or log", "knap": "knaps stone on the craft grid",
	"carve": "carves wood on the craft grid", "strip": "hold left click on a birch to peel its bark",
	"ignite": "hold left click on laid tinder to drill an ember"}
const KIND_NAMES := {"knap": "Knapping (hammerstone)", "carve": "Carving (flake or hand axe)", "": "Hand work and assembly"}


## [{"title", "pages": [page ids]}] in reading order; the generated chapters
## also carry "folders": [{"title", "pages"}]. Built once per loaded game data
## and kept in Engine metadata (sorting 900 pages on every call would be slow).
static func chapters() -> Array:
	return _layout()["chapters"]


static func _layout() -> Dictionary:
	var meta := "guide_layout"
	var db := GameData._db()
	if Engine.has_meta(meta):
		var cached: Dictionary = Engine.get_meta(meta)
		if is_same(cached["db"], db):
			return cached
	var chs := _build_chapters()
	# Chapters under each tab in the tabs' order, keeping their own order within one.
	var tab_rank := {}
	for t in tabs():
		tab_rank[str(t["id"])] = tab_rank.size()
	var by_tab := []
	for t in tabs():
		for ch in chs:
			if str(ch.get("tab", "guides")) == str(t["id"]):
				by_tab.append(ch)
	for ch in chs:
		if not tab_rank.has(str(ch.get("tab", "guides"))):
			by_tab.append(ch)
	chs = by_tab
	var where := {}
	var tab_of_ch := {}
	var order: Array[String] = []
	var reading: Array[String] = [CONTENTS]   # order with the guide's contents and each written chapter's contents page before its pages
	where[CONTENTS] = ""
	for ch in chs:
		tab_of_ch[ch["title"]] = str(ch.get("tab", "guides"))
		if ch.has("id"):
			where[contents_page(ch["id"])] = ch["title"]
			reading.append(contents_page(ch["id"]))
		for p in ch["pages"]:
			where[p] = ch["title"]
			order.append(p)
			reading.append(p)
	var lay := {"db": db, "chapters": chs, "where": where, "order": order, "reading": reading, "tab_of": tab_of_ch}
	Engine.set_meta(meta, lay)
	return lay


static func _build_chapters() -> Array:
	var out := _written_chapters()
	# The controls (question 3006, Block 2026-12-23): F1's help pages, so search
	# finds keys too; F1 itself stays.
	var cp: Array[String] = []
	for i in HUD.help_pages().size():
		cp.append("controls:%d" % i)
	out.append({"title": CONTROLS_CHAPTER, "pages": cp, "tab": "mechanics"})
	out.append_array(_block_chapters())
	# The generated chapters come in folders (question 3005, Block 2026-12-23):
	# recipes by how they're made, items by category, each folder A to Z.
	var rfolders := {}
	for rid in GameData.recipes():
		var f := recipe_folder(rid)
		(rfolders.get_or_add(f, []) as Array).append("recipe:" + rid)
	var rnames: Array = rfolders.keys()
	rnames.sort_custom(func(a, b): return _folder_rank(a) < _folder_rank(b) or (_folder_rank(a) == _folder_rank(b) and a < b))
	var rch := _foldered(RECIPES_CHAPTER, rnames, rfolders)
	rch["tab"] = "items"
	out.append(rch)
	var ifolders := {}
	var inames := []
	for cat in CATEGORY_ORDER:
		var pages := []
		for iid in GameData.items():
			if GameData.item(iid).get("category", "") == cat:
				pages.append("item:" + iid)
		if not pages.is_empty():
			var name := str(CATEGORY_FOLDERS.get(cat, cat))
			ifolders[name] = pages
			inames.append(name)
	var ich := _foldered(ITEMS_CHAPTER, inames, ifolders)
	ich["tab"] = "items"
	out.append(ich)
	return out


## The tabs over the guide's list, in order: [{"id", "title", "about"}].
static func tabs() -> Array:
	var t: Array = GameData.guide_layout().get("tabs", [])
	return TABS if t.is_empty() else t


## The tab a page is listed under ("guides" for the Contents page and anything unknown).
static func tab_of(page: String) -> String:
	return str((_layout()["tab_of"] as Dictionary).get(chapter_of(page), "guides"))


## The block types the guide has a page for: every one but air, the stand-in
## for unknown blocks and half-height steps (told on their full block's page).
static func _block_types() -> PackedStringArray:
	var t := BlockRegistry.tables()
	var out := PackedStringArray()
	for tn in t["type_names"]:
		if tn == "air" or tn == BlockRegistry.UNKNOWN:
			continue
		var s := BlockRegistry.state_of(tn)
		if s < 0 or int(t["half_base"][s]) != 0:
			continue
		out.append(tn)
	return out


## The Blocks tab's chapters: one per folder data/guide_layout.json's
## "block_folders" names, in its order, pages in its order; a block it doesn't
## list goes in Other blocks, A to Z.
static func _block_chapters() -> Array:
	var have := {}
	for tn in _block_types():
		have[tn] = true
	var out := []
	var folders: Dictionary = GameData.guide_layout().get("block_folders", {})
	for fname in folders:
		var pages: Array[String] = []
		for tn in folders[fname]:
			if have.has(str(tn)):
				pages.append("block:" + str(tn))
				have.erase(str(tn))
		if not pages.is_empty():
			out.append({"title": str(fname), "pages": pages, "tab": "blocks"})
	if not have.is_empty():
		var rest := []
		for tn in have:
			rest.append([title("block:" + str(tn)).to_lower(), "block:" + str(tn)])
		rest.sort()
		var pages: Array[String] = []
		for r in rest:
			pages.append(r[1])
		out.append({"title": OTHER_BLOCKS, "pages": pages, "tab": "blocks"})
	return out


## The tools whose action is `action` ("break", "loosen", "scoop"), as links, the first few.
static func _tools_that(action: String, most := 5) -> String:
	var names := PackedStringArray()
	var more := 0
	for iid in GameData.items():
		if ToolDefs.is_tool_item(iid) and ToolDefs.tool_data(iid).has(action):
			if names.size() < most:
				names.append(link("item:" + iid))
			else:
				more += 1
	if names.is_empty():
		return ""
	return ", ".join(names) + (" and %d more" % more if more > 0 else "")


## A block's page: what it is, how to break or take it down and what that
## gives, how well it keeps warmth in, built from data/blocks.json.
static func _block_text(tn: String) -> String:
	var t := BlockRegistry.tables()
	var s := BlockRegistry.state_of(tn)
	if s < 0:
		return ""
	var lines := PackedStringArray()
	var harvest := int(t["harvest"][s])
	var tough := float(t["toughness"][s])
	var hard := ""
	for h in HARDNESS:
		if tough <= float(h[0]):
			hard = str(h[1])
			break
	var into := ""
	var bt := int(t["breaks_to"][s])
	if bt > 0:
		into = link("block:" + BlockRegistry.type_name(bt), str(t["labels"][bt]).to_lower()) if exists("block:" + BlockRegistry.type_name(bt)) else str(t["labels"][bt]).to_lower()
	var see_digging := (" See %s." % link("entry:digging")) if not _entry("digging").is_empty() else ""
	if int(t["shape"][s]) > 0:
		var dr := str(t["drops"][s])
		var back := (" It comes back as %s when you take it down." % link("item:" + dr)) if dr != "" and not GameData.item(dr).is_empty() else ""
		lines.append("[b]A piece you place.[/b] You set it down whole, and it falls when nothing holds it up.%s" % back)
		if bool(t["carries"][s]):
			lines.append("Other pieces can stand on it.")
	elif harvest == BlockRegistry.HARVEST["stone"]:
		var tools := _tools_that("break")
		lines.append("[b]Breaking it.[/b] Hold the left mouse button on it with a tool that breaks rock%s to break it%s, then collect that by hand (hold E) or with a spade. It is %s.%s"
			% [(" (" + tools + ")") if tools != "" else "", (" into " + into) if into != "" else "", hard, see_digging])
	elif harvest == BlockRegistry.HARVEST["soil"]:
		var tools := _tools_that("loosen")
		lines.append("[b]Digging it.[/b] Hold the left mouse button on it with a tool that loosens soil%s to loosen it%s, then collect that by hand (hold E) or with a spade. It is %s.%s"
			% [(" (" + tools + ")") if tools != "" else "", (" into " + into) if into != "" else "", hard, see_digging])
	elif harvest == BlockRegistry.HARVEST["loose"]:
		var y := str(t["yields"][s])
		var gives := (", and gives %s" % link("item:" + y)) if y != "" and not GameData.item(y).is_empty() else ""
		var tools := _tools_that("scoop")
		lines.append("[b]Collecting it.[/b] It is loose: collect it by hand (hold E) or faster with a spade%s%s.%s" % [(" (" + tools + ")") if tools != "" else "", gives, see_digging])
		if bool(t["falls"][s]):
			lines.append("Piled too steeply, it slumps down until it can hold its slope.")
	elif harvest == BlockRegistry.HARVEST["unbreakable"]:
		lines.append("Nothing breaks it.")
	elif not bool(t["solid"][s]):
		lines.append("It can't be dug or collected as it is.")
	var warm := float(t["insulation"][s])
	if warm > 0.0 and (bool(t["solid"][s]) or bool(t["seals"][s])):
		var how := "well" if warm >= 0.6 else ("fairly well" if warm >= 0.4 else "poorly")
		lines.append("[b]Warmth.[/b] As part of a shelter's wall it keeps warmth in %s.%s" % [how,
			" It closes a gap in a room's wall." if bool(t["seals"][s]) and int(t["shape"][s]) > 0 else ""])
	for hs in (t["half_base"] as PackedInt32Array).size():
		if int(t["half_base"][hs]) == s:
			lines.append("It also lies as a half-height step, so hills rise in half blocks.")
			break
	if not GameData.item(tn).is_empty():
		lines.append("As an item: %s." % link("item:" + tn))
	return "\n\n".join(lines)


## The written chapters in reading order (Block, 2026-12-25: "more logically
## organized"): as data/guide_layout.json lists them, each with its id and
## "about" line. A page the layout doesn't list goes at the end of the chapter
## that takes its guide.json chapter; a guide chapter nobody takes (a mod's
## new one) follows on its own.
static func _written_chapters() -> Array:
	var lay := GameData.guide_layout()
	var out := []
	var by_id := {}
	var home := {}   # guide.json chapter id -> the layout chapter that takes its unlisted pages
	var listed := {}
	for lc in lay.get("chapters", []):
		var ch := {"id": str(lc["id"]), "title": str(lc["title"]), "about": str(lc.get("about", "")), "pages": [], "tab": str(lc.get("tab", "guides"))}
		for p in lc.get("pages", []):
			if not _entry(str(p)).is_empty():
				(ch["pages"] as Array).append("entry:" + str(p))
				listed[str(p)] = true
		for t in lc.get("takes", []):
			home[str(t)] = ch
		by_id[ch["id"]] = ch
		out.append(ch)
	for gc in GameData.guide_chapters():
		var gid := str(gc.get("id", ""))
		var ch: Dictionary = home.get(gid, {})
		if ch.is_empty():
			ch = by_id.get(gid, {})
		if ch.is_empty():
			ch = {"id": gid, "title": str(gc.get("title", gid)), "about": "", "pages": [], "tab": "guides"}
			by_id[gid] = ch
			out.append(ch)
		for en in gc.get("entries", []):
			var eid := str(en["id"])
			if not listed.has(eid):
				(ch["pages"] as Array).append("entry:" + eid)
				listed[eid] = true
	var kept := []
	for ch in out:
		if not (ch["pages"] as Array).is_empty():
			kept.append(ch)
	return kept


## The guide's own contents page: how to use the guide and every chapter
## with its line (Block, 2026-12-25: the list begins collapsed). The guide
## opens here the first time.
const CONTENTS := "contents"


static func _guide_contents_text() -> String:
	var lines := PackedStringArray()
	lines.append("New here? Start with %s. Press [b]G[/b] while looking at something to open its page, and [b]Ctrl+F[/b] to search every page." % link("entry:first_day"))
	for t in tabs():
		var items := PackedStringArray()
		for ch in chapters():
			if str(ch.get("tab", "guides")) != str(t["id"]):
				continue
			if ch.has("id"):
				items.append(link(contents_page(ch["id"]), ch["title"]) + ((": " + expand(str(ch["about"]))) if str(ch.get("about", "")) != "" else ""))
			elif not (ch["pages"] as Array).is_empty():
				items.append(link(str(ch["pages"][0]), ch["title"]))
		if items.is_empty():
			continue
		lines.append("[b]%s[/b]%s" % [t["title"], (": " + str(t["about"])) if str(t.get("about", "")) != "" else ""])
		lines.append("[ul]%s[/ul]" % "\n".join(items))
	return "\n\n".join(lines)


## A written chapter's contents page ("chapter:ID"): what the chapter is for
## and a line about each of its pages.
static func contents_page(chapter_id: String) -> String:
	return "chapter:" + chapter_id


static func _chapter(id: String) -> Dictionary:
	for ch in chapters():
		if str(ch.get("id", "")) == id:
			return ch
	return {}


## The line saying what a written page is for (data/guide_layout.json "about"; "" for none).
static func summary(page: String) -> String:
	if not page.begins_with("entry:"):
		return ""
	return expand(str((GameData.guide_layout().get("about", {}) as Dictionary).get(page.get_slice(":", 1), "")))


static func _contents_text(id: String) -> String:
	var ch := _chapter(id)
	var lines := PackedStringArray()
	if str(ch.get("about", "")) != "":
		lines.append(expand(str(ch["about"])))
	var items := PackedStringArray()
	for p in ch.get("pages", []):
		var about := summary(p)
		items.append(link(p) + ((": " + about) if about != "" else ""))
	if not items.is_empty():
		lines.append("[ul]%s[/ul]" % "\n".join(items))
	return "\n\n".join(lines)


## Folder names for the item categories, in CATEGORY_ORDER.
const CATEGORY_FOLDERS := {"material": "Raw materials", "part": "Parts", "tool": "Tools", "ammo": "Ammunition", "container": "Containers",
	"clothing": "Clothing", "food": "Food", "waste": "Waste", "bulk": "Loose materials", "block": "Blocks"}
## Recipe folders by how they're made: these first, in this order, then
## "Hand work: ..." by what is made, then repairs.
const METHOD_FOLDERS := ["Knapping", "Carving", "Weaving", "Spinning", "Pottery", "Metalworking"]
const REPAIR_FOLDER := "Repairs"


## The folder a recipe is listed in: its kind of work (Skills), with the big
## assembly kind split by what it makes ("Hand work: tools").
static func recipe_folder(rid: String) -> String:
	var r := GameData.recipe(rid)
	if r.get("kind", "") == "repair":
		return REPAIR_FOLDER
	var kind := Skills.kind_of(r)
	var name := Skills.kind_name(kind)
	if METHOD_FOLDERS.has(name):
		return name
	var cat := str(GameData.item(str(r.get("output", ""))).get("category", ""))
	return "Hand work: " + str(CATEGORY_FOLDERS.get(cat, "other")).to_lower()


static func _folder_rank(name: String) -> int:
	var i := METHOD_FOLDERS.find(name)
	if i >= 0:
		return i
	return 100 if name == REPAIR_FOLDER else 50


## A generated chapter: its folders (pages A to Z by title) and every page in
## that order.
static func _foldered(chapter: String, names: Array, folders: Dictionary) -> Dictionary:
	var all: Array[String] = []
	var fl := []
	for n in names:
		var pages: Array = folders[n]
		var keyed := []
		for p in pages:
			keyed.append([title(p).to_lower(), p])
		keyed.sort()
		var sorted: Array[String] = []
		for k in keyed:
			sorted.append(k[1])
		fl.append({"title": n, "pages": sorted})
		all.append_array(sorted)
	return {"title": chapter, "pages": all, "folders": fl}


static func all_pages() -> Array[String]:
	var out: Array[String] = []
	out.assign(_layout()["order"])
	return out


static func exists(page: String) -> bool:
	return (_layout()["where"] as Dictionary).has(page)


static func _entry(id: String) -> Dictionary:
	for ch in GameData.guide_chapters():
		for en in ch.get("entries", []):
			if en.get("id", "") == id:
				return en
	return {}


static func title(page: String) -> String:
	var kind := page.get_slice(":", 0)
	var id := page.get_slice(":", 1)
	match kind:
		"entry":
			return str(_entry(id).get("title", id))
		"recipe":
			return str(GameData.recipe(id).get("name", id))
		"item":
			return ItemDefs.item_name(id)
		"controls":
			var hp := HUD.help_pages()
			return str(hp[int(id)][0]) if int(id) < hp.size() else page
		"chapter":
			return str(_chapter(id).get("title", page))
		"block":
			var s := BlockRegistry.state_of(id)
			return str(BlockRegistry.tables()["labels"][s]) if s >= 0 else id
		CONTENTS:
			return "Contents"
	return page


## True for pages about systems that aren't built yet.
static func planned(page: String) -> bool:
	return page.begins_with("entry:") and _entry(page.get_slice(":", 1)).get("status", "") in ["planned", "building"]


const LINK_COLOUR := UiStyle.INK_LINK


static func link(page: String, text := "") -> String:
	return "[color=%s][url=%s]%s[/url][/color]" % [LINK_COLOUR, page, title(page) if text == "" else text]


## Page text as BBCode. `full`: every long list in full (false: the first
## LIST_SHOWN entries and an "and N more" link, MORE, as the guide shows them).
static func text(page: String, full := true) -> String:
	var kind := page.get_slice(":", 0)
	var id := page.get_slice(":", 1)
	match kind:
		"entry":
			var en := _entry(id)
			var lines := PackedStringArray()
			if planned(page):
				var when := "being built now for %s" if en.get("status", "") == "building" else "planned for %s"
				lines.append("[i][color=%s]Not in the game yet: %s. This page describes the plan and will be filled in when it's built.[/color][/i]" % [UiStyle.INK_NOTE, when % en.get("milestone", "a later milestone")])
			for line in en.get("text", []):
				lines.append(expand(str(line)))
			return "\n\n".join(lines)
		"recipe":
			return _recipe_text(id, full)
		"item":
			return _item_text(id, full)
		"controls":
			return _controls_text(int(id))
		"chapter":
			return _contents_text(id)
		"block":
			return _block_text(id)
		CONTENTS:
			return _guide_contents_text()
	return ""


## Plain text without BBCode or pictures (for search and tests).
static func plain(page: String) -> String:
	var img := RegEx.new()
	img.compile("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	# A table cell's end becomes a space, so the words of neighbouring cells
	# don't run together for search.
	return re.sub(img.sub(text(page).replace("[/cell]", " [/cell]"), "", true), "", true)


static func image_path(name: String) -> String:
	return IMAGE_DIR + name + ".png"


## The pictures a written page shows ({img:NAME} tokens), as resource paths.
static func images(page: String) -> Array[String]:
	var out: Array[String] = []
	if not page.begins_with("entry:"):
		return out
	var re := RegEx.new()
	re.compile(TOKEN)
	for line in _entry(page.get_slice(":", 1)).get("text", []):
		for m in re.search_all(str(line)):
			if m.get_string(1) == "img":
				out.append(image_path(m.get_string(2)))
	return out


## --- Search (question 3000, Block 2026-12-23: find what players type) -------
## A page matches a typed word when one of its words starts with the typed
## word, both cut down to a stem first (plurals and -ing/-ed endings come off,
## so "axes" finds axe and "knives" knife, and "bed" no longer finds barbed).
## Filler words ("how", "to", "make") are skipped when other words are left;
## data/guide.json "search_words" gives other words to try ("firestarter"
## also tries "fire drill"); when nothing matches, a word one letter away from
## a word the guide uses is tried instead ("fier" -> "fire"). Results come in
## groups: the pages titled what was typed, then written guide pages, items
## and recipes, each best first.

const WORD := "[\\p{L}\\p{N}°]+"
const STOP_WORDS := ["a", "an", "and", "are", "can", "do", "does", "for", "get", "getting", "how", "i", "in", "is", "it", "make",
	"making", "my", "of", "on", "or", "the", "to", "use", "using", "what", "when", "where", "which", "with", "you"]
const BEST_GROUP := "Best match"
const BEST_MAX := 6        # pages shown under Best match at most; the rest stay in their groups
const PREFIX_MIN := 3      # a typed stem this long or more also finds longer words it starts
const FEW_HITS := 3        # fewer results than this: try a one-letter fix too, and show it if it finds far more
const ENTRY_GROUP := "Guide pages"


## A word cut down to the stem search compares: lower case, a plural or an
## -ing/-ed ending off, a final e off, a doubled last letter single, and a final
## f read as v (so knife and knives, hive and hives, leaf and leaves meet). It
## needn't be a real word: both sides are cut the same way.
static func stem(word: String) -> String:
	var s := word.to_lower()
	if s.ends_with("'s"):
		s = s.left(-2)
	if s.length() <= 3:
		return s
	if s.ends_with("ies") and s.length() > 4:
		s = s.left(-3) + "y"
	elif s.ends_with("ing") and s.length() > 5 and _has_vowel(s.left(-3)):
		s = s.left(-3)
	elif s.ends_with("ed") and s.length() > 4 and _has_vowel(s.left(-2)):
		s = s.left(-2)
	elif s.ends_with("ses") or s.ends_with("zes") or s.ends_with("ches") or s.ends_with("shes"):
		s = s.left(-2)
	elif s.ends_with("s") and not (s.ends_with("ss") or s.ends_with("us") or s.ends_with("is")):
		s = s.left(-1)
	if s.length() > 3 and s.ends_with("e"):
		s = s.left(-1)
	var n := s.length()
	if n > 3 and s[n - 1] == s[n - 2] and not "aeiouyls".contains(s[n - 1]):
		s = s.left(-1)
	if s.length() > 2 and s.ends_with("f"):
		s = s.left(-1) + "v"
	return s


static func _has_vowel(s: String) -> bool:
	for c in s:
		if "aeiouy".contains(c):
			return true
	return false


## The words of `text`, lower case, in order (`re`: WORD compiled, to reuse).
static func words(text: String, re: RegEx = null) -> PackedStringArray:
	if re == null:
		re = RegEx.new()
		re.compile(WORD)
	var out := PackedStringArray()
	for m in re.search_all(text.to_lower()):
		out.append(m.get_string())
	return out


static func _stems(ws: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for w in ws:
		out.append(stem(w))
	return out


## The words of a search, lower case, filler words left out (unless that
## would leave none).
static func terms(query: String) -> PackedStringArray:
	var ws := words(query)
	var kept := PackedStringArray()
	for w in ws:
		if not STOP_WORDS.has(w):
			kept.append(w)
	return ws if kept.is_empty() else kept


## Every page's words, built once per units setting (pages are generated, so
## building them on every key press would stutter), kept in Engine metadata
## like GameData's tables: "pages" {page: {"title", "text", "tstems"}},
## "order", "vocab" {stem: {page index: times}}, "tvocab" {stem: {page index:
## true}}, "keys" (every stem, sorted, to find the ones a typed word starts),
## "shown" {stem: a word on the pages with that stem}.
static func _index() -> Dictionary:
	index_some(-1)
	return Engine.get_meta(INDEX_META)


## True when the search index for the units setting is built.
static func index_ready() -> bool:
	return Engine.has_meta(INDEX_META) and str((Engine.get_meta(INDEX_META) as Dictionary).get("key", "")) == _index_key()


static func _index_key() -> String:
	return "%s, %d-day seasons" % ["imperial" if Units.imperial() else "metric", int(Calendar.season_days())]


## Build the search index a little at a time: pages until `budget_us` has
## gone (at least one a call), or all that are left with a budget below 0.
## True once it is ready. Built in one go it held the first search, or the
## first G on something aimed at, for 3 to 4 seconds (the bug hunt,
## 2026-12-24): the guide panel builds it in the background from the start of
## a world (`GuidePanel._process`), and a search that comes sooner finishes it.
static func index_some(budget_us: int) -> bool:
	if index_ready():
		return true
	var key := _index_key()
	var job: Dictionary = Engine.get_meta(INDEX_JOB) if Engine.has_meta(INDEX_JOB) else {}
	if str(job.get("key", "")) != key:
		job = {"key": key, "i": 0, "pages": {}, "vocab": {}, "tvocab": {}, "shown": {}, "order": all_pages(), "cut": {}}
		Engine.set_meta(INDEX_JOB, job)
	var pages: Dictionary = job["pages"]
	var vocab: Dictionary = job["vocab"]
	var tvocab: Dictionary = job["tvocab"]
	var shown: Dictionary = job["shown"]
	var order: Array = job["order"]
	var cut: Dictionary = job["cut"]   # word -> stem, so each word is cut once
	var re := RegEx.new()
	re.compile(WORD)
	var t0 := Time.get_ticks_usec()
	var i := int(job["i"])
	var first := i
	while i < order.size():
		if budget_us >= 0 and i > first and Time.get_ticks_usec() - t0 >= budget_us:
			break
		var p: String = order[i]
		if budget_us < 0:
			LoadProgress.at(float(i) / order.size())
		var t := title(p)
		var body := plain(p)
		var tw := words(t, re)
		var ts := _stems(tw)
		for j in ts.size():
			var tper: Dictionary = tvocab.get_or_add(ts[j], {})
			tper[i] = true
			if not shown.has(ts[j]):
				shown[ts[j]] = tw[j]
		for w in words(body, re):
			var st: String = cut.get(w, "")
			if st == "":
				st = stem(w)
				cut[w] = st
			var per: Dictionary = vocab.get_or_add(st, {})
			per[i] = int(per.get(i, 0)) + 1
			if not shown.has(st):
				shown[st] = w
		pages[p] = {"title": t.to_lower(), "text": body.to_lower(), "tstems": ts}
		i += 1
	job["i"] = i
	if i < order.size():
		return false
	var keys := PackedStringArray(shown.keys())
	keys.sort()
	Engine.set_meta(INDEX_META, {"key": key, "pages": pages, "order": order, "vocab": vocab, "tvocab": tvocab, "keys": keys, "shown": shown})
	Engine.remove_meta(INDEX_JOB)
	return true


## Forget the search index (after the data or the units change).
static func reset_index() -> void:
	if Engine.has_meta(INDEX_META):
		Engine.remove_meta(INDEX_META)
	if Engine.has_meta(INDEX_JOB):
		Engine.remove_meta(INDEX_JOB)


## The stems in the index that start with `s` (only `s` itself when it is
## shorter than PREFIX_MIN, so "co" and "op" don't find every cord and opening).
static func _stems_starting(idx: Dictionary, s: String) -> PackedStringArray:
	var keys: PackedStringArray = idx["keys"]
	var out := PackedStringArray()
	if s.length() < PREFIX_MIN:
		if (idx["shown"] as Dictionary).has(s):
			out.append(s)
		return out
	var at := keys.bsearch(s)
	while at < keys.size() and keys[at].begins_with(s):
		out.append(keys[at])
		at += 1
	return out


## The ways a typed word can be met: itself, then its other words from
## data/guide.json, each as a list of stems (all needed).
static func _alternatives(w: String) -> Array:
	var out := [PackedStringArray([stem(w)])]
	var others: Dictionary = GameData.guide_search_words()
	var sw := stem(w)
	for k in others:
		if stem(str(k)) == sw:
			for alt in others[k]:
				out.append(_stems(words(str(alt))))
	return out


## {page index: [score, in title]} for one stem: pages with a word starting
## with it.
static func _stem_hits(idx: Dictionary, s: String) -> Dictionary:
	var out := {}
	var vocab: Dictionary = idx["vocab"]
	var tvocab: Dictionary = idx["tvocab"]
	for k in _stems_starting(idx, s):
		for i in vocab.get(k, {}):
			var cur: Array = out.get_or_add(i, [0.0, false])
			cur[0] = minf(float(cur[0]) + float(vocab[k][i]), 10.0)
		for i in tvocab.get(k, {}):
			var cur: Array = out.get_or_add(i, [0.0, false])
			cur[1] = true
	return out


## {page index: score} for the pages one typed word matches, through any of
## its alternatives (the best one counts).
static func _word_hits(idx: Dictionary, w: String) -> Dictionary:
	var out := {}
	for alt in _alternatives(w):
		var got := {}
		var first := true
		for s in alt:
			var hits := _stem_hits(idx, s)
			if first:
				for i in hits:
					got[i] = (40.0 if hits[i][1] else 0.0) + float(hits[i][0])
				first = false
			else:
				for i in got.keys():
					if hits.has(i):
						got[i] += (40.0 if hits[i][1] else 0.0) + float(hits[i][0])
					else:
						got.erase(i)
		for i in got:
			out[i] = maxf(float(out.get(i, 0.0)), float(got[i]))
	return out


## Edit distance at most 1 (one letter added, dropped, changed or two swapped).
static func _one_off(a: String, b: String) -> bool:
	if a == b or absi(a.length() - b.length()) > 1:
		return a == b
	if a.length() == b.length():
		var diff := []
		for i in a.length():
			if a[i] != b[i]:
				diff.append(i)
		return diff.size() == 1 or (diff.size() == 2 and diff[1] == diff[0] + 1 and a[diff[0]] == b[diff[1]] and a[diff[1]] == b[diff[0]])
	var lo := a if a.length() < b.length() else b
	var hi := b if a.length() < b.length() else a
	var i := 0
	while i < lo.length() and lo[i] == hi[i]:
		i += 1
	return lo.substr(i) == hi.substr(i + 1)


## The word the guide uses that is one letter away from `w`, found on the most
## pages ("" if none, or `w` is too short to guess at).
static func _nearest(idx: Dictionary, w: String) -> String:
	if w.length() < 4:
		return ""
	var best := ""
	var best_n := 0
	var sw := stem(w)
	var vocab: Dictionary = idx["vocab"]
	for k in idx["keys"]:
		var word: String = idx["shown"][k]
		if not (_one_off(word, w) or _one_off(k, sw)):
			continue
		var n: int = (vocab.get(k, {}) as Dictionary).size()
		if n > best_n:
			best = word
			best_n = n
	return best


## The search's groups: {"groups": [[title, [pages]]], "query": the words
## searched for (the typed ones, or the one-letter fixes when nothing matched
## as typed), "fixed": true when those are fixes}. An empty search gives one
## group of every page in reading order.
static func find(query: String) -> Dictionary:
	var ws := terms(query)
	if ws.is_empty():
		return {"groups": [["", all_pages()]], "query": "", "fixed": false}   # no search: the index isn't needed
	var idx := _index()
	var got := _find(idx, ws)
	var n := _count(got)
	if n >= FEW_HITS:
		return {"groups": got, "query": " ".join(ws), "fixed": false}
	# Nothing or nearly nothing: try each word one letter away from a word
	# the guide uses on more pages ("fier" -> "fire"), and show that when it
	# finds far more.
	var fixed := PackedStringArray()
	var changed := false
	for w in ws:
		# Only a word the guide never uses as it stands, and that has no other
		# words listed, gets a fix.
		if (idx["shown"] as Dictionary).has(stem(w)) or _alternatives(w).size() > 1:
			fixed.append(w)
			continue
		var near := _nearest(idx, w)
		var mine := 0
		for alt in _alternatives(w):
			for k in _stems_starting(idx, alt[0]):
				mine += (idx["vocab"].get(k, {}) as Dictionary).size()
		if near != "" and stem(near) != stem(w) and (idx["vocab"].get(stem(near), {}) as Dictionary).size() > mine:
			fixed.append(near)
			changed = true
		else:
			fixed.append(w)
	if changed:
		var alt_got := _find(idx, fixed)
		if _count(alt_got) > maxi(n * 3, 0) and _count(alt_got) > 0:
			return {"groups": alt_got, "query": " ".join(fixed), "fixed": true}
	return {"groups": got, "query": " ".join(ws), "fixed": false}


## Which result group a page goes in: "entry" for written pages and the
## controls pages, else "item" or "recipe".
static func _group_kind(page: String) -> String:
	var kind := page.get_slice(":", 0)
	return "entry" if kind == "controls" else kind


static func _count(groups: Array) -> int:
	var n := 0
	for g in groups:
		n += (g[1] as Array).size()
	return n


static func _find(idx: Dictionary, ws: PackedStringArray) -> Array:
	var scores := {}
	var first := true
	for w in ws:
		var hits := _word_hits(idx, w)
		if first:
			scores = hits
			first = false
		else:
			for i in scores.keys():
				if hits.has(i):
					scores[i] += hits[i]
				else:
					scores.erase(i)
		if scores.is_empty():
			return []
	var q := _stems(ws)
	var order: Array = idx["order"]
	var best := []
	var groups := {"entry": [], "item": [], "recipe": [], "block": []}
	var any_equal := false
	var any_lead := false
	for i in scores:
		var p: String = order[i]
		var ts: PackedStringArray = idx["pages"][p]["tstems"]
		var score := float(scores[i])
		var named := ts == q
		if not named and p.begins_with("entry:"):
			# A written page named for the words typed is their main page, even
			# when its title says more ("fire" -> Lighting a fire).
			named = _stems(p.substr(6).split("_")) == q
		var lead := ts.slice(0, q.size()) == q
		var inside := (" " + " ".join(ts) + " ").contains(" " + " ".join(q) + " ")
		if named:
			score += 200.0
			any_equal = true
		elif lead:
			score += 80.0
			any_lead = true
		elif inside:
			score += 30.0
		if p.begins_with("entry:"):
			score += 15.0
		var row := [score, i, p, named, lead, inside]
		groups[_group_kind(p)].append(row)
	# Best match: the pages titled (or, for written pages, named) exactly what
	# was typed, else those whose titles start with it, else those whose
	# titles hold it.
	var col := 3 if any_equal else (4 if any_lead else 5)
	for kind in groups:
		var keep := []
		for row in groups[kind]:
			if row[col]:
				best.append(row)
			else:
				keep.append(row)
		groups[kind] = keep
	var by := func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1])
	var kind_rank := {"entry": 0, "item": 1, "block": 2, "recipe": 3}
	best.sort_custom(func(a, b):
		var ka: int = kind_rank[_group_kind(str(a[2]))]
		var kb: int = kind_rank[_group_kind(str(b[2]))]
		return ka < kb or (ka == kb and by.call(a, b)))
	if best.size() > BEST_MAX:
		var spill := best.slice(BEST_MAX)
		best = best.slice(0, BEST_MAX)
		for row in spill:
			groups[_group_kind(str(row[2]))].append(row)
	var out := []
	for g in [[BEST_GROUP, best], [ENTRY_GROUP, groups["entry"]], [ITEMS_CHAPTER, groups["item"]], [BLOCKS_GROUP, groups["block"]], [RECIPES_CHAPTER, groups["recipe"]]]:
		var rows: Array = g[1]
		if rows.is_empty():
			continue
		if g[0] != BEST_GROUP:
			rows.sort_custom(by)
		var pages: Array[String] = []
		for row in rows:
			pages.append(row[2])
		out.append([g[0], pages])
	return out


## The matching pages, best first, in the order the groups show them (every
## page in reading order for an empty search).
static func search(query: String) -> Array[String]:
	var out: Array[String] = []
	for g in find(query)["groups"]:
		out.append_array(g[1])
	return out


## The chapter title a page is in.
static func chapter_of(page: String) -> String:
	return str((_layout()["where"] as Dictionary).get(page, ""))


## The folder a generated page is in ("" for a written page).
static func folder_of(page: String) -> String:
	if page.begins_with("recipe:"):
		return recipe_folder(page.get_slice(":", 1))
	if page.begins_with("item:"):
		return str(CATEGORY_FOLDERS.get(str(GameData.item(page.get_slice(":", 1)).get("category", "")), ""))
	return ""


## The page before and after `page` in reading order ("" at either end).
static func neighbours(page: String) -> Array[String]:
	var order: Array = _layout()["reading"]
	var i := order.find(page)
	var out: Array[String] = ["", ""]
	if i < 0:
		return out
	out[0] = order[i - 1] if i > 0 else ""
	out[1] = order[i + 1] if i + 1 < order.size() else ""
	return out


## The stems a search highlights: every typed word's and its other words'.
static func _mark_stems(query: String) -> PackedStringArray:
	var out := PackedStringArray()
	for w in terms(query):
		for alt in _alternatives(w):
			out.append_array(alt)
	return out


static func _marks(word: String, ms: PackedStringArray) -> bool:
	var s := stem(word)
	for m in ms:
		if s.begins_with(m):
			return true
	return false


## A short piece of a page's text around the first word the search matches,
## for search results ("" when only the title matches).
static func snippet(page: String, query: String, width := 90) -> String:
	var ms := _mark_stems(query)
	if ms.is_empty():
		return ""
	var body := plain(page).replace("\n", " ")
	var re := RegEx.new()
	re.compile(WORD)
	for m in re.search_all(body):
		if not _marks(m.get_string(), ms):
			continue
		var at := m.get_start()
		var start := maxi(0, at - width / 3)
		var end := mini(body.length(), start + width)
		var s := body.substr(start, end - start).strip_edges()
		return ("…" if start > 0 else "") + s + ("…" if end < body.length() else "")
	return ""


## BBCode page text with every word the search matches highlighted, outside tags.
static func highlight(bbcode: String, query: String) -> String:
	var ms := _mark_stems(query)
	if ms.is_empty():
		return bbcode
	var tag := RegEx.new()
	tag.compile("\\[img[^\\]]*\\][^\\[]*\\[/img\\]|\\[[^\\]]*\\]")
	var out := ""
	var at := 0
	for m in tag.search_all(bbcode):
		out += _mark_words(bbcode.substr(at, m.get_start() - at), ms)
		out += m.get_string()
		at = m.get_end()
	return out + _mark_words(bbcode.substr(at), ms)


static func _mark_words(s: String, ms: PackedStringArray) -> String:
	var re := RegEx.new()
	re.compile(WORD)
	var out := ""
	var at := 0
	for m in re.search_all(s):
		if _marks(m.get_string(), ms):
			out += s.substr(at, m.get_start() - at) + "[bgcolor=%s]%s[/bgcolor]" % [UiStyle.INK_MARK, m.get_string()]
			at = m.get_end()
	return out + s.substr(at)


## {item:ID}, {recipe:ID}, {entry:ID} -> links, named after the page or
## {item:ID|own text}; {auto:NAME} -> generated text. Numbers with units go
## through Units so the player's choice applies: {c:37} a temperature,
## {dc:10} a temperature difference, {m:5} a length in metres, {cm:5} a
## small length in centimetres.
static func expand(s: String) -> String:
	var re := RegEx.new()
	re.compile(TOKEN)
	var out := ""
	var at := 0
	for m in re.search_all(s):
		out += s.substr(at, m.get_start() - at)
		var kind := m.get_string(1)
		var id := m.get_string(2)
		if kind == "auto":
			out += auto(id)
		elif kind == "img":
			out += "[center][img=%d]%s[/img][/center]" % [IMAGE_WIDTH, image_path(id)]
		elif UNIT_KINDS.has(kind):
			out += unit(kind, float(id))
		else:
			out += link("%s:%s" % [kind, id], m.get_string(3))
		at = m.get_end()
	return out + s.substr(at)


## A number from guide text in the player's units (see expand()).
static func unit(kind: String, v: float) -> String:
	match kind:
		"c":
			return Units.temp(v)
		"dc":
			return Units.temp_diff(v)
		"m":
			return Units.length(v, 0)
		"cm":
			return Units.small(v)
	return str(v)


# --- generated sections ------------------------------------------------------

static func auto(name: String) -> String:
	var lines := PackedStringArray()
	match name:
		"stages":
			for sid in ["improvised", "basic", "refined"]:
				lines.append("  •  [b]%s[/b]: quality up to %d" % [GameData.stage_name(sid), int(GameData.stage_ceiling(sid))])
		"tools_by_stage":
			for sid in ["improvised", "basic", "refined"]:
				var names := PackedStringArray()
				for iid in GameData.items():
					var d := GameData.item(iid)
					if d.get("stage", "") == sid and d.get("category", "") in ["tool", "container"]:
						names.append(link("item:" + iid))
				lines.append("  •  %s: %s" % [GameData.stage_name(sid), ", ".join(names)])
		"tiers":
			var tiers: Array = GameData.quality_cfg()["tiers"]
			var parts := PackedStringArray()
			for i in tiers.size():
				var lo := int(tiers[i][1])
				var hi := "+" if i == tiers.size() - 1 else "-%d" % (int(tiers[i + 1][1]) - 1)
				parts.append("[b]%s[/b] %d%s" % [tiers[i][0], lo, hi])
			lines.append("Quality tiers: " + "  ·  ".join(parts))
		"quality":
			var qc := GameData.quality_cfg()
			lines.append("  •  An item with several parts scores the weighted mean of its parts, but never more than its weakest part + %d." % int(qc["cap_above_weakest"]))
			lines.append("  •  How it was made multiplies that: the surface, mistakes and your tool's quality. Together they stay between %s and %s." % [Percent.of(float(qc["modifier_min"])), Percent.of(float(qc["modifier_max"]))])
			lines.append("  •  Finally the tool's stage caps it (see %s)." % link("entry:progression"))
		"curing":
			for cat in ["wood", "fibre"]:
				var c := GameData.curing(cat)
				if c.is_empty():
					continue
				var h := float(c["hours"])
				lines.append("  •  [b]%s[/b] (%s): %s → %s after %d game hours (%s), %s." % [c.get("verb", cat), cat,
					GameData.condition(cat, c["from"]).get("name", c["from"]).to_lower(),
					GameData.condition(cat, c["to"]).get("name", c["to"]).to_lower(), int(h), _days(h),
					{"any": "anywhere, even in your inventory", "ground": "only while lying on the ground",
						"woodpile": "only while stacked in a woodpile", "rack": "only while hung on a drying rack"}.get(c["where"], c["where"])])
				if cat == "wood":
					var fast := PackedStringArray()
					for iid in GameData.items():
						var sp := float(GameData.item(iid).get("cure_speed", 1.0))
						if sp > 1.0:
							fast.append("%s in %d hours" % [link("item:" + iid), ceili(h / sp)])
					if not fast.is_empty():
						lines.append("      Split wood dries faster: %s." % ", ".join(fast))
				else:
					for iid in GameData.items():
						if GameData.item(iid).get("cure_where", "") == "rack":
							lines.append("      %s dries instead, in the same %d hours, only hung on a %s." % [link("item:" + iid), int(h), link("item:drying_rack")])
			lines.append("One game day is %d real minutes, so a game hour is %.0f real minutes. F6 → Time skips ahead." % [
				int(GameClock.REAL_SECONDS_PER_DAY / 60.0), GameClock.REAL_SECONDS_PER_DAY / 60.0 / 24.0])
		"surfaces":
			var done := {}
			for rid in GameData.recipes():
				var r := GameData.recipe(rid)
				var k: String = r.get("tool", "")
				if done.has(k) or StoneStriking.is_struck(rid):
					continue
				done[k] = true
				lines.append("  •  %s: %s" % [KIND_NAMES.get(k, k), _surface_line(r)])
			lines.append("Each recipe page has its own numbers.")
		"mistakes":
			var lo := 99
			var hi := 0
			for rid in GameData.recipes():
				var r := GameData.recipe(rid)
				if r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil":
					lo = mini(lo, int(r.get("max_mistakes", 3)))
					hi = maxi(hi, int(r.get("max_mistakes", 3)))
			lines.append("Each one leaves %s of the quality (less is lost as your skill grows). A recipe allows %s; one more ruins the piece. Ruined stone leaves some %s." % [
				Percent.of(1.0 - float(GameData.craft_cfg()["mistake_penalty"])), ("%d" % lo) if lo == hi else "%d to %d" % [lo, hi], link("entry:salvage", "salvage")])
		"fracture":
			for cond in ["sound", "weathered", "flawed", "heat_treated"]:
				var wp := {"src": Gathering.stack_of("chert_nodule", "chert", cond)}
				lines.append("  •  %s chert: about %.0f%% per strike with an average hammerstone, %.0f%% with a fine one" % [
					cond.capitalize(), 100.0 * Crafting.fracture_chance(wp, 50.0), 100.0 * Crafting.fracture_chance(wp, 90.0)])
			lines.append("  •  each flaw on or next to the struck cell: +%.0f%%" % (100.0 * float(GameData.craft_cfg()["flaw_fracture"])))
			lines.append("  •  knapping skill: down to %s as often at 100" % Percent.of(Skills.fracture_mult(100.0)))
			lines.append("When a fracture happens, the extra cell breaks off along a flaw if one is next to it.")
		"flaws":
			var fl := PackedStringArray()
			for cond in ["sound", "weathered", "flawed", "heat_treated"]:
				var fr := GameData.flaw_range("stone", cond)
				fl.append("%s %s" % [cond, ("%d" % int(fr[0])) if int(fr[0]) == int(fr[1]) else "%d-%d" % [int(fr[0]), int(fr[1])]])
			lines.append("Flaws per stone: %s. A strike on or next to a flaw is %.0f%% more likely to fracture, per flaw. Each flaw left inside the finished outline leaves %s of the quality." % [
				", ".join(fl), 100.0 * float(GameData.craft_cfg()["flaw_fracture"]), Percent.of(1.0 - float(GameData.craft_cfg()["flaw_penalty"]))])
		"salvage":
			for iid in GameData.items():
				var sv := GameData.salvage(iid)
				if sv.is_empty():
					continue
				var t := "  •  A ruined %s: 1 %s per %d cells struck off (up to %d)" % [link("item:" + iid, ItemDefs.item_name(iid).to_lower()),
					link("item:" + str(sv["flake"]), ItemDefs.item_name(sv["flake"]).to_lower()), int(sv["cells_per_flake"]), int(sv.get("max_flakes", 3))]
				if sv.has("core"):
					t += ", plus a %s if at least %d cells of stone are left" % [link("item:" + str(sv["core"]), ItemDefs.item_name(sv["core"]).to_lower()), int(sv.get("core_min_cells", 16))]
				lines.append(t + ".")
		"repair":
			for rid in GameData.recipes():
				var r := GameData.recipe(rid)
				if r["kind"] != "repair":
					continue
				var sg: Dictionary = Crafting.stages(r)[0]
				lines.append("  •  %s: %d swings %s, keeping %s of the quality each time" % [link("recipe:" + rid), int(sg["hits"]),
					"by hand" if sg.get("tool", "") == "" else "with " + Crafting.tool_word(sg), Percent.of(1.0 - float(r["quality_loss"]))])
		"skill":
			var sk := Skills.cfg()
			lines.append("Each strike or swing gives %s experience and each finished piece %s (half that for a ruined one). Level = 100 x experience / (experience + %d): level 50 at %d experience, 75 at %d." % [
				String.num(float(sk["xp_per_action"])), String.num(float(sk["xp_per_finish"])), int(sk["half_xp"]), int(sk["half_xp"]), 3 * int(sk["half_xp"])])
			lines.append("At level 100: knapping fractures %s as often, each mistake costs %s as much, and finished pieces get %s quality (never above the stage's limit)." % [
				Percent.of(Skills.fracture_mult(100.0)), Percent.of(Skills.mistake_mult(100.0)), Percent.of(Skills.quality_mod(100.0))])
		"climate":
			var c := Survival.cfg("climate")
			lines.append("On the first day it is coldest at about [b]%s[/b] around %s and warmest at about [b]%s[/b] around %s. Evenings cool slowly; mornings warm up faster." % [
				Units.temp(float(c["night_min_c"])), _clock(float(c["coldest_hour"])), Units.temp(float(c["day_max_c"])), _clock(float(c["warmest_hour"]))])
		"seasons":
			var cal := Calendar.cfg()
			lines.append("A year has four seasons of [b]%d game days[/b], spring first; each season has three months (early, mid and late) of about %d days. The game starts in early spring." % [
				int(cal["season_days"]), roundi(Calendar.month_days())])
			lines.append("The season length, %d days or %d, was picked when this world was made." % [SeasonLength.usual(), SeasonLength.short()])
			var parts := PackedStringArray()
			for i in 4:
				var mid := (float(i) * Calendar.season_days() + Calendar.season_days() * 0.5 - float(cal["start_day"])) * 24.0
				parts.append("%s about %s, days of %d hours" % [Calendar.season_name(mid), Units.temp(Climate.seasonal_mean_c(mid), 0), roundi(Calendar.day_length_h(mid))])
			lines.append("Mid-season averages: " + "; ".join(parts) + ".")
		"comfort":
			var b := Survival.cfg("body")
			var dressed := float(b["comfort_c"]) + Clothing.comfort_shift(Inventory.starting_clothes(), 0.0)
			lines.append("In your starting clothes you need at least [b]%s[/b] (%s with nothing on). Warmer clothes lower it. These raise it:" % [Units.temp(dressed, 0), Units.temp(float(b["comfort_c"]), 0)])
			lines.append("  •  being wet: up to %s when soaked" % Units.temp_diff(float(Survival.cfg("wetness")["comfort_penalty_c"]), -1, true))
			var nu := Survival.cfg("nutrition")
			for g in Survival.GROUPS:
				var gd: Dictionary = nu["groups"][g]
				if gd.has("comfort_c"):
					lines.append("  •  low %s: %s" % [str(gd["name"]).to_lower(), Units.temp_diff(float(gd["comfort_c"]), -1, true)])
			for st in nu["stages"]:
				if float(st.get("comfort_c", 0.0)) > 0.0:
					lines.append("  •  %s: %s" % [str(st["name"]).to_lower(), Units.temp_diff(float(st["comfort_c"]), -1, true)])
			lines.append("  •  sleeping on bare ground: %s" % Units.temp_diff(float(b["sleep_comfort_penalty_c"]), -1, true))
		"body_stages":
			var b := Survival.cfg("body")
			for st in b["stages"]:
				lines.append("  •  [b]%s[/b] below %s: %s" % [st["name"], Units.temp(float(st["below"])), _effects(st, "a warning (shivering burns food and tires you)")])
			lines.append("  •  [b]Death[/b] below %s" % Units.temp(float(b["fatal_below"])))
		"wetness":
			var w := Survival.cfg("wetness")
			var names := PackedStringArray()
			for st in w["stages"]:
				names.append("%s above %d" % [st["name"], int(st["above"])])
			lines.append("Water wets you by how deep it is where you stand: knee-deep (%s) to about [b]%d[/b] out of 100, and [b]%s[/b] (chest height) or deeper soaks you to 100, within about a game minute. Out of the water you dry by %.0f points an hour, plus %.1f for every %s of warmth you feel, so you dry much faster in the warm afternoon (and by a %s, once there is one). Stages: %s." % [
				Units.length(0.5), roundi(Survival.wet_cap(0.5)), Units.length(float(w["soaked_depth_m"])), float(w["dry_base_per_hour"]),
				float(w["dry_per_c_hour"]), Units.temp_diff(1.0), link("entry:fire", "fire"), ", ".join(names)])
		"water":
			var h := Survival.cfg("hydration")
			lines.append("You start at %d%%. It drops by %.1f an hour, up to %.1f more while you work, and more slowly asleep. Each sip gives +%d." % [
				int(h["start"]), float(h["drain_per_hour"]), float(h["exertion_drain_per_hour"]), int(h["sip_amount"])])
			for st in h["stages"]:
				lines.append("  •  [b]%s[/b] below %d%%: %s" % [st["name"], int(st["below"]), _effects(st, "a warning")])
			lines.append("At 0%% you die after [b]%d game hours[/b]." % int(h["fatal_hours_at_zero"]))
		"energy":
			var nu := Survival.cfg("nutrition")
			lines.append("You start with %d kcal and can hold up to %d. You burn %d an hour at rest, up to %d more while working and %d more while shivering: about %d a day if you take it easy." % [
				int(nu["start_kcal"]), int(nu["max_kcal"]), int(nu["burn_per_hour"]), int(nu["exertion_burn_per_hour"]),
				int(nu["shiver_burn_per_hour"]), int(float(nu["burn_per_hour"]) * 24.0)])
			for st in nu["stages"]:
				var at := "at 0 kcal" if float(st["below"]) < 1.0 else "below %d kcal" % int(st["below"])
				lines.append("  •  [b]%s[/b] %s: %s" % [st["name"], at, _effects(st, "a warning")])
			lines.append("Starving for [b]%d game hours[/b] kills you. Your stomach limits how fast you can eat: each portion fills part of it, and it empties by %d%% an hour." % [
				int(nu["fatal_hours_starving"]), int(nu["digest_per_hour"])])
		"diet":
			var nu := Survival.cfg("nutrition")
			lines.append("Four nutrient groups, each 0-100, start at %d and fade by %.1f an hour. Below %d, each has its own effect:" % [
				int(nu["group_start"]), float(nu["group_fade_per_hour"]), int(nu["group_low"])])
			for g in Survival.GROUPS:
				var gd: Dictionary = nu["groups"][g]
				lines.append("  •  [b]%s[/b], low: %s" % [gd["name"], _effects(gd, "no effect yet")])
		"foods":
			for iid in GameData.items():
				if Survival.is_food(iid):
					lines.append("  •  %s: %s" % [link("item:" + iid), _portion(iid)])
		"rest":
			var fa := Survival.cfg("fatigue")
			for st in fa["stages"]:
				lines.append("  •  [b]%s[/b] after %d h awake: %s" % [st["name"], int(st["above"]), _effects(st, "a warning")])
			lines.append("  •  At [b]%d h[/b] you collapse and fall asleep where you stand." % int(fa["collapse_hours"]))
			lines.append("Sleep needs at least %d h awake and a body temperature of at least %s. [b]%d h[/b] asleep on the bare ground clear all your exhaustion, however much you have; a better bed clears it sooner. A shorter sleep clears its share, never less than %d h of exhaustion for each of those hours. Rested, you can sleep on as long as you like and get up with Z; you wake by yourself only when you get too cold (below %s) or are parched or starving. While every player sleeps, time runs [b]x%d[/b]; in co-op a sleeper is told how many are asleep until then, and a player who is up sees who is." % [
				int(fa["min_to_sleep"]), Units.temp(float(fa["sleep_min_core_c"])), int(fa["full_rest_hours"]), int(ceilf(float(fa["full_rest_floor_h"]) / float(fa["full_rest_hours"]))),
				Units.temp(float(fa["wake_below_core_c"])), int(fa["sleep_time_scale"])])
		"respawn":
			var r := Survival.cfg("respawn")
			lines.append("You come back with %d%% water, %d kcal and every nutrient group at %d." % [int(r["hydration"]), int(r["kcal"]), int(r["groups"])])
			lines.append("A camp needs its fire pit within %s of the bed, and a roof no more than %s above it." % [Units.length(float(r["camp_radius_m"]), 0), Units.length(float(r["camp_roof_m"]), 0)])
		"tinder":
			var fc := GameData.fire_cfg()
			for mid in fc["tinder"]:
				var parts := PackedStringArray()
				for cnd in fc["tinder"][mid]:
					parts.append("%s %d%%" % [GameData.condition(GameData.material(mid)["category"], cnd).get("name", cnd).to_lower(), int(fc["tinder"][mid][cnd])])
				lines.append("  •  %s: %s dry" % [GameData.material(mid).get("name", mid), ", ".join(parts)])
			for iid in GameData.items():
				var ig: Dictionary = GameData.item(iid).get("tool", {}).get("ignite", {})
				if not ig.is_empty():
					lines.append("  •  %s: %d strokes with bone-dry tinder (%.1f s each at quality 50)" % [link("item:" + iid), int(ig["strokes"]), float(ig["swing"])])
			lines.append("Lighting never fails, but damp tinder needs more strokes: twice as many at 50%% dry, and never more than %d times as many. Cold hands or exhaustion need more too." % int(fc["max_drill_factor"]))
		"fuel":
			var fc2 := GameData.fire_cfg()
			for iid in fc2["pieces"]:
				var kind: String = fc2["pieces"][iid]
				var best := PackedStringArray()
				for mid in GameData.materials():
					if GameData.material(mid)["category"] != "wood":
						continue
					var pc := {"item": iid, "material": mid, "condition": "seasoned"}
					best.append("%s %s" % [GameData.material(mid)["name"].to_lower(), Fires.game_time(Fires.piece_hours(pc))])
				lines.append("  •  %s (%s): %s" % [link("item:" + iid), kind, ", ".join(best)])
			lines.append("Green wood (moisture over %d%%) won't catch from tinder or kindling and gives half the heat once the fire is going; rotting wood gives less still." % int(fc2["max_moisture"]))
		"kindling":
			var fk := GameData.fire_cfg()
			var effs := PackedStringArray()
			for iid in fk.get("kindling_efficiency", {}):
				effs.append("%s %d min" % [link("item:" + iid), roundi(float(fk["catch_minutes"]) / float(fk["kindling_efficiency"][iid]))])
			lines.append("the kindling has to burn about %s first (%s)." % [Fires.game_time(float(fk["catch_minutes"]) / 60.0), ", ".join(effs)])
		"splitting":
			var fs := GameData.fire_cfg()
			var tl := PackedStringArray()
			for iid in GameData.items():
				if Firewood.can_split(iid):
					tl.append("%s: %s" % [link("item:" + iid), Firewood.outputs_text(Firewood.outputs(iid, 50.0, "split", "billet"))])
			lines.append("One raw timber splits into %d pieces' worth; how many come out as firewood depends on the axe (a better tool gives a little more), and the rest come out as kindling and scraps. At average quality: %s. Wedges and a mallet will split cleaner still." % [
				int(fs["pieces_per_billet"]), "; ".join(tl)])
		"boiling":
			var fb := GameData.fire_cfg()
			lines.append("%s of water takes about %d game minutes on the embers to boil; food then boils in %d minutes. That much water holds %d portions, and about %s of water steams away per game hour." % [
				Units.volume(1.0, 2), roundi(float(fb["heat_minutes_per_l"])), roundi(float(fb["boil_minutes"])), roundi(float(fb["portions_per_l"])), Units.volume(float(fb["boil_off_l_per_hour"]))])
		"hardening":
			var fd := GameData.fire_cfg()
			lines.append("It takes about %d game minutes on the embers; past %d it chars. A hardened point gets +%d quality (up to its stage's ceiling) and lasts %s times as long; a charred one loses %d%% of its quality. An open flame does it %s times as fast, so it chars quickly." % [
				roundi(float(fd["harden_minutes"])), roundi(float(fd["char_minutes"])), roundi(float(fd["harden_q_bonus"])),
				str(snappedf(float(fd["harden_dur_mult"]), 0.1)), roundi(100.0 * float(fd["char_q_loss"])), str(snappedf(float(fd["harden_flame_rate"]), 0.1))])
		"hot_stones":
			var fh := GameData.fire_cfg()
			var cl := PackedStringArray()
			for m in fh["crack"]:
				cl.append("%s %d%%" % [GameData.material(m).get("name", m), roundi(100.0 * float(fh["crack"][m][0]))])
			lines.append("A stone is hot after about %d game minutes in a burning or glowing fire, and stays hot in the tongs for about %d. %s of water needs about %s hot stones to boil; after that each stone keeps that much water boiling for about %d minutes. A fire holds %d stones. Chance a sound stone cracks on its first heating: %s; it rises with every heating, and weathered or flawed stones crack sooner." % [
				roundi(float(fh["stone_heat_minutes"])), roundi(float(fh["stone_hot_minutes"])), Units.volume(1.0, 2), str(snappedf(float(fh["stones_per_l"]), 0.1)),
				roundi(float(fh["keep_minutes_l"])), int(fh["max_stones"]), ", ".join(cl)])
		"ash":
			var fa := GameData.fire_cfg()
			# How soon a kept fire gets there, in lengths of raw timber and
			# hours of oak (found by the night 3 run in the rain, 2026-12-26:
			# its camp fire in the open was choked after a day to a day and a half).
			var per_length := float(GameData.item("billet").get("weight", 0.0)) * float(fa["ash_per_kg"])
			var lengths := floori(float(fa["ash_max_kg"]) / maxf(per_length, 0.0001))
			var oak_h := roundi(lengths * Fires.piece_hours({"item": "billet", "material": "oak", "condition": "deadwood"}))
			lines.append("About %s per %s of wood burned. At %s the fire is choked: nothing new catches and it can't be lit." % [
				Units.mass(float(fa["ash_per_kg"]) * 10.0), Units.mass(10.0, 0), Units.mass(float(fa["ash_max_kg"]))])
			# The plain-words rhythm holds only while the numbers give it.
			var rhythm := ": a fire kept going day and night needs clearing every day or two" if oak_h >= 24 and oak_h <= 72 else ""
			lines.append("[b]How soon:[/b] about %d lengths of %s fill the pit. That is about %d hours of dry oak burning in still air, and sooner in wind or with wood that burns faster%s." % [
				lengths, link("item:billet", ItemDefs.item_name("billet").to_lower()), oak_h, rhythm])
			lines.append("[b]Clearing it:[/b] ash can't be scooped from under a fire or its embers, so let it go out first. Then hold the left mouse button on the cold pit with a %s (one %s per spadeful). Stop when it is empty: with no ash left, the spade fills the pit in. Lay new tinder and light it again." % [
				link("item:wooden_spade"), link("item:wood_ash")])
		"woodpile":
			lines.append("A pile holds up to %s." % Units.mass(Woodpiles.max_kg(), 0))
		"fire_heat":
			var fc3 := GameData.fire_cfg()
			lines.append("A fire burning well adds up to %s to the air you feel within %s, fading to nothing at %s. Kindling gives half that, embers about a third. Oak and birch burn hotter than pine and spruce. The warmer you feel, the faster you warm back up after a cold spell." % [
				Units.temp_diff(Fires.felt_warmth(float(fc3["peak_c"])), 0), Units.length(float(fc3["full_radius_m"]), 1), Units.length(float(fc3["radius_m"]), 0)])
		"fire_temps":   # a fire's own heat in degrees (FireHeat; Block, question 3535)
			var smc := Smelting.cfg()
			var fhc := FireHeat.cfg()
			lines.append("Tinder flames are about %s, a wood fire about %s, embers about %s and banked embers about %s. A fire mostly of charcoal reaches about %s, and bellows blast it hotter still. Copper melts at %s, so a wood fire never melts it." % [
				Units.temp(float(fhc["tinder_c"]), 0), Units.temp(float(smc["wood_c"]), 0), Units.temp(float(smc["embers_c"]), 0),
				Units.temp(float(fhc["banked_c"]), 0), Units.temp(float(smc["charcoal_c"]), 0), Units.temp(float(smc["melt_c"]), 0)])
		"carry":
			var cc := GameData.carry_cfg()
			lines.append("Weight only slows you down: full speed up to %s, then slower, down to %s speed at %s. No sprinting above %s." % [
				Units.mass(float(cc["comfortable_kg"]), 0), Percent.of(float(cc["slowest_speed"])), Units.mass(float(cc["heavy_kg"]), 0), Units.mass(float(cc["no_sprint_above_kg"]), 0)])
		"wild_plants":
			var sps: Array = GameData.plants_cfg("species").keys()
			sps.sort()
			for sp in sps:
				var pd := GameData.plant(sp)
				var gives := PackedStringArray()
				for g in pd.get("gives", []):
					gives.append(link("item:" + str(g["item"])))
				lines.append("  •  [b]%s[/b] (%s): %s" % [Mushrooms.stand_name(sp), WHERE_NAMES.get(str(pd.get("where", "")), str(pd.get("where", ""))), ", ".join(gives)])
		"animals":
			var spc: Dictionary = Animals.cfg("species")
			for sp in spc:
				var s: Dictionary = spc[sp]
				var act: Array = s.get("active", [0, 24])
				var when := "day and night" if int(act[0]) == 0 and int(act[1]) == 24 else "%s to %s" % [_clock(float(act[0])), _clock(float(act[1]))]
				var note := ""
				if bool(s.get("charge", false)):
					note = "; turns on you if hurt or crowded"
				elif sp == "wolf":
					note = "; some nights, hunts you"
				var hab_name: String = HABITAT_NAMES.get(str(s.get("habitat", "")), str(s.get("habitat", "")))
				if str(s.get("waters", "fresh")) == "sea":
					hab_name = "the sea" + (", on the bed" if bool(s.get("bottom", false)) else "")
				elif str(s.get("waters", "fresh")) == "lagoon":
					hab_name = "lagoons behind a pebble bar"
				elif str(s.get("waters", "fresh")) == "both":
					hab_name += " and the sea"
				if s.has("current"):   # river and lake fish (FishWaters)
					hab_name += {"fast": ", in running water", "slow": ", in slow or still water", "still": ", in still water"}.get(str(s["current"]), "")
				if s.has("cold_c"):   # the Arctic char: cold lakes only
					hab_name += ", only where summers stay cold"
				# Months by water (river fish); a species of the sea alone (the
				# basking shark in summer) shows its sea months.
				var fm: Array = FishWaters.months_by_water(s).get("fresh", [])
				var sm: Array = FishWaters.months_by_water(s).get("sea", [])
				if str(s.get("waters", "fresh")) == "sea" and sm.size() == 2:
					hab_name += ", only %s to %s" % [Calendar.month_label(int(sm[0])), Calendar.month_label(int(sm[1]))]
				if fm.size() == 2:
					hab_name += ", inland only %s to %s" % [Calendar.month_label(int(fm[0])), Calendar.month_label(int(fm[1]))]
				lines.append("  •  [b]%s[/b]: %s, active %s%s" % [s.get("name", sp), hab_name, when, note])
		"traps":
			var tc: Dictionary = Animals.cfg("traps")
			for kind in tc:
				if str(kind).begins_with("_") or not GameData.items().has(kind):
					continue
				var k: Dictionary = tc[kind]
				var names := PackedStringArray()
				for sp in k.get("catch", {}):
					names.append(str(Animals.cfg("species").get(sp, {}).get("name", sp)).to_lower())
				var need := ""
				if k.has("bait"):
					need = "; carry bait (%s) when you set it" % ", ".join(PackedStringArray((k["bait"] as Array).map(func(b): return ItemDefs.item_name(str(b)).to_lower())))
				elif k.has("keeps"):
					need = "; needs a heavy stone (rubble) carried"
				elif bool(k.get("pit", false)):
					need = "; set over a pit dug %s deep" % Units.length(float(k.get("depth_m", 1.5)), 1)
				lines.append("  •  %s (%s): %s%s" % [link("item:" + kind), "in water" if bool(k.get("water", false)) else "on land", ", ".join(names), need])
		"shelter_classes":
			var sc := Survival.cfg("shelter")
			lines.append("  •  [b]Open air[/b]: no roof over you. No extra warmth.")
			lines.append("  •  [b]Covered[/b]: a roof overhead. %s." % Units.temp_diff(float(sc["covered_c"]), 1, true))
			lines.append("  •  [b]Partial[/b]: a roof and three or more walls. %s." % Units.temp_diff(float(sc["partial_c"]), 0, true))
			lines.append("  •  [b]Shelter[/b]: a closed room with at most %d openings. Up to %s, by how well it keeps heat in." % [int(sc["openings_max"]), Units.temp_diff(float(sc["shelter_c"]), 0, true)])
			lines.append("  •  [b]Solid shelter[/b]: a closed room whose walls and roof insulate well. Up to %s." % Units.temp_diff(float(sc["solid_c"]), 0, true))
			lines.append("A room is at most %s across and %s high. Each opening costs a little warmth; a gap up to %d blocks wide counts as one opening, a wider one as one per %d blocks." % [
				Units.length(float(sc["room_max_m"]), 0), Units.length(float(sc["ceiling_max_m"]), 0), int(sc["blocks_per_opening"]), int(sc["blocks_per_opening"])])
		"lights":
			for iid in GameData.items():
				var lt: Dictionary = GameData.item(iid).get("light", {})
				if lt.is_empty():
					continue
				if str(lt.get("kind", "")) == "lamp":
					lines.append("  •  %s: lights about %s around it; each fill of fat burns %s, up to %s" % [link("item:" + iid), Units.length(float(lt["range_m"]), 1),
						Fires.game_time(float(lt["fuel_h"])), Fires.game_time(float(lt["fuel_max_h"]))])
				else:
					lines.append("  •  %s: burns %s, lights about %s around you" % [link("item:" + iid), Fires.game_time(float(lt["burn_h"])), Units.length(float(lt["range_m"]), 0)])
		"materials":
			lines.append(MaterialAdvice.guide_table())
		"map_tiers":
			var tiers: Dictionary = GameData.maps_cfg("tiers")
			for iid in tiers:
				var t: Dictionary = tiers[iid]
				var side: Array = t["side_m"]
				var extra := PackedStringArray()
				if int(t.get("pages", 1)) > 1:
					extra.append("%d pages" % int(t["pages"]))
				if int(t.get("auto_pages", 0)) > 1:
					extra.append("lays up to %d pages by itself as you walk off one" % int(t["auto_pages"]))
				if bool(t.get("live", false)):
					extra.append("marks itself in the map slot")
				if int(t.get("fade_days", 0)) > 0:
					extra.append("fades over about %d days" % int(t["fade_days"]))
				if float(t.get("death_q_loss", 0)) > 0.0:
					extra.append("loses quality if you die carrying it")
				lines.append("  •  %s: covers %s to %s a side by quality, sees %s around you%s" % [link("item:" + iid),
					Units.length(float(side[0]), 0), Units.length(float(side[1]), 0), Units.length(float(t["sight_m"]), 0),
					"" if extra.is_empty() else "; " + ", ".join(extra)])
	return "\n".join(lines)


const WHERE_NAMES := {"valley": "damp valley ground", "stream_edge": "stream and river shallows", "under_oak": "under oaks", "under_birch": "under birches", "under_beech": "under beeches", "under_crab_apple": "under crab apple trees", "under_wild_cherry": "under wild cherry trees",
	"outcrop": "on the bare rock of limestone outcrops", "meadow": "open meadows", "forest": "in the forest", "bank": "on river and stream banks",
	"marsh": "around ponds", "moor": "on granite moors", "moor_wet": "in the wet hollows of granite moors",
	"bog": "on the moss of raised bogs", "bog_pool": "at the edges of bog pools", "fen": "in sedge fens",
	"moor_taiga": "on granite moors and under the taiga's trees", "taiga": "under the taiga's trees", "taiga_wet": "on wet ground in the taiga",
	"floodplain": "on the flood meadows of big rivers",
	"sea_beach": "on the beach along the tide line", "sea_edge": "at the sea's edge", "sea_flats": "on sand the low tide bares",
	"sea_gravel": "on gravel out in the sea", "sea_meadow": "in seagrass meadows on sheltered sand", "sea_oyster": "on reefs and sheltered gravel shallows",
	"sea_reef": "in kelp forests on rocky reefs", "sea_rocks": "on rocks and gravel at low water", "sea_sand": "on sandy sea shallows",
	"sea_boulders": "on the rocks of boulder reefs, out past the shallows",
	"stump": "on the stump of a felled tree, a few seasons after felling",
	"farmed": "only where you set it out yourself, in the shallow sea"}
const HABITAT_NAMES := {"open": "open ground", "forest": "forest", "water": "rivers, streams and ponds", "shore": "near the water's edge", "coast": "on the coast, hauled out by the sea",
	"hills": "the hills", "any": "anywhere"}


static func _clock(h: float) -> String:
	return "%02d:%02d" % [int(h), roundi(fmod(h, 1.0) * 60.0)]


## "speed x0.92, crafting x0.93, no sprinting" from a survival stage.
static func _effects(st: Dictionary, none: String) -> String:
	var parts := PackedStringArray()
	if float(st.get("speed", 1.0)) < 1.0:
		parts.append("speed x%s" % String.num(float(st["speed"]), 2))
	if float(st.get("craft", 1.0)) < 1.0:
		parts.append("crafting x%s" % String.num(float(st["craft"]), 2))
	if not bool(st.get("sprint", true)):
		parts.append("no sprinting")
	if float(st.get("fatigue", 1.0)) > 1.0:
		parts.append("exhaustion builds x%s faster" % String.num(float(st["fatigue"]), 2))
	if float(st.get("comfort_c", 0.0)) > 0.0:
		parts.append("you need %s more warmth" % Units.temp_diff(float(st["comfort_c"])))
	return none if parts.is_empty() else ", ".join(parts)


## "60 kcal, starch +10, greens +1, water +2; fills 14% of the stomach".
static func _portion(iid: String) -> String:
	var f := Survival.food_of(iid)
	var groups: Dictionary = Survival.cfg("nutrition")["groups"]
	var parts := PackedStringArray(["%d kcal" % int(f.get("kcal", 0))])
	for g in Survival.GROUPS:
		if float(f.get(g, 0.0)) > 0.0:
			parts.append("%s +%d" % [str(groups[g]["name"]).to_lower(), int(f[g])])
	if float(f.get("water", 0.0)) > 0.0:
		parts.append("water +%d" % int(f["water"]))
	return "%s; fills %d%% of the stomach" % [", ".join(parts), int(f.get("bulk", 0))]


static func _days(h: float) -> String:
	var d := h / 24.0
	return "1 day" if is_equal_approx(d, 1.0) else ("%s days" % (str(int(d)) if is_equal_approx(d, roundf(d)) else "%.1f" % d))


static func _surface_line(r: Dictionary) -> String:
	var parts := PackedStringArray()
	var surfs: Dictionary = r.get("surfaces", {})
	var keys := surfs.keys()
	keys.sort_custom(func(a, b): return float(surfs[a]) > float(surfs[b]))
	for s in keys:
		parts.append("%s %s" % [str(GameData.surfaces().get(s, s)).get_slice(" ", 0), Percent.of(float(surfs[s]))])
	return "  ·  ".join(parts)


# --- recipe and item pages ------------------------------------------------------

static func _recipe_text(rid: String, full := true) -> String:
	var r := GameData.recipe(rid)
	if r.is_empty():
		return ""
	var out_id: String = r["output"]
	var od := GameData.item(out_id)
	var stage: String = od.get("stage", "")
	var lines := PackedStringArray()
	var made := link("item:" + out_id)
	if int(r.get("count", 1)) > 1:
		made += " x%d" % int(r["count"])
	if stage != "" and stage != "raw":
		made += "   ·   %s stage, quality up to %d" % [GameData.stage_name(stage), int(GameData.stage_ceiling(stage))]
	var input: String = r["input"]
	if r["kind"] == "repair":
		lines.append("[b]Repairs:[/b] a worn %s. It comes back at full durability, and its quality drops by %d%% each time. See %s." % [
			link("item:" + input), roundi(100.0 * float(r["quality_loss"])), link("entry:repair")])
		lines.append("[b]Start with:[/b] the worn %s, laid on a surface (%s). One that is still sharp can't be laid down for this." % [
			link("item:" + input), link("entry:workpieces", "how")])
	else:
		lines.append("[b]Makes:[/b] " + made)
		lines.append("[b]Start with:[/b] 1 %s, laid on a surface (%s). %s" % [link("item:" + input), link("entry:workpieces", "how"), _how_to_get(input, full)])
	var ex := Crafting.all_uses(r)
	if not ex.is_empty():
		var parts := PackedStringArray()
		for k in ex:
			parts.append("%d %s" % [int(ex[k]), link("item:" + k)])
		lines.append("[b]Also uses:[/b] %s, from your inventory %s." % [", ".join(parts),
			"when it's finished" if r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil" else "as the step that needs it is done"])
	if r["kind"] == "coil":
		lines.append("[b]Method:[/b] coil building. Press E on the clay and build the wall from the base up, %d coils (about %.1f s each): left click a cell in the lit row to lay that coil out to it, matching the dashed outline, then right click to smooth it down into the coil below. Each cell off the outline is a mistake, and so is a coil set more than a cell further out than the one under it; more than %d and the wall slumps back into a lump of clay. A coil never smoothed in leaves a weak seam that may crack in the firing. The best filler you carry is kneaded in with the first coil, and a hammerstone carried burnishes the finished pot. See %s." % [
			Coiling.total(r), float(r["seconds"]), int(r.get("max_mistakes", 3)), link("entry:pottery", "pottery")])
	elif r["kind"] == "weave":
		lines.append("[b]Method:[/b] weaving. Press E on the workpiece and work the grid row by row: left click passes the weft over a crossing, right click under it, to match the pattern (%d crossings, about %.1f s each). A wrong crossing is a mistake; more than %d and you unpick it and get the stock back. See %s." % [
			Weaving.total(r), float(r["seconds"]), int(r.get("max_mistakes", 3)), link("entry:pattern_work")])
	elif r["kind"] == "pattern":
		lines.append("[b]Tool:[/b] %s." % ("your hands, or anything you hold" if r.get("tool", "") == "" else Crafting.tool_word(r) + ", selected on the hotbar"))
		lines.append("[b]Method:[/b] %s. Place the outline first (move, turn or flip it to keep %s outside), then remove %d cells and keep the outline (shown below). Up to %d mistakes. See %s." % [
			"Knapping" if r.get("tool", "") == "knap" else "Carving", link("entry:flaws", "flaws"), Crafting.total_to_remove(r),
			int(r.get("max_mistakes", 3)), link("entry:pattern_work")])
	else:
		var sl := PackedStringArray()
		var ss := Crafting.stages(r)
		for i in ss.size():
			var sg: Dictionary = ss[i]
			var u := ""
			if not sg.get("uses", {}).is_empty():
				var us := PackedStringArray()
				for k in sg["uses"]:
					us.append("%d %s" % [int(sg["uses"][k]), link("item:" + k)])
				u = "; uses " + ", ".join(us)
			sl.append("  %d.  %s: %d swing%s of about %.1f s, %s%s." % [i + 1, sg["verb"], int(sg["hits"]), "" if int(sg["hits"]) == 1 else "s",
				float(sg["seconds"]), "by hand" if sg.get("tool", "") == "" else "with " + Crafting.tool_word(sg), u])
			if bool(sg.get("fire", false)):
				sl[sl.size() - 1] += " Needs a burning fire or embers beside the workpiece."
			if bool(sg.get("optional", false)):
				sl[sl.size() - 1] += " Optional%s: the work stops here and asks, right click does it, holding the left mouse button leaves it out." % (", and it raises the quality (to %s)" % Percent.of(float(sg["glue"])) if sg.has("glue") else "")
		if StoneStriking.is_struck(rid):
			lines.append("[b]Method:[/b] hold the cobble in your hand, aim at solid rock or a boulder and hold the left mouse button: %d blows of about %.1f s each. Nothing is laid down and there is no list to choose from. A soft cobble crumbles instead." % [
				int(ss[0]["hits"]), float(ss[0]["seconds"])])
		else:
			lines.append("[b]Method:[/b] hold the left mouse button on the workpiece, %s. See %s.\n%s" % [
				"one step after another" if ss.size() > 1 else "in one step", link("entry:timed_jobs"), "\n".join(sl)])
	if not StoneStriking.is_struck(rid):
		lines.append("[b]Surfaces:[/b] " + _surface_line(r))
	var q_from := "the material's own quality, the surface, your tool's quality"
	if r["kind"] == "repair":
		q_from = "the tool's quality before, less %d%%" % roundi(100.0 * float(r["quality_loss"]))
	elif r["kind"] == "pattern":
		q_from += ", any mistakes, flaws left inside the outline"
	elif r["kind"] == "weave":
		q_from += ", any wrong crossings"
	elif r["kind"] == "coil":
		q_from += ", any uneven or sagging coils"
	if r["kind"] != "repair":
		if (r.get("parts", []) as Array).size() > 1:
			q_from += ", the quality of the parts you add (they're averaged, capped at the weakest + 20)"
		q_from += " and your %s (see %s)" % [link("entry:skill", Skills.kind_name(Skills.kind_of(r)).to_lower() + " skill"), link("entry:quality", "quality")]
	lines.append("[b]Quality comes from:[/b] %s." % q_from)
	var uses := _used_in(out_id, full)
	if uses != "":
		lines.append("[b]Leads to:[/b] " + uses)
	var does := tool_uses(out_id)
	if does != "":
		lines.append("[b]What it does:[/b] " + does + ".")
	return "\n\n".join(lines)


static func _how_to_get(iid: String, full := true) -> String:
	var by := DataLookups.making(iid)
	if not by.is_empty():
		return "Made by: %s." % link_list(by, full)
	return expand(GameData.source(iid))


## Links to the recipes that take this item as stock or as an extra part.
static func _used_in(iid: String, full := true) -> String:
	var ls := []
	for rid in DataLookups.touching(iid):
		var r := GameData.recipe(rid)
		if r.get("kind", "") != "repair" and (r.get("input", "") == iid or Crafting.all_uses(r).has(iid)):
			ls.append(rid)
	return link_list(ls, full)


## One of F1's help pages as a guide page: each "Name   keys" line a row of
## a table (lines indented under it join it), other lines as they are.
static func _controls_text(i: int) -> String:
	var hp := HUD.help_pages()
	if i < 0 or i >= hp.size():
		return ""
	var rows := []
	var loose := PackedStringArray()
	for raw in str(hp[i][1]).split("\n"):
		var ln := raw.replace("[", "[lb]")
		if ln.strip_edges() == "":
			continue
		if ln.begins_with(" ") and not rows.is_empty():
			rows[-1][1] += " " + ln.strip_edges()
		elif ln.length() > 12 and ln[0] != " " and ln[11] == " " and ln[10] != ".":
			rows.append([ln.substr(0, 12).strip_edges(), ln.substr(12).strip_edges()])
		else:
			loose.append(ln.strip_edges())
	var out := "F1 shows these keys over the game too (press it again for the next page).\n\n"
	if not rows.is_empty():
		out += "[table=2]"
		for r in rows:
			out += "[cell][b]%s[/b]   [/cell][cell]%s[/cell]" % [r[0], r[1]]
		out += "[/table]"
	if not loose.is_empty():
		out += "\n\n" + "\n\n".join(loose)
	return out


## Long recipe lists on generated pages (question 3002, Block 2026-12-23):
## recipes sharing a name before its brackets are joined into one entry
## ("Rawhide strip (11 ways: beaver, fox...)", each way a link named by what
## sets it apart), and past LIST_SHOWN entries the rest wait behind an "and N
## more" link (MORE) unless `full`.
const LIST_SHOWN := 8
const MORE := "more:lists"


static func link_list(rids: Array, full := true) -> String:
	var groups := []
	var at := {}
	for rid in rids:
		var base := title("recipe:" + str(rid)).get_slice(" (", 0)
		if not at.has(base):
			at[base] = groups.size()
			groups.append([base, []])
		(groups[at[base]][1] as Array).append(str(rid))
	var parts := PackedStringArray()
	for g in groups:
		var ids: Array = g[1]
		if ids.size() == 1:
			parts.append(link("recipe:" + str(ids[0])))
			continue
		var tails := []
		for rid in ids:
			var nm := title("recipe:" + str(rid))
			var open := nm.find(" (")
			tails.append(nm.substr(open + 2).trim_suffix(")") if open >= 0 else "")
		var short := _trim_common(tails)
		var ls := PackedStringArray()
		var shown := ids.size() if full or ids.size() <= LIST_SHOWN else LIST_SHOWN
		for i in shown:
			ls.append(link("recipe:" + str(ids[i]), short[i] if short[i] != "" else "way %d" % (i + 1)))
		if shown < ids.size():
			# One name made many ways (Cordage) is cut short like a long list.
			ls.append(link(MORE, "and %d more" % (ids.size() - shown)))
		parts.append("%s (%d ways: %s)" % [g[0], ids.size(), ", ".join(ls)])
	if full or parts.size() <= LIST_SHOWN:
		return ", ".join(parts)
	return ", ".join(parts.slice(0, LIST_SHOWN)) + ", " + link(MORE, "and %d more" % (parts.size() - LIST_SHOWN))


## The words that set each text apart: words every one starts or ends with
## are dropped ("cut from beaver rawhide", "cut from fox rawhide" -> "beaver",
## "fox"). A text left empty keeps all its words.
static func _trim_common(texts: Array) -> Array:
	var ws := []
	var shortest := 1 << 20
	for tx in texts:
		var w := str(tx).split(" ", false)
		ws.append(w)
		shortest = mini(shortest, w.size())
	var lead := 0
	while lead < shortest and _all_same(ws, func(w: PackedStringArray) -> String: return w[lead]):
		lead += 1
	var tail := 0
	while tail < shortest - lead and _all_same(ws, func(w: PackedStringArray) -> String: return w[w.size() - 1 - tail]):
		tail += 1
	var out := []
	for i in ws.size():
		var w: PackedStringArray = ws[i]
		var mid := " ".join(w.slice(lead, w.size() - tail)).strip_edges().trim_suffix(",").trim_suffix(";").strip_edges()
		out.append(mid if mid != "" else str(texts[i]))
	return out


static func _all_same(ws: Array, pick: Callable) -> bool:
	var first := str(pick.call(ws[0]))
	for w in ws:
		if str(pick.call(w)) != first:
			return false
	return true


## What a tool action leads to in the world, for the craft panel's "Leads to"
## line (decided by Block, M6 playtest).
const ACTION_LEADS := {"chop": "raw timber", "strip": "birch bark", "ignite": "fire", "loosen": "loose earth and clay",
	"scoop": "loose earth and clay", "break": "broken rock"}
## What a placed building part (its `places_shape`) makes of a shelter.
const SHAPE_LEADS := {"BEAM": "a roof frame", "RAFTER": "a roof frame", "POST": "a roof frame",
	"WATTLE_WALL": "shelter walls", "BARK_WALL": "shelter walls", "HURDLE_DOOR": "a closed room",
	"PLANK_DOOR": "a closed room", "PLANK_SHUTTER": "a closed room", "CHIMNEY": "a smokehouse"}
## Fire steps the first-day entry doesn't link yet; ranked with its recipes.
const EARLY_RECIPES := ["tinder_from_grass", "tinder_from_bark", "fire_drill"]
const LEADS_SHOWN := 3


## Recipes in the field guide's first-day walkthrough, in the order it names
## them, then EARLY_RECIPES: the early loop, listed first in "Leads to".
static func early_recipes() -> Array[String]:
	var out: Array[String] = []
	for line in _entry("first_day").get("text", []):
		var s := str(line)
		var i := s.find("{recipe:")
		while i >= 0:
			var j := s.find("}", i)
			var rid := s.substr(i + 8, j - i - 8).get_slice("|", 0)
			if not out.has(rid):
				out.append(rid)
			i = s.find("{recipe:", j)
	for rid in EARLY_RECIPES:
		if not out.has(rid) and GameData.recipe(rid).size() > 0:
			out.append(rid)
	return out


## The names of what recipe `rid`'s output leads to, most useful first: what
## its tool actions do in the world (raw timber, birch bark, fire), lighting a
## fire for tinder and fuel, then the recipes that take it as stock or a part,
## then the recipes its tool actions can work. Early-loop recipes come first,
## then lower stages and fewer parts.
static func leads_to_names(rid: String) -> Array[String]:
	var out: Array[String] = []
	var oid := str(GameData.recipe(rid).get("output", ""))
	if oid == "":
		return out
	var acts := ToolDefs.tool_data(oid)
	for a in acts:
		if ACTION_LEADS.has(a) and not out.has(ACTION_LEADS[a]):
			out.append(ACTION_LEADS[a])
	if (GameData.item(oid).get("tinder", false) or Fires.piece_kind(oid) != "") and not out.has("fire"):
		out.append("fire")
	# Building parts: what they make of a shelter (M5), so building shows up.
	var od := GameData.item(oid)
	var shape := str(od.get("places_shape", ""))
	if SHAPE_LEADS.has(shape):
		out.append(SHAPE_LEADS[shape])
	if od.has("roof_cover"):
		out.append("a roof")
	var early := early_recipes()
	var found: Array = []   # [sort key, output]: early loop first, then stock or part before tool work
	var order := 0
	for r_id in GameData.recipes():
		order += 1
		var r := GameData.recipe(r_id)
		if r.get("kind", "") == "repair" or str(r.get("output", "")) == oid:
			continue
		var uses := Crafting.all_uses(r)
		var key := (early.find(r_id) if early.has(r_id) else 999) * 10000000 + _stage_rank(str(r["output"])) * 100000 + mini(uses.size(), 99) * 1000 + order
		if r.get("input", "") == oid or uses.has(oid):
			found.append([key, str(r["output"])])
			continue
		var stg: Array = [r] if r.get("kind", "") == "pattern" or r.get("kind", "") == "weave" or r.get("kind", "") == "coil" else Crafting.stages(r)
		for sg in stg:
			var tl := str(sg.get("tool", ""))
			if tl != "" and not bool(sg.get("optional", false)) and acts.has(tl):
				found.append([key + 1000000, str(r["output"])])
				break
	found.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
	for pair in found:
		var n := ItemDefs.item_name(str(pair[1])).to_lower()
		if not out.has(n):
			out.append(n)
	# Uses out in the world (smelting, washing, casting, firing, grinding).
	for u in WorldUses.leads(oid):
		if not out.has(str(u["name"])):
			out.append(str(u["name"]))
	return out


static func _stage_rank(iid: String) -> int:
	return {"improvised": 0, "raw": 1, "basic": 1, "refined": 2}.get(str(GameData.item(iid).get("stage", "")), 3)


## One line for the craft panel: "Leads to: raw timber, birch bark, digging
## stick and more" ("" when it leads nowhere yet).
static func leads_to(rid: String) -> String:
	var ns := leads_to_names(rid)
	if ns.is_empty():
		return ""
	var shown := ns.slice(0, LEADS_SHOWN)
	return "Leads to: " + ", ".join(PackedStringArray(shown)) + (" and more" if ns.size() > LEADS_SHOWN else "")


## "loosens soil, breaks rock and knaps stone" ("" if not a tool).
static func tool_uses(iid: String) -> String:
	var t: Dictionary = ToolDefs.tool_data(iid)
	var verbs := PackedStringArray()
	for a in t:
		if TOOL_VERBS.has(a):
			verbs.append(TOOL_VERBS[a])
	if verbs.is_empty():
		return ""
	var s := verbs[0]
	if verbs.size() > 1:
		var last := verbs[verbs.size() - 1]
		verbs.remove_at(verbs.size() - 1)
		s = ", ".join(verbs) + " and " + last
	return s.substr(0, 1).to_upper() + s.substr(1)


static func _item_text(iid: String, full := true) -> String:
	var d := GameData.item(iid)
	if d.is_empty():
		return ""
	var lines := PackedStringArray()
	var head: String = CATEGORY_NAMES.get(d.get("category", ""), "Item")
	var stage: String = d.get("stage", "")
	if stage != "" and stage != "raw":
		head += "   ·   %s stage (quality up to %d)" % [GameData.stage_name(stage), int(GameData.stage_ceiling(stage))]
	head += "   ·   %s   ·   stacks to %d" % [Units.mass(float(d.get("weight", 0.0)), 2), int(d.get("stack", 1))]
	lines.append(head)
	var does := tool_uses(iid)
	if does != "":
		lines.append("[b]What it does:[/b] %s." % does)
	var shoot: Dictionary = ToolDefs.tool_data(iid).get("shoot", {})
	if not shoot.is_empty():
		lines.append("[b]What it does:[/b] shoots %s up to %s: select it, hold the right button to draw and let go where you aim. Each shot uses one %s you carry; it lands where it stops (pick it up with E) unless it breaks." % [
			link("item:" + str(shoot["ammo"]), ItemDefs.item_name(shoot["ammo"]).to_lower() + "s"), Units.length(float(shoot["range_m"])), ItemDefs.item_name(shoot["ammo"]).to_lower()])
	if d.get("category", "") == "ammo":
		var by := PackedStringArray()
		for other in DataLookups.shot_by(iid):
			by.append(link("item:" + other))
		lines.append("[b]What it does:[/b] shot from a %s (damage %d at full quality). Stacks average their quality." % [" or ".join(by), int(d["ammo"]["damage"])])
	if d.get("category", "") == "container" and Belt.is_pouch(iid):
		lines.append("[b]What it does:[/b] needs a belt: it only works hung from a belt loop, so wear a %s (braided from cordage, no tool needed) or a %s first (Tab), then drag the pouch onto one of its loops. It holds a few small things (up to %s each)." % [link("recipe:cord_belt", "cord belt"), link("item:leather_belt"), Units.mass(Belt.pouch_max_kg(iid), 2)])
	elif d.get("category", "") == "container" and str(d.get("wear", "")) == "back":
		lines.append("[b]What it does:[/b] worn on your back for more inventory slots. Put it in the back slot (Tab).")
	if Clothing.is_clothing(iid):
		var cl: Dictionary = d["clothing"]
		var txt := "worn in the %s slot, it lowers the temperature you need by up to %s (less at lower quality)" % [Clothing.slot_of(iid), Units.temp_diff(float(cl["comfort_c"]))]
		if float(cl.get("stuffed_c", 0.0)) > 0.0:
			txt += ", %s more stuffed with grass" % Units.temp_diff(float(cl["stuffed_c"]))
		txt += ". Soaked, untreated fur keeps only %d%% of its warmth" % roundi(100.0 * float(cl.get("wet_keep", 1.0)))
		lines.append("[b]What it does:[/b] %s. The wear slots come with the equipment screen." % txt)
	if Clothing.is_treatment(iid):
		lines.append("[b]Treating fur:[/b] select it and right-click into the open air (not at the ground or anything) to rub one into the first untreated fur garment you wear or carry: wet, it keeps %d%% of its warmth instead of less." % roundi(100.0 * Clothing.tuning("treated_keep")))
	if Survival.is_food(iid):
		lines.append("[b]One portion:[/b] %s. Select it on the hotbar and hold right click to eat. See %s." % [_portion(iid), link("entry:food")])
		var cooks: String = d.get("cooks_into", "")
		if cooks != "":
			lines.append("[b]Cooked:[/b] becomes %s, %d kcal. Right-click it onto a burning %s to cook it." % [link("item:" + cooks), int(Survival.food_of(cooks).get("kcal", 0)), link("entry:fire_keeping", "fire")])
		for other in DataLookups.cooked_from(iid):
			lines.append("[b]Made by cooking:[/b] %s over a %s." % [link("item:" + other), link("entry:fire_keeping", "fire")])
		var boils: String = d.get("boils_into", "")
		if boils != "":
			lines.append("[b]Boiled:[/b] becomes %s, %d kcal. Put it in a bark pot of water on the embers (see %s)." % [link("item:" + boils), int(Survival.food_of(boils).get("kcal", 0)), link("entry:boiling", "boiling")])
		for other in DataLookups.boiled_from(iid):
			lines.append("[b]Made by boiling:[/b] %s in a bark pot (see %s)." % [link("item:" + other), link("entry:boiling", "boiling")])
	var how := _how_to_get(iid, full)
	if how != "":
		lines.append("[b]How to get it:[/b] " + how)
	var stock := []
	var fixes := []
	for rid in DataLookups.for_input(iid):
		if GameData.recipe(rid)["kind"] == "repair":
			fixes.append(rid)
		else:
			stock.append(rid)
	if not stock.is_empty():
		lines.append("[b]Material for:[/b] %s. Right-click it onto a rock, stump, log or the ground, then press E on it." % link_list(stock, full))
	if not fixes.is_empty():
		lines.append("[b]When it wears:[/b] %s. Right-click the worn tool onto a surface, then hold the left mouse button on it. See %s." % [
			link_list(fixes, full), link("entry:repair")])
	var extra := DataLookups.using(iid)
	if not extra.is_empty():
		lines.append("[b]Also needed for:[/b] %s." % link_list(extra, full))
	var tool_for: Array[String] = []
	for rid: String in DataLookups.needing_tool(ToolDefs.tool_data(iid)):
		if Crafting.uses_tool(GameData.recipe(rid), iid):
			tool_for.append(rid)
	if not tool_for.is_empty():
		lines.append("[b]The tool for:[/b] %s." % link_list(tool_for, full))
	var world := WorldUses.sentence(iid)
	if world != "":
		lines.append("[b]Leads to:[/b] " + world)
	var best := MaterialAdvice.guide_lines(iid)   # every part, ranked (Block, 2026-12-23)
	if best != "":
		lines.append("[b]Best materials:[/b] " + best)
	var more := ItemUses.guide_line(iid)
	if more != "":
		lines.append(more)
	return "\n\n".join(lines)


## Pattern preview for a pattern recipe page: {"blank": rows, "pattern": rows}.
static func pattern(page: String) -> Dictionary:
	if page.get_slice(":", 0) != "recipe":
		return {}
	var r := GameData.recipe(page.get_slice(":", 1))
	if r.get("kind", "") != "pattern":
		return {}
	return {"blank": GameData.blank(r["blank"]).get("rows", []), "pattern": r.get("pattern", [])}


# --- short texts the HUD uses ----------------------------------------------------

## One line on what the held item is for ("" if nothing useful to say).
## `st`, the held stack when known, gives food its own kcal (a stew's, or
## salted food's, which fills more: question 2016).
static func purpose(iid: String, st: Dictionary = {}) -> String:
	if iid == "":
		return "Hands: E picks up and gathers; hold E to scoop loose ground, drink at water or pick up something you set down"
	var d := GameData.item(iid)
	if Survival.is_food(iid):
		var kcal := float(Survival.food_of(iid).get("kcal", 0)) if st.is_empty() else Salting.kcal_of(st)
		return "Food: hold right click to eat one (%d kcal)" % int(kcal)
	var how := PackedStringArray()
	for a in ToolDefs.tool_data(iid):
		if HUD_HOW.has(a):
			how.append(HUD_HOW[a])
	if not how.is_empty():
		var s := "  ·  ".join(how)
		return s.substr(0, 1).to_upper() + s.substr(1)
	if not GameData.recipes_for_input(iid).is_empty() and not Crafting.repair_only(iid):
		return "Material to craft: right-click it onto a surface, then E on it (G: what it makes)"
	if d.get("category", "") == "container" and Belt.is_pouch(iid):
		return "Needs a belt (a cord belt is braided from cordage): wear one, then hang the pouch from a loop (Tab)"
	if d.get("category", "") == "container" and str(d.get("wear", "")) == "back":
		return "Wear it on your back: drag it to the back slot (Tab)"
	for rid in GameData.recipes():
		if Crafting.all_uses(GameData.recipe(rid)).has(iid):
			return "A part for: %s" % GameData.recipe(rid)["name"]
	if ItemDefs.placeable(iid):
		return "Right-click to place it"
	return ""
