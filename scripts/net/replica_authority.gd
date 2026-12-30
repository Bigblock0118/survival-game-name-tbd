class_name ReplicaAuthority
extends GameAuthority
## The co-op client's authority (M6 co-op playtest). It holds a mirror of the
## host's state, which NetSync keeps up to date, so the UI and the player read
## it exactly as in solo. It never changes the world itself: every request_*
## (and the F6 debug calls) goes to the host through `forward`, and the host's
## GameAuthority runs the real rules. The reply comes back as a pending result
## now and the host's answer later (NetSession.result_arrived).

## Calls the host may run for a client: method -> argument types after the
## player id. The host refuses anything else (NetSession._c_request).
const FORWARDED := {
	"request_set_body": [TYPE_STRING],
	"request_set_look": [TYPE_DICTIONARY],
	"request_hide_hint": [TYPE_STRING],
	"request_show_hints": [],
	"request_sneak": [TYPE_BOOL],
	"request_guard": [TYPE_BOOL],
	"request_climb": [TYPE_BOOL],
	"request_land": [TYPE_FLOAT, TYPE_VECTOR3],
	"request_emote": [TYPE_STRING],
	"request_chat": [TYPE_STRING],
	"request_swing": [TYPE_DICTIONARY],
	"request_throw": [TYPE_VECTOR3],
	"request_throw_ready": [TYPE_BOOL],
	"request_thrust": [TYPE_VECTOR3],
	"request_haul_line": [],
	"request_fish": [TYPE_STRING, TYPE_VECTOR3, TYPE_FLOAT],
	"request_farm_work": [TYPE_STRING, TYPE_DICTIONARY],
	"request_camp": [TYPE_STRING, TYPE_INT],
	"request_join_parts": [TYPE_STRING, TYPE_STRING],
	"request_scoop": [TYPE_DICTIONARY],
	"request_interact": [TYPE_DICTIONARY],
	"request_take_up": [TYPE_DICTIONARY],
	"request_make_camp": [TYPE_VECTOR3I],
	"request_study_ruin": [TYPE_VECTOR3I],
	"request_woodpile_take": [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT],
	"request_smith_order": [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_ARRAY],
	"request_trade": [TYPE_INT, TYPE_ARRAY, TYPE_ARRAY],
	"request_place": [TYPE_STRING, TYPE_DICTIONARY],
	"request_drop": [TYPE_STRING, TYPE_INT, TYPE_VECTOR3],
	"request_move": [TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_DICTIONARY],
	"request_select": [TYPE_INT],
	"request_offhand_swap": [],
	"request_snuff": [],
	"request_quick_draw": [],
	"request_map_stroke": [],
	"request_spin": [],
	"request_wheel_spin": [TYPE_INT],
	"request_grind": [TYPE_INT],
	"request_hold_e": [TYPE_DICTIONARY],
	"request_map_touch": [],
	"request_map_page": [TYPE_STRING, TYPE_INT],
	"request_map_name": [TYPE_STRING, TYPE_STRING],
	"request_map_sign": [TYPE_STRING, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING, TYPE_BOOL],
	"request_map_unsign": [TYPE_STRING, TYPE_INT],
	"request_quick_move": [TYPE_STRING, TYPE_DICTIONARY],
	"request_bag_first": [TYPE_BOOL],
	"request_bag_item": [TYPE_STRING, TYPE_BOOL],
	"request_store_close": [],
	"request_store_take_up": [],
	"request_hitch": [],
	"request_drag": [TYPE_INT],
	"request_lift": [TYPE_INT],
	"request_lift_down": [TYPE_DICTIONARY],
	"request_lift_cargo": [],
	"request_board": [TYPE_BOOL],
	"request_tread": [TYPE_BOOL],
	"request_steer": [TYPE_FLOAT],
	"request_paddle": [TYPE_BOOL],
	"request_cut_loose": [],
	"request_craft_choose": [TYPE_INT, TYPE_STRING],
	"request_craft_again": [TYPE_DICTIONARY],
	"request_craft_orient": [TYPE_INT, TYPE_STRING],
	"request_craft_strike": [TYPE_INT, TYPE_INT],
	"request_craft_weave": [TYPE_INT, TYPE_INT, TYPE_BOOL],
	"request_craft_take_back": [TYPE_INT],
	"request_hand_work": [TYPE_INT],
	"request_hand_take_apart": [],
	"request_mend": [TYPE_STRING],
	"request_drink": [TYPE_VECTOR3I],
	"request_eat": [TYPE_STRING],
	"request_study_mushroom": [],
	"request_study_outcrop": [TYPE_VECTOR3I],
	"request_sleep": [],
	"request_wake": [],
	"give_test_kit": [TYPE_VECTOR3],
	"debug_give_stack": [TYPE_DICTIONARY],
	"debug_skip_hours": [TYPE_FLOAT],
	"debug_refill": [],
	"debug_set_weather": [TYPE_STRING],
	"debug_set_block_prank": [TYPE_BOOL],   # PRANK: remove before release (Kyle, 2026-12-24); any player can flip it, the last change wins (Kyle, 2026-12-24)
	"debug_set_god": [TYPE_BOOL],
	"debug_strand_whale": [],
	"debug_bandits": [],
	"debug_bandit_camp": [],
	"debug_spawn_crab": [],
}

## Callable(method: String, args: Array): sends a call to the host.
var forward: Callable
## Where the local player is, sent to the host by NetSession every net tick.
var local_pos := Vector3.ZERO
var local_yaw := 0.0
var local_pitch := 0.0
## True once this game has joined a host and holds its world (NetSession):
## from then on the land ahead of the player is made in the background.
var land_ahead := false
var _land_accum := 0.0
## A joined game gives back the seed's land far from every player it knows of,
## as the host does (question 93001 (b), Block, 2026-12-27: the land's data
## first, in its own pull request): filled columns no player changed are
## dropped (`VoxelWorld.unload_far`), far column data is packed
## (`VoxelWorld.pack_far`) and far regions' column data and placement caches
## are stowed in a file (`FarLand`). All of it is the seed's alone, so it comes
## back exactly and needs nothing from the host; a chunk the host changed is
## marked changed here (`net_take_chunk`) and kept. Its generated entities stay
## (FarLand stows only the seed copies of entities FarEntities let go, which a
## client never does): far things are not let go yet. A test can turn it off.
var far_land := true


## True when `args` fits what the host accepts for `method`.
static func args_ok(method: String, args: Array) -> bool:
	if not FORWARDED.has(method):
		return false
	var want: Array = FORWARDED[method]
	if args.size() != want.size():
		return false
	for i in want.size():
		if typeof(args[i]) != int(want[i]):
			return false
	if not RequestCheck.sound(args):
		return false
	if method in ["request_move", "request_quick_move"]:
		return Storage.selection_valid(args[-1])
	if RequestCheck.AIMED.has(method):
		return RequestCheck.target_ok(args[-1])
	return true


func _send(method: String, args: Array, res := {}) -> Dictionary:
	if forward.is_valid():
		forward.call(method, args)
	var out := {"ok": true, "pending": true}
	out.merge(res, true)
	return out


# The client simulates nothing: the host steps the world, the meters, the
# fires and the animals, and sends the results. It only makes the seed's land
# ahead of its player and gives back the seed's land far from every player.
func tick(delta: float) -> void:
	world.take_edits()
	world.take_growth_edits()
	if land_ahead:
		_make_land_ahead(delta)


## Land this player is walking toward is made in the background, a little
## each frame, as the host's tick makes it for every player
## (`VoxelWorld.queue_regions_near`, `step_regions`), and its entities join
## over the next frames (`GeneratedEntities.join_some`). A client used to
## make a region only when it first read a column of it, at once: a freeze
## of seconds at every 512 m of new land (the 2026-12-23 bug test, Kyle).
## The land comes from the seed, the same on every machine; what the host
## changed in it is sent as before.
func _make_land_ahead(delta: float) -> void:
	var at: Array = [local_pos]
	_land_accum += delta
	var pts := _known_points()
	if _land_accum >= UNLOAD_INTERVAL:
		_land_accum = 0.0
		world.queue_regions_near(at, world.keep_m + region_ahead_m)
		if far_land:
			world.unload_far(pts)   # filled columns no player changed, far from every player: they fill again from the seed
			FarLand.check(world, pts)   # far regions' land stowed whole, taken back before a player comes near
	FrameBudget.set_urgent(world.pending_region_m(at) <= world.keep_m + ENSURE_AHEAD_M + URGENT_AHEAD_M)
	var t0 := Time.get_ticks_usec()
	world.step_regions(float(FrameBudget.take_region(int(REGION_BUDGET_MS * 1000.0))) / 1000.0)
	FrameBudget.spend(t0)
	t0 = Time.get_ticks_usec()
	GeneratedEntities.join_some(world, entities, FrameBudget.take(GeneratedEntities.JOIN_BUDGET_US))
	FrameBudget.spend(t0)
	if far_land:
		t0 = Time.get_ticks_usec()
		world.pack_far(pts, FrameBudget.take(VoxelWorld.PACK_BUDGET_US))   # column data far from every player, packed
		FrameBudget.spend(t0)
		t0 = Time.get_ticks_usec()
		FarLand.step(world, FrameBudget.take(FarLand.BUDGET_US))
		FrameBudget.spend(t0)


## Where this game's player and every other player it knows of stand: the
## land is kept round each of them, so drawing or hearing another player far
## off never fills or takes back land over and over.
func _known_points() -> Array:
	var pts: Array = [local_pos]
	for pid in players:
		var p = players[pid].get("pos")
		if p is Vector3:
			pts.append(p)
	return pts


func cure_now() -> void:
	pass


func survive_now(_budget_us := -1) -> void:
	pass


var host_drift := Vector2.ZERO


func swim_drift(_pos: Vector3) -> Vector2:
	return host_drift


func update_player_position(id: int, pos: Vector3) -> void:
	if players.has(id):
		Canoes.follow(self, id, players[id]["pos"], pos)   # the mirror's canoe stays under its rider between the host's updates
		players[id]["pos"] = pos
	local_pos = pos


func update_player_facing(id: int, yaw: float, pitch := 0.0) -> void:
	if players.has(id):
		players[id]["yaw"] = yaw
	local_yaw = yaw
	local_pitch = pitch


func request_sneak(_pid: int, on: bool) -> Dictionary:
	return _send("request_sneak", [on])


func request_guard(_pid: int, on: bool) -> Dictionary:
	return _send("request_guard", [on])


func request_climb(_pid: int, on: bool) -> Dictionary:
	return _send("request_climb", [on])


func request_land(_pid: int, drop_m: float, at: Vector3) -> Dictionary:
	return _send("request_land", [drop_m, at])   # the host works out the harm (FallDamage)


func request_emote(_pid: int, emote: String) -> Dictionary:
	return _send("request_emote", [emote], {"action": "emote", "emote": emote})


## The line is shown when the host sends it back to everyone (Chat), so
## every player sees the lines in the same order.
func request_chat(_pid: int, text: String) -> Dictionary:
	return _send("request_chat", [text])


func request_set_body(_pid: int, body: String) -> Dictionary:
	return _send("request_set_body", [body])


func request_set_look(_pid: int, look: Dictionary) -> Dictionary:
	return _send("request_set_look", [look])


func request_hide_hint(_pid: int, id: String) -> Dictionary:
	return _send("request_hide_hint", [id])


func request_show_hints(_pid: int) -> Dictionary:
	return _send("request_show_hints", [])


func request_swing(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_swing", [target])


func request_throw_ready(_pid: int, on: bool) -> Dictionary:
	return _send("request_throw_ready", [on], {"action": "throw_ready", "on": on})


func request_throw(_pid: int, dir: Vector3) -> Dictionary:
	return _send("request_throw", [dir])


func request_thrust(_pid: int, dir: Vector3) -> Dictionary:
	return _send("request_thrust", [dir])


func request_haul_line(_pid: int) -> Dictionary:
	return _send("request_haul_line", [])


func request_fish(_pid: int, what: String, dir: Vector3, power: float) -> Dictionary:
	return _send("request_fish", [what, dir, power])


func request_camp(_pid: int, what: String, id: int) -> Dictionary:
	return _send("request_camp", [what, id])


func request_farm_work(_pid: int, what: String, target: Dictionary) -> Dictionary:
	return _send("request_farm_work", [what, target])


func request_scoop(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_scoop", [target])


func request_interact(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_interact", [target])


func request_take_up(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_take_up", [target])


func request_woodpile_take(_pid: int, id: int, index: int, selection: String, count: int) -> Dictionary:
	return _send("request_woodpile_take", [id, index, selection, count])


func request_smith_order(_pid: int, id: int, kind: String, what: String, key: String, give: Array) -> Dictionary:
	return _send("request_smith_order", [id, kind, what, key, give])


func request_trade(_pid: int, id: int, give: Array, take: Array) -> Dictionary:
	return _send("request_trade", [id, give, take])


func request_place(_pid: int, addr: String, target: Dictionary) -> Dictionary:
	return _send("request_place", [addr, target], {"position": target.get("position", Vector3.ZERO)})


func request_drop(_pid: int, addr: String, count: int, at: Vector3) -> Dictionary:
	return _send("request_drop", [addr, count, at])


func request_move(pid: int, from: String, to: String, count := -1, selection := {}) -> Dictionary:
	var chosen := Storage.move_selection(self, pid, from, to) if selection.is_empty() else selection
	return _send("request_move", [from, to, count, chosen])


func request_join_parts(_pid: int, from: String, to: String) -> Dictionary:
	return _send("request_join_parts", [from, to])


func request_select(pid: int, index: int) -> Dictionary:
	# Show the new slot at once; the host's answer confirms it.
	if players.has(pid):
		var inv := inventory(pid)
		inv["sel"] = posmod(index, Inventory.hotbar_size(inv))
		inventory_changed.emit(pid)
	return _send("request_select", [index])


func request_offhand_swap(_pid: int) -> Dictionary:
	return _send("request_offhand_swap", [])


func request_snuff(_pid: int) -> Dictionary:
	return _send("request_snuff", [])


func request_quick_draw(_pid: int) -> Dictionary:
	return _send("request_quick_draw", [])


func request_map_stroke(_pid: int) -> Dictionary:
	return _send("request_map_stroke", [])


func request_spin(_pid: int) -> Dictionary:
	return _send("request_spin", [])


func request_wheel_spin(_pid: int, id: int) -> Dictionary:
	return _send("request_wheel_spin", [id])


func request_grind(_pid: int, id: int) -> Dictionary:
	return _send("request_grind", [id])


func request_hold_e(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_hold_e", [target])


func request_map_touch(_pid: int) -> Dictionary:
	return _send("request_map_touch", [])


func request_map_page(_pid: int, addr: String, delta: int) -> Dictionary:
	return _send("request_map_page", [addr, delta])


func request_map_name(_pid: int, addr: String, text: String) -> Dictionary:
	return _send("request_map_name", [addr, text])


func request_map_sign(_pid: int, addr: String, idx: int, x: float, z: float, icon: String, label: String, show := false) -> Dictionary:
	return _send("request_map_sign", [addr, idx, x, z, icon, label, show])


func request_map_unsign(_pid: int, addr: String, idx: int) -> Dictionary:
	return _send("request_map_unsign", [addr, idx])


func request_quick_move(pid: int, addr: String, selection := {}) -> Dictionary:
	var chosen := Storage.move_selection(self, pid, addr) if selection.is_empty() else selection
	return _send("request_quick_move", [addr, chosen])


func request_bag_first(_pid: int, on: bool) -> Dictionary:
	return _send("request_bag_first", [on])


func request_bag_item(_pid: int, item_id: String, on: bool) -> Dictionary:
	return _send("request_bag_item", [item_id, on])


func request_store_close(_pid: int) -> Dictionary:
	return _send("request_store_close", [])


func request_hitch(_pid: int) -> Dictionary:
	return _send("request_hitch", [])


func request_drag(_pid: int, id: int) -> Dictionary:
	return _send("request_drag", [id])


func request_lift(_pid: int, id: int) -> Dictionary:
	return _send("request_lift", [id])


func request_lift_down(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_lift_down", [target])


func request_lift_cargo(_pid: int) -> Dictionary:
	return _send("request_lift_cargo", [])


## Getting out shows at once in the mirror, so the player's own client
## doesn't seat them again before the host's state comes back.
func request_board(pid: int, on: bool) -> Dictionary:
	if not on and players.has(pid):
		var e := Canoes.riding(self, pid)
		players[pid].erase("boat")
		if not e.is_empty():
			if int(e.get("rider", -1)) == pid:
				e.erase("rider")
			(e.get("crew", []) as Array).erase(pid)   # a hide boat's or raft's crew (Kyle, 2026-12-24)
	return _send("request_board", [on])


## Stepping out of a treadwheel shows at once in the mirror too, so the
## player's own client doesn't hold them on the treads again.
func request_tread(pid: int, on: bool) -> Dictionary:
	if not on and players.has(pid):
		var e := Treadwheels.riding(self, pid)
		players[pid].erase("tread")
		if not e.is_empty() and int(e.get("walker", -1)) == pid:
			e.erase("walker")
	return _send("request_tread", [on])


func request_paddle(_pid: int, on: bool) -> Dictionary:
	return _send("request_paddle", [on])


func request_steer(pid: int, yaw: float) -> Dictionary:
	var e := Canoes.riding(self, pid)
	if not e.is_empty():
		e["yaw"] = yaw   # the mirror turns at once; the host's copy follows
	return _send("request_steer", [yaw])


func request_cut_loose(_pid: int) -> Dictionary:
	return _send("request_cut_loose", [])


func request_store_take_up(_pid: int) -> Dictionary:
	return _send("request_store_take_up", [])


func request_craft_choose(_pid: int, id: int, recipe_id: String) -> Dictionary:
	return _send("request_craft_choose", [id, recipe_id])


func request_hand_work(_pid: int, spot := -1) -> Dictionary:
	return _send("request_hand_work", [spot])


func request_hand_take_apart(_pid: int) -> Dictionary:
	return _send("request_hand_take_apart", [])


func request_mend(_pid: int, addr := "") -> Dictionary:
	return _send("request_mend", [addr])


func request_craft_again(_pid: int, target: Dictionary) -> Dictionary:
	return _send("request_craft_again", [target])


func request_craft_orient(_pid: int, id: int, op: String) -> Dictionary:
	return _send("request_craft_orient", [id, op])


func request_craft_strike(_pid: int, id: int, cell: int) -> Dictionary:
	return _send("request_craft_strike", [id, cell])


func request_craft_weave(_pid: int, id: int, cell: int, over: bool) -> Dictionary:
	return _send("request_craft_weave", [id, cell, over])


func request_craft_take_back(_pid: int, id: int) -> Dictionary:
	return _send("request_craft_take_back", [id])


func request_drink(_pid: int, mc: Vector3i) -> Dictionary:
	return _send("request_drink", [mc])


func request_eat(_pid: int, addr: String) -> Dictionary:
	return _send("request_eat", [addr])


func request_study_mushroom(_pid: int) -> Dictionary:
	return _send("request_study_mushroom", [])


func request_study_ruin(_pid: int, b: Vector3i) -> Dictionary:
	return _send("request_study_ruin", [b])

func request_study_outcrop(_pid: int, mc: Vector3i) -> Dictionary:
	return _send("request_study_outcrop", [mc])


func request_sleep(_pid: int) -> Dictionary:
	return _send("request_sleep", [])


func request_make_camp(_pid: int, b: Vector3i) -> Dictionary:
	return _send("request_make_camp", [b])


func request_wake(_pid: int) -> Dictionary:
	return _send("request_wake", [])


func give_test_kit(_pid: int, at: Vector3) -> void:
	_send("give_test_kit", [at])


func debug_give_stack(_pid: int, st: Dictionary) -> int:
	_send("debug_give_stack", [st])
	return int(st.get("count", 1))


func debug_skip_hours(_pid: int, h: float) -> void:
	_send("debug_skip_hours", [h])


func debug_refill(_pid: int) -> void:
	_send("debug_refill", [])


func debug_set_god(_pid: int, on: bool) -> void:
	_send("debug_set_god", [on])


func debug_strand_whale(_pid: int) -> void:
	_send("debug_strand_whale", [])


func debug_bandits(_pid: int) -> void:
	_send("debug_bandits", [])


func debug_bandit_camp(_pid: int) -> void:
	_send("debug_bandit_camp", [])


func debug_spawn_crab(_pid: int) -> void:
	_send("debug_spawn_crab", [])


func debug_set_weather(_pid: int, kind: String) -> void:
	_send("debug_set_weather", [kind])


## The Block prank can be flipped by any player (Kyle, 2026-12-24): the call
## goes to the host, which applies it for everyone, and the last change wins.
# PRANK: remove before release (Kyle, 2026-12-24)
func debug_set_block_prank(_pid: int, on: bool) -> void:
	_send("debug_set_block_prank", [on])


## PvP is the host's switch (Kyle, 2026-12-28): a client can't change it, so
## it isn't forwarded.
func set_pvp(pid: int, _on: bool) -> Dictionary:
	feedback.emit(pid, "Only the host can switch PvP.")
	return {"ok": false, "reason": "host"}


## The Jimbo debuff is the host's switch (Block, 2026-12-23): a client's
## debug menu can't change it, so it isn't in FORWARDED.
func debug_set_jimbo(pid: int, _on: bool) -> void:
	feedback.emit(pid, "Only the host can switch the Jimbo debuff.")
