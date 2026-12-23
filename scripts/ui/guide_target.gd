class_name GuideTarget
extends RefCounted
## Which field guide page G opens for what the crosshair is on (question 3001,
## Block 2026-12-23: G opens the page for whatever the crosshair box names,
## and the guide where it was when nothing is aimed at).
## Only reads; main opens the page.


## The page for `target` (the player's aimed target: kind "entity", "water"
## or a block), "" when nothing is aimed at. `box_title` is the crosshair
## box's title, used to find a page by name when nothing more exact fits.
static func page(target: Dictionary, entities: EntityManager, box_title: String) -> String:
	if target.is_empty():
		return ""
	match str(target.get("kind", "")):
		"water":
			return "entry:water"
		"entity":
			var e := entities.get_entity(int(target["id"]))
			return "" if e.is_empty() else for_entity(e, box_title)
	return named(box_title, "entry:digging")


## The page for one entity.
static func for_entity(e: Dictionary, box_title: String) -> String:
	match str(e.get("type", "")):
		"workpiece":
			return CraftInWorld.guide_page(e)
		"animal":
			return "entry:husbandry" if Husbandry.is_kept(e) else "entry:animals"
		"carcass":
			return "entry:butchery"
		"tree", "stump", "log":
			return "entry:felling"
		"fire":
			return "entry:fire"
		"plant":
			# A mushroom goes by its look until known, so its own page would
			# give its name away: the mushrooms page instead.
			if bool(GameData.plant(str(e.get("species", ""))).get("fungus", false)):
				return "entry:mushrooms"
			return "entry:wild_plants"
	var iid := _item_of(e)
	if iid != "":
		if Mushrooms.is_mushroom(iid):
			return "entry:mushrooms"
		return "item:" + iid
	return named(box_title, "")


## The item an entity is, or holds as its placed form ("" if none).
static func _item_of(e: Dictionary) -> String:
	var iid := str(e.get("item", ""))
	if iid == "" and e.get("stack") is Dictionary:
		iid = str((e["stack"] as Dictionary).get("item", ""))
	return iid if GameData.items().has(iid) else ""


## The page a name leads to: the search's best match, else its first result,
## else `fallback`.
static func named(name: String, fallback: String) -> String:
	if name.strip_edges() == "":
		return fallback
	var hits := GuideBook.search(name)
	return fallback if hits.is_empty() else hits[0]
