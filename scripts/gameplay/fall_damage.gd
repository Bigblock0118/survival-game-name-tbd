class_name FallDamage
extends RefCounted
## Falls and sprains (Block put them first among the Stone Age suggestions,
## questions 330 and 2400; built 2026-12-23, questions 3290 to 3299).
##
## A fall is measured from the highest point of the time in the air to where
## you land: on the ground, or into water. Its height, made worse by what you
## carry and softened by water or soft surfaces, gives the health lost
## (`harm_m`, a table of [height, health] read between its rows) and, from
## `sprain_from_m`, maybe a sprained ankle (`sprain_chance`, likelier the
## higher the fall; question 4050) whose limp lasts longer the higher the
## fall (`sprain_h`; Block, question 3290: sprains, worse for higher falls,
## no broken bones yet). The limp slows you and stops sprinting, less as it
## heals; nothing but time heals it (Block, question 3291: willow bark does
## nothing for it). Health lost in the fall comes back as any other harm
## does, and the dressings and salves speed that.
##
## Who sees the fall: the moving player (`Player`), which knows when it is on
## the ground, in water, on a ladder or flying, tracks the fall with `track`
## and reports a landing with `GameAuthority.request_land`; the authority (the
## host in co-op) works out the harm here, from its own idea of the landing and
## the load, and applies it. Numbers in data/survival.json "falls".
##
## State: the vitals key "sprain_h" (game hours of limp left), stepped in game
## time from Survival.step. An optional key, so saves didn't change version.

const SPRAIN := "sprain_h"
const SALT := 3291


static func cfg() -> Dictionary:
	return Survival.cfg("falls")


## Drops shorter than this aren't reported at all (a jump, a step down).
static func report_min_m() -> float:
	return float(cfg()["report_min_m"])


## Read a table of [x, y] rows (x rising) at `x`: 0 below the first row, in
## a line between rows, and past the last row on along the last two rows' slope.
static func table_at(rows: Array, x: float) -> float:
	if rows.is_empty() or x <= float(rows[0][0]):
		return 0.0 if rows.is_empty() else float(rows[0][1])
	for i in range(1, rows.size()):
		var x1 := float(rows[i][0])
		if x <= x1:
			var x0 := float(rows[i - 1][0])
			return lerpf(float(rows[i - 1][1]), float(rows[i][1]), (x - x0) / maxf(x1 - x0, 0.001))
	var n := rows.size()
	if n < 2:
		return float(rows[n - 1][1])
	var slope := (float(rows[n - 1][1]) - float(rows[n - 2][1])) / maxf(float(rows[n - 1][0]) - float(rows[n - 2][0]), 0.001)
	return float(rows[n - 1][1]) + slope * (x - float(rows[n - 1][0]))


## How high the fall counts as: a load adds to it (`load_per_kg` for each
## kilogram over `load_free_kg`), and water under you takes some away
## (`water_m_per_m` of fall for each metre of water, at most `water_max_m`).
## A soft landing may take some off instead; cushions do not stack.
static func effective_m(drop_m: float, carried_kg: float, water_m: float, soft_m := 0.0) -> float:
	var c := cfg()
	var h := maxf(drop_m, 0.0) * (1.0 + float(c["load_per_kg"]) * maxf(carried_kg - float(c["load_free_kg"]), 0.0))
	var cushion := minf(maxf(water_m, 0.0) * float(c["water_m_per_m"]), float(c["water_max_m"]))
	return maxf(h - maxf(cushion, soft_m), 0.0)


## Health lost to a fall that counts as `eff_m` high.
static func harm_for(eff_m: float) -> float:
	return maxf(table_at(cfg()["harm_m"], eff_m), 0.0)


## Game hours of limp from a fall that counts as `eff_m` high, if it
## sprains the ankle (0: too low to sprain).
static func sprain_for(eff_m: float) -> float:
	if eff_m < float(cfg()["sprain_from_m"]):
		return 0.0
	return minf(maxf(table_at(cfg()["sprain_h"], eff_m), 0.0), float(cfg()["sprain_max_h"]))


## The chance (0 to 1) that a fall counting `eff_m` high sprains the ankle:
## none below `sprain_from_m`, then `sprain_chance` read by the height, so a
## fall just high enough to sprain often doesn't, and a high one always does
## (question 4050).
static func sprain_chance(eff_m: float) -> float:
	if eff_m < float(cfg()["sprain_from_m"]):
		return 0.0
	return clampf(table_at(cfg()["sprain_chance"], eff_m), 0.0, 1.0)


## The roll a landing's sprain is decided by (0 to 1): from the player, the
## place and the game minute, so the host and a replay agree.
static func sprain_roll(pid: int, at: Vector3, hours: float) -> float:
	return WorldGenerator.hash3(pid * 131 + floori(at.x * 2.0), floori(at.z * 2.0), floori(hours * 60.0), SALT)


## How deep the water is that someone landing at `pos` comes down into
## (metres, 0 on dry ground): the column of water at the feet, from its top
## down to its bed.
static func water_below(world: VoxelWorld, pos: Vector3) -> float:
	var x := floori(pos.x * 2.0)
	var z := floori(pos.z * 2.0)
	var y := floori((pos.y + 0.05) * 2.0)
	if world.get_micro(x, y, z) != VoxelDefs.WATER:
		y -= 1   # landing on the surface itself
		if world.get_micro(x, y, z) != VoxelDefs.WATER:
			return 0.0
	var top := y
	while top - y < 16 and world.get_micro(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	var bed := y
	while y - bed < 32 and world.get_micro(x, bed - 1, z) == VoxelDefs.WATER:
		bed -= 1
	return (top - bed + 1) * 0.5


## Q3292: only actual collision surfaces at the feet count, not nearby
## items, bedding above/below the player, or the air beside a sloped roof.
## Match the mover's foot width and allow for its small landing tolerance.
static func soft_piece_at(world: VoxelWorld, pos: Vector3) -> String:
	var foot := AABB(pos - Vector3(0.3, 0.06, 0.3), Vector3(0.6, 0.08, 0.6))
	for x in range(floori(foot.position.x), floori(foot.end.x) + 1):
		for z in range(floori(foot.position.z), floori(foot.end.z) + 1):
			# Pieces on half steps may extend below their own block.
			for y in range(floori(pos.y - 0.06), floori(pos.y + 0.5) + 1):
				var state := world.get_block(x, y, z)
				var kind := ""
				if Shapes.is_bedding(state):
					kind = "bedding"
				elif Roofs.is_roof_state(state):
					var item := VoxelDefs.drops(state)
					if item == "boughs" or item == "thatch_bundle":
						kind = "boughs" if item == "boughs" else "thatch"
				if kind.is_empty():
					continue
				for box in world.piece_boxes(x, y, z, state):
					var top := box.end.y + float(y)
					if top < pos.y - 0.06 or top > pos.y + 0.02:
						continue
					if AABB(box.position + Vector3(x, y, z), box.size).intersects(foot):
						return kind
	return ""


## Snow already accounts for climate, elevation, water and overhead cover.
## Take the better cushion, never add snow to bedding or stack with water.
static func soft_landing(world: VoxelWorld, pos: Vector3, hours: float) -> Dictionary:
	var c := cfg()
	var snow := minf(Snow.lying_cm(world, pos, hours) * float(c["snow_m_per_cm"]), float(c["snow_max_m"]))
	var piece := soft_piece_at(world, pos)
	var pad := float(c["soft_piece_m"]) if not piece.is_empty() else 0.0
	if snow > pad:
		return {"kind": "snow", "m": snow}
	return {"kind": piece, "m": pad}


## How far above the ground under them someone standing `half_w` wide at
## `pos` is (metres): down to the highest thing under their feet that would
## stop them (a cell, a piece, ice), looked for no further than `max_m`: INF
## when nothing is that close, so a long fall is never cut short. Rows are taken whole, so a piece
## lower than its row's top reads a little nearer, never further.
static func ground_gap(world: VoxelWorld, pos: Vector3, half_w: float, max_m: float) -> float:
	var x0 := floori((pos.x - half_w) * 2.0)
	var x1 := floori((pos.x + half_w) * 2.0 - 0.0001)
	var z0 := floori((pos.z - half_w) * 2.0)
	var z1 := floori((pos.z + half_w) * 2.0 - 0.0001)
	var lo := floori((pos.y - max_m) * 2.0)
	for my in range(floori(pos.y * 2.0), lo - 1, -1):
		var y0 := my * 0.5
		var h := minf(0.5, pos.y - y0)
		if h <= 0.0:
			continue
		var box := AABB(Vector3(pos.x - half_w, y0, pos.z - half_w), Vector3(half_w * 2.0, h, half_w * 2.0))
		for mz in range(z0, z1 + 1):
			for mx in range(x0, x1 + 1):
				if world.cell_blocks_box(mx, my, mz, box):
					return maxf(pos.y - minf(y0 + 0.5, pos.y), 0.0)
	return INF


## How far down `ground_gap` looks while the player is in the air (metres).
static func gap_look_m() -> float:
	return float(cfg()["gap_look_m"])


## The moving player's side: follow one fall. `st` keeps the highest point
## of the time in the air ("top"; none while on the ground), the most they
## were above the ground under them meanwhile ("gap") and the last place seen
## ("last"). Call every physics frame with where the player is, whether they
## are in the air (not on the ground, not in water), whether they can't fall
## now (flying, on a ladder) and, in the air, how far the ground under them
## is (`ground_gap`). Returns the drop when a fall ends this frame (on the
## ground or in water), else -1: the height lost since the top, but never
## more than they were above the ground under them, so running or jumping
## down a slope counts the hop over the ground, not the whole hillside
## passed over (Block, 2026-12-24: "spraining ankles and fall damage occurs
## too often"). A jump of the position far beyond the speed (a respawn, a
## load, back to spawn) forgets the fall.
static func track(st: Dictionary, pos: Vector3, airborne: bool, held: bool, speed_mps: float, delta: float, gap := INF) -> float:
	var last: Variant = st.get("last")
	st["last"] = pos
	if held or (last != null and (pos - (last as Vector3)).length() > 3.0 + speed_mps * delta * 2.0):
		st.erase("top")
		st.erase("gap")
		return -1.0
	if airborne:
		st["top"] = maxf(float(st.get("top", pos.y)), pos.y)
		st["gap"] = maxf(float(st.get("gap", 0.0)), gap)
		return -1.0
	if not st.has("top"):
		return -1.0
	var drop := minf(float(st["top"]) - pos.y, float(st.get("gap", INF)))
	st.erase("top")
	st.erase("gap")
	return maxf(drop, 0.0)


## How far the view dips on landing from a drop of `drop_m` (metres).
static func dip_m(drop_m: float) -> float:
	var c := cfg()
	return clampf((drop_m - report_min_m() * 0.5) * float(c["dip_per_m"]), 0.0, float(c["dip_max_m"]))


## The authority's side: player `pid` landed at `at` after dropping `drop_m`.
## Works out the harm and the sprain and applies them; a fall that takes the
## last of your health kills you at once ("fall").
static func land(a: GameAuthority, pid: int, drop_m: float, at: Vector3) -> Dictionary:
	if not a.players.has(pid) or OneLife.is_out(a, pid) or not is_finite(drop_m) or a.survival_frozen:
		return {"ok": false}
	var p: Dictionary = a.players[pid]
	var pos: Vector3 = p["pos"]
	if at.is_finite() and at.distance_to(pos) < 4.0:
		pos = at   # the mover's own landing place, a moment ahead of the last position heard
	var drop := clampf(drop_m, 0.0, float(cfg()["max_drop_m"]))
	var water := water_below(a.world, pos)
	var load_kg := a.carry_kg(pid)
	var soft := {"kind": "", "m": 0.0}
	if water <= 0.0 and harm_for(effective_m(drop, load_kg, 0.0)) > 0.0:
		soft = soft_landing(a.world, pos, a.clock.hours)
	var cushion := float(soft["m"])
	var eff := effective_m(drop, load_kg, water, cushion)
	var harm := harm_for(eff)
	var sprain := sprain_for(eff)
	if sprain > 0.0 and sprain_roll(pid, pos, a.clock.hours) >= sprain_chance(eff):
		sprain = 0.0   # landed well this time
	var out := {"ok": true, "action": "land", "drop": drop, "effective": eff, "harm": harm, "sprain_h": sprain, "water": water, "soft_m": cushion, "soft_surface": soft["kind"]}
	if harm <= 0.0 and sprain <= 0.0:
		if water > 0.0 and harm_for(effective_m(drop, a.carry_kg(pid), 0.0)) > 0.0:
			a.feedback.emit(pid, "The water broke your fall.")
		elif cushion > 0.0:
			a.feedback.emit(pid, "The %s softened your fall." % soft["kind"])
		return out
	var v: Dictionary = p["vitals"]
	Survival.hurt(v, harm)
	var lines := PackedStringArray()
	lines.append("Hurt by a fall of %s (health %d)." % [Units.length(drop, 1), roundi(Survival.health(v))])
	if water > 0.0:
		lines.append("The water took some of it.")
	elif cushion > 0.0:
		lines.append("The %s softened your fall." % soft["kind"])
	if sprain > 0.0:
		var had := sprain_left(v)
		v[SPRAIN] = maxf(had, sprain)
		lines.append("You've sprained your ankle: you'll limp, and can't sprint, for about %d game hours." % ceili(sprain_left(v)) if had <= 0.0
			else "Your sprained ankle is worse: about %d game hours more of limping." % ceili(sprain_left(v)))
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, "fall")
		out["died"] = true
		return out
	a.feedback.emit(pid, " ".join(lines))
	return out


## Game hours of limp left (0: not sprained).
static func sprain_left(v: Dictionary) -> float:
	return float(v.get(SPRAIN, 0.0))


static func sprained(v: Dictionary) -> bool:
	return sprain_left(v) > 0.0


## The limp's stage, for Survival's list of effects ({} when not sprained):
## slower the more hours are left, and no sprinting.
static func effect(v: Dictionary) -> Dictionary:
	var h := sprain_left(v)
	if h <= 0.0:
		return {}
	var c := cfg()
	var s := clampf((h - float(c["limp_mild_h"])) / maxf(float(c["limp_bad_h"]) - float(c["limp_mild_h"]), 0.001), 0.0, 1.0)
	return {"name": "Sprained ankle", "speed": lerpf(float(c["limp_mild_speed"]), float(c["limp_bad_speed"]), s), "sprint": false}


## Called from Survival.step: the sprain heals with game time. Returns
## events like the other survival steps.
static func step(v: Dictionary, dt: float) -> Array:
	var h := sprain_left(v)
	if h <= 0.0:
		return []
	h -= dt
	if h > 0.0:
		v[SPRAIN] = h
		return []
	v.erase(SPRAIN)
	return [{"kind": "healed", "text": "Your ankle has healed: you can walk and run normally again."}]


## Checks for data/survival.json "falls" (GameData's validation).
static func validate(c: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for k in ["report_min_m", "load_free_kg", "load_per_kg", "water_m_per_m", "water_max_m", "sprain_from_m", "sprain_max_h",
			"snow_m_per_cm", "snow_max_m", "soft_piece_m", "limp_mild_h", "limp_bad_h", "limp_mild_speed", "limp_bad_speed", "dip_per_m", "dip_max_m", "max_drop_m", "gap_look_m"]:
		if not c.has(k):
			errors.append("survival.json falls: missing %s" % k)
	for k in ["snow_m_per_cm", "snow_max_m", "soft_piece_m"]:
		if c.has(k) and (not is_finite(float(c[k])) or float(c[k]) < 0.0):
			errors.append("survival.json falls: %s must be finite and non-negative" % k)
	for k in ["harm_m", "sprain_h", "sprain_chance"]:
		var rows: Array = c.get(k, [])
		if rows.size() < 2:
			errors.append("survival.json falls: %s needs at least two [height, value] rows" % k)
			continue
		for i in rows.size():
			if (rows[i] as Array).size() != 2 or (i > 0 and float(rows[i][0]) <= float(rows[i - 1][0])):
				errors.append("survival.json falls: %s rows must be [height, value] with heights rising" % k)
				break
	if errors.is_empty() and float(c["limp_bad_h"]) <= float(c["limp_mild_h"]):
		errors.append("survival.json falls: limp_bad_h must be above limp_mild_h")
	return errors
