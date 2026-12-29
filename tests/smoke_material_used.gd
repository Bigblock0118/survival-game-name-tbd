extends RefCounted
## Smoke checks for the fifth fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): a piece made with something else than
## its recipe names first (copper wire for cordage, elk rawhide for red deer)
## is made of that, in the hands too, and wire round a haft doesn't make a
## tool a metal one. Found by itself.

const JOINS := preload("res://tests/smoke_hand_joins.gd")


static func run(t) -> void:
	print("-- the material used counts")
	_every_other(t)
	_shields(t)
	_wire_is_no_blade(t)
	_in_the_hands(t)


## Every recipe with a part that has something else to use in its place.
static func _every_other(t) -> void:
	var wrong := PackedStringArray()
	var n := 0
	for rid: String in GameData.recipes():
		var r := GameData.recipe(rid)
		var ps: Array = r.get("parts", [])
		for i in ps.size():
			var src := str(ps[i].get("from", ""))
			for alt: String in _others(r, src):
				n += 1
				var used := Quality.make_stack(alt)
				var made := _made(rid, alt, used)
				var want := str(used["state"]["parts"][0]["material"])
				if str(made["state"]["parts"][i]["material"]) != str(ps[i].get("material", want)):
					wrong.append("%s with %s" % [rid, alt])
	t.check(n >= 20 and wrong.is_empty(), "in all %d cases a piece is made of what was used (%s)" % [n, ", ".join(wrong)])
	var fine := _made("copper_axe", "copper_wire", JOINS._stack("copper_wire", 80.0))
	var poor := _made("copper_axe", "copper_wire", JOINS._stack("copper_wire", 20.0))
	t.check(float(fine["q"]) > float(poor["q"]), "good wire binds an axe better than poor wire (%.1f, %.1f)" % [float(fine["q"]), float(poor["q"])])
	var corded := _made("copper_axe", "cordage", JOINS._stack("cordage", 80.0))
	t.check(str(corded["state"]["parts"][2]["material"]) == "nettle" and str(fine["state"]["parts"][2]["material"]) == "copper", "bound with cordage it is still cordage")


static func _shields(t) -> void:
	var seen := {}
	for hide in ["red_deer_rawhide", "boar_rawhide", "elk_rawhide", "aurochs_rawhide", "bear_rawhide"]:
		var made := _made("hide_shield", hide, Quality.make_stack(hide))
		seen[made["state"]["parts"][0]["material"]] = roundf(float(made["q"]))
	t.check(seen.size() == 5, "a hide shield is made of the hide it was stretched from (%s)" % str(seen))


static func _wire_is_no_blade(t) -> void:
	var stone := _made("hafted_stone_axe", "copper_wire", Quality.make_stack("copper_wire"))
	t.check(ColdWork.metal_part(stone).is_empty(), "wire round a stone axe doesn't make it a metal tool")
	var bronze := _made("hafted_stone_axe", "copper_wire", Quality.make_stack("copper_wire", 1, [{"material": "bronze", "condition": "annealed"}]))
	t.check(Smelting.remelt_metal(bronze) == "" and Smelting.remelt_metal(Quality.make_stack("bronze_sword")) == "bronze", "nor does bronze wire let it be melted down as bronze")
	var iron := Quality.make_stack("copper_wire", 1, [{"material": "wrought_iron", "condition": "annealed"}])
	var axe := _made("copper_axe", "copper_wire", iron)
	t.check(str(axe["state"]["parts"][2]["material"]) == "wrought_iron" and not Bloomery.is_iron(axe) and Bloomery.is_iron(iron),
		"iron wire round a copper axe doesn't make it an iron one")
	t.check(str(ColdWork.metal_part(axe).get("material", "")) == "copper", "its metal is its blade's")
	var hot := GameData.recipe("reedge_copper_axe")
	t.check(hot.is_empty() or Crafting.metal_ok(hot, axe), "so it is re-edged as a copper axe is")


## The same axe joined in the hands, wire in the off-hand.
static func _in_the_hands(t) -> void:
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var inv: Dictionary = a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = JOINS._stack("stone_axe_head", 70.0)
	inv["hotbar"][3] = JOINS._stack("chert_flake", 50.0)
	inv["offhand"][0] = JOINS._stack("haft", 60.0)
	JOINS._work(t, a, 6)
	t.check(HandAssembly.is_piece(inv["hotbar"][0]), "a head is seated on its haft in the hands")
	inv["offhand"][0] = JOINS._stack("copper_wire", 60.0)
	var res: Dictionary = JOINS._work(t, a, 5)
	var made = inv["hotbar"][0]
	t.check(res.get("completed", false) and made != null and str(made["item"]) == "hafted_stone_axe" and str(made["state"]["parts"][2]["material"]) == "copper",
		"bound with wire in the hands, its binding is copper (%s)" % str(res.get("reason", "")))
	t._clear_inv()
	inv["offhand"][0] = null
	a.survival_frozen = false


static func _others(r: Dictionary, src: String) -> Array:
	var out := []
	for sg: Dictionary in Crafting.stages(r):
		if (sg.get("uses", {}) as Dictionary).has(src):
			for alt: Dictionary in sg.get("alt", []):
				for k: String in alt.get("uses", {}):
					if not (sg["uses"] as Dictionary).has(k) and not k in out and not (GameData.item(k).get("parts", []) as Array).is_empty():
						out.append(k)
	return out


## `rid` finished with `used` taken as its `item`, everything else as written.
static func _made(rid: String, item: String, used: Dictionary) -> Dictionary:
	var r := GameData.recipe(rid)
	var wp := Crafting.make_workpiece(Quality.make_stack(str(r["input"])), Vector3.ZERO, "ground")
	wp["recipe"] = rid
	var taken := {item: [used]}
	for p: Dictionary in r.get("parts", []):
		var src := str(p.get("from", ""))
		if src != "input" and src != item and not item in _others(r, src):
			taken[src] = [Quality.make_stack(src)]
	wp["taken"] = taken
	wp["stage"] = Crafting.stages(r).size()
	return Crafting.output_stack(wp, {}, ToolDefs.HAND, -1.0)
