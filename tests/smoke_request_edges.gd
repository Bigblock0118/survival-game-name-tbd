extends RefCounted
## Edge checks for request_quick_draw, request_map_name and request_throw.
## This step sets up every state it uses so it can run alone.


static func _ledger(a: GameAuthority) -> Dictionary:
	var out := {}
	var inv := a.inventory(1)
	for addr in Inventory.addresses(inv) + [Inventory.MAP_SLOT]:
		var st = Inventory.get_slot(inv, addr)
		if st != null:
			out[str(st["item"])] = int(out.get(str(st["item"]), 0)) + int(st["count"])
	for st in Belt.hangs(inv):
		if st != null:
			out[str(st["item"])] = int(out.get(str(st["item"]), 0)) + int(st["count"])
	return out


static func run(t) -> void:
	print("-- Authority request edges")
	var a: GameAuthority = t.authority
	var inv := a.inventory(1)
	t._clear_inv()

	# Quick-draw with a held item that can't hang is refused without moving
	# either item.
	var belt_i := Inventory.WORN_SLOTS.find("belt")
	inv["worn"][belt_i] = Quality.make_stack("leather_belt")
	var belt: Dictionary = inv["worn"][belt_i]
	Belt.hangs_of(belt)
	belt["hangs"][0] = Quality.make_stack("tongs")
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack("acorns")
	var ledger_before := _ledger(a)
	var r := a.request_quick_draw(1)
	t.check(not r.get("ok", true) and inv["hotbar"][0]["item"] == "acorns"
		and belt["hangs"][0]["item"] == "tongs",
		"a quick draw with a full hand and an item that can't hang keeps both items")
	t.check(_ledger(a) == ledger_before,
		"a refused quick draw adds up to the same held and belt counts")

	# An empty belt takes the held tool instead of losing it.
	belt["hangs"][0] = null
	inv["hotbar"][0] = Quality.make_stack("tongs")
	r = a.request_quick_draw(1)
	var ledger_empty := _ledger(a)
	t.check(r.get("ok", false) and inv["hotbar"][0] == null
		and belt["hangs"][0]["item"] == "tongs",
		"a quick draw from an empty belt hangs the held tool, leaving the hand empty")
	t.check(ledger_empty.get("tongs", 0) == 1,
		"quick drawing from an empty belt does not duplicate or lose the tool")

	# Name a held map, refuse a name with no map, and trim past the code limit.
	t._clear_inv()
	inv["map"][0] = null
	r = a.request_map_name(1, Inventory.MAP_SLOT, "No map")
	t.check(not r.get("ok", true), "naming a map without a map held is refused")
	inv["map"][0] = Quality.make_stack("map_bark")
	var limited := "x".repeat(40)
	r = a.request_map_name(1, Inventory.MAP_SLOT, limited)
	var named: Dictionary = Maps.current_page(inv["map"][0])
	t.check(r.get("ok", false) and str(named["name"]).length() == 32
		and str(named["name"]) == "x".repeat(32),
		"a map name is accepted and cut to the 32-character limit")

	# A throwing stick thrown through the authority succeeds and lands one item.
	t._clear_inv()
	inv["map"][0] = null
	inv["worn"][belt_i] = null
	inv["offhand"][0] = null
	a.give_stack(1, Quality.make_stack("throwing_stick"))
	t._select("throwing_stick")
	t.tick(5000)
	r = a.request_throw(1, Vector3(1, 0, 0))
	t.check(r.get("ok", false) and r.has("landed"),
		"request_throw throws a held throwing stick through the request")
	t.check(a.count_item(1, "throwing_stick") == 0
		and t.entities.get_entity(int(r.get("landed", -1))).get("item", "") == "throwing_stick",
		"a successful authority throw removes one stick from hand and lands one on the ground")

	# The authority gate refuses a throw while asleep.
	a.give_stack(1, Quality.make_stack("throwing_stick"))
	t._select("throwing_stick")
	t.tick(5000)
	a.vitals(1)["asleep"] = true
	r = a.request_throw(1, Vector3(1, 0, 0))
	t.check(not r.get("ok", true) and a.count_item(1, "throwing_stick") == 1,
		"request_throw is refused while asleep and leaves the held stick in inventory")
	a.vitals(1)["asleep"] = false
	t._clear_inv()
