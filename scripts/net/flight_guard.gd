class_name FlightGuard
extends RefCounted
## The host's check that a joined player isn't flying while the world's cheats
## are off (Block, 2026-12-28; Cheats). A client says where it stands, so an
## altered or out-of-step one could still move as it likes: the host puts back
## a player who rises well above, or hangs above, anything that could hold them.
## One state per player, kept by NetSession.

const SUPPORT_M := 1.5     # solid this far under the feet still holds you up (a jump, a step, a ledge)
const RISE_M := 2.6        # higher than a jump and a knock reach above the last support
const HOVER_S := 2.0       # longer in the air without dropping than any jump
const SINK_MPS := 1.5      # dropping slower than this counts as hanging
const STEP_S := 0.25       # most time one report counts for (a late one isn't a long hover)
const FEET_HALF := 0.35


## Take one report of where a player is. `held_up`: something there can hold
## them. Returns null when it is fine, else where to put them back.
static func check(st: Dictionary, pos: Vector3, now_ms: int, held_up: bool) -> Variant:
	if held_up or not st.has("anchor"):
		st["anchor"] = pos
		st["y"] = pos.y
		st["ms"] = now_ms
		st["hover"] = 0.0
		return null
	var dt := clampf((now_ms - int(st["ms"])) / 1000.0, 0.0, STEP_S)
	if float(st["y"]) - pos.y < SINK_MPS * dt:
		st["hover"] = float(st["hover"]) + dt
	st["y"] = pos.y
	st["ms"] = now_ms
	var anchor: Vector3 = st["anchor"]
	if pos.y <= anchor.y + RISE_M and float(st["hover"]) <= HOVER_S:
		return null
	st["y"] = anchor.y
	st["hover"] = 0.0
	return anchor


## Can anything at `pos` hold player `pid` up: ground, a placed thing, water,
## a ladder, a canoe or a treadwheel. Land the host hasn't made counts, since
## it can't tell what is there.
static func held_up(a: GameAuthority, world: VoxelWorld, entities: EntityManager, pid: int, pos: Vector3) -> bool:
	for dx: float in [-FEET_HALF, FEET_HALF]:
		for dz: float in [-FEET_HALF, FEET_HALF]:
			var col := Vector2i(floori((pos.x + dx) / VoxelDefs.CHUNK), floori((pos.z + dz) / VoxelDefs.CHUNK))
			if not world.filled.has(col):
				return true
	if FallDamage.ground_gap(world, pos, FEET_HALF, SUPPORT_M) != INF:
		return true
	var x := floori(pos.x * 2.0)
	var z := floori(pos.z * 2.0)
	for i in range(0, int(SUPPORT_M * 2.0) + 1):
		if world.get_micro(x, floori(pos.y * 2.0) - i, z) == VoxelDefs.WATER:
			return true
	if Swimming.surface_at(world, pos) != -INF:
		return true
	var under := AABB(pos - Vector3(FEET_HALF, SUPPORT_M, FEET_HALF), Vector3(FEET_HALF * 2.0, SUPPORT_M + 0.1, FEET_HALF * 2.0))
	for box: AABB in entities.colliders_near(pos):
		if under.intersects(box):
			return true
	return not RopeLadders.at(entities, pos).is_empty() or not Canoes.riding(a, pid).is_empty() \
		or not Treadwheels.riding(a, pid).is_empty()
