class_name ItemCategories
extends RefCounted
## Groups items for the F6 spawn list (M6 playtest, asked for by Block: "items
## should be categorized"). Worked out from each item's data, so new items
## land in a group without a list to keep up. First matching rule wins.

const ALL := "All items"
const ORDER := ["Building", "Tools", "Hunting and traps", "Fire and light", "Food", "Remedies", "Clothing and gear",
	"Containers", "Blocks and soil", "Parts", "Materials"]
## Tool forms made for work that also have a proper blow (Weapons): still tools.
const WORK_FORMS := ["axe", "hand_axe", "knife"]


static func of(item_id: String) -> String:
	var d := GameData.item(item_id)
	var cat := String(d.get("category", ""))
	if d.has("places_shape") or d.has("roof_cover") or d.has("beam_length_m"):
		return "Building"
	if cat == "ammo" or d.has("guard") or GameData.animals_cfg("traps").has(item_id):
		return "Hunting and traps"
	if cat == "tool":
		var td := ToolDefs.tool_data(item_id)
		if (td.has("strike") or td.has("throw") or td.has("shoot")) and not ToolDefs.form_of(item_id) in WORK_FORMS:
			return "Hunting and traps"
		if td.has("ignite"):
			return "Fire and light"
		return "Tools"
	if d.has("remedy") and cat != "food":
		return "Remedies"
	if d.has("light") or d.has("tinder") or d.has("ember"):
		return "Fire and light"
	if cat == "food":
		return "Food"
	if cat == "clothing" or d.has("wear") or d.has("belt") or d.has("pouch"):
		return "Clothing and gear"
	if cat == "container" or d.has("vessel") or d.has("holds_water_l") or d.has("bowl") or d.has("beehive"):
		return "Containers"
	if cat in ["bulk", "block"] or d.has("places_cell") or d.has("places_block"):
		return "Blocks and soil"
	if cat == "part":
		return "Parts"
	return "Materials"


## Item ids in `category` (ALL for every item) whose name or id contains
## `search` (case-insensitive), sorted by name.
static func filter(category: String, search: String) -> Array:
	var s := search.strip_edges().to_lower()
	var out: Array = []
	for id in GameData.items().keys():
		if category != ALL and of(id) != category:
			continue
		if s != "" and not (String(id).to_lower().contains(s) or String(GameData.item(id)["name"]).to_lower().contains(s)):
			continue
		out.append(id)
	if s == "":
		out.sort_custom(func(x, y): return String(GameData.item(x)["name"]) < String(GameData.item(y)["name"]))
		return out
	# Closest matches first (the second Stone Age playtest, 2026-12-24: "tin"
	# listed "Antler tine" before the piece of tin).
	var rank := {}
	for id in out:
		rank[id] = match_rank(id, s)
	out.sort_custom(func(x, y):
		if int(rank[x]) != int(rank[y]):
			return int(rank[x]) < int(rank[y])
		return String(GameData.item(x)["name"]) < String(GameData.item(y)["name"]))
	return out


## How closely an item matches lower-case search text `s`: 0 its whole name
## or id, 1 a whole word of either, 2 the start of a word, 3 anywhere.
static func match_rank(id: String, s: String) -> int:
	var name := String(GameData.item(id)["name"]).to_lower()
	if name == s or id.to_lower() == s:
		return 0
	var words := PackedStringArray()
	for w in name.replace("(", " ").replace(")", " ").replace(",", " ").replace("-", " ").split(" ", false):
		words.append(w)
	for w in id.to_lower().split("_", false):
		words.append(w)
	if words.has(s):
		return 1
	for w in words:
		if w.begins_with(s):
			return 2
	return 3
