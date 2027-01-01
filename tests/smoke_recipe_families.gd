extends RefCounted
## Smoke checks for recipe families not named in other tests (T-0197):
## scraping/brain-tanning/dehairing, fur/hide wearables and pit liners,
## rawhide thongs/bowstrings/gorge lines, stone/clay shaping, and re-edging/re-pointing.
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
	{"id": "scrape_badger", "input": "badger_pelt", "output": "badger_pelt_scraped", "count": 1, "extras": {}},
	{"id": "brain_tan_badger", "input": "badger_pelt_scraped", "output": "badger_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "dehair_boar", "input": "boar_hide_scraped", "output": "boar_hide_bare", "count": 1, "extras": {}},
	{"id": "fur_mitts_badger", "input": "badger_fur", "output": "fur_mitts", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_hat_badger", "input": "badger_fur", "output": "fur_hat", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_cloak_otter", "input": "otter_fur", "output": "fur_cloak", "count": 1, "extras": {"otter_fur": 2, "cordage": 3}},
	{"id": "foot_wraps_lynx", "input": "lynx_fur", "output": "foot_wraps", "count": 1, "extras": {"cordage": 2}},
	{"id": "hide_pit_liner_boar", "input": "boar_rawhide", "output": "hide_pit_liner", "count": 1, "extras": {"cordage": 2}},
	{"id": "thong_hare", "input": "hare_rawhide", "output": "cordage", "count": 2, "extras": {}},
	{"id": "bowstring_cord", "input": "cordage", "output": "bowstring", "count": 1, "extras": {"cordage": 2}},
	{"id": "gorge_line_twine", "input": "twine", "output": "gorge_line", "count": 1, "extras": {"stick": 1}},
	{"id": "crushing_stone_granite", "input": "granite_slab", "output": "crushing_stone", "count": 1, "extras": {}},
	{"id": "dark_stone_block", "input": "basalt_rubble", "output": "dark_stone_block", "count": 1, "extras": {"basalt_rubble": 7}},
	{"id": "dark_stone_block_slate", "input": "slate_rubble", "output": "dark_stone_block", "count": 1, "extras": {"slate_rubble": 7}},
	{"id": "cobble_paving", "input": "basalt_rubble", "output": "cobble_paving", "count": 4, "extras": {"basalt_rubble": 7, "gravel": 2}},
	{"id": "cobble_paving_slate", "input": "slate_rubble", "output": "cobble_paving", "count": 4, "extras": {"slate_rubble": 7, "gravel": 2}},
	{"id": "break_clay_bowl", "input": "clay_bowl", "output": "potsherd", "count": 2, "extras": {}},
	{"id": "unfired_sickle_mould", "input": "clay", "output": "unfired_sickle_mould", "count": 1, "extras": {}},
]

const REPAIR_CASES := [
	{"id": "reedge_hand_axe", "item": "stone_hand_axe"},
	{"id": "repoint_improvised_stick", "item": "digging_stick_improvised"},
	{"id": "reedge_copper_knife", "item": "copper_knife"},
]


static func run(t) -> void:
	print("-- Recipe families: fur, clothing, cordage, stone/clay, repairs")
	var site: Vector3i = t._find_flat_site(250, 250)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for recipe families")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	for entry in STEPS_CASES:
		_run_steps(t, a, site, entry)
	for entry in REPAIR_CASES:
		_run_repair(t, a, site, entry)
	_finish(t, a, site, was, saved_pos)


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
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, rid)
	t.check(cr.get("ok", false), "%s chosen on stone (%s)" % [rid, cr.get("reason", "")])
	var r: Dictionary = t._work_with(wid, TOOLS)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	var st: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(st.get("item", "")) == out_id and int(st.get("count", 0)) == want_count,
		"%s makes %s x%d (%s)" % [rid, out_id, want_count, str(st.get("item", "-"))])
	# Verify inputs and extras were consumed (unless output shares input id).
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
	t._select(item_id)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, rid)
	t.check(cr.get("ok", false), "%s chosen on stone (%s)" % [rid, cr.get("reason", "")])
	var r: Dictionary = t._work_with(wid, TOOLS)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	var st: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(st.get("item", "")) == item_id and int(st.get("dur", 0)) > 5,
		"%s repairs %s (dur %s)" % [rid, item_id, str(st.get("dur", "-"))])
	t.check(a.count_item(1, item_id) == 1, "%s kept exactly one %s (no duplicate)" % [rid, item_id])
	_clear_ground_items(a, site)


static func _clear_ground_items(a: GameAuthority, site: Vector3i) -> void:
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))


static func _finish(t, a: GameAuthority, site: Vector3i, was: int, saved_pos: Vector3) -> void:
	_clear_ground_items(a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
