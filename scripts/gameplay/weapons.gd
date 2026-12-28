class_name Weapons
extends RefCounted
## What a weapon adds to a strike (asked for by Kyle, 2026-12-28; first draft;
## docs/design/weapons.md). Hunting and Thrust still do the striking:
##
## - Edge material: a bronze edge hits harder than a copper one, and copper
##   than stone (hunting.edge_material in data/animals.json), whatever the
##   tool. It reads the stack in the hand, so a tool has one strike in the
##   data and every metal it is made in follows.
## - Reach: a strike's "blow_m" is how far that blow goes when it isn't the
##   usual 3.5 m: an axe or knife only close in, a halberd further. (A
##   spear's "reach_m" makes it a thrust, Thrust.)
## - Stagger: a heavy weapon's "stagger_s" stops an animal where it stands
##   for that long, when the blow was a fair share of its health
##   (hunting.stagger), and holds back a struck player's next swing.

const HELD := ["war_club", "hide_shield", "wooden_shield", "copper_spear", "copper_dagger", "bronze_sword", "copper_halberd", "sling"]
const UNTIL := "stagger_until"   # on an animal: the game hour it finds its feet again


## Whether an item is drawn in the hand from its own weapon model
## (data/textures/weapons.json).
static func has_held(item_id: String) -> bool:
	return item_id in HELD


## How many times as hard the held tool hits for what its edge is made of.
static func edge_mult(a: GameAuthority, pid: int, tool_id: String) -> float:
	var st = Inventory.held(a.inventory(pid))
	if st == null or str(st["item"]) != tool_id:
		return 1.0
	return stack_mult(st)


static func stack_mult(st: Dictionary) -> float:
	if not ToolDefs.is_edge_role(str(GameData.form(ToolDefs.form_of(str(st["item"]))).get("edge_role", ""))):
		return 1.0
	return float((Hunting.cfg().get("edge_material", {}) as Dictionary).get(ToolDefs.edge_material(st), 1.0))


## True when `box` is out of a short weapon's blow from where the player stands.
static func too_short(a: GameAuthority, pid: int, tool_id: String, box: AABB) -> bool:
	var sd := Hunting.strike_data(tool_id)
	if not sd.has("blow_m"):
		return false
	return a._eye(pid).distance_to(a._closest_on(pid, box)) > float(sd["blow_m"]) + float(Hunting.cfg().get("thrust_aim_m", 0.3))


## Whether the tool's blow is shorter or longer than the usual reach, so the
## player strikes along the look line with it even with an animal aimed at.
static func own_reach(tool_id: String) -> bool:
	return Hunting.strike_data(tool_id).has("blow_m")


static func stagger_hours(tool_id: String) -> float:
	return float(Hunting.strike_data(tool_id).get("stagger_s", 0.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## A blow of `dmg` staggers animal `e` when the weapon can and the blow was
## heavy enough for its size. True when it did.
static func stagger(a: GameAuthority, e: Dictionary, tool_id: String, dmg: float) -> bool:
	var h := stagger_hours(tool_id)
	if h <= 0.0 or a.clock == null:
		return false
	var least := float((Hunting.cfg().get("stagger", {}) as Dictionary).get("min_share", 0.1))
	if dmg < float(Animals.spec(e["species"]).get("hp", 1.0)) * least:
		return false
	e[UNTIL] = a.clock.hours + h
	return true


## Whether an animal is still reeling; forgets it once it isn't.
static func staggered(a: GameAuthority, e: Dictionary) -> bool:
	if not e.has(UNTIL):
		return false
	if a.clock.hours < float(e[UNTIL]):
		return true
	e.erase(UNTIL)
	return false


## A struck player's next swing of any kind waits out the stagger, unless a
## shield took the blow.
static func stagger_player(a: GameAuthority, pid: int, tool_id: String, res: Dictionary) -> void:
	var s := float(Hunting.strike_data(tool_id).get("stagger_s", 0.0))
	if s <= 0.0 or bool(res.get("blocked", false)) or res.has("killed") or not a.players.has(pid):
		return
	a.players[pid]["last_swing"] = maxi(int(a.players[pid]["last_swing"]), int(a.now_ms.call()) + int(s * 1000.0))
	res["staggered"] = true
