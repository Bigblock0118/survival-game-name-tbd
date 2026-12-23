class_name HintCtx
extends RefCounted
## Everything a hint helper needs to read about the world and the local
## player while it works out the target box (TargetHints) and the
## right-click line (RmbHints). One per game, kept by Main and pointed at the
## current target before each look (`look`). Hint helpers only read: all
## changes still go through GameAuthority.request_*.

var authority: GameAuthority
var entities: EntityManager
var world: VoxelWorld
var clock: GameClock
var pid := 1

## The current look: the target (as Player.target), where the player stands,
## and whether the player has chosen to fit stones as dry stone (C), or to
## mark the trail with a stone or stick (C; TrailMarkers).
var target: Dictionary = {}
var pos := Vector3.ZERO
var fitted := false
## The see-through place preview the player has worked out for the held
## building piece (Player.place_ghost, PlaceGhost; {} when none).
var ghost: Dictionary = {}
var marker := false
## What C is set to (Player.c_settings), added to the right-click line by
## CKeyHints ({} when unknown).
var c_settings: Dictionary = {}

## The tool in hand and its quality (-1 when bare-handed), read by
## TargetHints once it knows the target isn't water.
var tool: String = ToolDefs.HAND
var tool_q := -1.0

var _likely_cache := {}


func bind(p_authority: GameAuthority, p_entities: EntityManager, p_world: VoxelWorld, p_clock: GameClock, p_pid: int) -> void:
	authority = p_authority
	entities = p_entities
	world = p_world
	clock = p_clock
	pid = p_pid


func look(p_target: Dictionary, p_pos: Vector3, p_fitted: bool, p_ghost: Dictionary = {}, p_c_settings: Dictionary = {}, p_marker := false) -> void:
	target = p_target
	pos = p_pos
	fitted = p_fitted
	ghost = p_ghost
	marker = p_marker
	c_settings = p_c_settings


## The stack in the selected hotbar slot (null when empty).
func held() -> Variant:
	return Inventory.held(authority.inventory(pid))


## The type of the entity the target is, or "" when it isn't one.
func entity_type(t: Dictionary) -> String:
	if t.get("kind", "") != "entity":
		return ""
	return str(entities.get_entity(t["id"]).get("type", ""))


## The likely craft from this (stand-in) workpiece's stock, cached.
func likely_craft(e: Dictionary) -> String:
	var inv := authority.inventory(pid)
	var h = Inventory.held(inv)
	var key := "%s|%s|%s|%s|%s" % [e["src"]["item"], e["surface"], "" if h == null else str(h["item"]),
		str(Inventory.weight(inv)), CraftChoices.last_pick(authority, pid, str(e["src"]["item"]))]
	if not _likely_cache.has(key):
		if _likely_cache.size() > 32:
			_likely_cache.clear()
		_likely_cache[key] = CraftChoices.likely(authority, pid, e)
	return str(_likely_cache[key])
