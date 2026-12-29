extends RefCounted
## Smoke checks for the soft half of the last small crafts worked by hand
## (SoftMoveModels and its drawers, LayerMoveModels; plan approved by Block,
## 2026-12-29): each of the 71 can be made place by place, one skipped place
## costs a little quality where the thing has any and is never asked for in
## order where it hasn't, all of it can be reached held in the hands, and badly
## mixed cob, mortar, plaster and limewash go less far. How every place looks
## and is aimed at on the ground: tests/smoke_hand_moves.gd. A found step.

const H := preload("res://tests/smoke_hand_moves.gd")
const FURS := ["fur_cloak_wolverine", "fur_cloak_marten", "foot_wraps_wolverine", "foot_wraps_marten", "foot_wraps_squirrel",
	"fur_mitts_wolverine", "fur_mitts_marten", "fur_mitts_squirrel", "fur_hat_wolverine", "fur_hat_marten",
	"scrape_wolverine", "scrape_marten", "scrape_squirrel", "brain_tan_wolverine", "brain_tan_marten", "brain_tan_squirrel",
	"thong_wolverine", "thong_marten", "thong_squirrel"]
const MOULDS := ["unfired_spear_mould", "unfired_dagger_mould", "unfired_halberd_mould", "unfired_sword_mould"]
const SHEETS := ["bark_bowl", "bark_basket", "bark_pouch", "map_bark", "paunch_bag", "bark_rain_cape", "padded_tunic", "hide_armour"]
const TOOLS := {"carve": "chert_flake", "stitch": "bone_awl", "scrape": "scraper", "brush": "grass_brush"}


static func run(t) -> void:
	print("-- Baskets, nets, cords and other soft things by hand")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}
	var all := _listed(t)
	_made(t, a, all)
	_skipped(t, a)
	_in_hand(t)
	_poor(t, a)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


static func _listed(t) -> PackedStringArray:
	var all := PackedStringArray(FURS + SHEETS + MOULDS)
	for rid in HandMoves.cfg()["recipes"]:
		if HandMoves.craft(rid).has("soft"):
			all.append(rid)
	var missing := PackedStringArray()
	for rid in all:
		if HandMoves.craft(rid).is_empty():
			missing.append(rid)
	t.check(missing.is_empty() and all.size() == 71, "all 71 soft crafts are worked by hand (%d, missing: %s)" % [all.size(), ", ".join(missing)])
	return all


## A stack of `item` as `r` wants it (twine in two plies).
static func _stock(r: Dictionary, item: String) -> Dictionary:
	var st: Dictionary = H._stack(item)
	if item == str(r["input"]) or (r.get("state", {}) as Dictionary).has("plies") and item == "twine":
		(st["state"] as Dictionary).merge(r.get("state", {}), true)
	return st


## Lays `rid` out with all it uses at hand and works it to its end, stage by
## stage from the first place to the last; `skip` leaves the second place of
## each ordered stage till last. Returns [the last swing's answer, the piece].
static func _work_through(t, a: GameAuthority, rid: String, skip := false) -> Array:
	var r := GameData.recipe(rid)
	var ss := Crafting.stages(r)
	t._clear_inv()
	a.players[1]["skills"] = {}   # a beginner: one place a stroke
	var inv := a.inventory(1)
	inv["sel"] = 7
	inv["hotbar"][7] = H._stack("chert_flake", 60.0)   # keeps the tool's slot free of what is used up
	for sg in ss:
		for item in sg.get("uses", {}):
			var st := _stock(r, str(item))
			st["count"] = int(sg["uses"][item])
			a.give_stack(1, st)
	var id := H._lay(a, str(r["input"]), rid, _stock(r, str(r["input"])))
	var e := a.entities.get_entity(id)
	var res := {}
	for i in ss.size():
		var tool := str(ss[i].get("tool", ""))
		if tool != "":
			inv["hotbar"][7] = H._stack(str(TOOLS.get(tool, "chert_flake")), 60.0)
		if bool(ss[i].get("optional", false)):
			a.request_craft_orient(1, id, Workpieces.APPLY)
		var order := range(int(ss[i]["hits"]))
		if skip and order.size() > 2:
			order.append(order.pop_at(1))
		for k in order:
			res = H._swing(t, a, id, k)
			if not res.get("ok", false):
				res["at"] = "stage %d place %d" % [i, k]
				a.entities.remove(id)
				return [res, e]
	return [res, e]


static func _made(t, a: GameAuthority, all: PackedStringArray) -> void:
	var bad := PackedStringArray()
	var told := PackedStringArray()
	for rid in all:
		if HandMoves.craft(rid).has("clay"):
			continue   # laid like a coil pot: smoke_hand_moves works every clay piece
		var got := _work_through(t, a, rid)
		var res: Dictionary = got[0]
		var out: Dictionary = res.get("output", {})
		if not res.get("completed", false) or str(out.get("item", "")) != HideMoveModels._makes({"recipe": rid}):
			bad.append("%s (%s, %s)" % [rid, res.get("at", "not finished"), res.get("reason", "")])
			continue
		if int((got[1] as Dictionary).get("rough", 0)) > 0:
			bad.append("%s has a bad place though worked in turn" % rid)
		if float(out.get("q", Quality.NONE)) == Quality.NONE and HandMoves.craft(rid).has("soft"):
			for i in Crafting.stages(GameData.recipe(rid)).size():
				if bool(HandMoves.look_of(rid, i).get("order", false)):
					told.append("%s stage %d" % [rid, i])
	t.check(bad.is_empty(), "each is made by working its places (%s)" % "; ".join(bad.slice(0, 8)))
	t.check(told.is_empty(), "nothing without a quality warns about a skipped place (%s)" % ", ".join(told))


static func _skipped(t, a: GameAuthority) -> void:
	for rid in ["grass_basket", "fishing_net", "sling", "hide_armour"]:
		var good := _work_through(t, a, rid)
		var slack := _work_through(t, a, rid, true)
		var q := float(good[0].get("output", {}).get("q", 0.0))
		var p := float(slack[0].get("output", {}).get("q", 0.0))
		t.check(int((slack[1] as Dictionary).get("rough", 0)) > 0 and p < q and p > q * 0.8, "%s with places skipped is a little poorer, never lost (%.1f, %.1f)" % [rid, q, p])


## Held up with R: the whole piece is in view, and the hand reaches every place.
static func _in_hand(t) -> void:
	var v := HandJoinView.new()
	var bad := PackedStringArray()
	var wide := 0.0
	for rid in HandMoves.cfg()["recipes"]:
		var c := HandMoves.craft(rid)
		var r := GameData.recipe(rid)
		if not (c.has("soft") or c.has("sheet") or c.has("vessel")) or not HandAssembly.suits(r):
			continue
		for i in Crafting.stages(r).size():
			var n := int(Crafting.stages(r)[i]["hits"])
			for k in n:
				var e := Crafting.make_workpiece(H._stack(str(r["input"])), Vector3.ZERO, "ground")
				e.merge({"type": "workpiece", "id": 0, "recipe": rid, "stage": i, "hits": k}, true)
				v.piece = e
				var xf := v.place()
				wide = maxf(wide, HandMoveModels.half(e).x * 2.0 * xf.basis.x.length())
				v._point = v._over(k)
				if int(HandMoveModels.aim(e, xf, Vector3.ZERO, v.hand_at().normalized()).get("spot", -1)) != k:
					bad.append("%s stage %d place %d" % [rid, i, k])
	v.free()
	t.check(bad.is_empty(), "held in the hands, every place can be reached (%s)" % "; ".join(bad.slice(0, 6)))
	t.check(wide > 0.3 and wide < 0.5, "and a hide or a net is held at a size that fits the view (%.2f m)" % wide)


## Badly mixed cob, mortar, plaster and limewash: a poor batch that now and
## then takes one more, never when there is no more, and never lays more.
static func _poor(t, a: GameAuthority) -> void:
	var marked := PackedStringArray()
	for rid in ["cob", "cob_subsoil", "lime_mortar", "lime_plaster", "limewash_chalk"]:
		var st := Quality.make_stack(str(GameData.recipe(rid)["output"]))
		PoorBatch.mark({"recipe": rid, "rough": 2}, st, 0.0)
		if PoorBatch.lost(st) <= 0.0:
			marked.append(rid)
	t.check(marked.is_empty(), "badly mixed, each is a poor batch (%s)" % ", ".join(marked))
	var poor := Quality.make_stack("cob", 1)
	poor[PoorBatch.KEY] = 0.2
	var used := [0, 0]
	for kind in 2:
		for i in 400:
			t._clear_inv()
			var st: Dictionary = poor.duplicate(true)
			if kind == 1:
				st.erase(PoorBatch.KEY)
			st["count"] = 9
			a.inventory(1)["hotbar"][0] = st
			var laid := Inventory.remove(a.inventory(1), "hotbar:0", 1)
			PoorBatch.spend_more(a.inventory(1), laid, Vector3i(i, 3, i * 7))
			used[kind] += 9 - Inventory.count_item(a.inventory(1), "cob")
	t.check(used[1] == 400 and used[0] > 440 and used[0] < 520, "poor cob goes about a fifth less far, good cob all the way (%s for 400 places)" % str(used))
	t._clear_inv()
	t.check(PoorBatch.spend_more(a.inventory(1), poor, Vector3i(0, 3, 0)) == "", "with none left the last one still holds")
	# Laid for real: one cell each time, whatever it took.
	var b := Vector3i((a.players[1]["pos"] as Vector3).floor()) + Vector3i(2, 0, 0)
	var was := []
	for y in 3:
		was.append(a.world.get_block(b.x, b.y - 1 + y, b.z))
	a.world.set_block(b.x, b.y - 1, b.z, VoxelDefs.LIMESTONE)
	var spent := 0
	var laid_n := 0
	for i in 24:
		a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		a.world.set_block(b.x, b.y + 1, b.z, VoxelDefs.AIR)
		t._clear_inv()
		var st: Dictionary = poor.duplicate(true)
		st["count"] = 20 + i
		a.inventory(1)["hotbar"][0] = st
		var r := Digging.place_cell(a, 1, "hotbar:0", "cob", {"kind": "voxel", "micro": b * 2 + Vector3i(0, -1, 0), "normal": Vector3i.UP})
		laid_n += int(r.get("ok", false))
		var took := 20 + i - Inventory.count_item(a.inventory(1), "cob")
		if took < 1 or took > 2:
			spent = -999
		spent += took
	t.check(laid_n == 24 and spent > 24 and spent < 40, "laid in a wall, poor cob crumbles in some of the places (%d cob for %d cells)" % [spent, laid_n])
	for y in 3:
		a.world.set_block(b.x, b.y - 1 + y, b.z, was[y])
