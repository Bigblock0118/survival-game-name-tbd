class_name ModelWear
## Which voxel models look used: brown stains, dirt and a few nicks, drawn by
## voxel_pixel.gdshader (Block, 2026-12-29; docs/art_mood.md). Made things
## wear. Food, ore, raw stuff, fire, plants and fresh metal don't. Look only.

const USED := 1.0
const NONE := 0.0
## Item categories that are never worn, and those that are even with no recipe.
const BARE := ["food", "waste", "bulk", "block"]
const ALWAYS := ["clothing", "container"]


## How worn the model of `key` is drawn: an item id, "<item>~<material>" or a
## voxel scene key with its part ("hauler.travois#...").
static func of(key: String) -> float:
	if key.begins_with("hauler."):
		return USED
	if key.contains("."):   # plants, grass, trees and fire
		return NONE
	var id: String = StoneLooks.split(key)[0]
	var cat := str(GameData.item(id).get("category", ""))
	if cat in BARE or "ore" in id.split("_") or DrearyDays.keep_of(key) > 0.0:
		return NONE
	if cat in ALWAYS or not GameData.recipes_making(id).is_empty():
		return USED
	return NONE
