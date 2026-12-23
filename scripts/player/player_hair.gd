class_name PlayerHair
extends RefCounted
## The hair and beard on PlayerModel's head, by style (PlayerLook.STYLES,
## BEARDS; character customization, asked for by Block, 2026-12-23, with more
## beards and styles, "especially a long shaggy beard"). Boxes merged into one
## mesh per part, in PlayerModel's chunky style, under the neck pivot: "hair"
## (every style), "long_hair" (the long style, the old female hair), "tail"
## (tied back), "braids", "knot" (top knot) and "beard".
##
## short: the old male hair (cap, back, a lock before each ear, an uneven
## fringe). long: short plus hair to between the shoulder blades. tied: short
## without the side locks, gathered in a bun and a tail with a cord round it
## (no bun under a hat). cropped: a close cap only. shaggy: thick and uneven,
## over the ears and down to the nape, ragged at every edge. braids: tied's
## head with two braids down the back, tied off. topknot: cropped with a knot
## on the crown tied with a cord (none under a hat). shaved: a close stubble.
##
## Beards: stubble, moustache (drooping at the ends), goatee, short, full,
## and the long shaggy beard: full, then hanging to the chest in ragged locks.
## Every face sits clear of the head's and each other's planes, or they
## flicker (the hair flicker fix, pull request 542; checked by
## smoke_player_look's _check_head_faces over every style and beard).


## Build the hair and beard under neck. hair, cord and stubble are
## materials; hy is the head centre's height on the neck, head its size.
static func build(neck: Node3D, hair: Material, cord: Material, style: String, beard: String,
		hy: float, head: Vector3, hatted := false, stubble: Material = null, jaw_out := 0.0, chin_down := 0.0) -> void:
	if stubble == null:
		stubble = hair
	var top := hy + head.y * 0.5
	var hf := head.z * 0.5 + 0.01   # the face's z
	var hb: Array = []
	match style:
		"cropped", "topknot":
			_cropped(hb, hy, head, top, hf)
		"shaggy":
			_shaggy(hb, hy, head, top, hf)
		"shaved":
			_shaved(neck, stubble, hy, head, top)
		_:
			_short(hb, hy, head, top, hf, style == "short" or style == "long")
	if not hb.is_empty():
		PlayerModel.merged(neck, "hair", hb, hair)
	if style == "long":
		# Falls behind the neck to between the shoulder blades.
		var long := PlayerModel.pivot(neck, "long_hair", Vector3.ZERO)
		var lb: Array = []
		lb.append([Vector3(0, hy - 0.2, -0.15), Vector3(0.26, 0.34, 0.05)])
		for sx: float in [-1.0, 1.0]:
			lb.append([Vector3(sx * (head.x * 0.5 + 0.008), hy - 0.06, -0.03), Vector3(0.024, 0.2, 0.16)])
		PlayerModel.merged(long, "long", lb, hair)
	elif style == "tied":
		var back := -head.z * 0.5 - 0.02
		var tb: Array = []
		if not hatted:
			tb.append([Vector3(0, hy + 0.07, back - 0.03), Vector3(0.1, 0.09, 0.07)])   # bun
		tb.append([Vector3(0, hy - 0.1, back - 0.012), Vector3(0.07, 0.24, 0.045)])   # tail
		PlayerModel.merged(neck, "tail", tb, hair)
		PlayerModel.box(neck, Vector3(0, hy + 0.0, back - 0.012), Vector3(0.08, 0.025, 0.055), cord)
	elif style == "braids":
		_braids(neck, hair, cord, hy)
	elif style == "topknot" and not hatted:
		PlayerModel.merged(neck, "knot", [[Vector3(0, top + 0.055, -0.02), Vector3(0.085, 0.075, 0.085)]], hair)
		PlayerModel.box(neck, Vector3(0, top + 0.03, -0.02), Vector3(0.095, 0.022, 0.095), cord)
	if beard == "stubble":
		_stubble(neck, stubble, hy, head, hf, jaw_out, chin_down)
	elif beard != "none" and beard in PlayerLook.BEARDS:
		var bb: Array = []
		_beard(bb, beard, hy, head, hf, jaw_out, chin_down)
		PlayerModel.merged(neck, "beard", bb, hair)


## The old male hair: cap, back, sides, an uneven fringe and (locks) a lock
## before each ear.
static func _short(hb: Array, hy: float, head: Vector3, top: float, hf: float, locks: bool) -> void:
	hb.append([Vector3(0, top + 0.012, 0.005), Vector3(head.x + 0.02, 0.05, head.z + 0.02)])
	hb.append([Vector3(0, hy + 0.013, -head.z * 0.5 + 0.002), Vector3(head.x + 0.016, head.y * 0.82, 0.04)])
	hb.append([Vector3(0, top - 0.025, hf - 0.007), Vector3(head.x + 0.016, 0.035, 0.03)])
	for sx: float in [-1.0, 1.0]:
		hb.append([Vector3(sx * (head.x * 0.5 + 0.006), hy + 0.05, -0.05), Vector3(0.022, head.y * 0.6, 0.18)])
		if locks:
			hb.append([Vector3(sx * (head.x * 0.5 + 0.006), hy + 0.035, 0.065), Vector3(0.022, 0.13, 0.04)])   # lock before the ear
		hb.append([Vector3(sx * 0.1, top - 0.05, hf - 0.004), Vector3(0.06, 0.03, 0.03)])   # uneven fringe


static func _cropped(hb: Array, hy: float, head: Vector3, top: float, hf: float) -> void:
	hb.append([Vector3(0, top + 0.006, 0.0), Vector3(head.x + 0.012, 0.024, head.z + 0.012)])
	hb.append([Vector3(0, hy + 0.05, -head.z * 0.5), Vector3(head.x + 0.012, head.y * 0.5, 0.016)])
	for sx: float in [-1.0, 1.0]:
		hb.append([Vector3(sx * (head.x * 0.5 + 0.004), hy + 0.08, -0.04), Vector3(0.014, head.y * 0.35, 0.16)])
	hb.append([Vector3(0, top - 0.012, hf - 0.008), Vector3(head.x + 0.008, 0.02, 0.022)])


## Thick, uneven hair over the ears and down to the nape, ragged at the fringe,
## the sides and the back.
static func _shaggy(hb: Array, hy: float, head: Vector3, top: float, hf: float) -> void:
	hb.append([Vector3(0, top + 0.012, 0.005), Vector3(head.x + 0.02, 0.05, head.z + 0.02)])
	hb.append([Vector3(0, hy - 0.02, -head.z * 0.5 - 0.002), Vector3(head.x + 0.026, 0.3, 0.044)])
	var back_x := [-0.1, -0.035, 0.03, 0.095]
	var back_h := [0.07, 0.1, 0.06, 0.09]
	for i in back_x.size():
		var h: float = back_h[i]
		hb.append([Vector3(back_x[i], hy - 0.16 - h * 0.5, -0.137 - i * 0.003), Vector3(0.055, h, 0.04)])
	for sx: float in [-1.0, 1.0]:
		hb.append([Vector3(sx * (head.x * 0.5 + 0.011), hy - 0.01, -0.035), Vector3(0.03, 0.25, 0.19)])   # over the ear
		hb.append([Vector3(sx * (head.x * 0.5 + 0.01), hy + 0.02, 0.07), Vector3(0.024, 0.16, 0.05)])   # lock before the ear
		hb.append([Vector3(sx * (head.x * 0.5 + 0.012), hy - 0.165, -0.09), Vector3(0.026, 0.06, 0.05)])
		hb.append([Vector3(sx * (head.x * 0.5 + 0.0105), hy - 0.155, -0.02), Vector3(0.024, 0.04, 0.05)])
	var fx := [-0.105, -0.05, 0.005, 0.06, 0.112]
	var fl := [0.05, 0.075, 0.04, 0.07, 0.045]
	for i in fx.size():
		var l: float = fl[i]
		hb.append([Vector3(fx[i], top - 0.008 - l * 0.5, hf - 0.006 - i * 0.0008), Vector3(0.048, l, 0.03)])


## A close stubble over the crown, back and sides, in its own material.
static func _shaved(neck: Node3D, stubble: Material, hy: float, head: Vector3, top: float) -> void:
	var sb: Array = []
	sb.append([Vector3(0, top + 0.003, 0.01), Vector3(head.x + 0.006, 0.008, head.z + 0.006)])
	sb.append([Vector3(0, hy + 0.06, -head.z * 0.5 + 0.007), Vector3(head.x + 0.006, 0.14, 0.006)])
	sb.append([Vector3(0, top - 0.017, head.z * 0.5 + 0.011), Vector3(head.x + 0.004, 0.03, 0.006)])   # the hairline
	for sx: float in [-1.0, 1.0]:
		sb.append([Vector3(sx * (head.x * 0.5 + 0.004), hy + 0.08, -0.03), Vector3(0.006, 0.12, 0.16)])
	PlayerModel.merged(neck, "hair", sb, stubble)


## Two braids down the back, each in alternating plaits, tied off with cord.
static func _braids(neck: Node3D, hair: Material, cord: Material, hy: float) -> void:
	var bb: Array = []
	for sx: float in [-1.0, 1.0]:
		for k in 6:
			var even := k % 2 == 0
			bb.append([Vector3(sx * 0.07, hy - 0.08 - k * 0.055, -0.165),
				Vector3(0.052 if even else 0.044, 0.057, 0.046 if even else 0.04)])
		bb.append([Vector3(sx * 0.07, hy - 0.41, -0.165), Vector3(0.046, 0.04, 0.042)])   # the end below the tie
		PlayerModel.box(neck, Vector3(sx * 0.07, hy - 0.385, -0.165), Vector3(0.056, 0.02, 0.05), cord)
	PlayerModel.merged(neck, "braids", bb, hair)


## A close stubble on the lip, chin, jaw and under the chin.
static func _stubble(neck: Node3D, stubble: Material, hy: float, head: Vector3, hf: float, jaw_out := 0.0, chin_down := 0.0) -> void:
	var sb: Array = []
	sb.append([Vector3(0, hy - 0.07, hf + 0.003), Vector3(0.12, 0.02, 0.006)])   # lip
	sb.append([Vector3(0, hy - 0.1155, hf + 0.002), Vector3(head.x * 0.8, 0.061, 0.006)])   # chin
	sb.append([Vector3(0, hy - 0.146 - chin_down, 0.07), Vector3(head.x * 0.8, 0.006, 0.14)])   # under the chin (a long chin's)
	for sx: float in [-1.0, 1.0]:
		sb.append([Vector3(sx * (head.x * 0.5 + 0.002 + jaw_out), hy - 0.093, 0.06), Vector3(0.006, 0.1, 0.16)])   # jaw (a square one's)
	PlayerModel.merged(neck, "beard", sb, stubble)


static func _beard(bb: Array, beard: String, hy: float, head: Vector3, hf: float, jaw_out := 0.0, chin_down := 0.0) -> void:
	match beard:
		"moustache":
			bb.append([Vector3(0, hy - 0.07, hf + 0.012), Vector3(0.13, 0.022, 0.02)])
			for sx: float in [-1.0, 1.0]:
				bb.append([Vector3(sx * 0.07, hy - 0.09, hf + 0.011), Vector3(0.025, 0.05, 0.016)])   # drooping ends
		"goatee":
			bb.append([Vector3(0, hy - 0.07, hf + 0.012), Vector3(0.13, 0.022, 0.02)])
			bb.append([Vector3(0, hy - 0.125, hf + 0.006), Vector3(0.09, 0.1, 0.026)])   # chin tuft
		"short", "full":
			bb.append([Vector3(0, hy - 0.07, hf + 0.012), Vector3(0.13, 0.022, 0.02)])   # moustache
			bb.append([Vector3(0, hy - 0.11 - chin_down * 0.5, hf + 0.006), Vector3(head.x * 0.78, 0.065 + chin_down, 0.024)])   # chin (a long one's)
			for sx: float in [-1.0, 1.0]:
				bb.append([Vector3(sx * (head.x * 0.5 + 0.004 + jaw_out), hy - 0.072, 0.05), Vector3(0.014, 0.13, 0.13)])   # along the jaw, clear of the side hair
			if beard == "full":
				bb.append([Vector3(0, hy - 0.17, hf - 0.004), Vector3(head.x * 0.82, 0.08, 0.05)])
				bb.append([Vector3(0, hy - 0.22, hf - 0.03), Vector3(head.x * 0.62, 0.07, 0.07)])
		"shaggy":
			# Full and thick, then hanging to the chest in ragged locks.
			bb.append([Vector3(0, hy - 0.068, hf + 0.014), Vector3(0.15, 0.026, 0.022)])   # moustache
			for sx: float in [-1.0, 1.0]:
				bb.append([Vector3(sx * 0.075, hy - 0.1, hf + 0.012), Vector3(0.03, 0.06, 0.02)])   # its drooping ends
				bb.append([Vector3(sx * (head.x * 0.5 + 0.006 + jaw_out), hy - 0.08, 0.05), Vector3(0.018, 0.15, 0.13)])   # along the jaw
				bb.append([Vector3(sx * 0.105, hy - 0.29, hf - 0.02), Vector3(0.04, 0.11, 0.05)])   # side locks
			bb.append([Vector3(0, hy - 0.12, hf + 0.008), Vector3(head.x * 0.86, 0.09, 0.03)])   # cheeks and chin
			bb.append([Vector3(0, hy - 0.2, hf - 0.01), Vector3(head.x * 0.8, 0.11, 0.08)])   # under the chin
			bb.append([Vector3(0, hy - 0.305, hf), Vector3(head.x * 0.72, 0.15, 0.07)])   # hanging
			var tl := [0.05, 0.09, 0.12, 0.15, 0.11, 0.08, 0.05]
			for i in tl.size():
				var l: float = tl[i]
				bb.append([Vector3(-0.09 + i * 0.03, hy - 0.37 - l * 0.5, hf - 0.005 + i * 0.0015), Vector3(0.026, l, 0.05)])   # ragged tips
