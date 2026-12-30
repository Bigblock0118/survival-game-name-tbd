class_name TechBuilding
extends RefCounted
## The building parts listed under the tree on each age's page (Block,
## 2026-12-29: "Put parts on the age pages"): walls, roofs, floors, doors and
## frame pieces by kind, each card saying what it takes. They are boxes of the
## same graph (`TechGraph`), so states, the Filter choices, the card and the
## pin work as for any box; they are only drawn apart from the tree, which
## stays as readable as it was. data/discovery.json "tech_graph" "building"
## names them.


static func cfg() -> Dictionary:
	return TechGraph.cfg().get("building", {})


## {listed id: its entry} for every part.
static func entries() -> Dictionary:
	var out := {}
	for col: Dictionary in cfg().get("columns", []):
		for p: Dictionary in col.get("parts", []):
			out[str(p["id"])] = p
	return out


## Marks the listed boxes in a built graph: they go under the Filter's
## building segment, wherever their ids would have put them.
static func mark(nodes: Dictionary, of: Dictionary) -> void:
	for id: String in entries():
		if of.has(id):
			var n: Dictionary = nodes[of[id]]
			n["part"] = true
			n["seg"] = "building"


## The section under an age's tree: [{"name", "ids": the parts shown, "more":
## how many of this kind and age are not}], kinds with nothing this age left out.
static func columns(g: Dictionary, vis: Dictionary, age: String, off: Dictionary) -> Array:
	var out: Array = []
	if off.has("building"):
		return out
	var of: Dictionary = g["of"]
	for col: Dictionary in cfg().get("columns", []):
		var shown: Array = []
		var more := 0
		for p: Dictionary in col.get("parts", []):
			var nid := str(of.get(str(p["id"]), ""))
			if nid == "" or str(g["nodes"][nid]["era"]) != age:
				continue
			if vis.has(nid):
				shown.append(nid)
			else:
				more += 1
		if not shown.is_empty() or more > 0:
			out.append({"name": str(col["name"]), "ids": shown, "more": more})
	return out


## What one part takes, in a line: the entry's own "takes" where the recipes
## can't say it, else counted from its first recipe so it never goes stale.
static func takes(nid: String) -> String:
	var e: Dictionary = entries().get(nid, {})
	if e.has("takes"):
		return str(e["takes"])
	for rid in GameData.recipes():
		var r: Dictionary = GameData.recipes()[rid]
		if str(r.get("output", "")) != nid:
			continue
		var uses: Dictionary = Crafting.all_uses(r).duplicate()
		var first := str(r.get("input", ""))
		var order: Array = []
		if first != "":
			order.append(first)   # the piece the work starts from, then what goes on it
			uses[first] = int(uses.get(first, 0)) + 1
		for k: String in uses:
			if not order.has(k):
				order.append(k)
		var bits := PackedStringArray()
		for k: String in order:
			bits.append("%s ×%d" % [ItemDefs.item_name(k), int(uses[k])])
		var line := ", ".join(bits)
		for w in RecipeRequirements.tools(r):
			var word := Crafting.tool_word(w).get_slice(" (", 0)
			line += " · " + word.trim_prefix("a ").trim_prefix("an ")
		if int(r.get("count", 1)) > 1:
			line += " · makes %d" % int(r.get("count", 1))
		return line
	return ""
