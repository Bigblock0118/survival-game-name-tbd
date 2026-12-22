class_name Mushrooms
extends RefCounted
## Mushrooms with dangerous look-alikes (Block, 2026-12-22, questions
## 2020-2023). Eight kinds are wild plant stands (data/plants.json, "fungus")
## that show only in their fruiting months (`hidden_stage` the rest of the
## year: nothing drawn, nothing to aim at). Look-alikes share a look name
## ("Pale gilled mushroom") until the player knows the kind: I on a raw one
## in hand studies it, and eating one teaches it (safe kinds at once,
## poisonous ones when the sickness starts). What each player knows is
## players[pid]["fungi"] ({kind: true}), kept with the player through death.
## Eating a poisonous one starts a FoodPoisoning course (an item's "poison").

const VIEW_META := "fungi_view"


## The mushroom kind of an item ("death_cap" for a raw or cooked death cap),
## or "" for anything else.
static func kind_of(item_id: String) -> String:
	if item_id == "":
		return ""
	return str((GameData.item(item_id).get("mushroom", {}) as Dictionary).get("kind", ""))


static func is_mushroom(item_id: String) -> bool:
	return kind_of(item_id) != ""


# --- what the player knows ----------------------------------------------------------

static func knows(a: GameAuthority, pid: int, kind: String) -> bool:
	if not a.players.has(pid):
		return false
	return (a.players[pid].get("fungi", {}) as Dictionary).has(kind)


## Learn a kind. Returns true when it was new.
static func learn(a: GameAuthority, pid: int, kind: String) -> bool:
	if kind == "" or not a.players.has(pid) or knows(a, pid, kind):
		return false
	var known: Dictionary = a.players[pid].get("fungi", {})
	known[kind] = true
	a.players[pid]["fungi"] = known
	a.inventory_changed.emit(pid)   # its stacks are relabelled
	return true


## The local player's knowledge, which item names on this screen follow
## (main sets it every frame from players[local_pid]). With none set (tests,
## tools) every name is the true one.
static func set_viewer(known: Dictionary) -> void:
	Engine.set_meta(VIEW_META, known)


static func clear_viewer() -> void:
	if Engine.has_meta(VIEW_META):
		Engine.remove_meta(VIEW_META)


static func known_here(kind: String) -> bool:
	if not Engine.has_meta(VIEW_META):
		return true
	return (Engine.get_meta(VIEW_META) as Dictionary).has(kind)


## An item's name as this screen shows it (ItemDefs.item_name): a mushroom
## the viewer doesn't know goes by its look.
static func shown_name(d: Dictionary, fallback: String) -> String:
	var f: Dictionary = d.get("mushroom", {})
	if not f.is_empty() and not known_here(str(f.get("kind", ""))):
		return str(f.get("look", fallback))
	return str(d.get("name", fallback))


## A stand's name for the target box: its look until its kind is known.
static func stand_name(sp: String) -> String:
	var pd := GameData.plant(sp)
	if bool(pd.get("fungus", false)) and pd.has("look_name") and not known_here(sp):
		return str(pd["look_name"])
	return str(pd.get("name", sp))


## The same for a given player (messages the host sends to one player).
static func name_for(a: GameAuthority, pid: int, item_id: String) -> String:
	var d := GameData.item(item_id)
	var f: Dictionary = d.get("mushroom", {})
	if not f.is_empty() and not knows(a, pid, str(f.get("kind", ""))):
		return str(f.get("look", item_id))
	return str(d.get("name", item_id))


# --- stands out of season -----------------------------------------------------------

## True while a stand shows nothing (out of its fruiting months, or picked
## and not come back yet): not drawn, not aimed at, nothing to gather.
static func hidden(e: Dictionary, hours: float) -> bool:
	if e.get("type", "") != "plant":
		return false
	var pd := GameData.plant(str(e.get("species", "")))
	if not pd.has("hidden_stage"):
		return false
	return PlantGrowth.stage(e, hours) == str(pd["hidden_stage"])


# --- studying -----------------------------------------------------------------------

## Whether I (inspect) should study the held item instead of showing a
## thought: at nothing, holding a raw mushroom the player doesn't know yet.
static func wants_study(a: GameAuthority, pid: int, target: Dictionary) -> bool:
	if not target.is_empty() and str(target.get("kind", "")) != "voxel" and str(target.get("kind", "")) != "water":
		return false
	var st = Inventory.held(a.inventory(pid))
	if st == null:
		return false
	var item := str(st["item"])
	return is_mushroom(item) and not knows(a, pid, kind_of(item))


## Study the raw mushroom in hand: turn it over, look at the gills, the
## ring and the foot, and know the kind from then on. A cooked one has lost
## the marks that tell it.
static func study(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid) or a._asleep(pid):
		return a._fail(pid, "")
	var st = Inventory.held(a.inventory(pid))
	if st == null or not is_mushroom(str(st["item"])):
		return a._fail(pid, "Hold a mushroom to study it.")
	var item := str(st["item"])
	var f: Dictionary = GameData.item(item)["mushroom"]
	var kind := str(f["kind"])
	if knows(a, pid, kind):
		a.feedback.emit(pid, "You know this one: %s." % str(GameData.item(kind)["name"]).to_lower())
		return {"ok": true, "action": "study", "kind": kind, "new": false}
	if bool(f.get("cooked", false)):
		return a._fail(pid, "Cooked, it has shrunk and darkened: the gills, ring and foot that tell one mushroom from another are gone. Study them raw.")
	learn(a, pid, kind)
	a.feedback.emit(pid, "You turn it over and look closely. %s" % str(f["study"]))
	return {"ok": true, "action": "study", "kind": kind, "new": true}


# --- eating -------------------------------------------------------------------------

## Called after a portion is eaten (PlayerSurvival.eat): a poisonous one
## starts its course (you'll learn what it was when the sickness starts); a
## safe one teaches its kind now. Returns the extra message (or "").
static func after_eating(a: GameAuthority, pid: int, v: Dictionary, item_id: String) -> String:
	var d := GameData.item(item_id)
	if not d.has("mushroom"):
		return ""
	var kind := kind_of(item_id)
	var p: Dictionary = d.get("poison", {})
	if not p.is_empty():
		FoodPoisoning.start(v, str(p["kind"]), float(p["dose"]), item_id)
		return ""
	if learn(a, pid, kind):
		return "  It tastes good and sits well: you'll know %ss again." % str(GameData.item(kind)["name"]).to_lower()
	return ""
