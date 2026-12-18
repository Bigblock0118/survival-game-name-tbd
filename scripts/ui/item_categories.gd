class_name ItemCategories
extends RefCounted
## Groups items for the F6 spawn list (M6 playtest, asked for by Block: "items
## should be categorized"). Worked out from each item's data, so new items
## land in a group without a list to keep up. First matching rule wins.

const ALL := "All items"
const ORDER := ["Building", "Tools", "Hunting and traps", "Fire and light", "Food", "Remedies", "Clothing and gear",
	"Containers", "Blocks and soil", "Parts", "Materials"]


static func of(item_id: String) -> String:
	var d := GameData.item(item_id)
	var cat := String(d.get("category", ""))
	if d.has("places_shape") or d.has("roof_cover") or d.has("beam_length_m"):
		return "Building"
	if cat == "ammo" or GameData.animals_cfg("traps").has(item_id):
		return "Hunting and traps"
	if cat == "tool":
		var td := ToolDefs.tool_data(item_id)
		if td.has("strike") or td.has("throw") or td.has("shoot"):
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
	out.sort_custom(func(x, y): return String(GameData.item(x)["name"]) < String(GameData.item(y)["name"]))
	return out
