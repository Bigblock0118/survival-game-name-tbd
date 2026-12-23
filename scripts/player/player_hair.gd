class_name PlayerHair
extends RefCounted
## The hair and beard on PlayerModel's head, by style (PlayerLook.STYLES,
## BEARDS; character customization, asked for by Block, 2026-12-23). Boxes
## merged into one mesh per part, in PlayerModel's chunky style, under the
## neck pivot: "hair" (every style), "long_hair" (the long style, the old
## female hair), "tail" (tied back) and "beard".
##
## short: the old male hair (cap, back, a lock before each ear, an uneven
## fringe). long: short plus hair to between the shoulder blades. tied: short
## without the side locks, gathered in a bun and a tail with a cord round it
## (no bun under a hat). cropped: a close cap only.


## Build the hair and beard under neck. hair and cord are materials; hy is
## the head centre's height on the neck, head its size.
static func build(neck: Node3D, hair: Material, cord: Material, style: String, beard: String,
		hy: float, head: Vector3, hatted := false) -> void:
	var top := hy + head.y * 0.5
	var hf := head.z * 0.5 + 0.01   # the face's z
	var hb: Array = []
	if style == "cropped":
		hb.append([Vector3(0, top + 0.006, 0.0), Vector3(head.x + 0.012, 0.024, head.z + 0.012)])
		hb.append([Vector3(0, hy + 0.05, -head.z * 0.5), Vector3(head.x + 0.012, head.y * 0.5, 0.016)])
		for sx: float in [-1.0, 1.0]:
			hb.append([Vector3(sx * (head.x * 0.5 + 0.004), hy + 0.08, -0.04), Vector3(0.014, head.y * 0.35, 0.16)])
		hb.append([Vector3(0, top - 0.012, hf - 0.008), Vector3(head.x + 0.008, 0.02, 0.022)])
	else:
		# Every face clear of the head's and each other's planes, or they
		# flicker (the hair flicker fix, pull request 542).
		hb.append([Vector3(0, top + 0.012, 0.005), Vector3(head.x + 0.02, 0.05, head.z + 0.02)])
		hb.append([Vector3(0, hy + 0.013, -head.z * 0.5 + 0.002), Vector3(head.x + 0.016, head.y * 0.82, 0.04)])
		hb.append([Vector3(0, top - 0.025, hf - 0.007), Vector3(head.x + 0.016, 0.035, 0.03)])
		for sx: float in [-1.0, 1.0]:
			hb.append([Vector3(sx * (head.x * 0.5 + 0.006), hy + 0.05, -0.05), Vector3(0.022, head.y * 0.6, 0.18)])
			if style != "tied":
				hb.append([Vector3(sx * (head.x * 0.5 + 0.006), hy + 0.035, 0.065), Vector3(0.022, 0.13, 0.04)])   # lock before the ear
			hb.append([Vector3(sx * 0.1, top - 0.05, hf - 0.004), Vector3(0.06, 0.03, 0.03)])   # uneven fringe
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
	if beard == "short" or beard == "full":
		var full := beard == "full"
		var bb: Array = []
		bb.append([Vector3(0, hy - 0.07, hf + 0.012), Vector3(0.13, 0.022, 0.02)])   # moustache
		bb.append([Vector3(0, hy - 0.11, hf + 0.006), Vector3(head.x * 0.78, 0.065, 0.024)])   # chin
		for sx: float in [-1.0, 1.0]:
			bb.append([Vector3(sx * (head.x * 0.5 + 0.004), hy - 0.072, 0.05), Vector3(0.014, 0.13, 0.13)])   # along the jaw, clear of the side hair
		if full:
			bb.append([Vector3(0, hy - 0.17, hf - 0.004), Vector3(head.x * 0.82, 0.08, 0.05)])
			bb.append([Vector3(0, hy - 0.22, hf - 0.03), Vector3(head.x * 0.62, 0.07, 0.07)])
		PlayerModel.merged(neck, "beard", bb, hair)
