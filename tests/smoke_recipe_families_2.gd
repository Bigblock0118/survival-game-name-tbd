extends RefCounted
## Smoke checks for the remaining recipe families not named in other tests (T-0216):
## scraping, brain-tanning, dehairing, fur/hide wearables and pit liners,
## rawhide thongs, bowstring from twine, stone shaping, tool repairs, and
## the coiled large fireclay crucible.
## Discovered automatically by tests/step_finder.gd (`static func run(t)`).

const TOOLS := {
	"": "hand",
	"knap": "hammerstone",
	"hammer": "hammerstone",
	"crush": "hammerstone",
	"carve": "chert_flake",
	"scrape": "scraper",
	"stitch": "bone_needle",
}

const STEPS_CASES := [
	{"id": "bowstring_twine", "input": "twine", "output": "bowstring", "count": 1, "extras": {"twine": 1}},
	{"id": "brain_tan_bare_boar", "input": "boar_hide_bare", "output": "hide_brained", "count": 2, "extras": {"brains": 1}},
	{"id": "brain_tan_bare_roe_deer", "input": "roe_deer_hide_bare", "output": "hide_brained", "count": 2, "extras": {"brains": 1}},
	{"id": "brain_tan_bear", "input": "bear_pelt_scraped", "output": "bear_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "brain_tan_beaver", "input": "beaver_pelt_scraped", "output": "beaver_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "brain_tan_fox", "input": "fox_pelt_scraped", "output": "fox_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "brain_tan_otter", "input": "otter_pelt_scraped", "output": "otter_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "brain_tan_wolf", "input": "wolf_pelt_scraped", "output": "wolf_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "crushing_stone_basalt", "input": "basalt_slab", "output": "crushing_stone", "count": 1, "extras": {}},
	{"id": "dehair_roe_deer", "input": "roe_deer_hide_scraped", "output": "roe_deer_hide_bare", "count": 1, "extras": {}},
	{"id": "foot_wraps_otter", "input": "otter_fur", "output": "foot_wraps", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_cloak_seal", "input": "sealskin", "output": "fur_cloak", "count": 1, "extras": {"sealskin": 1, "cordage": 3}},
	{"id": "fur_hat_seal", "input": "sealskin", "output": "fur_hat", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_mitts_lynx", "input": "lynx_fur", "output": "fur_mitts", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_mitts_otter", "input": "otter_fur", "output": "fur_mitts", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_mitts_seal", "input": "sealskin", "output": "fur_mitts", "count": 1, "extras": {"cordage": 2}},
	{"id": "hide_pit_liner_wolf", "input": "wolf_rawhide", "output": "hide_pit_liner", "count": 1, "extras": {"cordage": 2}},
	{"id": "scrape_bear", "input": "bear_pelt", "output": "bear_pelt_scraped", "count": 1, "extras": {}},
	{"id": "scrape_beaver", "input": "beaver_pelt", "output": "beaver_pelt_scraped", "count": 1, "extras": {}},
	{"id": "scrape_boar", "input": "boar_hide", "output": "boar_hide_scraped", "count": 1, "extras": {}},
	{"id": "scrape_fox", "input": "fox_pelt", "output": "fox_pelt_scraped", "count": 1, "extras": {}},
	{"id": "scrape_otter", "input": "otter_pelt", "output": "otter_pelt_scraped", "count": 1, "extras": {}},
	{"id": "scrape_red_deer", "input": "red_deer_hide", "output": "red_deer_hide_scraped", "count": 1, "extras": {}},
	{"id": "scrape_roe_deer", "input": "roe_deer_hide", "output": "roe_deer_hide_scraped", "count": 1, "extras": {}},
	{"id": "scrape_walrus", "input": "walrus_hide", "output": "walrus_hide_scraped", "count": 1, "extras": {}},
	{"id": "scrape_wolf", "input": "wolf_pelt", "output": "wolf_pelt_scraped", "count": 1, "extras": {}},
	{"id": "stone_block_limestone", "input": "limestone_rubble", "output": "stone_block", "count": 1, "extras": {"limestone_rubble": 7}},
	{"id": "stone_block_sandstone", "input": "sandstone_rubble", "output": "stone_block", "count": 1, "extras": {"sandstone_rubble": 7}},
	{"id": "thong_badger", "input": "badger_rawhide", "output": "cordage", "count": 4, "extras": {}},
	{"id": "thong_bear", "input": "bear_rawhide", "output": "cordage", "count": 12, "extras": {}},
	{"id": "thong_beaver", "input": "beaver_rawhide", "output": "cordage", "count": 4, "extras": {}},
	{"id": "thong_fox", "input": "fox_rawhide", "output": "cordage", "count": 3, "extras": {}},
	{"id": "thong_otter", "input": "otter_rawhide", "output": "cordage", "count": 3, "extras": {}},
	{"id": "thong_roe_deer", "input": "roe_deer_rawhide", "output": "cordage", "count": 6, "extras": {}},
	{"id": "thong_seal", "input": "seal_rawhide", "output": "cordage", "count": 10, "extras": {}},
]

const REPAIR_CASES := [
	{"id": "reedge_copper_chisel", "item": "copper_chisel"},
	{"id": "reedge_copper_hoe", "item": "copper_hoe"},
	{"id": "reedge_spade", "item": "wooden_spade"},
	{"id": "repoint_refined_stick", "item": "digging_stick_refined"},
]


static func run(t) -> void:
	print("-- Recipe families 2: remaining steps, repairs, and large crucible coil (T-0216)")
	var site: Vector3i = t._find_flat_site(260, 250)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for recipe families 2")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen: bool = a.survival_frozen
	var saved_inv: Dictionary = a.inventory(1).duplicate(true)
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	for entry in STEPS_CASES:
		_run_steps(t, a, site, entry)
	for entry in REPAIR_CASES:
		_run_repair(t, a, site, entry)
	_run_large_crucible(t, a, site)
	_finish(t, a, site, was, saved_pos, saved_frozen, saved_inv)


static func _run_steps(t, a: GameAuthority, site: Vector3i, entry: Dictionary) -> void:
	var rid := str(entry["id"])
	var inp := str(entry["input"])
	var out_id := str(entry["output"])
	var want_count := int(entry["count"])
	var extras: Dictionary = entry["extras"]
	t._clear_inv()
	a.give(1, inp, 1)
	for k in extras:
		a.give(1, str(k), int(extras[k]))
	a.give(1, "hammerstone", 1)
	a.give(1, "chert_flake", 1)
	a.give(1, "scraper", 1)
	t._select(inp)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr: Dictionary = a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr: Dictionary = a.request_craft_choose(1, wid, rid)
	t.check(bool(cr.get("ok", false)), "%s chosen on stone (%s)" % [rid, str(cr.get("reason", ""))])
	var r: Dictionary = t._work_with(wid, TOOLS)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	var st: Dictionary = r.get("output", {})
	t.check(bool(r.get("completed", false)) and str(st.get("item", "")) == out_id and int(st.get("count", 0)) == want_count,
		"%s makes %s x%d (%s)" % [rid, out_id, want_count, str(st.get("item", "-"))])
	if inp != out_id:
		t.check(a.count_item(1, inp) == 0, "%s consumed input %s" % [rid, inp])
	for k in extras:
		if str(k) != out_id:
			t.check(a.count_item(1, str(k)) == 0, "%s consumed extra %s" % [rid, str(k)])
	_clear_ground_items(a, site)


static func _run_repair(t, a: GameAuthority, site: Vector3i, entry: Dictionary) -> void:
	var rid := str(entry["id"])
	var item_id := str(entry["item"])
	t._clear_inv()
	var worn := Quality.make_stack(item_id, 1, [])
	worn["dur"] = 5
	a.give_stack(1, worn)
	a.give(1, "hammerstone", 1)
	a.give(1, "chert_flake", 1)
	t._select(item_id)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr: Dictionary = a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr: Dictionary = a.request_craft_choose(1, wid, rid)
	t.check(bool(cr.get("ok", false)), "%s chosen on stone (%s)" % [rid, str(cr.get("reason", ""))])
	var r: Dictionary = t._work_with(wid, TOOLS)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	var st: Dictionary = r.get("output", {})
	t.check(bool(r.get("completed", false)) and str(st.get("item", "")) == item_id and int(st.get("dur", 0)) > 5,
		"%s repairs %s (dur %s)" % [rid, item_id, str(st.get("dur", "-"))])
	t.check(a.count_item(1, item_id) == 1, "%s kept exactly one %s (no duplicate)" % [rid, item_id])
	_clear_ground_items(a, site)


static func _run_large_crucible(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "fireclay", 2)
	t._select("fireclay")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr: Dictionary = a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr: Dictionary = a.request_craft_choose(1, wid, "unfired_large_crucible")
	t.check(wid >= 0 and bool(cr.get("ok", false)),
		"unfired_large_crucible chosen on stone (%s)" % str(cr.get("reason", "")))
	if wid < 0 or not bool(cr.get("ok", false)):
		return
	var e: Dictionary = a.entities.get_entity(wid)
	var r := GameData.recipe("unfired_large_crucible")
	var res := {}
	for k in Coiling.total(r):
		t.tick(5000)
		res = a.request_craft_weave(1, wid, _cell(e, k, Coiling.target_half(r, k)), true)
		if k > 0 and not bool(res.get("completed", false)):
			t.tick(5000)
			res = a.request_craft_weave(1, wid, _cell(e, k, 1), false)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	var out: Dictionary = res.get("output", {})
	t.check(bool(res.get("completed", false)) and str(out.get("item", "")) == "unfired_large_crucible" and int(out.get("count", 0)) == 1,
		"unfired_large_crucible makes unfired_large_crucible x1 (%s)" % str(out.get("item", "-")))
	t.check(a.count_item(1, "fireclay") == 0, "unfired_large_crucible consumed both fireclay")
	_clear_ground_items(a, site)


static func _cell(e: Dictionary, k: int, half: int) -> int:
	var w := int(e["w"])
	return Coiling.row_of(e, k) * w + w / 2 + half - 1


static func _clear_ground_items(a: GameAuthority, site: Vector3i) -> void:
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))


static func _finish(t, a: GameAuthority, site: Vector3i, was: int, saved_pos: Vector3,
		saved_frozen: bool, saved_inv: Dictionary) -> void:
	_clear_ground_items(a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	a.players[1]["inv"] = saved_inv
	a.inventory_changed.emit(1)
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen
