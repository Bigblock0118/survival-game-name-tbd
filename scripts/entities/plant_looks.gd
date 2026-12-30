class_name PlantLooks
extends RefCounted
## How each plant near the camera is drawn now, kept so that EntityViews
## doesn't work it out again each time the camera moves (flying over a
## boulder reef, Kyle, 2026-12-28: some 800 stands of anemones, sponges and
## sea fans, about 30 ms every 6 m). A plant looks the same until the game
## hour turns (its growth stage) or it changes (picked, bitten, sown), so a
## look is found again only then, a few milliseconds a frame while playing.

var view: EntityViews
var _near := {}   # plant id -> [hour, [[model, its entry, from, to (metres)] for each it is drawn with], does the tide bend it]
var _far := {}    # plant id -> [hour, "" (nothing shows) or its list, its instance (EntityViews._plant_instance)]


func _init(v: EntityViews) -> void:
	view = v


## The game hour looks are found for.
func hour() -> int:
	return floori(view.clock.hours) if view.clock != null else 0


## Plant `id` changed: its looks are found again, the old ones drawn until then.
func stale(id: int) -> void:
	if _near.has(id):
		(_near[id] as Array)[0] = -1
	if _far.has(id):
		(_far[id] as Array)[0] = -1


func forget(id: int) -> void:
	_near.erase(id)
	_far.erase(id)


func clear() -> void:
	_near.clear()
	_far.clear()


## The close-up look kept for plant `e`, or [] when none is; out of date
## when its first value isn't `hour()`.
func near(id: int) -> Array:
	return _near.get(id, [])


## Plant `e`'s close-up look, found now: [hour, its models, whether the tide
## bends it]. Each model is [its path, its entry as ModelNodes.place_cells
## takes them, and the distances it is drawn from and to].
func find_near(e: Dictionary) -> Array:
	var pair := view._model_pair(e)
	var parts: Array = []
	if not pair.is_empty() and not SeedCast.unsprouted(e):   # only seed on the soil yet: SeedViews draws it
		var xf := view._scatter_model_xf(e, pair)
		var crop := CropStands.is_crop(e) and pair[0] == pair[1]
		if crop:   # a stand on each patch that was sown
			parts = CropStands.near_parts(e, view._stage_models(e), pair[0], xf)
		for i in (0 if crop else 1 if pair[0] == pair[1] else 2):
			parts.append([pair[i], [xf, Color.WHITE, EntityViews.model_band(pair, pair[i]), Vector3.INF],
				0.0 if i == 0 else EntityViews.MODEL_NEAR_M - EntityViews.MODEL_NEAR_FADE_M,
				EntityViews.MODEL_NEAR_M if i == 0 and pair[0] != pair[1] else EntityViews.MODEL_FAR_M])
	var look: Array = [hour(), parts, Sea.tide_plant(e)]
	_near[int(e["id"])] = look
	return look


## The path seaweed `e`'s model `part` (from find_near) is drawn by at
## `tide`: bent to go no higher than the water. Kept with it until the tide
## has moved, since reading the water's depth is the slow part.
func drooped(e: Dictionary, part: Array, tide: float) -> String:
	if part.size() > 4 and part[4] == tide:
		return part[5]
	var mp: String = part[0]
	var reach := Sea.plant_reach(view.world, e)
	if reach < INF:
		mp = SeaweedDroop.path(mp, reach / view._model_top(mp, part[1][0]))
	part.resize(4)
	part.append_array([tide, mp])
	return mp


## Is plant `id`'s far look the one for this hour?
func far_ready(id: int) -> bool:
	return _far.has(id) and int((_far[id] as Array)[0]) == hour()


## Plant `e`'s look in its tile: [hour, "" or the list it is drawn in, its
## instance]. Seaweed the tide bends is worked out every time.
func far(e: Dictionary) -> Array:
	var id := int(e["id"])
	if far_ready(id) and not Sea.tide_plant(e):
		return _far[id]
	var hours := view.clock.hours if view.clock != null else GameClock.START_HOUR
	var look: Array = [hour(), "", []]
	if not Mushrooms.hidden(e, hours) and not SeedCast.unsprouted(e):   # a mushroom stand out of season shows nothing
		look[1] = "plant" if view._model_pair(e).is_empty() else EntityViews.FADE_PREFIX + "plant"
		look[2] = view._plant_instance(e, e["pos"], EntityViews.scatter_yaw(id))
		if CropStands.is_crop(e):   # as wide as the ground that was sown
			var pair := view._model_pair(e)
			look[2][0] = CropStands.whole_xf(e, look[2][0], CropStands.widen(pair[0], CropStands.PLOT_W, CropStands.PLOT_MOST) if not pair.is_empty() else 1.6)
	_far[id] = look
	return look
