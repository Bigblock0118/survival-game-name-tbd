extends RefCounted
## Smoke checks for the full iron tool set (Block, 2026-12-28, on a card:
## "Full set, forged from bars"; docs/roadmap/iron-forge.md): the iron chisel,
## adze, hoe, sickle and spade-shoe heads and the saw forged from bars and
## sheet on an anvil beside a blown forge; iron names and the whetstone; the
## iron-shod spade; brackets that brace a long level beam and come back with
## it; strap fittings that band a plank door. Found by itself.

const FORGE := preload("res://tests/smoke_forge.gd")
const HELP := preload("res://tests/smith_helper.gd")

## Recipe, what it is laid from, what comes out and the name it carries.
const HEADS := [
	["forge_iron_chisel", "copper_bar", "cast_chisel", 1, "Forged iron chisel blank"],
	["forge_iron_adze_head", "copper_bar", "cast_adze_head", 1, "Forged iron adze blade"],
	["forge_iron_hoe_blade", "copper_bar", "cast_hoe_blade", 1, "Forged iron hoe blade"],
	["forge_iron_sickle_blade", "copper_bar", "cast_sickle_blade", 1, "Forged iron sickle blade"],
	["forge_iron_spade_shoe", "copper_bar", "iron_spade_shoe", 1, "Iron spade shoe"],
	["forge_iron_brackets", "copper_bar", "iron_bracket", 2, "Iron bracket"],
	["forge_iron_straps", "copper_sheet", "iron_straps", 1, "Iron strap fittings"],
	["forge_iron_bars", "copper_bar", "iron_bars", 1, "Iron bars"],
	["iron_saw", "copper_sheet", "bronze_saw", 1, "Iron saw"],
]

const AT := Vector3i(52, 112 + Basins.LIFT, 52)   # high in the air, inside one chunk


static func run(t) -> void:
	print("-- The full iron tool set and iron fittings (Block, 2026-12-28)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var frozen := a.survival_frozen
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	_forge(t, a)
	_door(t, a)
	_brackets(t, a)
	t._clear_inv()
	a.survival_frozen = frozen
	a.update_player_position(1, saved_pos)


static func _iron(item: String, q := 55.0) -> Dictionary:
	return Quality.make_stack(item, 1, [{"material": "wrought_iron", "condition": "annealed", "q": q}])


static func _data(t) -> void:
	var iron := {"state": {"parts": [{"material": "wrought_iron"}]}}
	var copper := {"state": {"parts": [{"material": "copper"}]}}
	var bronze := {"state": {"parts": [{"material": "bronze"}]}}
	for h in HEADS:
		var r := GameData.recipe(h[0])
		var hot := not (r.get("stages", []) as Array).is_empty()
		for sg in r.get("stages", []):
			if str(sg.get("tool", "")) == "forge":
				hot = hot and bool(sg.get("fire", false))
		var s: Dictionary = r.get("surfaces", {})
		t.check(hot and Crafting.metal_ok(r, iron) and not Crafting.metal_ok(r, copper) and not Crafting.metal_ok(r, bronze)
			and s.has("stone_anvil") and not s.has("stone"), "%s is hot anvil work, offered only for iron" % h[0])
	for k in ["copper_chisel", "copper_adze", "copper_hoe", "bronze_sickle", "bronze_saw"]:
		t.check(ItemDefs.stack_name(_iron(k)).begins_with("Iron "), "%s in wrought iron is named iron (%s)" % [k, ItemDefs.stack_name(_iron(k))])
		t.check(StoneLooks.recolours(k, "wrought_iron"), "%s is drawn in iron's colour" % k)
	for c: String in ["bz", "bz_d", "bz_l"]:
		t.check(StoneLooks.recolour_bronze(CopperModels.COLORS[c], "wrought_iron") != CopperModels.COLORS[c], "the %s of a bronze model turns to iron" % c)
	for c: String in ["wood", "wood_d", "cord"]:
		t.check(StoneLooks.recolour_bronze(CopperModels.COLORS[c], "wrought_iron") == CopperModels.COLORS[c], "the %s of an iron sickle or saw stays as it is" % c)
	var hoe: Dictionary = ItemDefs.by_material(_iron("copper_hoe")).get("tool", {})
	t.check(float(hoe.get("till", {}).get("power", 0.0)) > float(GameData.item("copper_hoe")["tool"]["till"]["power"]),
		"the iron hoe breaks ground better than the copper one")
	var worn := _iron("bronze_sickle")
	worn["dur"] = 10.0
	t.check(Whetting.whettable(worn) and Whetting.whettable(_iron("bronze_saw")) and not Whetting.whettable(Quality.make_stack("copper_knife")),
		"a whetstone takes iron edges as well as bronze, never copper")
	var shod: Dictionary = GameData.item("iron_shod_spade")
	var wooden: Dictionary = GameData.item("wooden_spade")
	t.check(float(shod["durability"]) > float(wooden["durability"]) and float(shod["tool"]["scoop"]["damage"]) > float(wooden["tool"]["scoop"]["damage"])
		and float(shod["tool"]["loosen"]["damage"]) > float(wooden["tool"]["loosen"]["damage"]), "the iron shoe digs harder and lasts longer than bare wood")
	t.check(ActionMotions.pick("iron_shod_spade", "scoop") == "scoop" and ActionMotions.pick("iron_shod_spade", "swing") == "scoop",
		"the iron-shod spade scoops like the wooden one")
	t.check(HeldModels.has_model("iron_shod_spade"), "the iron-shod spade is seen in the hand")
	for k in ["iron_spade_shoe", "iron_shod_spade", "iron_bracket", "iron_straps"]:
		t.check(VoxelItems.has_model(k), "%s has its voxel model" % k)


## Every new head is forged hot on an anvil beside a blown forge, then the
## chisel is finished and the spade is shod.
static func _forge(t, a: GameAuthority) -> void:
	var site: Vector3i = t._find_flat_site(560, 340)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the iron work")
	if site == Vector3i(-1, -1, -1):
		return
	t._stand(Vector3(site.x + 2.0, site.y + 1, site.z + 2.4))
	var ids: Array = FORGE.ready_forge(t, a, site)
	var fid: int = ids[0]
	var anvil: int = ids[1]
	var here := Vector3(site.x + 2.0, site.y + 1, site.z + 0.5)
	var outputs := {}
	for h in HEADS:
		t._clear_inv()
		var blown := a.entities.get_entity(fid)
		blown["blast_until"] = a.clock.hours + 50.0
		blown["burn_h"] = 6.0
		a.give_stack(1, _iron(h[1]))
		if h[0] == "forge_iron_bars":
			for k in 2:
				a.give_stack(1, _iron("copper_bar"))
		if h[0] == "iron_saw":
			a.give_stack(1, Quality.make_stack("haft", 1))
			a.give(1, "copper_rivets", 2)
		t._select(h[1])
		var wid := int(a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true}).get("id", -1))
		var chosen: Dictionary = a.request_craft_choose(1, wid, h[0])
		var r: Dictionary = HELP.shape(t, a, wid) if chosen.get("ok", false) else chosen
		if r.get("shaped", false) and not r.get("completed", false):
			r = t._work_with(wid, {"hammer": "copper_hammer", "carve": "copper_knife", "": ToolDefs.HAND})   # the saw's teeth and handle
		var out: Dictionary = r.get("output", {})
		var ok: bool = r.get("completed", false) and str(out.get("item", "")) == h[2] and int(out.get("count", 0)) == int(h[3])
		t.check(ok and ItemDefs.stack_name(out) == h[4], "%s forges %d × %s (%s %s)" % [h[0], h[3], h[4],
			ItemDefs.stack_name(out) if not out.is_empty() else "-", r.get("reason", "")])
		if ok:
			outputs[h[2]] = out
		for it in a.entities.near(here, 3.0, "item"):
			a.entities.remove(int(it["id"]))
		if not t.entities.get_entity(wid).is_empty():
			t.entities.remove(wid)
	t.entities.remove(fid)
	t.entities.remove(anvil)
	_chisel(t, a, site, outputs.get("cast_chisel", _iron("cast_chisel")))
	_shoe(t, a, site, outputs.get("iron_spade_shoe", _iron("iron_spade_shoe")))


static func _chisel(t, a: GameAuthority, site: Vector3i, blank: Dictionary) -> void:
	t._clear_inv()
	a.give_stack(1, blank.duplicate(true))
	var at := site + Vector3i(0, 0, 2)
	var was: int = t.world.get_block(at.x, at.y, at.z)
	t.world.set_block(at.x, at.y, at.z, VoxelDefs.GRANITE)   # ground keen on stone, like copper
	var wid: int = t._lay_and_choose("cast_chisel", "copper_chisel", at)
	var r: Dictionary = t._work_with(wid, {"hammer": "copper_hammer", "": ToolDefs.HAND})
	var out: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and ItemDefs.stack_name(out) == "Iron chisel",
		"the iron blank finishes into an iron chisel (%s %s)" % [ItemDefs.stack_name(out) if not out.is_empty() else "-", r.get("reason", "")])
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	t.world.set_block(at.x, at.y, at.z, was)


static func _shoe(t, a: GameAuthority, site: Vector3i, shoe: Dictionary) -> void:
	t._clear_inv()
	a.give_stack(1, shoe.duplicate(true))
	a.give_stack(1, Quality.make_stack("wooden_spade", 1))
	a.give(1, "copper_nails", 4)
	var wid: int = t._lay_and_choose("iron_spade_shoe", "iron_shod_spade", site + Vector3i(2, 0, 2))
	var r: Dictionary = t._work_with(wid, {"carve": "copper_knife", "hammer": "copper_hammer", "": ToolDefs.HAND})
	var out: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(out.get("item", "")) == "iron_shod_spade" and a.count_item(1, "copper_nails") == 0
		and a.count_item(1, "wooden_spade") == 0, "a shoe and 4 nails shoe a wooden spade (%s)" % r.get("reason", ""))
	var parts: Array = out.get("state", {}).get("parts", []) if not out.is_empty() else []
	t.check(parts.size() == 2 and str(parts[1].get("material", "")) == "wrought_iron", "the shod spade remembers its iron shoe")
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)


static func _door(t, a: GameAuthority) -> void:
	for rid in ["plank_door", "plank_shutter"]:
		var sg: Dictionary = {}
		for s in GameData.recipe(rid)["stages"]:
			if s.has("alt"):
				sg = s
		t._clear_inv()
		a.give(1, "stick", 1)
		a.give(1, "cordage", 4)
		a.give(1, "copper_nails", 12)
		var plain := str(Workpieces.stage_variant(a, 1, sg).get("bonus", [""])[0])
		a.give(1, "iron_straps", 1)
		var banded := Workpieces.stage_variant(a, 1, sg)
		t.check(plain == "Nailed with copper nails" and str(banded.get("bonus", [""])[0]) == "Iron-banded"
			and float(banded["bonus"][1]) > 1.08 and int(banded["uses"].get("iron_straps", 0)) == 1,
			"strap fittings make an iron-banded %s (%s, then %s)" % [rid, plain, banded.get("bonus", ["-"])[0]])
	t._clear_inv()


## Two brackets in the off hand brace a level beam a little too long to bear.
static func _brackets(t, a: GameAuthority) -> void:
	var w: VoxelWorld = t.world
	var limit := Beams.span_limit_m(Quality.make_stack("hewn_beam", 1))
	var n := int(floor(limit + 0.001)) + 1
	t.check(float(n) <= limit * BeamBrackets.mult(), "a test span between %.2f m and the braced reach (%d)" % [limit, n])
	var ends := [AT + Vector3i(-1, 0, 0), AT + Vector3i(n, 0, 0)]
	var stone := BlockRegistry.state_of("stone_block")
	for b: Vector3i in ends:
		w.set_block(b.x, b.y, b.z, stone)
	t._stand(Vector3(AT.x + 0.5, AT.y - 1, AT.z + 2.5))
	t._clear_inv()
	a.give(1, "hewn_beam", n)
	var target := {"kind": "voxel", "micro": (AT + Vector3i(n, 0, 0)) * 2, "normal": Vector3i(-1, 0, 0),
		"beam_start": AT, "beam_level": "low"}
	var place := func() -> Dictionary:
		t._select("hewn_beam")
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		return a.request_place(1, "", target)
	var r: Dictionary = place.call()
	t.check(not r.get("ok", false) and not str(r.get("reason", "")).contains("brackets"), "too long a beam doesn't go up (%s)" % r.get("reason", ""))
	a.give(1, "iron_bracket", 3)
	r = place.call()
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("off hand"), "carrying brackets, it says to hold them in the off hand (%s)" % r.get("reason", ""))
	Inventory.take_item(a.inventory(1), "iron_bracket", 3)
	Inventory._put(a.inventory(1), Hands.OFFHAND, _iron("iron_bracket").merged({"count": 3}, true))
	r = place.call()
	var id := int(r.get("beam", -1))
	t.check(r.get("ok", false) and a.beams.has(id) and BeamBrackets.braced(a.beams[id]) and a.count_item(1, "hewn_beam") == 0,
		"with two in the off hand the beam goes up (%s)" % r.get("reason", ""))
	var off: Variant = Inventory.get_slot(a.inventory(1), Hands.OFFHAND)
	t.check(off != null and int(off["count"]) == 1, "it takes exactly two brackets")
	if a.beams.has(id):
		var rec: Dictionary = a.beams[id]
		t.check(Beams.bears(w, rec) and float(rec["limit_m"]) > limit * 1.3, "braced, it bears %.2f m of its %.2f" % [float(rec["span_m"]), float(rec["limit_m"])])
		t.check(Beams.describe(a, AT).ends_with("braced with iron"), "looking at it says it is braced (%s)" % Beams.describe(a, AT))
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		r = Beams.take_down(a, 1, AT * 2)
		var in_off: Variant = Inventory.get_slot(a.inventory(1), Hands.OFFHAND)
		var got := a.count_item(1, "iron_bracket") + (int(in_off["count"]) if in_off != null and str(in_off["item"]) == "iron_bracket" else 0)
		var wood := a.count_item(1, "hewn_beam")
		for it in a.entities.near(Vector3(AT) + Vector3(0.5, 0.5, 0.5), 4.0, "item"):
			var s: Dictionary = it.get("stack", {})
			if str(s.get("item", "")) == "iron_bracket":
				got += int(s.get("count", 1))
			if str(s.get("item", "")) == "hewn_beam":
				wood += int(s.get("count", 1))
			a.entities.remove(int(it["id"]))
		t.check(r.get("ok", false) and str(r.get("item", "")) == "hewn_beam" and got == 3 and wood == n,
			"taking it down gives back the %d beams and the two brackets, no more (%d, %d)" % [n, wood, got])
	# A beam that holds on its own takes no brackets.
	t._clear_inv()
	a.give(1, "hewn_beam", 2)
	Inventory._put(a.inventory(1), Hands.OFFHAND, _iron("iron_bracket").merged({"count": 2}, true))
	w.set_block(AT.x + 2, AT.y, AT.z, stone)
	target["micro"] = (AT + Vector3i(2, 0, 0)) * 2
	r = place.call()
	id = int(r.get("beam", -1))
	off = Inventory.get_slot(a.inventory(1), Hands.OFFHAND)
	t.check(r.get("ok", false) and off != null and int(off["count"]) == 2 and not BeamBrackets.braced(a.beams.get(id, {})),
		"a beam short enough leaves the brackets in the hand (%s)" % r.get("reason", ""))
	if a.beams.has(id):
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		Beams.take_down(a, 1, AT * 2)
	for it in a.entities.near(Vector3(AT) + Vector3(0.5, 0.5, 0.5), 4.0, "item"):
		a.entities.remove(int(it["id"]))
	w.set_block(AT.x + 2, AT.y, AT.z, VoxelDefs.AIR)
	for b: Vector3i in ends:
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
