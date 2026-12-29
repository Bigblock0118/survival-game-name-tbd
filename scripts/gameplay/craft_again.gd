class_name CraftAgain
extends RefCounted
## "Craft another" (Block, 2026-12-28: "an optional "Craft another"
## prompt/hotkey on completed workpieces"). When a piece on the ground is
## finished, R on that spot lays the same stock there again, set to make the
## same thing. The stock is a carried one, else one from a pile beside the
## player (NearPiles). The offer lasts a while, in game time, and only near
## where the piece lay; crafts joined in the hands already go on while R is held.

const KEY := "again"   # in the player's dict: {"rid", "item", "pos", "h"}


## Workpieces._finish: remember what was made and where.
static func note(a: GameAuthority, pid: int, e: Dictionary) -> void:
	if not a.players.has(pid) or str(Crafting.recipe_of(e).get("kind", "")) == "repair" or not e.has("src") or e.has("in_fire") or BuildSites.is_site(e):   # a big thing is started from its outline
		return
	a.players[pid][KEY] = {"rid": str(e["recipe"]), "item": str(e["src"]["item"]), "pos": e["pos"], "h": a.clock.hours}


## The recipe R would start again at this target, or "": still fresh, aimed
## near where the last one lay, with stock for it, and R not wanted for a map
## or for parts in the hands.
static func offer(a: GameAuthority, pid: int, target: Dictionary) -> String:
	if not a.players.has(pid) or not a.players[pid].has(KEY):
		return ""
	var g: Dictionary = a.players[pid][KEY]
	var since := a.clock.hours - float(g["h"])
	if since < 0.0 or since > float(CraftChoices.cfg()["again_h"]) or not target.has("position"):
		return ""
	if (target["position"] as Vector3).distance_to(g["pos"]) > float(CraftChoices.cfg()["again_m"]):
		return ""
	var held = Inventory.held(a.inventory(pid))
	if held != null and Maps.is_map(str(held["item"])):
		return ""
	if not Lifting.held(a, pid).is_empty() or HandAssembly.can_take_apart(a, pid) or HandAssembly.match_recipe(a, pid) != "":
		return ""
	var spot := Workpieces.surface_at(a, target)
	if spot.has("error") or _stock(a, pid, g, spot).is_empty():
		return ""
	return str(g["rid"])


## The stock to lay: {"addr"} for a carried stack or {"pile"} for one on the
## ground, the held one first. {} for none that suits the recipe and the spot.
static func _stock(a: GameAuthority, pid: int, g: Dictionary, spot: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var held = Inventory.held(inv)
	if held != null and _suits(a, pid, held, g, spot):
		return {"addr": Inventory.selected_addr(inv)}
	for pair in Inventory.stacks(inv):
		if _suits(a, pid, pair[1], g, spot):
			return {"addr": str(pair[0])}
	for e in NearPiles.piles(a, pid):
		if _suits(a, pid, GameAuthority.entity_stack(e), g, spot):
			return {"pile": int(e["id"])}
	return {}


static func _suits(a: GameAuthority, pid: int, st: Dictionary, g: Dictionary, spot: Dictionary) -> bool:
	if str(st["item"]) != str(g["item"]) or Workpieces.lay_refusal(a, pid, st, spot) != "":
		return false
	return Crafting.choose(Crafting.make_workpiece(st, spot["pos"], str(spot["surface"])), str(g["rid"])) == ""


## R: lay the same stock where the player aims and choose the same recipe.
static func start(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var rid := offer(a, pid, target)
	if rid == "":
		return a._fail(pid, "")
	var spot := Workpieces.surface_at(a, target)
	var from := _stock(a, pid, a.players[pid][KEY], spot)
	var piece: Dictionary
	if from.has("addr"):
		piece = Workpieces.take_one(a.inventory(pid), str(from["addr"]))
		a.inventory_changed.emit(pid)
	else:
		var e := a.entities.get_entity(int(from["pile"]))
		piece = Inventory.piece_of(GameAuthority.entity_stack(e), 1)
		if int(e.get("count", 1)) <= 1:
			a.entities.remove(int(from["pile"]))
		else:
			Inventory.drop_front(e, 1)
			a.entities.changed(int(from["pile"]))
	var id := Workpieces.lay(a, pid, piece, spot)
	var why := Crafting.choose(a.entities.get_entity(id), rid)
	if why == "":
		CraftChoices.remember(a, pid, str(piece["item"]), rid)
	a.entities.changed(id)
	a.feedback.emit(pid, Workpieces.again_text(str(piece["item"]), str(spot.get("where", "down")), rid, ItemDefs.stack_name(piece)))
	return {"ok": true, "action": "workpiece", "id": id, "position": spot["pos"], "surface": spot["surface"], "recipe": rid}


## What the prompt calls it: "Craft another flint knife blade".
static func words(rid: String) -> String:
	return "Craft another %s" % str(GameData.recipe(rid)["name"]).get_slice(" (", 0).to_lower()
