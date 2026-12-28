class_name SettlementGrowth
extends RefCounted
## Settlements grow when kept supplied through hard times and shrink or move
## away when left short through hard winters or raided (Block, question 2269,
## 2026-12-22). Event-driven and light: nothing ticks for distant camps. All
## changes are stamped from game time passed and recorded supply when a player
## comes near again (`Settlements.catch_up` and `Settlements.step`).
## Numbers live in data/trade.json "growth" (as built until a playtest,
## Block's rule, 2026-12-24).

const SALT := 9249
## Things players set down that a band neither moves in over nor builds over.
const PLACED: Array[String] = ["fire", "workpiece", "storage", "kiln", "furnace", "bloomery", "forge",
	"anvil", "rack", "machine", "mill", "chute", "compost", "juice_press", "hoist",
	"pot_bellows", "pounding", "marker", "trap", "seine", "sluice", "rope_bridge",
	"rope_ladder", "drive_train", "shellfish_farm"]


static func cfg() -> Dictionary:
	return Settlements.cfg("growth")


static func is_abandoned(rec: Dictionary) -> bool:
	return bool(rec.get("abandoned", false))


## Record food/fuel (or configured supply_kinds) given by a player in trade.
## Returns the hours of supply added.
static func record_supply(rec: Dictionary, give_st: Array) -> float:
	var kinds: Array = cfg().get("supply_kinds", ["food", "fuel"])
	var add := 0.0
	for st in give_st:
		if Settlements.kind_of(str(st.get("item", ""))) in kinds:
			add += Settlements.unit_worth(st) * int(st.get("count", 0))
	if add > 0.0:
		rec["supplied_h"] = float(rec.get("supplied_h", 0.0)) + add
	return add


## Stamp winter-by-winter growth, shrinking, abandonment or resettling when
## `rec` catches up from season `prev_sn` to `new_sn` (host only). Returns a
## summary dict.
static func on_season_advance(a: GameAuthority, rec: Dictionary, prev_sn: int, new_sn: int, copper: bool) -> Dictionary:
	var out := {"grew": 0, "shrank": 0, "abandoned": false, "resettled": false}
	if prev_sn < 0 or new_sn <= prev_sn:
		return out
	var c := cfg()
	if c.is_empty():
		return out
	var goal_h := float(c.get("supply_goal_h", 12.0))
	var grow_need := maxi(1, int(c.get("grow_winters", 1)))
	var shrink_need := maxi(1, int(c.get("shrink_winters", 2)))
	var abandon_need := maxi(shrink_need, int(c.get("abandon_winters", 4)))
	var resettle_need := maxi(1, int(c.get("resettle_winters", 3)))
	var min_p := maxi(1, int(c.get("min_people", 2)))
	var max_p := maxi(min_p, int(c.get("max_people", 8)))
	var per_shelter := maxi(1, int(c.get("people_per_shelter", 2)))
	var start_p := int(rec.get("start_people", (rec.get("people", []) as Array).size()))
	var supplied_left := float(rec.get("supplied_h", 0.0))
	for sn in range(prev_sn + 1, new_sn + 1):
		if sn % 4 != 0:
			continue   # only a turn out of winter into spring evaluates supply
		if is_abandoned(rec):
			var ew := int(rec.get("empty_winters", 0)) + 1
			rec["empty_winters"] = ew
			if ew >= resettle_need and a.world != null:
				var s := SettlementSites.site(a.world, str(rec.get("sid", "")))
				if not s.is_empty() and not _player_occupies(a, s, rec):
					_resettle(a, rec, sn)
					out["resettled"] = true
					break
			continue
		var supplied := supplied_left
		supplied_left = 0.0
		if supplied >= goal_h:
			rec["short_winters"] = 0
			var gw := int(rec.get("good_winters", 0)) + 1
			rec["good_winters"] = gw
			var people: Array = rec.get("people", [])
			# Food alone takes a band to max_people; bronze takes it on from there (BronzeTrade).
			var by_bronze := people.size() >= max_p and BronzeTrade.can_grow(rec, people.size())
			if gw >= grow_need and (people.size() < max_p or by_bronze):
				rec["good_winters"] = 0
				var was_village := BronzeTrade.is_village(rec)
				if by_bronze:
					BronzeTrade.spend(rec)
				people.append(_new_person(a.world.world_seed if a.world != null else 0, str(rec.get("sid", "")), sn, people, copper))
				rec["people"] = people
				var built := (rec.get("extra_shelters", []) as Array).size() + int(rec.get("pending_shelters", 0))
				var want := mini(BronzeTrade.max_shelters(rec), maxi(0, (people.size() - start_p) / per_shelter))
				if want > built:
					rec["pending_shelters"] = int(rec.get("pending_shelters", 0)) + (want - built)
				rec["last_change"] = "village" if by_bronze and not was_village else "grew"
				rec["change_told"] = false
				out["grew"] = int(out["grew"]) + 1
		else:
			rec["good_winters"] = 0
			var sw := int(rec.get("short_winters", 0)) + 1
			rec["short_winters"] = sw
			var people: Array = rec.get("people", [])
			if sw >= shrink_need and not people.is_empty():
				_remove_one(people)
				rec["people"] = people
				rec["last_change"] = "shrank"
				rec["change_told"] = false
				out["shrank"] = int(out["shrank"]) + 1
			if sw >= abandon_need or (rec.get("people", []) as Array).size() < min_p:
				_abandon(rec)
				out["abandoned"] = true
				break
		rec["supplied_h"] = 0.0
	return out


static func _remove_one(people: Array) -> void:
	for i in range(people.size() - 1, -1, -1):
		if str((people[i] as Dictionary).get("role", "")) != "elder":
			people.remove_at(i)
			return
	people.pop_back()


static func _abandon(rec: Dictionary) -> void:
	rec["abandoned"] = true
	rec["people"] = []
	rec["stores"] = []
	rec["empty_winters"] = 0
	rec["last_change"] = "abandoned"
	rec["change_told"] = false
	rec["needs_decay"] = true


## Move a fresh small band into an abandoned camp after enough quiet winters
## with no player living or building there (Block, question 102602 (b)).
static func _resettle(a: GameAuthority, rec: Dictionary, sn: int) -> void:
	var c := cfg()
	var min_p := maxi(1, int(c.get("min_people", 2)))
	var max_p := maxi(min_p, int(c.get("max_people", 8)))
	var want_p := clampi(int(c.get("resettle_people", 3)), min_p, max_p)
	var gen := int(rec.get("band_gen", 0)) + 1
	var sid := str(rec.get("sid", ""))
	var wseed := a.world.world_seed if a.world != null else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([wseed, sid, gen, sn, SALT])
	var band := Settlements.cfg("band")
	var roles: Array = band.get("roles", ["hunter"])
	var furs: Array = (band.get("wear", {}) as Dictionary).get("furs", ["wolf_hide"])
	var people: Array = []
	for i in want_p:
		var role := "elder" if i == 0 else str(roles[rng.randi() % roles.size()])
		var body := "female" if rng.randf() < 0.5 else "male"
		var look := {
			"skin": rng.randi_range(1, PlayerLook.SKIN_TONES.size() - 1),
			"hair": rng.randi() % PlayerLook.HAIR_COLOURS.size(),
			"style": str(PlayerLook.STYLES[rng.randi() % 6]),
			"eyes": rng.randi() % PlayerLook.EYE_COLOURS.size(),
			"beard": "none" if body == "female" else str(PlayerLook.BEARDS[rng.randi() % PlayerLook.BEARDS.size()]),
			"height": rng.randi_range(1, 3),
			"build": str(PlayerLook.BUILDS[rng.randi() % PlayerLook.BUILDS.size()]),
		}
		people.append({"name": Settlements._name(rng), "role": role, "body": body, "look": look,
			"fur": str(furs[rng.randi() % furs.size()])})
	rec["band_gen"] = gen
	rec["name"] = "%s's band" % str((people[0] as Dictionary)["name"])
	rec["start_people"] = people.size()
	rec["people"] = people
	rec["stores"] = []
	rec["brought"] = {}
	rec["goodwill"] = {}
	rec["met"] = {}
	rec["abandoned"] = false
	rec["decayed"] = false
	rec["needs_decay"] = false
	rec["needs_restore"] = true
	rec["empty_winters"] = 0
	rec["good_winters"] = 0
	rec["short_winters"] = 0
	rec["supplied_h"] = 0.0
	rec["bronze_h"] = 0.0
	rec["pending_shelters"] = 0
	rec["extra_shelters"] = []
	rec["mend_season"] = -1
	rec["mends"] = 0
	rec["raids"] = 0
	rec["last_change"] = "resettled"
	rec["change_told"] = false


## True when a player has built, lit a fire, painted, stored goods or tilled
## ground near an abandoned camp, so a new band will not move in on top of them.
static func _player_occupies(a: GameAuthority, s: Dictionary, rec: Dictionary) -> bool:
	var clear_m := float(cfg().get("resettle_clear_m", 16.0))
	var center: Vector3 = s["pos"]
	var sid := str(s["id"])
	if a.entities != null:
		for e in a.entities.within_xz(center, clear_m, PLACED):
			var et := str(e.get("type", ""))
			if et == "fire" and str(e.get("band", "")) == sid and str(e.get("stage", "")) == "out":
				continue   # the camp's own cold hearth
			if str(e.get("smithy", "")) == sid:
				continue   # left by the band's own smith (Smithies)
			if et == "trap" and bool(e.get("generated", false)):
				continue
			return true
	var w := a.world
	if w == null:
		return false
	var camp_blocks := {}
	for lean in all_lean_tos(s, rec):
		for piece in Camps.whole_blocks(lean):
			camp_blocks[piece[0]] = true
		var bed_b := Camps.bed_block(lean)
		camp_blocks[bed_b] = true
		camp_blocks[bed_b + (lean["fwd"] as Vector3i)] = true
	for k in ["smithy", "old_smithy"]:
		if rec.has(k):
			for piece in SmithySites.pieces(rec[k]):
				camp_blocks[piece[0]] = true
	var cx0 := floori(center.x - clear_m) >> 4
	var cx1 := floori(center.x + clear_m) >> 4
	var cz0 := floori(center.z - clear_m) >> 4
	var cz1 := floori(center.z + clear_m) >> 4
	var c2 := Vector2(center.x, center.z)
	for cx in range(cx0, cx1 + 1):
		for cz in range(cz0, cz1 + 1):
			var cc := Vector2i(cx, cz)
			if not w.filled.has(cc):
				continue
			for cy in w.levels(cx, cz):
				var ch := w.chunk_at(Vector3i(cx, cy, cz))
				if ch == null or ch.data.is_empty():
					continue
				for key: int in ch.data:
					if key >= ChunkData.CELL_KEY_BASE:
						continue
					var d: Dictionary = ch.data[key]
					if not (d.has(Shapes.DATA_KEY) or d.has("paint") or d.has("storage") or d.has(Farming.KEY)):
						continue
					var b := Vector3i(cx * VoxelDefs.CHUNK + (key & 15), cy * VoxelDefs.CHUNK + ((key >> 8) & 15), cz * VoxelDefs.CHUNK + ((key >> 4) & 15))
					if camp_blocks.has(b):
						continue
					if Vector2(float(b.x) + 0.5, float(b.z) + 0.5).distance_to(c2) <= clear_m:
						return true
	return false


static func _new_person(world_seed: int, sid: String, sn: int, existing: Array, copper: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, sid, sn, existing.size(), SALT])
	var band := Settlements.cfg("band")
	var specs: Array = cfg().get("specialist_roles", ["potter", "weaver", "smith"])
	var used_specs := {}
	for p in existing:
		var r := str((p as Dictionary).get("role", ""))
		if r in specs:
			used_specs[r] = true
	var role := ""
	if used_specs.is_empty() or existing.size() % 2 == 1:
		var avail: Array = []
		for sr in specs:
			if str(sr) == "smith" and not copper:
				continue
			if not used_specs.has(str(sr)):
				avail.append(str(sr))
		if not avail.is_empty():
			role = str(avail[rng.randi() % avail.size()])
	if role == "":
		var roles: Array = band.get("roles", ["hunter"])
		role = str(roles[rng.randi() % roles.size()])
	var furs: Array = (band.get("wear", {}) as Dictionary).get("furs", ["wolf_hide"])
	var body := "female" if rng.randf() < 0.5 else "male"
	var look := {
		"skin": rng.randi_range(1, PlayerLook.SKIN_TONES.size() - 1),
		"hair": rng.randi() % PlayerLook.HAIR_COLOURS.size(),
		"style": str(PlayerLook.STYLES[rng.randi() % 6]),
		"eyes": rng.randi() % PlayerLook.EYE_COLOURS.size(),
		"beard": "none" if body == "female" else str(PlayerLook.BEARDS[rng.randi() % PlayerLook.BEARDS.size()]),
		"height": rng.randi_range(1, 3),
		"build": str(PlayerLook.BUILDS[rng.randi() % PlayerLook.BUILDS.size()]),
	}
	return {"name": Settlements._name(rng), "role": role, "body": body, "look": look,
		"fur": str(furs[rng.randi() % furs.size()])}


## Goods added each season by specialist roles living in `rec`.
static func specialist_goods(world_seed: int, sid: String, sn: int, rec: Dictionary) -> Array:
	var table: Dictionary = cfg().get("specialist_goods", {})
	if table.is_empty() or is_abandoned(rec):
		return []
	var roles := {}
	for p in rec.get("people", []):
		roles[str((p as Dictionary).get("role", ""))] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, sid, sn, SALT + 2])
	var out: Array = []
	for role in roles:
		if not table.has(role):
			continue
		for g in table[role]:
			var gd: Dictionary = g
			if rng.randf() >= float(gd.get("chance", 1.0)):
				continue
			var cr: Array = gd.get("count", [1, 1])
			var n := rng.randi_range(int(cr[0]), int(cr[1]))
			if n > 0:
				out.append(Quality.make_stack(str(gd["item"]), n))
	return out


## Clear hook for future raids (questions 2270 to 2275; host only). Raids are
## not built yet; calling this reduces people and stores and abandons the camp
## if its population drops below min_people.
static func mark_raided(a: GameAuthority, sid: String, severity := 1) -> Dictionary:
	if a is ReplicaAuthority:
		return {}
	var rec := Settlements.record(a, sid)
	if rec.is_empty() or is_abandoned(rec):
		return {}
	var c := cfg()
	rec["raids"] = int(rec.get("raids", 0)) + 1
	var stores: Array = rec.get("stores", [])
	var keep := stores.size() / 2
	rec["stores"] = stores.slice(0, keep)
	var loss := maxi(1, severity * maxi(1, int(c.get("raid_loss", 1))))
	var people: Array = rec.get("people", [])
	for _i in mini(loss, people.size()):
		_remove_one(people)
	rec["people"] = people
	rec["last_change"] = "raided"
	rec["change_told"] = false
	if people.size() < maxi(1, int(c.get("min_people", 2))):
		_abandon(rec)
	return {"ok": true, "abandoned": is_abandoned(rec), "people": (rec.get("people", []) as Array).size()}


## All lean-tos belonging to a band camp: the two generated ones plus any
## extra shelters stamped after growth (JSON-safe dicts unpacked to Vector3/Vector3i).
static func all_lean_tos(s: Dictionary, rec: Dictionary) -> Array:
	var out: Array = SettlementSites.lean_tos(s)
	for raw in rec.get("extra_shelters", []):
		var d: Dictionary = raw
		var p: Array = d.get("pos", [0, 0, 0])
		var f: Array = d.get("fwd", [1, 0, 0])
		out.append({
			"pos": Vector3(float(p[0]), float(p[1]), float(p[2])),
			"fwd": Vector3i(int(f[0]), int(f[1]), int(f[2])),
			"parts": ["lean_to"],
		})
	return out


## Stamp growth shelters, restore a resettled camp, or decay an abandoned
## camp when a player comes near (host only).
static func apply_camp_changes(a: GameAuthority, s: Dictionary, rec: Dictionary) -> int:
	if a is ReplicaAuthority or a.world == null:
		return 0
	if is_abandoned(rec):
		if bool(rec.get("needs_decay", false)) and not bool(rec.get("decayed", false)):
			var n := _decay_camp(a.world, s, rec)
			rec["decayed"] = true
			rec["needs_decay"] = false
			Settlements.put_out(a, s)
			return n
		return 0
	var stamped := 0
	if bool(rec.get("needs_restore", false)):
		stamped += _restore_camp(a.world, s)
		Settlements.keep_fire(a, s)
		rec["needs_restore"] = false
	var pend := int(rec.get("pending_shelters", 0))
	if pend <= 0:
		return stamped
	for _i in pend:
		var added := _stamp_extra_shelter(a, s, rec)
		if added.is_empty():
			break
		if not rec.has("extra_shelters"):
			rec["extra_shelters"] = []
		(rec["extra_shelters"] as Array).append(added)
		stamped += 1
	rec["pending_shelters"] = maxi(0, pend - stamped)
	return stamped


static func _restore_camp(w: VoxelWorld, s: Dictionary) -> int:
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	var n := 0
	for lean in SettlementSites.lean_tos(s):
		for piece in Camps.whole_blocks(lean):
			var b: Vector3i = piece[0]
			if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
				continue
			if w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR or int(piece[2]) < 0:
				continue
			w.set_block(b.x, b.y, b.z, int(piece[2]))
			var d: Dictionary = kinds.get(str(piece[1]), {})
			if not d.is_empty():
				w.set_block_data(b, Shapes.DATA_KEY, Camps._loot(d), 0.0)
			n += 1
		var bed_b := Camps.bed_block(lean)
		if w.filled.has(Vector2i(bed_b.x >> 4, bed_b.z >> 4)) and w.get_block(bed_b.x, bed_b.y, bed_b.z) == VoxelDefs.AIR:
			var bed := str((kinds.get("bed", {}) as Dictionary).get("item", "leaf_litter"))
			if not Shapes.stamp_generated(w, bed_b, bed, Vector3(lean["fwd"]), []).is_empty():
				n += 1
	return n


## Where a grown camp's extra lean-tos may go, best first, as [the spot it
## faces from, the way from that spot to it]: one on each side of the fire,
## closing the ring with the two that were there, then behind those, facing the
## open ground, then further out all round, facing in.
static func shelter_spots(s: Dictionary) -> Array[Array]:
	var g: Vector3 = s["pos"]
	var f: Vector3i = s["fwd"]
	var right := Vector3i(-f.z, 0, f.x)
	var ahead := Vector3(f) * 6.0
	var out: Array[Array] = [[g, right], [g, -right], [g + ahead, right], [g - ahead, -right], [g + ahead, -right], [g - ahead, right]]
	for far in range(3, 9):
		for aside: float in [0.0, 4.0, -4.0, 8.0, -8.0]:
			for d: Vector3i in [right, -right, f, -f]:
				out.append([g + Vector3(d) * float(far) + Vector3(-d.z, 0, d.x) * aside, d])
	return out


## The ground a lean-to put up at `spot` stands on, or -INF where that isn't
## made yet, lies over a block higher or lower than the fire, or isn't bare,
## dry and level natural ground with nothing on it.
static func _level_ground(a: GameAuthority, spot: Vector3, fwd: Vector3i) -> float:
	var w := a.world
	var y := -INF
	for b in Camps.lean_to_footprint({"pos": spot, "fwd": fwd}):
		if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or w.water_surface(b.x, b.z) >= 0:
			return -INF
		var gy := w.ground_height_at(b.x + 0.5, b.z + 0.5, spot.y + 3.0)
		if absf(gy - spot.y) > 1.01 or (y != -INF and absf(gy - y) > 0.01):
			return -INF
		if not w.ground_block(b.x, ceili(gy) - 1, b.z) in [VoxelDefs.GRASS, VoxelDefs.DIRT] or w.get_block(b.x, floori(gy + 0.5), b.z) != VoxelDefs.AIR:
			return -INF
		y = gy
	var mid := spot + Vector3(fwd) * float(Camps.LEAN_FRONT + 1)
	return -INF if not a.entities.within_xz(mid, 2.5, PLACED + (["tree"] as Array[String])).is_empty() else y


static func _stamp_extra_shelter(a: GameAuthority, s: Dictionary, rec: Dictionary) -> Dictionary:
	var w := a.world
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	for pair in shelter_spots(s):
		var base_p: Vector3 = pair[0]
		var fwd: Vector3i = pair[1]
		var mid := base_p + Vector3(fwd) * float(Camps.LEAN_FRONT + 1)
		var gy := -INF if SmithySites.near(rec, mid) else _level_ground(a, base_p, fwd)
		if gy == -INF:
			continue
		var pos := Vector3(base_p.x, gy, base_p.z)
		var lean := {"pos": pos, "fwd": fwd, "parts": ["lean_to"]}
		var placed := 0
		for piece in Camps.whole_blocks(lean):
			var b: Vector3i = piece[0]
			if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
				continue
			if w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR or int(piece[2]) < 0:
				continue
			w.set_block(b.x, b.y, b.z, int(piece[2]))
			var d: Dictionary = kinds.get(str(piece[1]), {})
			if not d.is_empty():
				w.set_block_data(b, Shapes.DATA_KEY, Camps._loot(d), 0.0)
			placed += 1
		var bed_b := Camps.bed_block(lean)
		if w.filled.has(Vector2i(bed_b.x >> 4, bed_b.z >> 4)) and w.get_block(bed_b.x, bed_b.y, bed_b.z) == VoxelDefs.AIR:
			var bed := str((kinds.get("bed", {}) as Dictionary).get("item", "leaf_litter"))
			Shapes.stamp_generated(w, bed_b, bed, Vector3(fwd), [])
		if placed > 0:
			return {"pos": [pos.x, pos.y, pos.z], "fwd": [fwd.x, fwd.y, fwd.z]}
	return {}


static func _decay_camp(w: VoxelWorld, s: Dictionary, rec: Dictionary) -> int:
	var cleared := 0
	for lean in all_lean_tos(s, rec):
		for piece in Camps.whole_blocks(lean):
			var kind := str(piece[1])
			if kind != "roof" and kind != "wall":
				continue
			var b: Vector3i = piece[0]
			if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
				continue
			if w.get_block(b.x, b.y, b.z) == int(piece[2]):
				w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
				cleared += 1
		var bed_b := Camps.bed_block(lean)
		for bp in [bed_b, bed_b + (lean["fwd"] as Vector3i)]:
			if w.filled.has(Vector2i(bp.x >> 4, bp.z >> 4)) and w.in_bounds_block(bp.x, bp.y, bp.z) and w.get_block(bp.x, bp.y, bp.z) != VoxelDefs.AIR:
				w.set_block(bp.x, bp.y, bp.z, VoxelDefs.AIR)
				cleared += 1
	return cleared


## One-time message to a visiting player describing the latest change.
static func announce_change(a: GameAuthority, rec: Dictionary, pid: int) -> void:
	if bool(rec.get("change_told", true)):
		return
	var ch := str(rec.get("last_change", ""))
	if ch == "":
		return
	rec["change_told"] = true
	var nm := str(rec.get("name", "The band"))
	match ch:
		"grew":
			a.feedback.emit(pid, "%s has grown since your last visit: more people share the fire now." % nm)
		"village":
			a.feedback.emit(pid, str(BronzeTrade.cfg().get("village", "%s has grown into a village.")) % nm)
		"shrank":
			a.feedback.emit(pid, "%s looks thinner than before: hard times have driven some away." % nm)
		"raided":
			a.feedback.emit(pid, "%s bears the marks of a raid." % nm)
		"abandoned":
			a.feedback.emit(pid, "Cold ashes and bare posts: %s has moved on." % nm)
		"resettled":
			a.feedback.emit(pid, "Smoke rises here again: %s has settled in the old camp." % nm)
