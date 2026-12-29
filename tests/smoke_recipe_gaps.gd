extends RefCounted
## Smoke checks for recipes not yet named in other tests (T-0259):
## marten, squirrel and wolverine pelt crafts (scraping, brain-tanning, rawhide
## thongs, foot wraps, fur mitts and fur cloaks) and four metal re-edge repairs.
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
	{"id": "scrape_marten", "input": "marten_pelt", "output": "marten_pelt_scraped", "count": 1, "extras": {}},
	{"id": "scrape_squirrel", "input": "squirrel_pelt", "output": "squirrel_pelt_scraped", "count": 1, "extras": {}},
	{"id": "scrape_wolverine", "input": "wolverine_pelt", "output": "wolverine_pelt_scraped", "count": 1, "extras": {}},
	{"id": "brain_tan_marten", "input": "marten_pelt_scraped", "output": "marten_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "brain_tan_squirrel", "input": "squirrel_pelt_scraped", "output": "squirrel_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "brain_tan_wolverine", "input": "wolverine_pelt_scraped", "output": "wolverine_pelt_brained", "count": 1, "extras": {"brains": 1}},
	{"id": "thong_marten", "input": "marten_rawhide", "output": "cordage", "count": 2, "extras": {}},
	{"id": "thong_squirrel", "input": "squirrel_rawhide", "output": "cordage", "count": 1, "extras": {}},
	{"id": "thong_wolverine", "input": "wolverine_rawhide", "output": "cordage", "count": 5, "extras": {}},
	{"id": "foot_wraps_marten", "input": "marten_fur", "output": "foot_wraps", "count": 1, "extras": {"marten_fur": 1, "cordage": 2}},
	{"id": "foot_wraps_squirrel", "input": "squirrel_fur", "output": "foot_wraps", "count": 1, "extras": {"squirrel_fur": 4, "cordage": 2}},
	{"id": "foot_wraps_wolverine", "input": "wolverine_fur", "output": "foot_wraps", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_mitts_marten", "input": "marten_fur", "output": "fur_mitts", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_mitts_wolverine", "input": "wolverine_fur", "output": "fur_mitts", "count": 1, "extras": {"cordage": 2}},
	{"id": "fur_cloak_marten", "input": "marten_fur", "output": "fur_cloak", "count": 1, "extras": {"marten_fur": 4, "cordage": 3}},
	{"id": "fur_cloak_wolverine", "input": "wolverine_fur", "output": "fur_cloak", "count": 1, "extras": {"wolverine_fur": 1, "cordage": 3}},
]

const REPAIR_CASES := [
	{"id": "reedge_copper_spear", "item": "copper_spear"},
	{"id": "reedge_copper_dagger", "item": "copper_dagger"},
	{"id": "reedge_copper_halberd", "item": "copper_halberd"},
	{"id": "reedge_bronze_sword", "item": "bronze_sword"},
]


static func run(t) -> void:
	print("-- Recipe gaps: marten/squirrel/wolverine pelts and metal re-edge repairs (T-0259)")
	var site: Vector3i = t._find_flat_site(270, 250)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for recipe gaps")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen: bool = a.survival_frozen
	var saved_hours: float = a.clock.hours
	var saved_inv: Dictionary = a.inventory(1).duplicate(true)
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	for entry in STEPS_CASES:
		_run_steps(t, a, site, entry)
	for entry in REPAIR_CASES:
		_run_repair(t, a, site, entry)
	_finish(t, a, site, was, saved_pos, saved_frozen, saved_hours, saved_inv)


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
	var q_before := float(worn.get("q", 50.0))
	a.give_stack(1, worn)
	a.give(1, "hammerstone", 1)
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
	var q_loss := float(GameData.recipe(rid).get("quality_loss", 0.0))
	var q_after := float(st.get("q", 0.0))
	t.check(q_after >= q_before - q_loss - 0.01,
		"%s quality loss within %.2f (%.2f -> %.2f)" % [rid, q_loss, q_before, q_after])
	t.check(a.count_item(1, item_id) == 1, "%s kept exactly one %s (no duplicate)" % [rid, item_id])
	_clear_ground_items(a, site)


static func _clear_ground_items(a: GameAuthority, site: Vector3i) -> void:
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))


static func _finish(t, a: GameAuthority, site: Vector3i, was: int, saved_pos: Vector3,
		saved_frozen: bool, saved_hours: float, saved_inv: Dictionary) -> void:
	_clear_ground_items(a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	a.players[1]["inv"] = saved_inv
	a.inventory_changed.emit(1)
	a.update_player_position(1, saved_pos)
	a.clock.hours = saved_hours
	a.survival_frozen = saved_frozen
