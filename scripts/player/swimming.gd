class_name Swimming
extends RefCounted
## Moving water and swimming (asked for by Block, first draft). Like walking,
## this only moves the player: it never changes the world, so it needs no
## authority request. The current comes from the generator's flow field
## (`VoxelWorld.flow_at`): the river and streams run downhill, ponds are
## still. Numbers: data/survival.json "water".


static func cfg() -> Dictionary:
	return GameData.survival_cfg("water")


## Height of the water surface over the feet, or -INF when the feet are dry.
static func surface_at(world: VoxelWorld, pos: Vector3) -> float:
	var x := floori(pos.x * 2.0)
	var z := floori(pos.z * 2.0)
	var y := floori((pos.y + 0.05) * 2.0)
	# The sea's waves lift and drop its surface (SeaWaves; 0 anywhere else).
	var wave := SeaWaves.height(world, pos.x, pos.z)
	if world.get_micro(x, y, z) != VoxelDefs.WATER:
		# Above the sea's blocks, but perhaps inside a crest passing over them.
		if wave <= 0.0:
			return -INF
		y = floori((pos.y + 0.05 - wave) * 2.0)
		if world.get_micro(x, y, z) != VoxelDefs.WATER:
			return -INF
	var top := y
	while top - y < 64 and world.get_micro(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	# The sea's surface stands below its blocks' top when the tide is out.
	var s := (top + 1) * 0.5 + Sea.surface_shift(world, pos.x, pos.z) + wave
	return s if s > pos.y + 0.05 else -INF


## The current (m/s, x and z) in the column at `pos`; zero on dry ground.
static func current_at(world: VoxelWorld, pos: Vector3) -> Vector2:
	var bx := floori(pos.x)
	var bz := floori(pos.z)
	if not world.has_column_data():
		return Vector2.ZERO
	return world.flow_at(bx, bz)


## Swim rather than walk: feet in water, and the chest under the surface or
## nothing underfoot.
static func is_swimming(surface: float, pos: Vector3, on_floor: bool) -> bool:
	if surface == -INF:
		return false
	return surface - pos.y > float(cfg()["chest_m"]) or not on_floor


## How far the current carries someone wading this frame (a share of it).
static func wading_drift(world: VoxelWorld, pos: Vector3, delta: float) -> Vector3:
	if surface_at(world, pos) == -INF:
		return Vector3.ZERO
	var cur := current_at(world, pos) * float(cfg()["wading_push"])
	return Vector3(cur.x, 0.0, cur.y) * delta


## How far under the surface the waves' lift reaches (metres past a floating
## swimmer's own depth, where it is whole; it fades to none at this).
const WAVE_DEPTH_M := 4.0


## Pull out at a bank: Space while pushing against it, with the chest at or
## above the surface (floating or wading). Returns the upward speed that
## lifts the feet climb_out_m above the surface, or 0 when there's no bank.
## can_climb false: arms too numb with cold to pull out (ColdWater.can_climb).
static func climb_velocity(mover: VoxelMover, world: VoxelWorld, pos: Vector3, wish: Vector3, can_climb := true) -> float:
	var c := cfg()
	var surface := surface_at(world, pos)
	if not can_climb or surface == -INF or wish.length() < 0.1:
		return 0.0
	if surface - (pos.y + float(c["chest_m"])) > float(c["climb_from_m"]):
		return 0.0
	if not mover.collides(pos + wish.normalized() * 0.35 + Vector3(0, 0.05, 0)):
		return 0.0
	var rise := surface + float(c["climb_out_m"]) - pos.y
	return sqrt(2.0 * Player.GRAVITY * maxf(rise, 0.0))


## Ignore the low swell on a calm day. The shore fade is in roughness.
static func rough_share(world: VoxelWorld, pos: Vector3) -> float:
	var start := float(cfg()["rough_from_m"])
	var height := SeaWaves.roughness(world, pos.x, pos.z)
	return clampf((height - start) / (float(SeaWaves.cfg()["storm_m"]) - start), 0.0, 1.0)


## One movement step while swimming. `wish` is the horizontal input (length
## up to 1); `up` is Space, `down` is Ctrl. Returns {pos, vel, on_floor, climbed}.
static func step(mover: VoxelMover, world: VoxelWorld, pos: Vector3, vel: Vector3, on_floor: bool,
		wish: Vector3, up: bool, down: bool, speed_factor: float, delta: float, can_climb := true, drift := Vector2.ZERO) -> Dictionary:
	var c := cfg()
	var surface := surface_at(world, pos)
	var swim_up := float(c["swim_up_mps"])
	var k := clampf(4.0 * delta, 0.0, 1.0)
	var tv := wish * float(c["swim_mps"]) * speed_factor
	vel.x = lerpf(vel.x, tv.x, k)
	vel.z = lerpf(vel.z, tv.z, k)
	var climbed := false
	if vel.y > swim_up + 0.1:
		# Already pulling out at a bank: let the lift play out.
		vel.y -= Player.GRAVITY * delta
	else:
		var chest_depth := surface - (pos.y + float(c["chest_m"]))
		var vy := clampf(chest_depth * 3.0, -1.5, float(c["float_mps"]))
		if up:
			vy = swim_up
		elif down:
			vy = -swim_up
		vel.y = lerpf(vel.y, vy, clampf(5.0 * delta, 0.0, 1.0))
		if up:
			var cv := climb_velocity(mover, world, pos, wish, can_climb)
			if cv > 0.0:
				vel.y = cv
				climbed = true
	var cur := current_at(world, pos) + drift
	# The sea's waves carry a swimmer up and down with the water, less the
	# deeper they are (SeaWaves; Kyle, 2026-12-26: a storm sea rises faster
	# than anyone swims, so without it every crest went over their head).
	var lift := SeaWaves.rise_mps(world, pos.x, pos.z)
	if lift != 0.0:
		lift *= clampf(1.0 - (surface - pos.y - 2.0) / WAVE_DEPTH_M, 0.0, 1.0)
	var r := mover.move(pos, (vel + Vector3(cur.x, lift, cur.y)) * delta, on_floor)
	var on := bool(r["on_floor"])
	if on and vel.y < 0.0:
		vel.y = 0.0
	if r["hit_ceiling"] and vel.y > 0.0:
		vel.y = 0.0
	return {"pos": r["pos"], "vel": vel, "on_floor": on, "climbed": climbed}
