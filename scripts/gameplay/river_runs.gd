class_name RiverRuns
extends RefCounted
## Running a river by boat (Kyle, 2026-12-28: "River travel: the current
## carries your raft or canoe downstream, all the way to the sea"; Block,
## question 3564 (b): a canoe can tip in fast river water, throwing you and
## the load in). Canoes.step does the moving with the helpers here; the host
## watches each paddled boat's water level drop (`follow`): a drop of RAPID_M
## is rapids, which roll a boat lying across them, and one of FALL_M is a
## waterfall, which throws everyone and the load out of any boat. It reads
## only the current (VoxelWorld.flow_at), the water's surface and the
## generated waterfalls (VoxelWorld.fall_feet), so it works on any river.
## Numbers per boat: `rapid_side`, `swing_dps`, `carry_s` in its boat block.

const RAPID_M := 0.75        # a step down in the river's surface this big is rapids
const FALL_M := 2.5          # and this big a waterfall (Basins.FALL_MIN is 3)
const CLIMB_M := 1.5         # no boat is paddled up a step higher than this
const LOOK_DOWN := 16        # cells looked down for the water under a waterfall (8 m; Basins.FALL_MAX is 6)
const HEAR_M := 45.0         # a waterfall this close down the river is heard
const HEAR_SIDE_M := 25.0    # and this far to the side of the way its water runs (bends)
const RAPID_LOOK_M := 10.0   # rapids this close downstream are seen
const CHECK_H := 0.005       # game hours between looks ahead (about half a second)
const FALL_WARN_H := 0.25    # game hours between warnings of a waterfall (about 30 s)
const WASH_WET := 12.0       # wetness rapids splash on everyone aboard a boat they don't roll

## Kept on a boat while someone steers it; dropped when nobody does.
const KEYS: Array[String] = ["river_y", "river_look", "fall_warned", "rapid_warned"]


static func forget(e: Dictionary) -> void:
	for k: String in KEYS:
		e.erase(k)


## A current slower than this, m/s, is a lake's drift toward its outlet: a boat
## glides down to it instead of stopping short, and it doesn't swing the bow.
const SLOW := 0.2


## The current's push on a boat this frame: a river's current as it is, else
## the last push dying away over `carry_s` seconds to the slow current of a
## lake, or to none in still water.
static func push(cur: Vector2, carry: Vector2, carry_s: float, delta: float) -> Vector2:
	if cur.length() >= SLOW or carry_s <= 0.0:
		return cur
	carry = cur + (carry - cur) * exp(-delta / carry_s)
	return carry if (carry - cur).length() > 0.05 else cur


## The heading after the current has swung the bow toward downstream.
static func swing(heading: float, cur: Vector2, dps: float, delta: float) -> float:
	var off := angle_difference(heading, atan2(cur.x, cur.y))
	return wrapf(heading + clampf(off, -deg_to_rad(dps) * delta, deg_to_rad(dps) * delta), -PI, PI)


## True when the water at the bow or under the boat stands more than CLIMB_M
## over the boat's own: the foot of a waterfall.
static func too_high(world: VoxelWorld, lead: Vector3, mid: Vector3, hull_y: float) -> bool:
	return Canoes.surface(world, lead.x, lead.z, hull_y) > hull_y + CLIMB_M \
		or Canoes.surface(world, mid.x, mid.z, hull_y) > hull_y + CLIMB_M


## A boat's height on its way down to `to` from `from` over a step in the
## river, faster the further it has to go; at once going up or on level water.
static func ease_down(from: float, to: float, delta: float) -> float:
	var gap := from - to
	if gap <= 0.05:
		return to
	return maxf(to, from - (2.5 + 2.0 * gap) * delta)


## How far across the current boat `e` lies: 0 along it, 1 square across.
static func side(e: Dictionary, cur: Vector2) -> float:
	return absf(sin(angle_difference(float(e.get("yaw", 0.0)), atan2(cur.x, cur.y))))


## True when rapids would roll boat `e` as it lies in the current `cur`.
static func rolls(e: Dictionary, cur: Vector2) -> bool:
	var most := float(Canoes.cfg(e).get("rapid_side", 0.0))
	return most > 0.0 and cur != Vector2.ZERO and side(e, cur) > most


## Metres down the river to the next waterfall within HEAR_M of `p`, or -1.
static func fall_ahead(world: VoxelWorld, p: Vector3) -> float:
	var best := -1.0
	for f: Dictionary in world.fall_feet:
		var foot: Vector3 = f["pos"]
		if absf(foot.x - p.x) > HEAR_M or absf(foot.z - p.z) > HEAR_M or p.y < foot.y + float(f["drop"]) * 0.5:
			continue
		var d: Vector2 = f["dir"]
		var to := Vector2(foot.x - p.x, foot.z - p.z)
		var along := to.dot(d)
		if along <= 0.0 or absf(to.dot(Vector2(-d.y, d.x))) > HEAR_SIDE_M or to.length() > HEAR_M:
			continue
		if best < 0.0 or to.length() < best:
			best = to.length()
	return best


## How far (metres) the river's surface steps down in the next RAPID_LOOK_M.
static func step_ahead(world: VoxelWorld, p: Vector3, level: float) -> float:
	var q := Vector2(p.x, p.z)
	for i in int(RAPID_LOOK_M / 2.0):
		var cur := Swimming.current_at(world, Vector3(q.x, level, q.y))
		if cur == Vector2.ZERO:
			return 0.0
		q += cur.normalized() * 2.0
		var s := Canoes.surface(world, q.x, q.y, level, false, LOOK_DOWN)
		if s != -INF and level - s >= RAPID_M:
			return level - s
	return 0.0


## The steered boat `e` moved (Canoes.follow, on the host; a co-op client's
## mirror waits to be told). True when the river threw everyone out of it.
static func follow(a: GameAuthority, e: Dictionary) -> bool:
	if a is ReplicaAuthority:
		return false
	var p: Vector3 = e["pos"]
	var cur := Swimming.current_at(a.world, p)
	if cur == Vector2.ZERO:
		e.erase("river_y")
		return false
	var level := Canoes.surface(a.world, p.x, p.z, p.y + 0.3, false, LOOK_DOWN)
	if level == -INF:
		return false
	var drop := float(e.get("river_y", level)) - level
	e["river_y"] = level
	if drop >= FALL_M:
		_throw(a, e, "The %s goes over the waterfall and throws you out" % Canoes.noun(e))
		return true
	if drop >= RAPID_M:
		if rolls(e, cur):
			_throw(a, e, "The rapids catch the %s from the side and roll it over, throwing you out" % Canoes.noun(e))
			return true
		for pid: int in Canoes.aboard(e):
			if a.players.has(pid):
				var v: Dictionary = a.players[pid]["vitals"]
				v["wet"] = minf(100.0, float(v["wet"]) + WASH_WET)
	_look_ahead(a, e, p, cur, level)
	return false


## Warn everyone aboard of a waterfall down the river, and of rapids that
## would roll the boat as it lies.
static func _look_ahead(a: GameAuthority, e: Dictionary, p: Vector3, cur: Vector2, level: float) -> void:
	var now: float = a.clock.hours if a.clock != null else 0.0
	if absf(now - float(e.get("river_look", -1000.0))) < CHECK_H:
		return
	e["river_look"] = now
	if absf(now - float(e.get("fall_warned", -1000.0))) >= FALL_WARN_H:
		var m := fall_ahead(a.world, p)
		if m >= 0.0:
			e["fall_warned"] = now
			_tell(a, e, "You hear a waterfall down the river, about %s off. Get to the bank and drag the %s round it, or it will throw you out." % [Units.length(m, 0), Canoes.noun(e)])
	if not rolls(e, cur) or absf(now - float(e.get("rapid_warned", -1000.0))) < float(Canoes.cfg(e).get("warn_every_h", 0.05)):
		return
	var s := step_ahead(a.world, p, level)
	if s >= RAPID_M and s < FALL_M:
		e["rapid_warned"] = now
		_tell(a, e, "Rapids ahead. Turn the %s along the current, or they will roll it." % Canoes.noun(e))


static func _tell(a: GameAuthority, e: Dictionary, line: String) -> void:
	for pid: int in Canoes.aboard(e):
		a.feedback.emit(pid, line)


## Everyone and the whole load go into the river; the boat stays afloat.
static func _throw(a: GameAuthority, e: Dictionary, line: String) -> void:
	var who := Canoes.aboard(e)
	for pid: int in who:
		Canoes.get_out(a, pid)
	var n := spill(a, e)
	for pid: int in who:
		a.feedback.emit(pid, line + (", and its load with you." if n > 0 else "."))


## Tip boat `e`'s load into the water round it: what floats drifts off with
## the current (FloatingItems), the rest lies on the bed. How many stacks.
static func spill(a: GameAuthority, e: Dictionary) -> int:
	var c := Storage.contents(e)
	var at: Vector3 = e["pos"]
	var n := 0
	for i in c.size():
		if c[i] == null:
			continue
		var pos := at + Vector3(cos(n * 1.3) * 0.8, 0.0, sin(n * 1.3) * 0.8)
		if Canoes.surface(a.world, pos.x, pos.z, at.y + 0.3) == -INF:
			pos = at   # the bank is too near
		pos.y = a.world.ground_height_at(pos.x, pos.z, at.y + 0.5)
		a._spawn_item(c[i], pos)
		c[i] = null
		n += 1
	# A basket or box lashed on top (Lifting's cargo) sinks to the bed whole.
	for c2: Dictionary in Lifting.cargo_of(e):
		var box: Dictionary = c2.duplicate(true)
		box["type"] = "storage"
		box["pos"] = Vector3(at.x, a.world.ground_height_at(at.x, at.z, at.y + 0.5), at.z)
		a.entities.add(box, true)
		n += 1
	e.erase(Lifting.CARGO)
	if n > 0:
		a.entities.changed(int(e["id"]))
	return n
