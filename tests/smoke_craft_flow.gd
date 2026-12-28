extends RefCounted
## Smoke checks for how a craft on the ground flows (Block, 2026-12-28): what
## is lacking comes from the piles set down beside the player (NearPiles), the
## best tool on the hotbar or belt is taken in the hand (ToolSwap), and R where
## a piece was finished makes another (CraftAgain). A found step.


static func run(t) -> void:
	print("-- Craft flow: materials from piles, tools from the belt, craft another")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(180, 260)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the craft flow checks")
	if site == Vector3i(-1, -1, -1):
		return
	var p: Dictionary = a.players[1]
	var inv := a.inventory(1)
	Inventory.ensure_areas(inv)
	var saved_pos: Vector3 = p["pos"]
	var saved_last: Dictionary = p.get(CraftChoices.LAST_KEY, {}).duplicate()
	var worn_i := Inventory.WORN_SLOTS.find(Belt.SLOT)
	var saved_belt = inv["worn"][worn_i]
	var was_frozen: bool = a.survival_frozen
	a.survival_frozen = true
	inv["worn"][worn_i] = null
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var before: Array = a.entities.typed("item").map(func(e): return int(e["id"]))
	_piles(t, a, site)
	_tools(t, a, site, worn_i)
	_again(t, a, site)
	for e in a.entities.typed("item") + a.entities.typed("workpiece"):
		if not before.has(int(e["id"])) and (e["pos"] as Vector3).distance_to(p["pos"]) < 8.0:
			a.entities.remove(int(e["id"]))
	t._clear_inv()
	p.erase(CraftAgain.KEY)
	inv["worn"][worn_i] = saved_belt
	p[CraftChoices.LAST_KEY] = saved_last
	p["pos"] = saved_pos
	a.survival_frozen = was_frozen


static func _swing(t, a: GameAuthority, id: int) -> Dictionary:
	t.tick(5000)
	return a.request_swing(1, t._fire_at(id))


## Set `n` of an item down on a tidy spot at `at`: its entity.
static func _pile(t, a: GameAuthority, item: String, n: int, at: Vector3) -> Dictionary:
	a.give(1, item, n)
	a.request_drop(1, t._addr_of(item), -1, at)
	for e in a.entities.near(at, 0.8, "item"):
		if str(e["item"]) == item and bool(e.get("spot", false)):
			return e
	return {}


static func _piles(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var feet: Vector3 = a.players[1]["pos"]
	var pile := _pile(t, a, "cordage", 3, feet + Vector3(1.0, 0, 0))
	t.check(int(pile.get("count", 0)) == 3 and a.count_item(1, "cordage") == 0, "three cordage lie in a pile beside the player")
	if pile.is_empty():
		return
	a.give(1, "leather", 1)
	a.give(1, "cordage", 1)
	a.give(1, "chert_flake", 1)
	var id: int = t._lay_and_choose("leather", "moccasins", site)
	var e: Dictionary = a.entities.get_entity(id)
	if e.is_empty():
		t.check(false, "leather laid down for moccasins")
		return
	var need: Array = RecipeRequirements.parts(a, 1, "moccasins")
	t.check(need.size() == 1 and int(need[0]["have"]) == 2 and int(need[0]["near"]) == 1, "the list counts one carried and one from the pile (%s)" % str(need))
	t.check(CraftChoices.missing_text(a, 1, e, "moccasins") == "", "so moccasins are ready to make")
	pile["pos"] = feet + Vector3(4.0, 0, 0)
	a.entities.moved(int(pile["id"]))
	t.check(NearPiles.count(a, 1, "cordage") == 0 and Workpieces.missing(a, 1, {"cordage": 2}) != "", "a pile four metres off is out of reach")
	pile["pos"] = feet + Vector3(1.0, 0, 0)
	a.entities.moved(int(pile["id"]))
	pile["spot"] = false
	t.check(NearPiles.count(a, 1, "cordage") == 0, "loose things on the ground aren't used")
	pile["spot"] = true
	t._hold_last("chert_flake")
	for i in 8:
		_swing(t, a, id)
	t.check(int(e["stage"]) == 2 and a.count_item(1, "cordage") == 0 and int(pile["count"]) == 2,
		"lacing takes the carried cordage first, then one from the pile (stage %d, %d left)" % [int(e["stage"]), int(pile["count"])])
	var parts := 0
	for st in (e.get("taken", {}) as Dictionary).get("cordage", []):
		parts += int(st["count"])
	t.check(parts == 2, "and both are in the piece")
	a.request_craft_take_back(1, id)
	t.check(a.count_item(1, "cordage") == 2 and int(pile["count"]) == 2, "taken apart it gives back two cordage, no more")
	# A jar with something in it isn't a material lying about.
	var jar := {"type": "item", "spot": true, "item": "cordage", "count": 1, "contents": {"liquid": "water"}}
	t.check(StackState.filled(jar), "what holds something is left out of the piles")


static func _tools(t, a: GameAuthority, site: Vector3i, worn_i: int) -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	a.give(1, "pole", 1)
	var id: int = t._lay_and_choose("pole", "stake", site)
	var e: Dictionary = a.entities.get_entity(id)
	t._clear_inv()
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack("cordage")
	t.check(not _swing(t, a, id).get("ok", false), "with no cutting tool a stake can't be carved")
	for pair in [[2, 30.0], [4, 60.0]]:
		var f := Quality.make_stack("chert_flake")
		f["q"] = pair[1]
		Durability.init(f)
		inv["hotbar"][pair[0]] = f
	var r := _swing(t, a, id)
	t.check(str(r.get("action", "")) == "draw" and Inventory.selected(inv) == 4 and int(e["hits"]) == 0, "the better of two flakes is taken in the hand first (%s, slot %d)" % [str(r), Inventory.selected(inv)])
	r = _swing(t, a, id)
	t.check(str(r.get("action", "")) == "craft" and int(e["hits"]) > 0, "the next stroke carves with it")
	inv["sel"] = 2
	_swing(t, a, id)
	t.check(Inventory.selected(inv) == 2, "a held tool that does the job stays in the hand")
	# From the belt: it changes places with what is held, or goes to an empty slot.
	inv["worn"][worn_i] = Quality.make_stack("leather_belt")
	var hung := Belt.hangs(inv)
	var knife := Quality.make_stack("chert_flake")
	knife["q"] = 80.0
	Durability.init(knife)
	hung[1] = knife
	inv["sel"] = 0
	var b := ToolSwap.best(a, 1, Crafting.current_stage(e))
	t.check(int(b.get("hang", -1)) == 1 and int(b["slot"]) == 1, "the best one hangs on the belt and would go to an empty slot (%s)" % str(b))
	r = _swing(t, a, id)
	t.check(str(r.get("action", "")) == "draw" and Inventory.selected(inv) == 1 and float(Inventory.held(inv)["q"]) == 80.0 and hung[1] == null,
		"it is drawn from the belt")
	inv["hotbar"][1] = null
	hung[1] = knife
	var mallet := Quality.make_stack("hammerstone")
	inv["hotbar"][3] = mallet
	inv["sel"] = 3
	if Belt.refuse(inv, mallet) == "":
		_swing(t, a, id)
		t.check(Inventory.selected(inv) == 3 and float(Inventory.held(inv)["q"]) == 80.0 and hung[1] == mallet, "a held tool that can hang changes places with it")
	t._clear_inv()
	inv["worn"][worn_i] = null
	a.entities.remove(id)


static func _again(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "pole", 2)
	var target: Dictionary = t._top_target(site)
	if not target.has("position"):
		target["position"] = Vector3(site.x + 0.25, site.y + 1, site.z + 0.25)
	a.players[1].erase(CraftAgain.KEY)
	t.check(CraftAgain.offer(a, 1, target) == "", "nothing to craft again before anything is made")
	var id: int = t._lay_and_choose("pole", "stake", site)
	target["position"] = a.entities.get_entity(id)["pos"]
	t._hold_last("chert_flake")
	var r := {}
	for i in 30:
		r = _swing(t, a, id)
		if bool(r.get("completed", false)):
			break
	t.check(bool(r.get("completed", false)), "a pole made into stakes")
	t.check(CraftAgain.offer(a, 1, target) == "stake", "with another pole carried, R there offers stakes again")
	var far := target.duplicate()
	far["position"] = (target["position"] as Vector3) + Vector3(2, 0, 0)
	t.check(CraftAgain.offer(a, 1, far) == "", "but not two metres to the side")
	r = a.request_craft_again(1, target)
	var e: Dictionary = a.entities.get_entity(int(r.get("id", -1)))
	t.check(r.get("ok", false) and str(e.get("recipe", "")) == "stake" and a.count_item(1, "pole") == 0, "R lays the pole and picks stakes (%s)" % str(r))
	t.check(CraftAgain.offer(a, 1, target) == "", "with a piece lying there it is not offered")
	for i in 30:
		r = _swing(t, a, int(e.get("id", -1)))
		if bool(r.get("completed", false)):
			break
	t.check(a.count_item(1, "stake") == 4 and CraftAgain.offer(a, 1, target) == "", "four stakes from two poles, and no more poles, no offer")
	var pile := _pile(t, a, "pole", 1, (a.players[1]["pos"] as Vector3) + Vector3(1.0, 0, 1.0))
	t.check(not pile.is_empty() and CraftAgain.offer(a, 1, target) == "stake", "a pole in a pile beside the player will do")
	r = a.request_craft_again(1, target)
	t.check(r.get("ok", false) and a.entities.get_entity(int(pile.get("id", -1))).is_empty(), "it is taken from the pile")
	a.request_craft_take_back(1, int(r.get("id", -1)))
	t.check(a.count_item(1, "pole") == 1, "and picked up again it is one pole")
	a.clock.hours += float(CraftChoices.cfg()["again_h"]) + 0.1
	t.check(CraftAgain.offer(a, 1, target) == "", "the offer ends after a while")
	a.clock.hours -= float(CraftChoices.cfg()["again_h"]) + 0.1
	t.check(ReplicaAuthority.FORWARDED.has("request_craft_again") and "request_craft_again" in RequestCheck.AIMED, "a joined player can ask for it too")
