class_name GuideBook
extends RefCounted
## The field guide's pages, built from the game data (static, no UI).
## Written chapters come from data/guide.json; the "Recipes" and "Materials
## and tools" chapters are generated, one page per recipe and per item, so new
## recipes and items appear without anyone writing a page.
## Page ids: "entry:ID", "recipe:ID", "item:ID". Text is BBCode; links use
## [url=PAGE_ID]...[/url].

const RECIPES_CHAPTER := "Recipes"
const TOKEN := "\\{(\\w+):(\\w+)(?:\\|([^}]*))?\\}"
const ITEMS_CHAPTER := "Materials and tools"
const CATEGORY_ORDER := ["material", "part", "tool", "container", "bulk", "block"]
const CATEGORY_NAMES := {"material": "Raw material", "part": "Part", "tool": "Tool", "container": "Container",
	"bulk": "Loose material", "block": "Block"}
const TOOL_VERBS := {"loosen": "loosens soil", "break": "breaks rock", "scoop": "scoops loose material",
	"cut": "cuts out whole blocks", "chop": "fells trees and cuts logs", "knap": "knaps stone",
	"carve": "carves wood", "strip": "peels bark"}
## How to use each tool action, for the HUD's held-item line.
const HUD_HOW := {"loosen": "hold LMB on soil to loosen it", "break": "hold LMB on rock to break it",
	"scoop": "hold LMB on loose ground to scoop it up", "cut": "hold LMB to cut out a whole block",
	"chop": "hold LMB on a tree or log", "knap": "knaps stone on the craft grid",
	"carve": "carves wood on the craft grid", "strip": "hold LMB on a birch to peel its bark"}
const KIND_NAMES := {"knap": "Knapping (hammerstone)", "carve": "Carving (flake or hand axe)", "": "Hand work and assembly"}


## [{"title", "pages": [page ids]}] in reading order.
static func chapters() -> Array:
	var out := []
	for ch in GameData.guide_chapters():
		var pages: Array[String] = []
		for en in ch.get("entries", []):
			pages.append("entry:" + str(en["id"]))
		out.append({"title": ch["title"], "pages": pages})
	var rp: Array[String] = []
	for rid in GameData.recipes():
		rp.append("recipe:" + rid)
	out.append({"title": RECIPES_CHAPTER, "pages": rp})
	var ip: Array[String] = []
	for cat in CATEGORY_ORDER:
		for iid in GameData.items():
			if GameData.item(iid).get("category", "") == cat:
				ip.append("item:" + iid)
	out.append({"title": ITEMS_CHAPTER, "pages": ip})
	return out


static func all_pages() -> Array[String]:
	var out: Array[String] = []
	for ch in chapters():
		out.append_array(ch["pages"])
	return out


static func exists(page: String) -> bool:
	return all_pages().has(page)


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
	return page


## True for pages about systems that aren't built yet.
static func planned(page: String) -> bool:
	return page.begins_with("entry:") and _entry(page.get_slice(":", 1)).get("status", "") in ["planned", "building"]


const LINK_COLOUR := "#8cc4ff"


static func link(page: String, text := "") -> String:
	return "[color=%s][url=%s]%s[/url][/color]" % [LINK_COLOUR, page, title(page) if text == "" else text]


## Page text as BBCode.
static func text(page: String) -> String:
	var kind := page.get_slice(":", 0)
	var id := page.get_slice(":", 1)
	match kind:
		"entry":
			var en := _entry(id)
			var lines := PackedStringArray()
			if planned(page):
				var when := "being built now for %s" if en.get("status", "") == "building" else "planned for %s"
				lines.append("[i][color=#e0b050]Not in the game yet: %s. This page describes the plan and will be filled in when it's built.[/color][/i]" % (when % en.get("milestone", "a later milestone")))
			for line in en.get("text", []):
				lines.append(expand(str(line)))
			return "\n\n".join(lines)
		"recipe":
			return _recipe_text(id)
		"item":
			return _item_text(id)
	return ""


## Plain text without BBCode (for search and tests).
static func plain(page: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(text(page), "", true)


## Pages whose title or text contains `query` (case ignored).
static func search(query: String) -> Array[String]:
	var q := query.strip_edges().to_lower()
	var out: Array[String] = []
	for p in all_pages():
		if q == "" or title(p).to_lower().contains(q) or plain(p).to_lower().contains(q):
			out.append(p)
	return out


## {item:ID}, {recipe:ID}, {entry:ID} -> links, named after the page or
## {item:ID|own text}; {auto:NAME} -> generated text.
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
		else:
			out += link("%s:%s" % [kind, id], m.get_string(3))
		at = m.get_end()
	return out + s.substr(at)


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
			lines.append("  •  How it was made multiplies that: the surface, mistakes and your tool's quality. Together they stay between x%.1f and x%.1f." % [float(qc["modifier_min"]), float(qc["modifier_max"])])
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
					"anywhere, even in your inventory" if c["where"] == "any" else "only while lying on the ground"])
			lines.append("One game day is %d real minutes, so a game hour is %.0f real minutes. F6 → Time skips ahead." % [
				int(GameClock.REAL_SECONDS_PER_DAY / 60.0), GameClock.REAL_SECONDS_PER_DAY / 60.0 / 24.0])
		"surfaces":
			var done := {}
			for rid in GameData.recipes():
				var r := GameData.recipe(rid)
				var k: String = r.get("tool", "")
				if done.has(k):
					continue
				done[k] = true
				lines.append("  •  %s: %s" % [KIND_NAMES.get(k, k), _surface_line(r)])
			lines.append("Each recipe page has its own numbers.")
		"mistakes":
			var lo := 99
			var hi := 0
			for rid in GameData.recipes():
				var r := GameData.recipe(rid)
				if r["kind"] == "pattern":
					lo = mini(lo, int(r.get("max_mistakes", 3)))
					hi = maxi(hi, int(r.get("max_mistakes", 3)))
			lines.append("Each one multiplies the result by x%.2f. A recipe allows %s; one more ruins the piece and the stock is lost." % [
				1.0 - float(GameData.craft_cfg()["mistake_penalty"]), ("%d" % lo) if lo == hi else "%d to %d" % [lo, hi]])
		"fracture":
			for cond in ["sound", "weathered", "flawed"]:
				var wp := {"src": Gathering.stack_of("chert_nodule", "chert", cond)}
				lines.append("  •  %s chert: about %.0f%% per strike with an average hammerstone, %.0f%% with a fine one" % [
					cond.capitalize(), 100.0 * Crafting.fracture_chance(wp, 50.0), 100.0 * Crafting.fracture_chance(wp, 90.0)])
		"carry":
			var cc := GameData.carry_cfg()
			lines.append("Weight only slows you down: full speed up to %d kg, then slower, down to x%.1f speed at %d kg. No sprinting above %d kg." % [
				int(cc["comfortable_kg"]), float(cc["slowest_speed"]), int(cc["heavy_kg"]), int(cc["no_sprint_above_kg"])])
	return "\n".join(lines)


static func _days(h: float) -> String:
	var d := h / 24.0
	return "1 day" if is_equal_approx(d, 1.0) else ("%s days" % (str(int(d)) if is_equal_approx(d, roundf(d)) else "%.1f" % d))


static func _surface_line(r: Dictionary) -> String:
	var parts := PackedStringArray()
	var surfs: Dictionary = r.get("surfaces", {})
	var keys := surfs.keys()
	keys.sort_custom(func(a, b): return float(surfs[a]) > float(surfs[b]))
	for s in keys:
		parts.append("%s x%.2f" % [str(GameData.surfaces().get(s, s)).get_slice(" ", 0), float(surfs[s])])
	return "  ·  ".join(parts)


# --- recipe and item pages ------------------------------------------------------

static func _recipe_text(rid: String) -> String:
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
	lines.append("[b]Makes:[/b] " + made)
	var input: String = r["input"]
	lines.append("[b]Start with:[/b] 1 %s, laid on a surface (%s). %s" % [link("item:" + input), link("entry:workpieces", "how"), _how_to_get(input)])
	var ex: Dictionary = r.get("extras", {})
	if not ex.is_empty():
		var parts := PackedStringArray()
		for k in ex:
			parts.append("%d %s" % [int(ex[k]), link("item:" + k)])
		lines.append("[b]Also uses:[/b] %s, from your inventory when it's finished." % ", ".join(parts))
	lines.append("[b]Tool:[/b] %s." % ("your hands, or anything you hold" if r.get("tool", "") == "" else Crafting.tool_word(r) + ", selected on the hotbar"))
	if r["kind"] == "pattern":
		lines.append("[b]Method:[/b] %s. Remove %d cells and keep the outline (shown below). Up to %d mistakes. See %s." % [
			"Knapping" if r.get("tool", "") == "knap" else "Carving", Crafting.total_to_remove(r), int(r.get("max_mistakes", 3)),
			link("entry:pattern_work")])
	else:
		lines.append("[b]Method:[/b] %s: hold the left mouse button on the workpiece, %d swings of about %.1f s with an average tool. See %s." % [
			r.get("verb", "Timed work"), int(r["hits"]), float(r["seconds"]), link("entry:timed_jobs")])
	lines.append("[b]Surfaces:[/b] " + _surface_line(r))
	var q_from := "the stock's own quality, the surface, your tool's quality"
	if r["kind"] == "pattern":
		q_from += " and any mistakes"
	if (r.get("parts", []) as Array).size() > 1:
		q_from += ", and the quality of the parts you add (they're averaged, capped at the weakest + 20)"
	lines.append("[b]Quality comes from:[/b] %s." % q_from)
	var uses := _used_in(out_id)
	if uses != "":
		lines.append("[b]Leads to:[/b] " + uses)
	var does := tool_uses(out_id)
	if does != "":
		lines.append("[b]What it does:[/b] " + does + ".")
	return "\n\n".join(lines)


static func _how_to_get(iid: String) -> String:
	var by := GameData.recipes_making(iid)
	if not by.is_empty():
		var ls := PackedStringArray()
		for rid in by:
			ls.append(link("recipe:" + rid))
		return "Made by: %s." % ", ".join(ls)
	var s := GameData.source(iid)
	return s


## Links to the recipes that take this item as stock or as an extra part.
static func _used_in(iid: String) -> String:
	var ls := PackedStringArray()
	for rid in GameData.recipes():
		var r := GameData.recipe(rid)
		if r.get("input", "") == iid or (r.get("extras", {}) as Dictionary).has(iid):
			ls.append(link("recipe:" + rid))
	return ", ".join(ls)


## "loosens soil, breaks rock and knaps stone" ("" if not a tool).
static func tool_uses(iid: String) -> String:
	var t: Dictionary = GameData.item(iid).get("tool", {})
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


static func _item_text(iid: String) -> String:
	var d := GameData.item(iid)
	if d.is_empty():
		return ""
	var lines := PackedStringArray()
	var head: String = CATEGORY_NAMES.get(d.get("category", ""), "Item")
	var stage: String = d.get("stage", "")
	if stage != "" and stage != "raw":
		head += "   ·   %s stage (quality up to %d)" % [GameData.stage_name(stage), int(GameData.stage_ceiling(stage))]
	head += "   ·   %.1f kg   ·   stacks to %d" % [float(d.get("weight", 0.0)), int(d.get("stack", 1))]
	lines.append(head)
	var does := tool_uses(iid)
	if does != "":
		lines.append("[b]What it does:[/b] %s." % does)
	if d.get("category", "") == "container":
		lines.append("[b]What it does:[/b] worn on your back for more inventory slots. Put it in the back slot (Tab).")
	var how := _how_to_get(iid)
	if how != "":
		lines.append("[b]How to get it:[/b] " + how)
	var stock := GameData.recipes_for_input(iid)
	if not stock.is_empty():
		var ls := PackedStringArray()
		for rid in stock:
			ls.append(link("recipe:" + rid))
		lines.append("[b]Craft stock for:[/b] %s. Right-click it onto a rock, stump, log or the ground, then press E on it." % ", ".join(ls))
	var extra := PackedStringArray()
	for rid in GameData.recipes():
		if (GameData.recipe(rid).get("extras", {}) as Dictionary).has(iid):
			extra.append(link("recipe:" + rid))
	if not extra.is_empty():
		lines.append("[b]Also needed for:[/b] %s." % ", ".join(extra))
	var tool_for := PackedStringArray()
	var t: Dictionary = d.get("tool", {})
	for rid in GameData.recipes():
		var need: String = GameData.recipe(rid).get("tool", "")
		if need != "" and t.has(need):
			tool_for.append(link("recipe:" + rid))
	if not tool_for.is_empty():
		lines.append("[b]The tool for:[/b] %s." % ", ".join(tool_for))
	var best := _best_materials(iid)
	if best != "":
		lines.append("[b]Best materials:[/b] " + best)
	return "\n\n".join(lines)


## For single-part items: each possible material's quality in the default
## condition, best first. Shows which wood or stone to look for.
static func _best_materials(iid: String) -> String:
	var parts: Array = GameData.item(iid).get("parts", [])
	if parts.size() != 1:
		return ""
	var p: Dictionary = parts[0]
	var cond: String = p.get("default_condition", "")
	var scored := []
	for mid in GameData.materials_for_role(p["role"]):
		var st := Quality.make_stack(iid, 1, [{"material": mid, "condition": cond}])
		scored.append([float(st.get("q", 0.0)), str(GameData.material(mid).get("name", mid))])
	if scored.size() < 2:
		return ""
	scored.sort_custom(func(a, b): return a[0] > b[0])
	if roundf(scored[0][0]) == roundf(scored[scored.size() - 1][0]):
		return ""   # all the same (usually the stage ceiling caps them)
	var ls := PackedStringArray()
	for s in scored:
		ls.append("%s %d" % [s[1], int(roundf(s[0]))])
	var cat: String = GameData.role(p["role"]).get("category", "")
	return "%s  (%s condition)." % ["  ·  ".join(ls), str(GameData.condition(cat, cond).get("name", cond)).to_lower()]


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
static func purpose(iid: String) -> String:
	if iid == "":
		return "Hands: hold E to scoop loose ground, E to pick things up and gather"
	var d := GameData.item(iid)
	var how := PackedStringArray()
	for a in d.get("tool", {}):
		if HUD_HOW.has(a):
			how.append(HUD_HOW[a])
	if not how.is_empty():
		var s := "  ·  ".join(how)
		return s.substr(0, 1).to_upper() + s.substr(1)
	var stock := GameData.recipes_for_input(iid)
	if not stock.is_empty():
		return "Craft stock: right-click it onto a surface, then E on it (G: what it makes)"
	if d.get("category", "") == "container":
		return "Wear it on your back: drag it to the back slot (Tab)"
	for rid in GameData.recipes():
		if (GameData.recipe(rid).get("extras", {}) as Dictionary).has(iid):
			return "A part for: %s" % GameData.recipe(rid)["name"]
	if ItemDefs.placeable(iid):
		return "Right-click to place it"
	return ""
