class_name PeopleLife
extends RefCounted
## The small things that make a band's people look alive (asked for by Block,
## 2026-12-28): each breathes in their own time and blinks, turns their head
## to whoever is near, works at something with a prop in their hands, and has
## a soft shadow under their feet. PeopleViews keeps one state per person.
## Visual only: nothing here reads or changes game state beyond the entity it
## is drawing. Numbers in data/motions.json "camp_life".

## Which of a role's things a person is at: "" (nothing), a carried prop
## ("spear", "basket"), sitting with it laid by ("sit_spear", "sit_basket"),
## or work at the fire ("stir", "tend"). "sit" is plain sitting.
const ACTS := ["", "sit", "spear", "basket", "sit_spear", "sit_basket", "stir", "tend"]
const POSES := ["spear", "basket", "stir", "tend"]
## Joints a fire-feeding motion leaves to the crouch under it.
const LEGS := ["hips", "hip_l", "hip_r", "knee_l", "knee_r"]
const HAND := Vector3(0, -0.315, 0.005)   # the hand's middle under the elbow (PlayerModel)
const PLAYER_BODIES := "player_bodies"    # other players' bodies (RemotePlayers)
const _SHADOW_META := "people_shadow"


static func cfg() -> Dictionary:
	return (GameData.motions().get("camp_life", {}) as Dictionary)


static func _num(table: String, key: String, fallback: float) -> float:
	return float((cfg().get(table, {}) as Dictionary).get(key, fallback))


static func _vec(a: Variant, fallback: Vector3) -> Vector3:
	if not a is Array or (a as Array).size() != 3:
		return fallback
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## A fresh state for person `id`, their own idle rhythm and blinking.
static func new_state(id: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, "people_life"])
	return {"rng": rng, "act": "", "w": 0.0, "prop": null, "prop_act": "", "t": 0.0,
		"blink_in": rng.randf_range(0.0, _num("blink", "max_s", 6.0)), "blink_t": 99.0, "shut": 0.0,
		"look": Vector2.ZERO, "look_w": 0.0, "glance_s": 0.0, "glance": "ahead", "head_y": 1.6}


## Where in the breath person `id` starts (seconds), spread evenly so that
## people made one after another don't sway together.
static func idle_phase(id: int) -> float:
	var breath := float((PlayerRig.cfg().get("idle", {}) as Dictionary).get("breath_s", 4.0))
	return fposmod(float(id) * 0.6180339887, 1.0) * breath


## What person `e` is at: walking, or `fire_d` metres from their fire. It
## changes only with a new walk ("t0"), so every screen picks the same.
static func activity(e: Dictionary, walk: bool, fire_d: float) -> String:
	var roles: Dictionary = cfg().get("roles", {})
	var role := str(e.get("role", ""))
	var r: Dictionary = roles.get(role, cfg().get("default_role", {}))
	if bool(r.get("none", false)):
		return ""
	var carry := str(r.get("carry", ""))
	if walk:
		return carry
	if fire_d > _num("work", "sit_m", 2.2) or _turned_away(e):
		return carry
	var list: Array = r.get("fire", ["sit"])
	var pick := str(list[posmod(hash([int(e.get("id", 0)), int(float(e.get("t0", 0.0)) * 600.0)]), list.size())])
	if pick == "tend" and fire_d > _num("work", "tend_m", 1.8):
		pick = "sit"   # too far for the stick to reach
	if pick == "sit" and carry != "":
		return "sit_" + carry
	return pick


## True when they stand facing away from their fire (an angry band turns to
## face you), so they aren't working at it.
static func _turned_away(e: Dictionary) -> bool:
	var fire: Vector3 = e.get("fire", Vector3.INF)
	var at: Vector3 = e.get("to", e.get("pos", Vector3.ZERO))
	if fire == Vector3.INF or not e.has("face"):
		return false
	return absf(angle_difference(float(e["face"]), atan2(fire.x - at.x, fire.z - at.z))) > 0.6


## Move toward activity `want`: what they were at is put down before the
## next is taken up.
static func advance(s: Dictionary, want: String, delta: float) -> void:
	s["t"] = float(s["t"]) + delta
	if str(s["act"]) != want:
		s["w"] = maxf(0.0, float(s["w"]) - delta / 0.3) if str(s["act"]) in POSES else 0.0
		if float(s["w"]) <= 0.0:
			s["act"] = want
	else:
		s["w"] = minf(1.0, float(s["w"]) + delta / 0.5)


## Whether the rig may sit them down by the fire.
static func may_sit(s: Dictionary) -> bool:
	var a := str(s["act"])
	return a == "" or a.begins_with("sit")


## The rig's pose with the activity's laid over it: {"pose", "motion", "t",
## "leave"} for ActionMotions.pose.
static func pose(s: Dictionary, base: Dictionary) -> Dictionary:
	var act := str(s["act"])
	var out := {"pose": base, "motion": "", "t": 0.0, "leave": []}
	if not act in POSES:
		return out
	var p: Dictionary = (cfg().get("poses", {}) as Dictionary).get(act, {})
	var over := {}
	if bool(p.get("crouch", false)):
		over = PlayerRig.held("crouch")
	for j in p:
		if p[j] is Array:
			over[j] = _vec(p[j], Vector3.ZERO)
	var t := float(s["t"])
	if act == "stir":
		var turn := TAU * t / maxf(0.2, _num("work", "stir_s", 1.8))
		var reach := _num("work", "stir_deg", 7.0)
		over["shoulder_r"] = (over.get("shoulder_r", Vector3.ZERO) as Vector3) + Vector3(sin(turn) * reach, 0, cos(turn) * reach)
	elif act == "tend":
		var every := maxf(1.0, _num("work", "poke_s", 2.4))
		var poke := maxf(0.0, sin(fposmod(t, every) / every * TAU * 2.0))
		over["shoulder_r"] = (over.get("shoulder_r", Vector3.ZERO) as Vector3) + Vector3(-poke * _num("work", "poke_deg", 12.0), 0, 0)
		# Now and then they lay something on with the free hand's own motion.
		var feed := maxf(2.0, _num("work", "feed_s", 9.0))
		var into := fposmod(t, feed)
		var long := ActionMotions.duration("place", 0.8)
		if float(s["w"]) >= 1.0 and t > feed and into < long:
			out["motion"] = "place"
			out["t"] = into / long
			out["leave"] = LEGS
	var w := smoothstep(0.0, 1.0, float(s["w"]))
	var mixed := base.duplicate()
	for j in over:
		mixed[j] = (mixed.get(j, Vector3.ZERO) as Vector3).lerp(over[j], w)
	out["pose"] = mixed
	return out


# --- the head -----------------------------------------------------------------

## Pick what to look at and turn the head toward it, after the body is posed.
## `root_at` is where they stand, `eyes` the players' eyes, `others` the other
## people's heads, `busy` true while their eyes belong on their work.
static func turn_head(s: Dictionary, model: Node3D, e: Dictionary, root_at: Vector3, delta: float,
		eyes: Array, others: Array, walk: bool) -> void:
	var neck := _part(s, model, "neck", "hips/torso/neck")
	var torso := _part(s, model, "torso", "hips/torso")
	var hips := _part(s, model, "hips", "hips")
	if neck == null or torso == null or hips == null:
		return
	var head_y := 1.6 + hips.position.y - 0.94
	s["head_y"] = head_y
	var head := root_at + Vector3(0, head_y, 0)
	var target := Vector3.INF
	var best := _num("look", "player_m", 5.0)
	for p: Vector3 in eyes:
		var d := p.distance_to(head)
		if d < best:
			best = d
			target = p
	var max_yaw := deg_to_rad(_num("look", "yaw_deg", 70.0))
	if target != Vector3.INF and absf(_yaw_to(model, head, target)) > deg_to_rad(_num("look", "behind_deg", 120.0)):
		target = Vector3.INF   # right behind them: unseen
	if target == Vector3.INF:
		target = _glance(s, e, head, delta, others, walk)
	var want := Vector2.ZERO
	var on := 0.0
	if target != Vector3.INF:
		var d := target - head
		var up := atan2(d.y, maxf(0.1, Vector2(d.x, d.z).length()))
		var max_pitch := deg_to_rad(_num("look", "pitch_deg", 30.0))
		want = Vector2(clampf(_yaw_to(model, head, target), -max_yaw, max_yaw), clampf(up, -max_pitch, max_pitch))
		on = 1.0
	var k := 1.0 - exp(-_num("look", "turn", 6.0) * delta)
	if on > 0.0:
		s["look"] = (s["look"] as Vector2).lerp(want, k)
	s["look_w"] = lerpf(float(s["look_w"]), on, k)
	var w := float(s["look_w"])
	if w < 0.001:
		return
	var look: Vector2 = s["look"]
	# The neck takes out the body's own bend, so the eyes end up on the mark.
	neck.rotation.x = lerp_angle(neck.rotation.x, -look.y - torso.rotation.x, w)
	neck.rotation.y = lerp_angle(neck.rotation.y, look.x - torso.rotation.y - hips.rotation.y, w)


static func _yaw_to(model: Node3D, from: Vector3, to: Vector3) -> float:
	return angle_difference(model.rotation.y, atan2(to.x - from.x, to.z - from.z))


## With no player near: the fire, a neighbour or straight ahead, for a few
## seconds each. Vector3.INF for straight ahead.
static func _glance(s: Dictionary, e: Dictionary, head: Vector3, delta: float, others: Array, walk: bool) -> Vector3:
	var rng: RandomNumberGenerator = s["rng"]
	s["glance_s"] = float(s["glance_s"]) - delta
	if float(s["glance_s"]) <= 0.0:
		s["glance_s"] = rng.randf_range(_num("look", "glance_min_s", 2.5), _num("look", "glance_max_s", 6.0))
		var roll := rng.randf()
		s["glance"] = "fire" if roll < 0.35 else ("near" if roll < 0.7 else "ahead")
		if str(s["act"]) in ["stir", "tend"] and roll > 0.25:
			s["glance"] = "ahead"
	if walk:
		return Vector3.INF
	var target := Vector3.INF
	match str(s["glance"]):
		"fire":
			var fire: Vector3 = e.get("fire", Vector3.INF)
			if fire != Vector3.INF and fire.distance_to(head) < 7.0:
				target = fire + Vector3(0, 0.2, 0)
		"near":
			var best := _num("look", "near_m", 4.5)
			for p: Vector3 in others:
				var d := p.distance_to(head)
				if d > 0.05 and d < best:
					best = d
					target = p
	return target


# --- blinking -----------------------------------------------------------------

## Close and open the eyes: PlayerFace.set_blink, 0 open to 1 shut.
static func blink(s: Dictionary, model: Node3D, delta: float) -> void:
	var length := maxf(0.03, _num("blink", "len_s", 0.12))
	s["blink_in"] = float(s["blink_in"]) - delta
	s["blink_t"] = float(s["blink_t"]) + delta
	if float(s["blink_in"]) <= 0.0:
		var rng: RandomNumberGenerator = s["rng"]
		s["blink_in"] = rng.randf_range(_num("blink", "min_s", 3.0), _num("blink", "max_s", 6.0))
		s["blink_t"] = 0.0
	var into := float(s["blink_t"]) / length
	var shut := clampf((1.0 - absf(into * 2.0 - 1.0)) * 2.0, 0.0, 1.0) if into < 1.0 else 0.0
	if shut == float(s["shut"]):
		return
	s["shut"] = shut
	var face: GDScript = _blinker()
	if face != null:
		face.call("set_blink", model, shut)


## PlayerFace, once it can blink (it gets set_blink with the painted eyes,
## which may merge after this), else null.
static func _blinker() -> GDScript:
	if not Engine.has_meta("people_blinker"):
		var face: GDScript = load("res://scripts/player/player_face.gd")
		var can := false
		for m in face.get_script_method_list():
			can = can or str(m["name"]) == "set_blink"
		Engine.set_meta("people_blinker", {"face": face if can else null})
	return (Engine.get_meta("people_blinker") as Dictionary)["face"]


# --- props --------------------------------------------------------------------

## Take up or put down the activity's prop and hold it to the hands.
static func hold(s: Dictionary, model: Node3D, e: Dictionary) -> void:
	var act := str(s["act"])
	if act != str(s["prop_act"]):
		var old = s["prop"]
		if old != null and is_instance_valid(old):
			(old as Node3D).get_parent().remove_child(old)
			(old as Node3D).queue_free()
		s["prop_act"] = act
		s["prop"] = _build_prop(act, str(e.get("role", "")))
		if s["prop"] != null:
			model.add_child(s["prop"])
	if s["prop"] == null or not is_instance_valid(s["prop"]):
		return
	var prop := s["prop"] as Node3D
	var hand := _hand(s, model, "r")
	match act:
		"spear":
			# Butt on the ground while they stand; carried just clear of it walking.
			var clear := float(prop.get_meta("clear", 0.0))
			prop.position = Vector3(hand.x, -float(prop.get_meta("bottom", 0.0)) + clear, hand.z)
		"sit_spear":
			prop.position = Vector3(-0.55, -float(prop.get_meta("bottom", 0.0)) - 0.08, 0.1)
		"basket":
			var mid := (hand + _hand(s, model, "l")) * 0.5
			prop.position = mid - Vector3(0, 0.15, 0)
		"sit_basket":
			prop.position = Vector3(0.55, 0.0, 0.15)
		"stir":
			# The pot stands where it was; the stick goes from the hand into it.
			var pot := _vec((cfg().get("work", {}) as Dictionary).get("pot_at"), Vector3(-0.14, 0, 0.55))
			(prop.get_node("pot") as Node3D).position = pot
			var turn := TAU * float(s["t"]) / maxf(0.2, _num("work", "stir_s", 1.8))
			_aim(prop.get_node("stick") as Node3D, hand, pot + Vector3(sin(turn) * 0.05, 0.12, cos(turn) * 0.05), true)
		"tend":
			var fire: Vector3 = e.get("fire", Vector3.INF)
			var at: Vector3 = e.get("to", e.get("pos", Vector3.ZERO))
			var d := Vector2(fire.x - at.x, fire.z - at.z).length() if fire != Vector3.INF else 1.4
			_aim(prop.get_node("stick") as Node3D, hand, Vector3(0, 0.12, d), false)
	prop.visible = not act in ["stir", "tend"] or float(s["w"]) > 0.6


static func _build_prop(act: String, role: String) -> Node3D:
	var props: Dictionary = cfg().get("props", {})
	match act:
		"spear", "sit_spear":
			var r: Dictionary = (cfg().get("roles", {}) as Dictionary).get(role, {})
			var model := HeldModels.build(str(r.get("spear", props.get("spear", "stone_tipped_spear"))), PlayerModel.material)
			if model == null:
				return null
			model.rotation = Vector3.ZERO
			var holder := Node3D.new()
			holder.add_child(model)
			holder.set_meta("bottom", _bottom(model, Transform3D.IDENTITY, 0.0))
			holder.set_meta("clear", 0.0)
			return holder
		"basket", "sit_basket":
			var mesh := VoxelItems.mesh(str(props.get("basket", "grass_basket")))
			if mesh == null:
				return null
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			return mi
		"stir", "tend":
			var work := Node3D.new()
			var stick := Node3D.new()
			stick.name = "stick"
			var long := _num("work", "stir_stick_m" if act == "stir" else "poke_stick_m", 0.6)
			HeldModels.seg(stick, Vector3.ZERO, Vector3(0, long, 0), 0.014, 0.011,
				PlayerModel.material(HeldModels.PEELED if act == "stir" else HeldModels.SCORCHED), 6)
			stick.set_meta("long", long)
			work.add_child(stick)
			if act == "stir":
				var mesh := VoxelItems.mesh(str(props.get("pot", "clay_pot")))
				var pot := MeshInstance3D.new()
				pot.name = "pot"
				pot.mesh = mesh
				work.add_child(pot)
			return work
	return null


## Lay a stick from the hand toward `to`; `reach` stretches it to get there.
static func _aim(stick: Node3D, from: Vector3, to: Vector3, reach: bool) -> void:
	var d := to - from
	if d.length() < 0.01:
		return
	var basis := Basis(Quaternion(Vector3.UP, d.normalized()))
	if reach:
		basis = basis * Basis.from_scale(Vector3(1.0, d.length() / maxf(0.05, float(stick.get_meta("long", 1.0))), 1.0))
	stick.transform = Transform3D(basis, from)


## The lowest point of a model's meshes in its parent's space.
static func _bottom(n: Node, t: Transform3D, low: float) -> float:
	if n is Node3D:
		t = t * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		low = minf(low, (t * (n as MeshInstance3D).mesh.get_aabb()).position.y)
	for c in n.get_children():
		low = _bottom(c, t, low)
	return low


## Where a hand is, in the model's own space.
static func _hand(s: Dictionary, model: Node3D, side: String) -> Vector3:
	var el := _part(s, model, "elbow_" + side, "hips/torso/shoulder_%s/elbow_%s" % [side, side])
	if el == null:
		return Vector3(-0.26 if side == "r" else 0.26, 1.0, 0.3)
	var at := HAND
	var n: Node3D = el
	while n != null and n != model:
		at = n.transform * at
		n = n.get_parent() as Node3D
	return at


static func _part(s: Dictionary, model: Node3D, key: String, path: String) -> Node3D:
	var k := "part_" + key
	if not s.has(k):
		s[k] = model.get_node_or_null(path)
	var n = s[k]
	return n as Node3D if n != null and is_instance_valid(n) else null


# --- the shadow ---------------------------------------------------------------

## A soft round shadow on the ground under their feet: one mesh and one
## material for everyone.
static func shadow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "foot_shadow"
	mi.mesh = _shadow_mesh()
	mi.position.y = 0.015
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = _num("shadow", "far_m", 35.0)
	return mi


## Wider under someone sitting or crouching.
static func spread_shadow(s: Dictionary, model: Node3D, mi: Node3D) -> void:
	var hips := _part(s, model, "hips", "hips")
	if hips == null:
		return
	var low := clampf((0.94 - hips.position.y) / 0.7, 0.0, 1.0)
	var wide := 1.0 + low * (_num("shadow", "sit_wide", 1.5) - 1.0)
	mi.scale = Vector3(wide, 1.0, wide)


static func _shadow_mesh() -> Mesh:
	if Engine.has_meta(_SHADOW_META):
		return Engine.get_meta(_SHADOW_META)
	var g := Gradient.new()
	var a := _num("shadow", "alpha", 0.35)
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, a), Color(0, 0, 0, a * 0.7), Color(0, 0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.render_priority = -1
	var r := _num("shadow", "radius_m", 0.38)
	var q := PlaneMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0)
	q.material = mat
	Engine.set_meta(_SHADOW_META, q)
	return q


## data/motions.json "camp_life" checks (ActionMotions.validate).
static func validate(c: Dictionary, errors: Array[String]) -> void:
	if c.is_empty():
		errors.append("motions.json: no camp_life")
		return
	var poses: Dictionary = c.get("poses", {})
	for name: String in poses:
		if not name in POSES:
			errors.append("motions.json: camp_life has unknown pose '%s'" % name)
		for j: String in (poses[name] as Dictionary):
			if j != "crouch" and j != "hips_pos" and not j in ActionMotions.JOINTS:
				errors.append("motions.json: camp_life pose %s names unknown joint '%s'" % [name, j])
	var roles: Dictionary = (c.get("roles", {}) as Dictionary).duplicate()
	roles["default_role"] = c.get("default_role", {})
	for name: String in roles:
		var r: Dictionary = roles[name]
		if not str(r.get("carry", "")) in ["", "spear", "basket"]:
			errors.append("motions.json: camp_life role %s carries unknown '%s'" % [name, str(r.get("carry", ""))])
		for a: Variant in r.get("fire", []):
			if not str(a) in ["sit", "stir", "tend"]:
				errors.append("motions.json: camp_life role %s has unknown fire work '%s'" % [name, str(a)])
		if r.has("spear") and GameData.item(str(r["spear"])).is_empty():
			errors.append("motions.json: camp_life role %s names unknown item '%s'" % [name, str(r["spear"])])
	for k: String in (c.get("props", {}) as Dictionary):
		if GameData.item(str(c["props"][k])).is_empty():
			errors.append("motions.json: camp_life props names unknown item '%s'" % str(c["props"][k]))
