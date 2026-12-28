class_name Ice
extends RefCounted
## Ice on ponds and slow water (Block, question 200; first draft). Numbers in
## data/climate.json "winter"; the hourly ice series comes from `Snow`.
##
## Still water cools toward the air over days and, once a cold spell sets
## in, freezes from the top, shallow water first (Kyle, 2026-12-23: ice
## mostly in winter); running water freezes thinner, in proportion to its current, and
## stays open from `open_mps` (the river's and streams' middles). Ice from
## `walk_cm` holds a person who walks; thinner ice (from winter "thin"
## "hold_cm") bears them but cracks, and holes broken in it are open water
## (Kyle, 2026-12-28; ThinIce). The top water cell then blocks movement like a
## solid cell (`VoxelWorld.cell_blocks_box` asks `holds`, once
## `world.ice_hours` is set by `refresh`). Nothing is saved: it all comes from
## the clock and the world seed.
##
## Also: containers can't be filled through ice without a tool to break it
## (`fill_refuse`), fish traps in frozen water catch nothing and come out worn
## in spring (Block, question 126; `trap_frozen`, `trap_wear`), and frozen
## ground eases a sledge (question 150; Haulers.ground_at).


static func cfg() -> Dictionary:
	return Snow.cfg()


## Tell the world the time, so movement can stand on ice. Called each frame
## by main and each step by the authority; -1 (never set, as in a fixed
## climate) turns ice off.
static func refresh(world: VoxelWorld, hours: float) -> void:
	if world == null:
		return
	world.ice_hours = -1.0 if Climate.is_fixed() else hours
	Sea.refresh(world, hours)   # and the tide


## Ice on still water at a time, latitude and height cooling (cm), `depth_m`
## deep: shallow water (a pond, a lake's edge, to data/climate.json winter
## "shallow_m") freezes first and thaws first; deep water (from "deep_m", a
## lake's middle) holds its summer warmth longer, so it freezes about a week
## later (Kyle, 2026-12-23: ice mostly in winter, ponds before lakes).
static func still_cm(hours: float, lat := 0.0, cool := 0.0, depth_m := 0.0) -> float:
	var c := cfg()
	var k := clampf((depth_m - float(c["shallow_m"])) / maxf(0.01, float(c["deep_m"]) - float(c["shallow_m"])), 0.0, 1.0)
	var cm := Snow.value(hours, lat, "ice", cool)
	if k <= 0.0:
		return cm
	return lerpf(cm, Snow.value(hours, lat, "deep_ice", cool), k)


## Ice on still deep water (a lake's middle) at a time, latitude and height
## cooling (cm).
static func deep_cm(hours: float, lat := 0.0, cool := 0.0) -> float:
	return Snow.value(hours, lat, "deep_ice", cool)


## How deep the generated water in column (x, z) is (m; 0 where there is
## none or it isn't loaded).
static func depth_at(world: VoxelWorld, x: int, z: int) -> float:
	if world == null:
		return 0.0
	var top := world.water_surface(x, z)
	if top < 0:
		return 0.0
	var h := world.gen_height(x, z)
	return float(top - h) if top > h else 0.5   # (the half-block ring by the shore)


## Ice on still sea water at a time and latitude (cm), where the sea can
## freeze at all (Sea.open_at_dist): it starts at data/climate.json winter
## "sea_freeze_c", slowly, and grows faster the colder it gets.
## Only in winter (Kyle, 2026-12-23): it comes and goes over the season's
## first and last tenth, so no sea ice is left in spring.
static func sea_cm(hours: float, lat := 0.0) -> float:
	if Climate.is_fixed() or Calendar.season(hours) != "winter":
		return 0.0
	var f := Calendar.season_frac(hours)
	return Snow.value(hours, lat, "sea_ice") * smoothstep(0.0, 0.1, f) * (1.0 - smoothstep(0.9, 1.0, f))


## Ice on the water in column (x, z) (cm): thinner where it runs, thicker up
## high (question 3225). `y`: the water's height (m); below 0, the ground
## the generator made there.
static func thick_cm(world: VoxelWorld, x: int, z: int, hours: float, y := -1.0) -> float:
	if Climate.is_fixed() or hours < 0.0:
		return 0.0
	if world != null and HotSprings.warm_at(world, x + 0.5, z + 0.5):
		return 0.0   # a hot spring's pool never freezes
	if y < 0.0:
		y = float(world.gen_height(x, z)) if world != null else 0.0
	var lat := Climate.latitude_at(world, Vector3(x, 0, z))
	var cm := still_cm(hours, lat, Climate.cool_c(y), depth_at(world, x, z))
	if cm <= 0.0:
		return 0.0   # (sea ice is never there without ice on fresh water)
	# The sea (question 2455): open, but for a strip by the shore in the far
	# north, and there its ice is salt water's (Snow's "sea_ice").
	var sdist := Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed) if world != null else 1.0
	if sdist < 0.0:
		if Sea.open_at_dist(sdist, z + 0.5, x + 0.5):
			return 0.0
		cm = sea_cm(hours, lat)
	var speed := world.flow_at(x, z).length() if world != null else 0.0
	cm *= maxf(0.0, 1.0 - speed / maxf(0.01, float(cfg()["open_mps"])))
	return cm * ThinIce.refrozen(world.ice_holes, Vector2i(x, z), hours) if world != null else cm


## Is the water in column (x, z) frozen hard enough to walk on?
static func frozen_at(world: VoxelWorld, x: int, z: int, hours: float, y := -1.0) -> bool:
	return thick_cm(world, x, z, hours, y) >= float(cfg()["walk_cm"])


## Does the water cell (micro coordinates) hold like a solid? Only the top
## water cell of a column freezes. Thin ice holds too, until it breaks (ThinIce).
static func holds(world: VoxelWorld, mx: int, my: int, mz: int) -> bool:
	if world.ice_hours < 0.0:
		return false
	if world.get_micro(mx, my + 1, mz) == VoxelDefs.WATER:
		return false
	return thick_cm(world, mx >> 1, mz >> 1, world.ice_hours, my * 0.5) >= float(ThinIce.cfg()["hold_cm"])


## Is the ground frozen (for dragging)?
static func ground_frozen(world: VoxelWorld, pos: Vector3, hours: float) -> bool:
	return still_cm(hours, Climate.latitude_at(world, pos), Climate.cool_at(world, pos)) >= float(cfg()["frozen_ground_cm"])


## Why water at a micro cell can't be reached through the ice ("" when it
## can): breaking the ice needs a carried tool (any item with a tool block).
static func fill_refuse(a: GameAuthority, pid: int, mc: Vector3i) -> String:
	if a.clock == null or not frozen_at(a.world, mc.x >> 1, mc.z >> 1, a.clock.hours):
		return ""
	if breaker(a, pid) != "":
		return ""
	return "The water is frozen over. Carry a tool to break a hole in the ice."


## The id of a carried tool that can break ice ("" if none).
static func breaker(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st == null:
			continue
		var id := str(st.get("item", ""))
		if ToolDefs.is_tool_item(id):
			return id
	return ""


## A water trap's hour: true when its water is frozen (no catch, and it
## counts the hour toward its wear).
static func trap_frozen(a: GameAuthority, e: Dictionary, hour: float) -> bool:
	var p: Vector3 = e["pos"]
	if not frozen_at(a.world, floori(p.x), floori(p.z), hour):
		return false
	e["iced_h"] = float(e.get("iced_h", 0.0)) + 1.0
	return true


## Wear a trap took from the ice, applied to its stack when it is taken up:
## quality lost (Block, question 126: worn, not lost). Returns the loss.
static func trap_wear(e: Dictionary) -> float:
	var h := float(e.get("iced_h", 0.0))
	if h <= 0.0:
		return 0.0
	var c := cfg()
	var loss := minf(float(c["trap_wear_max"]), h * float(c["trap_wear_per_frozen_h"]))
	var st: Dictionary = e["stack"]
	if st.has("q"):
		st["q"] = maxf(1.0, float(st["q"]) - loss)
	e.erase("iced_h")
	return loss
