extends RefCounted
## Smoke checks for copper and bronze worked by hand (MetalWork,
## PieceMoveModels; plan approved by Block, 2026-12-28): edges are hammered
## and rubbed from mark to mark, metal drawn out grows longer blow by blow,
## heads are set on their hafts in the hands, bad work costs a little quality
## and never the piece, and copper grows brittle as it did before. How every
## place looks and is aimed at: tests/smoke_hand_moves.gd. A found step.

const H := preload("res://tests/smoke_hand_moves.gd")
const S := preload("res://tests/smoke_stone_moves.gd")
const HAFTED := ["copper_axe", "copper_hoe", "copper_pick", "copper_hammer", "copper_adze", "copper_halberd", "copper_knife", "copper_spear",
	"copper_dagger", "bronze_sword", "bronze_sickle", "copper_tongs", "socketed_axe"]
const CRAFTS := ["copper_chisel", "copper_awl", "copper_fishhooks", "copper_beads", "copper_blade", "copper_nails", "copper_rivets", "copper_wire",
	"copper_awls_from_bar", "copper_fishhooks_from_bar", "copper_hinge_straps", "copper_pot",
	"reedge_copper_axe", "reedge_copper_hoe", "reedge_copper_pick", "reedge_copper_adze", "reedge_copper_halberd", "reedge_copper_knife",
	"reedge_copper_spear", "reedge_copper_dagger", "reedge_bronze_sword", "reedge_copper_chisel", "reedge_copper_blade", "repoint_copper_awl"]


static func run(t) -> void:
	print("-- Copper and bronze by hand")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	_listed(t)
	_drawn_out(t, a)
	_edge(t, a)
	_haft(t, a)
	_renew(t, a)
	_colour(t)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


static func _listed(t) -> void:
	var missing := PackedStringArray()
	var free := PackedStringArray()
	for rid: String in HAFTED + CRAFTS:
		if not HandMoves.craft(rid).has("piece"):
			missing.append(rid)
			continue
		var r := GameData.recipe(rid)
		if r["kind"] == "repair" or not (r.get("parts", []) as Array).is_empty():
			continue
		for i in Crafting.stages(r).size():
			if bool(HandMoves.look_of(rid, i).get("order", false)):
				free.append("%s stage %d" % [rid, i])
	t.check(missing.is_empty() and HAFTED.size() + CRAFTS.size() == 37, "all 37 crafts are worked by hand (missing: %s)" % ", ".join(missing))
	t.check(free.is_empty(), "a craft with no quality has nothing to get wrong (%s)" % ", ".join(free))
	var joined := PackedStringArray()
	for rid: String in HAFTED:
		if not HandAssembly.staged(GameData.recipe(rid)) or HandAssembly.hands_from(GameData.recipe(rid)) < 1:
			joined.append(rid)
	t.check(joined.is_empty(), "the 13 hafted tools are hammered on the ground and joined in the hands (not: %s)" % ", ".join(joined))


## A bar drawn down into a rod is longer after each blow, and too many blows
## make it brittle as they did when the button was only held.
static func _drawn_out(t, a: GameAuthority) -> void:
	S._fresh(t, a, "hammerstone")
	var id := H._lay(a, "copper_bar", "copper_nails")
	var e := a.entities.get_entity(id)
	var long := [HandMoveModels.mesh(e).get_aabb().size.x]
	for k in 4:
		H._swing(t, a, id, k)
		long.append(HandMoveModels.mesh(e).get_aabb().size.x)
	t.check(long[4] > long[0] * 1.2 and long[1] >= long[0] and long[2] >= long[1] and long[3] >= long[2], "the bar grows longer under the hammer (%s)" % str(long))
	var blows := 0
	for sg in Crafting.stages(GameData.recipe("copper_nails")):
		blows += int(sg["hits"]) if bool(sg.get("work", false)) else 0
	var r := S._all(t, a, id)
	var made: Dictionary = r.get("output", {})
	t.check(str(made.get("item", "")) == "copper_nails" and int(e.get("rough", 0)) == 0, "and becomes nails (%s)" % str(r.get("reason", "")))
	t.check(int(e.get("work", 0)) == blows and str(e.get("metal_condition", "")) == ColdWork.condition_for(blows, false),
		"each blow hardens the copper as before (%d of %d, %s)" % [int(e.get("work", 0)), blows, str(e.get("metal_condition", ""))])


## A cast edge hammered with a place left out: worse, but still a tool.
static func _edge(t, a: GameAuthority) -> void:
	var q := []
	for skip in [false, true]:
		S._fresh(t, a, "hammerstone")
		var id := H._lay(a, "cast_chisel", "copper_chisel")
		var e := a.entities.get_entity(id)
		if skip:
			H._swing(t, a, id, 3)
		var r := S._all(t, a, id)
		t.check(str(r.get("output", {}).get("item", "")) == "copper_chisel" and int(e.get("rough", 0)) == (1 if skip else 0), "a chisel, %s" % ("one place blunt" if skip else "its edge even"))
		q.append(float(r.get("output", {}).get("q", 0.0)))
	t.check(q[1] < q[0] and q[1] > q[0] * 0.9, "the unevenly hammered one is a little worse (%.1f, %.1f)" % [q[0], q[1]])


## The axe: hammered and rubbed bright on the ground, then slotted, seated and
## bound in the hands. The pitch is left out, and isn't drawn.
static func _haft(t, a: GameAuthority) -> void:
	S._fresh(t, a, "hammerstone")
	var id := H._lay(a, "cast_axe_head", "copper_axe")
	var r := S._all(t, a, id, 9)
	t.check(r.has("prepared"), "the hammered head comes back ready to haft (%s)" % str(r.get("reason", "")))
	if not r.has("prepared"):
		return
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["offhand"][0] = r["prepared"]
	inv["hotbar"][0] = H._stack("haft")
	inv["hotbar"][3] = H._stack("chert_flake")
	var p := HandAssembly.moving_piece(a, 1)
	t.check(int(p.get("stage", -1)) == 2 and p.get("worked", []) == [0, 1] and PieceMoveModels.handles(p), "in the hands its edge is already bright (%s)" % str(p.get("worked")))
	var dull := p.duplicate(true)
	dull["worked"] = []
	t.check(S._colours(p) != S._colours(dull), "and that shows")
	for k in 8:
		if HandAssembly.is_piece(Inventory.held(inv)):
			break
		t.tick(5000)
		a.request_hand_work(1, -1)
	t.check(HandAssembly.is_piece(Inventory.held(inv)), "the head is seated on the haft")
	inv["offhand"][0] = H._stack("cordage")
	p = HandAssembly.moving_piece(a, 1)
	t.check(int(p.get("stage", -1)) == 5 and not (p.get("worked", []) as Array).has(4), "cordage in the other hand passes the pitch over (stage %d)" % int(p.get("stage", -1)))
	var glued := p.duplicate(true)
	(glued["worked"] as Array).append(4)
	t.check(S._colours(p) != S._colours(glued), "and no pitch is drawn on the joint")
	for k in 6:
		t.tick(5000)
		a.request_hand_work(1, -1)
	var held = Inventory.held(inv)
	t.check(held != null and str(held["item"]) == "copper_axe", "and it is a copper axe (%s)" % str(held["item"] if held != null else "nothing"))


## A blunt copper edge hammered evenly, or with a place left out.
static func _renew(t, a: GameAuthority) -> void:
	var after := []
	for skip in [false, true]:
		S._fresh(t, a, "hammerstone")
		var worn := H._stack("copper_axe")
		Durability.init(worn)
		worn["dur"] = float(worn.get("dur", 10.0)) * 0.3
		var id := H._lay(a, "copper_axe", "reedge_copper_axe", worn)
		if skip:
			H._swing(t, a, id, 2)
		var r := S._all(t, a, id)
		after.append(float(r.get("output", {}).get("q", 0.0)))
	t.check(after[1] > 0.0 and after[1] < after[0] and after[1] > after[0] * 0.9, "a place left blunt costs a little more quality (%.1f, %.1f)" % [after[0], after[1]])


## A bronze head is bronze and a copper one copper, whatever the item looks like.
static func _colour(t) -> void:
	var c := MetalWork.src_color(H._stack("copper_bar"))
	var b := MetalWork.src_color(H._stack("cast_sword_blade"))
	t.check(c.is_equal_approx(MetalWork.src_color(H._stack("copper_axe"))) and not c.is_equal_approx(b), "a bar and an axe are the same copper, and bronze isn't")
	t.check(MetalWork.src_color(H._stack("bone_splinter")) == EntityViews.item_color(H._stack("bone_splinter")), "anything else keeps its own colour")
