class_name RequestCheck
extends RefCounted
## Host: is what a joined player's game sent in the form the game itself
## sends it? NetSession asks before the authority sees a request or a move
## (from Gemini's review, 2026-12-28). ReplicaAuthority.args_ok checks each
## argument's type; this looks inside them.

## Requests whose last argument is what the player aims at.
const AIMED := ["request_swing", "request_scoop", "request_interact", "request_take_up", "request_place",
	"request_hold_e", "request_lift_down", "request_craft_again", "request_farm_work"]
## What a target may hold and as what (Player._update_target and what placing
## adds). A key that isn't here only has to be `sound`.
const TARGET := {"kind": [TYPE_STRING], "id": [TYPE_INT], "micro": [TYPE_VECTOR3I], "normal": [TYPE_VECTOR3I],
	"position": [TYPE_VECTOR3], "distance": [TYPE_FLOAT, TYPE_INT], "material": [TYPE_INT], "cell": [TYPE_INT],
	"spot": [TYPE_INT], "over": [TYPE_INT, TYPE_BOOL], "beam_start": [TYPE_VECTOR3I], "beam_level": [TYPE_STRING],
	"beam_pitch": [TYPE_STRING], "inset": [TYPE_STRING], "roof_pitch": [TYPE_STRING], "mark": [TYPE_STRING],
	"flip": [TYPE_BOOL], "patch": [TYPE_INT], "tuft": [TYPE_INT], "bare": [TYPE_BOOL]}
const KINDS := ["", "voxel", "water", "entity"]
## Requests that name a cell (half blocks) or a block with their Vector3i.
const CELLS := ["request_drink", "request_study_outcrop"]
const NEAR_M := 48.0       # far past any reach: a held player (Arrivals) and a late message fit well inside
const FAR_M := 4.0e6       # no place in any world is further out
const DEEP := 4            # lists in lists
const MANY := 512          # things in one list
const LONG := 4096         # letters in one text
const EDGE_M := 64.0       # a player may stand this far outside the map
const ABOVE_M := 2048.0    # and fly this far over it (F6)


## Every number is a real one and nothing is absurdly long or deep.
static func sound(v: Variant, depth := 0) -> bool:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_COLOR:
			return true
		TYPE_FLOAT:
			return is_finite(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return str(v).length() <= LONG
		TYPE_VECTOR2:
			return (v as Vector2).is_finite()
		TYPE_VECTOR3:
			return (v as Vector3).is_finite() and (v as Vector3).abs()[(v as Vector3).abs().max_axis_index()] <= FAR_M
		TYPE_VECTOR2I:
			return true
		TYPE_VECTOR3I:
			return Vector3(v).abs()[Vector3(v).abs().max_axis_index()] <= FAR_M * 2.0
		TYPE_ARRAY:
			if depth >= DEEP or (v as Array).size() > MANY:
				return false
			for x in v:
				if not sound(x, depth + 1):
					return false
			return true
		TYPE_DICTIONARY:
			if depth >= DEEP or (v as Dictionary).size() > MANY:
				return false
			for k in v:
				if not sound(k, depth + 1) or not sound(v[k], depth + 1):
					return false
			return true
	return false


## A target as the game makes them: nothing, a cell of the ground or water
## with its side, or a thing by its id.
static func target_ok(t: Dictionary) -> bool:
	for k in t:
		if TARGET.has(k) and not typeof(t[k]) in TARGET[k]:
			return false
	var kind := str(t.get("kind", ""))
	if not kind in KINDS:
		return false
	if kind == "entity":
		return t.has("id")
	if kind != "":
		return t.has("micro") and t.has("normal")
	return true


## The places a request names are round the player, as far as the host has
## them: land out of anyone's sight is never made or read for one.
static func near(method: String, args: Array, at: Vector3) -> bool:
	for v in args:
		if v is Vector3i:
			var p := Vector3(v)
			if not _near(p * 0.5 if CELLS.has(method) else p, at):
				return false
	if AIMED.has(method):
		var t: Dictionary = args[-1]
		if t.has("micro") and not _near(Vector3(t["micro"]) * 0.5, at):
			return false
		if t.has("beam_start") and not _near(Vector3(t["beam_start"]), at):
			return false
		if t.has("position") and not _near(t["position"], at):
			return false
	return true


static func _near(p: Vector3, at: Vector3) -> bool:
	return p.distance_squared_to(at) <= NEAR_M * NEAR_M


## Can a joined player be at `pos`: in the map or just off it, not under it.
## The map runs from min_blocks up to size_blocks, its far edge and not its
## width (VoxelWorld.set_span): taken as a width, every place east or south of
## the start was refused and joined players stood still for the others.
static func place_ok(w: VoxelWorld, pos: Vector3) -> bool:
	if not pos.is_finite():
		return false
	var lo := Vector3(w.min_blocks) - Vector3(EDGE_M, EDGE_M, EDGE_M)
	var hi := Vector3(w.size_blocks) + Vector3(EDGE_M, ABOVE_M, EDGE_M)
	return pos.x >= lo.x and pos.z >= lo.z and pos.y >= lo.y and pos.x <= hi.x and pos.y <= hi.y and pos.z <= hi.z
