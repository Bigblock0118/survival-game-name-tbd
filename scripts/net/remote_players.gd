class_name RemotePlayers
extends Node3D
## Co-op: draws every other player (M6 co-op playtest). Each is a PlayerModel
## in what they wear, with their body, eased toward where the authority (or
## the host's updates, on a client) says they stand, and their name above
## them in their map colour. What they hold is drawn in their right hand
## (HeldModels), and `act()` plays the motion of what they did on their
## body (ActionMotions, from NetSession's `acted`). Visual only: nothing here
## changes state.

const EASE := 12.0
## The right hand's tool holder under elbow_r (held tools are modelled pointing
## ahead of the camera; turned so they point forward out of the hanging hand).
## tools/animation/bake_motion_pack.gd retargets the motion pack onto it.
const HELD_POS := Vector3(0, -0.31, 0.02)
const HELD_ROT := Vector3(90, 0, 0)
const SHIELD_POS := Vector3(0.1, -0.18, 0.0)   # a shield strapped outside the left forearm (Guard)
const SHIELD_ROT := Vector3(0, -90, 0)

var authority: GameAuthority
var local_pid := 1
var _shown := {}   # pid -> {"node": Node3D, "key": String, "held": String, "slot": int}


func setup(a: GameAuthority) -> void:
	authority = a


func _process(delta: float) -> void:
	if authority == null or (authority.players.size() < 2 and _shown.is_empty()):
		return   # alone: nobody else to draw
	var t0 := Time.get_ticks_usec()
	for pid in _shown.keys():
		if pid == local_pid or not authority.players.has(pid) or (authority.players[pid] as Dictionary).has("out"):
			(_shown[pid]["node"] as Node3D).queue_free()
			_shown.erase(pid)
	for pid in authority.players:
		if pid == local_pid:
			continue
		var p: Dictionary = authority.players[pid]
		if p.has("out"):
			continue   # out of a one-life world: only watching, no body (OneLife)
		var inv: Dictionary = p["inv"]
		var body := str(p.get("body", "male"))
		var look := PlayerLook.of(p)
		var key := PlayerLook.key(look) + str(Inventory.worn_ids(inv)) + str(Clothing.worn_materials(inv)) + str(PlayerModel.worn_tints(inv)) + PlayerModel.hip_map_id(inv)
		var s: Dictionary = _shown.get(pid, {})
		if s.is_empty() or s["key"] != key:
			s = _refresh_body(s, pid, p, inv, body, look, key)
		var held = Inventory.held(inv)
		var held_id: String = "" if held == null else str(held["item"])
		var pigment := "" if held == null else str(held.get("tint", ""))
		var work := {} if held == null or not held.has("smith") else held as Dictionary
		if not work.is_empty():
			held_id = Smithing.grip(authority, pid)   # tongs gripping the metal being forged
		if held_id != str(s.get("held", "-")) or pigment != str(s.get("pigment", "")):
			s["pigment"] = pigment
			s["held"] = held_id
			_set_held(s["node"], held_id, pigment)
			LightViews.mark_holder(_hand(s["node"]), _layer(s))
		_set_shield(s, Inventory.get_slot(inv, "offhand:0"))
		if _hand(s["node"]) != null:
			SmithModels.hold(_hand(s["node"]), work, held_id, 0.0 if work.is_empty() else Smithing.now_c(authority, work["smith"]["wp"]))
		# A lit torch or lamp in their hand (Lights): its flame and light. One
		# in the off-hand lights them too, from the hip (the left hand isn't drawn).
		var hand := _hand(s["node"])
		LightViews.set_lit(LightViews.anchor(hand), Lights.glow(authority, held), _layer(s))
		LightViews.upright(LightViews.anchor(hand))
		var off_g := Lights.glow(authority, Inventory.get_slot(inv, "offhand:0"))
		var hip := (s["node"] as Node3D).get_node_or_null("offhand_light") as Node3D
		if hip == null:
			hip = Node3D.new()
			hip.name = "offhand_light"
			hip.position = Vector3(-0.3, 1.0, 0.0)
			(s["node"] as Node3D).add_child(hip)
		LightViews.set_lit(hip, off_g, _layer(s))
		var n: Node3D = s["node"]
		var target: Vector3 = p["pos"]
		n.position = target if n.position.distance_to(target) > 4.0 else n.position.lerp(target, clampf(delta * EASE, 0.0, 1.0))
		var model: Node3D = n.get_node("PlayerModel")
		var lifted = p.get("lifted")
		LiftViews.sync(model, lifted if lifted is Dictionary else {}, LiftViews.ON_BODY)   # a basket or box in both hands (Lifting)
		# The camera looks down -Z at yaw 0; the model faces +Z.
		model.rotation.y = lerp_angle(model.rotation.y, _body_yaw(p), clampf(delta * EASE, 0.0, 1.0))
		var asleep := bool((p["vitals"] as Dictionary).get("asleep", false))
		WetLook.apply(model, WetLook.share(p["vitals"]))   # rain-soaked look (Block)
		var tilt := _step_motion(s, delta, n.position, asleep)
		_step_says(s, delta)
		model.rotation.x = -PI * 0.5 if asleep else tilt
		var swim: Dictionary = PlayerRig.cfg().get("swim", {})
		var swim_tilt := deg_to_rad(maxf(1.0, float(swim.get("tilt", 70.0))))
		model.position.y = 0.15 if asleep else 0.55 * clampf(tilt / swim_tilt, 0.0, 1.0)
	FrameTimes.add(CoopBench.FT_BODIES, t0)


## Equipment or appearance changes rebuild the meshes, not the player's
## render clock, pose, yaw, or emote. Keep the new body's own scale.
func _refresh_body(s: Dictionary, pid: int, p: Dictionary, inv: Dictionary, body: String, look: Dictionary, key: String) -> Dictionary:
	var at: Vector3 = p["pos"]
	var pose := {}
	var rot := Vector3.ZERO
	var lift := Vector3.ZERO
	var says := ""
	var says_left := 0.0
	if not s.is_empty():
		var old: Node3D = s["node"]
		at = old.position
		var old_model: Node3D = old.get_node("PlayerModel")
		pose = ActionMotions.capture_pose(old_model)
		rot = old_model.rotation
		lift = old_model.position
		var tag: Label3D = old.get_node("says")
		if tag.visible:
			says = tag.text
			says_left = float(tag.get_meta("until_s", 0.0))
		remove_child(old)
		old.queue_free()
	else:
		s = {"pid": pid, "slot": _free_slot()}
	s["node"] = _build(pid, p, inv, body, look)
	s["female"] = body == "female"
	s["key"] = key
	s.erase("held")
	var root: Node3D = s["node"]
	root.position = at
	var model: Node3D = root.get_node("PlayerModel")
	model.rotation = rot
	model.position = lift
	ActionMotions.pose(model, "", 0.0, {}, pose, 0.0)
	if says_left > 0.0:
		var tag: Label3D = root.get_node("says")
		tag.text = says
		tag.visible = true
		tag.set_meta("until_s", says_left)
	_shown[pid] = s
	LightViews.mark_holder(root, _layer(s))
	return s


## Which way a shown player's body faces: where they look, or toward the
## rungs while they climb a rope ladder (Block, question 1745).
func _body_yaw(p: Dictionary) -> float:
	if bool(p.get("climbing", false)) and authority != null:
		var e := RopeLadders.at(authority.entities, p["pos"])
		if not e.is_empty():
			var d := RopeLadders.out_dir(e)
			return atan2(-d.x, -d.z)
	return float(p.get("yaw", 0.0)) + PI


## Which motion kind each acted call is (ActionMotions.KINDS).
const KIND_OF := {"request_swing": "swing", "request_scoop": "scoop", "request_place": "place",
	"request_throw": "throw", "request_thrust": "swing", "request_craft_strike": "swing", "request_craft_weave": "gather", "request_take_up": "gather",
	"request_map_stroke": "map", "request_map_touch": "map", "request_spin": "spin", "request_wheel_spin": "turn", "request_grind": "grind", "request_hold_e": "gather", "request_fish": "gather", "request_farm_work": "gather", "request_haul_line": "haul", "request_eat": "eat", "request_drink": "drink"}
## How long a remote motion plays (their cooldown isn't sent): seconds,
## stretched to the motion's own limits.
const REMOTE_S := 0.6
## The joints a walking player keeps their own stride in while they throw.
const LEGS := ["hip_l", "hip_r", "knee_l", "knee_r", "hips_pos"]
## A raised throw whose spear has been gone this long was lost on the way.
const RAISED_LOST_S := 1.0
## A looping motion goes round while its job's strokes keep coming this close.
const HELD_S := 1.2
const WRAP_S := 0.12   # the blend from a loop's end back to its start


## The lowest LightViews holder slot (1 to 3) no shown player has: their
## body and what they hold stay out of their own torch's shadows.
func _free_slot() -> int:
	var used := {}
	for pid in _shown:
		used[int((_shown[pid] as Dictionary).get("slot", 0))] = true
	for i in range(1, LightViews.HOLDER_LAYERS.size()):
		if not used.has(i):
			return i
	return LightViews.HOLDER_LAYERS.size() - 1


static func _layer(s: Dictionary) -> int:
	return LightViews.HOLDER_LAYERS[int(s.get("slot", 1))]


## The right hand's holder under the elbow (PlayerModel's rig).
static func _hand(root: Node3D) -> Node3D:
	return root.get_node_or_null("PlayerModel/hips/torso/shoulder_r/elbow_r/held")


## The right hand of another player's body, or null (FishingLineViews).
func hand_of(pid: int) -> Node3D:
	var s: Dictionary = _shown.get(pid, {})
	return null if s.is_empty() else _hand(s["node"])


func _set_held(root: Node3D, item_id: String, pigment: String) -> void:
	var hand := _hand(root)
	if hand == null:
		return
	for c in hand.get_children():
		hand.remove_child(c)
		c.queue_free()
	hand.set_meta("head_turned", false)
	if item_id == "":
		return
	var model := HeldModels.build(item_id, PlayerModel.material)
	if model == null and pigment != "":
		model = HeldModels.painted_fallback(item_id)
	if model != null:
		PlayerModel.paint_held(model, pigment)
		ActionMotions.turn_head(model, StoneLooks.split(item_id)[0], hand)   # an axe's or halberd's head faces ahead of them
		hand.add_child(model)


## A shield in their off-hand, on the left forearm (Guard; Kyle, 2026-12-28).
func _set_shield(s: Dictionary, off: Variant) -> void:
	var id: String = str(off["item"]) if off != null and Guard.is_shield(str(off["item"])) else ""
	var arm := (s["node"] as Node3D).get_node_or_null("PlayerModel/hips/torso/shoulder_l/elbow_l") as Node3D
	if arm == null:
		return
	var old := arm.get_node_or_null("shield")
	if old != null and str(old.get_meta("item", "")) == id:
		return
	if old != null:
		arm.remove_child(old)
		old.queue_free()
	if id == "":
		return
	var model := HeldModels.build(id, PlayerModel.material)
	if model == null:
		return
	model.name = "shield"
	model.set_meta("item", id)
	model.position = SHIELD_POS
	model.rotation_degrees = SHIELD_ROT
	arm.add_child(model)
	LightViews.mark_holder(model, _layer(s))


## `pid` did something visible (NetSession's `acted`): play its motion on
## their body, picked from what they hold and the host's result.
func act(pid: int, method: String, res: Dictionary = {}) -> float:
	var s: Dictionary = _shown.get(pid, {})
	if s.is_empty():
		return 0.0
	if method == "request_emote":
		_emote(s, str(res.get("emote", "")) if res.get("ok", false) else "")
		return 0.0
	if method == "request_throw_ready":
		if res.get("ok", false) and bool(res.get("on", false)):
			var in_hand := str(s.get("held", ""))
			var raise := ActionMotions.pick(in_hand, "shoot") if Hunting.can_shoot(in_hand) else "throw"
			_begin_motion(s, raise)
			s["motion_len"] = ActionMotions.duration(raise, REMOTE_S if raise == "throw" else 1.2)
			s["raised"] = 0.0
		else:
			_lower(s)
		return 0.0
	if method == "request_throw" and not res.get("ok", false):
		_lower(s)
		return 0.0
	if method == "request_throw" and str(res.get("action", "")) == "throw":
		_let_fly(s)
		return 0.0
	if method == "request_throw" and s.has("raised") and str(res.get("action", "")) == "shoot":
		s.erase("raised")   # their drawn launcher looses: on from where it waits
		return 0.0
	if method == "request_farm_work" and (not res.get("ok", false) or str(res.get("action", "")) in ["milk", "squeeze_off", "squeeze_stop"]):
		return 0.0   # a hand that opens goes on with its squeeze: no new motion (HandMilking)
	var kind: String = KIND_OF.get(method, "swing")
	var held := str(s.get("held", ""))
	if kind == "throw":
		kind = "shoot" if Hunting.can_shoot(held) else "throw"
	var motion := ActionMotions.pick(held if held != "" else "hands", kind, str(res.get("action", "")))
	var work := WorkPose.look(res)
	motion = str(work.get("motion", motion))
	if method in ["request_craft_strike", "request_craft_weave"] or not work.is_empty():
		if not s.has("rig"):
			s["rig"] = PlayerRig.new_state()
		var rig: Dictionary = s["rig"]
		rig["worked_s"] = 0.0   # at work: down to it
		_fit(s, rig, work, motion, res)
	var loops := ActionMotions.loop_of(motion) != Vector2.ZERO
	s["held_s"] = HELD_S if loops else 0.0
	if loops and str(s.get("motion", "")) == motion:
		return 0.0   # the job goes on: no starting over (ActionMotions.loop_of)
	_begin_motion(s, motion)
	s["motion_len"] = ActionMotions.duration(motion, REMOTE_S)
	return float(s["motion_len"]) * ActionMotions.impact(motion)


## Their stance and reach for this blow, down to the height of what they work
## on (WorkFit).
func _fit(s: Dictionary, rig: Dictionary, work: Dictionary, motion: String, res: Dictionary) -> void:
	var base := {}
	if not work.is_empty() and res.has(WorkPose.TOP):
		var height := clampf(float(res[WorkPose.TOP]) - (s["node"] as Node3D).position.y, -0.2, 1.4)
		var fit := WorkFit.solve(work, motion, height, bool(s.get("female", false)))
		base = fit["base"]
		s["work_add"] = fit["add"]
	if base != rig.get("work", {}):
		rig["refit"] = true
	rig["work"] = base


## Their arm, drawn back or about to be, throws: on from the wait, or from
## there when the raise never arrived. The hand is empty as it follows through.
func _let_fly(s: Dictionary) -> void:
	if not s.has("raised"):
		_begin_motion(s, "throw")
		s["motion_len"] = ActionMotions.duration("throw", REMOTE_S)
		s["motion_t"] = float(ActionMotions.throw_windup()["hold"])
	s.erase("raised")
	s["loosed"] = true
	var hand := _hand(s["node"])
	if hand != null:
		hand.visible = false


## A raised throw let go of without throwing.
func _lower(s: Dictionary) -> void:
	if not s.has("raised"):
		return
	var model := (s["node"] as Node3D).get_node_or_null("PlayerModel") as Node3D
	s["motion_from"] = ActionMotions.capture_pose(model)
	s["motion"] = ""
	s.erase("raised")


func _begin_motion(s: Dictionary, motion: String) -> void:
	s.erase("raised")
	_show_hand(s)
	var model := (s["node"] as Node3D).get_node_or_null("PlayerModel") as Node3D
	if str(s.get("motion", "")) != "":
		s["motion_from"] = ActionMotions.capture_pose(model)
	else:
		s.erase("motion_from")
	s["motion"] = motion
	s["motion_t"] = 0.0
	s.erase("blend_left")


## An emote (Emotes): its motion on their body for its own time, and what
## they do written under their name ("waves") while it plays.
func _emote(s: Dictionary, id: String) -> void:
	var motion := Emotes.motion_of(id)
	if motion == "":
		return
	_begin_motion(s, motion)
	s["motion_len"] = Emotes.seconds(id)
	var says := (s["node"] as Node3D).get_node_or_null("says") as Label3D
	if says != null:
		says.text = Emotes.says(id)
		says.visible = true
		says.set_meta("until_s", s["motion_len"])


static func _show_hand(s: Dictionary) -> void:
	if s.has("loosed"):
		s.erase("loosed")
		var hand := _hand(s["node"])
		if hand != null:
			hand.visible = true


## What the player is doing now (an emote), under their name until it ends.
func emote_text(pid: int) -> String:
	var s: Dictionary = _shown.get(pid, {})
	if s.is_empty():
		return ""
	var says := (s["node"] as Node3D).get_node_or_null("says") as Label3D
	return says.text if says != null and says.visible else ""


func _step_says(s: Dictionary, delta: float) -> void:
	var says := (s["node"] as Node3D).get_node_or_null("says") as Label3D
	if says == null or not says.visible:
		return
	var left: float = float(says.get_meta("until_s", 0.0)) - delta
	says.set_meta("until_s", left)
	if left <= 0.0:
		says.visible = false


## One shown player's body this frame: their stance (PlayerRig: walking,
## swimming, sitting by a fire, crouching at work) with the motion of what
## they last did on top (ActionMotions), both on the render clock. Returns
## the body's face-down tilt (radians) for swimming.
func _step_motion(s: Dictionary, delta: float, at: Vector3, asleep := false) -> float:
	var model := (s["node"] as Node3D).get_node_or_null("PlayerModel") as Node3D
	if model == null:
		return 0.0
	if not s.has("rig"):
		s["rig"] = PlayerRig.new_state()
	var base := {}
	var tilt := 0.0
	if not asleep:
		var pd: Dictionary = (authority.players.get(int(s.get("pid", -1)), {}) as Dictionary) if authority != null else {}
		var climb := bool(pd.get("climbing", false))
		var seated := int(pd.get("boat", -1)) >= 0 or pd.has(CampWelcome.SEAT)   # in a dugout canoe (Canoes) or by a camp's fire
		var r := PlayerRig.step(s["rig"], at, delta, _near_fire(at), _deep(at) and not seated, bool(pd.get("sneak", false)), climb, seated)
		base = r["pose"]
		if bool(pd.get("guard", false)):
			base = _guard_pose(base)
		tilt = r["tilt"]
	var motion := str(s.get("motion", ""))
	var leave: Array = []
	if motion != "":
		var t: float = float(s.get("motion_t", 0.0)) + delta / maxf(0.05, float(s.get("motion_len", 0.5)))
		if s.has("raised"):
			t = minf(t, float(ActionMotions.windup(motion)["hold"]))
			# Gone from their hand with no throw heard of: stop waiting.
			var held_now := str(s.get("held", ""))
			s["raised"] = 0.0 if Hunting.can_throw(held_now) or Hunting.can_shoot(held_now) else float(s["raised"]) + delta
			if float(s["raised"]) > RAISED_LOST_S:
				_lower(s)
		var loop := ActionMotions.loop_of(motion)
		s["held_s"] = float(s.get("held_s", 0.0)) - delta
		if loop != Vector2.ZERO and float(s["held_s"]) > 0.0 and t >= loop.y:
			s["motion_from"] = ActionMotions.capture_pose(model)
			s["blend_left"] = WRAP_S
			t = loop.x + fmod(t - loop.y, loop.y - loop.x)
		s["motion_t"] = t
		if t >= 1.0 or str(s.get("motion", "")) == "":
			s["motion"] = ""
			motion = ""
			_show_hand(s)
		elif motion == "throw" and s.has("rig") and float((s["rig"] as Dictionary).get("speed", 0.0)) > 0.4:
			leave = LEGS   # walking with the spear raised
	if str((s.get("rig", {}) as Dictionary).get("stance", "")) == "work":
		leave = LEGS   # at work the fitted stance has the legs (WorkFit)
	var length := float(s.get("motion_len", 0.5))
	var w := ActionMotions.transition_weight(float(s.get("motion_t", 0.0)) * length, length) if motion != "" else 1.0
	if s.has("blend_left"):
		s["blend_left"] = float(s["blend_left"]) - delta
		w = clampf(1.0 - float(s["blend_left"]) / WRAP_S, 0.0, 1.0)
		if w >= 1.0:
			s.erase("blend_left")
	# Head and back toward where they look, not while lying, climbing or swimming.
	var still := not asleep and tilt <= 0.01 and str((s["rig"] as Dictionary).get("stance", "")) != "climb"
	var want := LookPitch.of(authority, int(s.get("pid", -1))) if still and authority != null else 0.0
	s["pitch"] = lerpf(float(s.get("pitch", 0.0)), want, clampf(delta * float((GameData.motions().get("look_lean", {}) as Dictionary).get("ease", 8.0)), 0.0, 1.0))
	var at_work := 1.0 if not asleep and str((s["rig"] as Dictionary).get("stance", "")) == "work" else 0.0
	var worked := move_toward(float(s.get("work_w", 0.0)), at_work, delta / maxf(0.01, float(PlayerRig.cfg().get("transition_s", 0.24))))
	s["work_w"] = worked
	var add := LookPitch.lean(float(s["pitch"]))
	var turns: Dictionary = s.get("work_add", {})
	for j in turns:
		add[j] = (add.get(j, Vector3.ZERO) as Vector3) + (turns[j] as Vector3) * worked
	ActionMotions.pose(model, motion, float(s.get("motion_t", 0.0)), base, s.get("motion_from", {}), w, leave, add)
	if worked > 0.0:
		WorkFit.plant(model, worked)
	if w >= 1.0:
		s.erase("motion_from")
	return tilt


## The stance with the shield arm raised (data/motions.json "fp_guard" tp).
static func _guard_pose(base: Dictionary) -> Dictionary:
	var out := base.duplicate()
	var tp: Dictionary = (GameData.motions().get("fp_guard", {}) as Dictionary).get("tp", {})
	for j in tp:
		out[j] = FpHands._v(tp[j], out.get(j, Vector3.ZERO))
	return out


## A burning fire close enough to sit by (PlayerRig's fire_m).
func _near_fire(at: Vector3) -> bool:
	if authority == null or authority.entities == null:
		return false
	for e in authority.entities.within_xz(at, float(PlayerRig.cfg().get("fire_m", 3.0)), ["fire"]):
		if str(e.get("stage", "")) in Fires.BURNING or str(e.get("stage", "")) == "embers":
			return true
	return false


## In water deeper than chest height: swimming. Read only where the land
## is filled: reading it anywhere else made the land there on the spot, its
## region and all, to draw a player far away (a joined game drawing the host,
## up to 17 s of the join, 2026-12-28). Until then the body walks.
func _deep(at: Vector3) -> bool:
	if authority == null or authority.world == null:
		return false
	if not authority.world.filled.has(Vector2i(floori(at.x) >> 4, floori(at.z) >> 4)):
		return false
	var surface := Swimming.surface_at(authority.world, at)
	return surface != -INF and surface - at.y > float(Swimming.cfg()["chest_m"])


func _build(pid: int, p: Dictionary, inv: Dictionary, body: String, look: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Player%d" % pid
	root.add_to_group(PeopleLife.PLAYER_BODIES)   # a band's people look up at them
	var worn := Inventory.worn_ids(inv)
	worn["mats"] = Clothing.worn_materials(inv)
	worn["tints"] = PlayerModel.worn_tints(inv)
	worn["map"] = PlayerModel.hip_map_id(inv)   # the map slot's map at the hip (question 2145)
	var model := PlayerModel.build(worn, Callable(), body, look)
	root.add_child(model)
	var el: Node3D = model.get_node_or_null("hips/torso/shoulder_r/elbow_r")
	if el != null:
		# Held tools are modelled pointing ahead of the camera; turned so they
		# point forward out of the hanging hand.
		var hand := Node3D.new()
		hand.name = "held"
		hand.position = HELD_POS
		hand.rotation_degrees = HELD_ROT
		el.add_child(hand)
	var tag := Label3D.new()
	tag.text = str(p.get("name", "Player %d" % pid))
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 2.05, 0)
	tag.pixel_size = 0.004
	tag.font_size = 48
	tag.outline_size = 10
	tag.modulate = Maps.player_color(pid)
	tag.no_depth_test = false
	root.add_child(tag)
	ShotPrivacy.mark(tag)   # names are left out of bug report screenshots
	# What they do while an emote plays ("waves"), under their name.
	var says := Label3D.new()
	says.name = "says"
	says.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	says.position = Vector3(0, 1.9, 0)
	says.pixel_size = 0.0035
	says.font_size = 40
	says.outline_size = 8
	says.modulate = UiStyle.TEXT
	says.visible = false
	root.add_child(says)
	ShotPrivacy.mark(says)
	add_child(root)
	return root
