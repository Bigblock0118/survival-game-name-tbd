class_name ItemUses
extends RefCounted
## What an item is for, with links to the field guide pages about it (asked for
## by Block, 2026-12-18): the inventory's details show it under the item's
## stats, and the guide's item page lists the written pages that mention it.
## Static and read-only: built from the game data and data/guide.json.
## Links are BBCode [url=PAGE_ID]; the inventory opens the guide on a click.

## Most recipe links shown before "and N more".
const MAKES_SHOWN := 5
## Most written guide pages linked.
const PAGES_SHOWN := 4
static var _heading := _heading_re()


static func _heading_re() -> RegEx:
	var re := RegEx.new()
	re.compile("\\[b\\][^\\[]*\\[/b\\]\\s*")
	return re


## Written guide pages ("entry:ID") whose text names the item ({item:IID}),
## in reading order.
static func entries_mentioning(iid: String) -> Array[String]:
	var out: Array[String] = []
	var tok := "{item:" + iid
	for ch in GameData.guide_chapters():
		for en in ch.get("entries", []):
			for line in en.get("text", []):
				var s := str(line)
				var i := s.find(tok)
				# The id must end there ("}" or "|"), so bark doesn't match bark_bucket.
				if i >= 0 and s.substr(i + tok.length(), 1) in ["}", "|"]:
					out.append("entry:" + str(en["id"]))
					break
	return out


## Written pages that name a recipe making or using the item, for items the
## text never names directly.
static func entries_by_recipe(iid: String) -> Array[String]:
	var rids: Array[String] = []
	for rid in GameData.recipes():
		var r := GameData.recipe(rid)
		if str(r.get("output", "")) == iid or str(r.get("input", "")) == iid or Crafting.all_uses(r).has(iid):
			rids.append(rid)
	var out: Array[String] = []
	for ch in GameData.guide_chapters():
		for en in ch.get("entries", []):
			var joined := " ".join(PackedStringArray(en.get("text", [])))
			for rid in rids:
				var tok := "{recipe:" + rid
				var i := joined.find(tok)
				if i >= 0 and joined.substr(i + tok.length(), 1) in ["}", "|"]:
					out.append("entry:" + str(en["id"]))
					break
	return out


## The guide pages to read about the item: pages naming it, else pages naming
## its recipes; at most PAGES_SHOWN, planned systems left out.
static func guide_pages(iid: String) -> Array[String]:
	var found := entries_mentioning(iid)
	if found.is_empty():
		found = entries_by_recipe(iid)
	var out: Array[String] = []
	for p in found:
		if not GuideBook.planned(p) and out.size() < PAGES_SHOWN:
			out.append(p)
	return out


## Recipes (not repairs) that take the item as stock or as a part, by recipe id.
static func used_in(iid: String) -> Array[String]:
	var out: Array[String] = []
	for rid in GameData.recipes():
		var r := GameData.recipe(rid)
		if r.get("kind", "") == "repair" or str(r.get("output", "")) == iid:
			continue
		if str(r.get("input", "")) == iid or Crafting.all_uses(r).has(iid):
			out.append(rid)
	return out


static func _link(page: String, colour: String, text := "") -> String:
	if text == "":
		text = GuideBook.title(page)
		# Recipe names carry a note in brackets ("Stone knife (a sharp flake in a handle)").
		# Short notes like "(basic)" tell recipes apart, so only longer ones go.
		var k := text.find(" (")
		if page.begins_with("recipe:") and k > 0 and text.substr(k + 2).contains(" "):
			text = text.substr(0, k)
	return "[color=%s][url=%s]%s[/url][/color]" % [colour, page, text]


## The first sentence of the field guide naming the item, as BBCode with links
## in `colour` ("" if none): what it's for when the data says nothing more.
static func guide_sentence(iid: String, colour: String) -> String:
	var tok := "{item:" + iid
	for p in entries_mentioning(iid):
		if GuideBook.planned(p):
			continue
		for en in GameData.guide_chapters():
			for e in en.get("entries", []):
				if "entry:" + str(e["id"]) != p:
					continue
				for line in e.get("text", []):
					# Bold run-in headings ("[b]Rawhide.[/b]") would split sentences wrongly.
					var s := _heading.sub(str(line), "", true)
					var i := s.find(tok)
					if i < 0 or not s.substr(i + tok.length(), 1) in ["}", "|"] or s.contains("{img:") or s.contains("{auto:"):
						continue
					var a := s.rfind(". ", i)
					a = 0 if a < 0 else a + 2
					var b := s.find(". ", i)
					b = s.length() if b < 0 else b + 1
					var out := GuideBook.expand(s.substr(a, b - a).strip_edges())
					if out != "" and out[0] != "[":
						out = out[0].to_upper() + out.substr(1)
					return out.replace("[color=%s]" % GuideBook.LINK_COLOUR, "[color=%s]" % colour)
	return ""


## The "Uses" block for the inventory's details, as BBCode lines: what it does
## (the HUD's held-item line), what it goes into (recipe links), and the guide
## pages to read (links). `colour` is the link colour for the background.
static func describe(iid: String, colour: String) -> PackedStringArray:
	var lines := PackedStringArray()
	if GameData.item(iid).is_empty():
		return lines
	var does := GuideBook.purpose(iid)
	var verbs := GuideBook.tool_uses(iid)
	if verbs != "":
		lines.append("[b]Uses:[/b] %s." % verbs)
	if does != "":
		lines.append(("" if verbs != "" else "[b]Uses:[/b] ") + does + ("" if does.ends_with(".") or does.ends_with(")") else "."))
	if verbs == "" and (does == "" or does == "Right-click to place it"):
		var said := guide_sentence(iid, colour)
		if said != "":
			lines.append("[b]%s[/b] [i]%s[/i]" % ["Uses:" if lines.is_empty() else "The guide says:", said])
	var makes := used_in(iid)
	if not makes.is_empty():
		var ls := PackedStringArray()
		for rid in makes.slice(0, MAKES_SHOWN):
			ls.append(_link("recipe:" + rid, colour))
		var more := makes.size() - MAKES_SHOWN
		lines.append("[b]Goes into:[/b] %s%s." % [", ".join(ls), (" and %d more" % more) if more > 0 else ""])
	var world := WorldUses.sentence(iid, func(pg: String, t: String) -> String: return _link(pg, colour, t))
	if world != "":
		lines.append("[b]Leads to:[/b] " + world)
	var pages := PackedStringArray()
	for p in guide_pages(iid):
		pages.append(_link(p, colour))
	pages.append(_link("item:" + iid, colour, "its own page"))
	lines.append("[b]In the field guide:[/b] %s." % ", ".join(pages))
	return lines


## One line for the guide's own item page: the written pages that mention it.
static func guide_line(iid: String) -> String:
	var ls := PackedStringArray()
	for p in guide_pages(iid):
		ls.append(GuideBook.link(p))
	return "" if ls.is_empty() else "[b]Read more:[/b] %s." % ", ".join(ls)
