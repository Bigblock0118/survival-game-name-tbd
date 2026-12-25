class_name StartTips
extends RefCounted
## The tips a new world opens with, in the tips box at the top right
## (`HUD.tip`). They read as one plan for the first night, step by step, in
## the order the next-step hints (`ProgressHints`) and the guide's "Your first
## day" go: gather, first edges and tinder, the fire, then wood and sleep for
## the night (Block, 2026-12-25: the old tips were "too vague and don't start
## you directly towards first night survival").
##
## INTRO shows in every new world; STEPS only with Options → Gameplay "Tips
## at the start". The tips box holds 4 tips at once (`HUD.MAX_TIPS`), so the
## intro and the steps together must fit it, or the first would be pushed out
## before it is read. Each step stays a little longer than the one before, so
## they leave in order and the fire steps stay up longest.

const INTRO := ["Early spring, day 1. You have nothing, and the night will be near freezing: make a fire before dark and sleep beside it. Tab shows sunset; F1 the controls, G the field guide.", 40.0]

const STEPS := [
	["1. Gather: pick up 6 dry fallen sticks under the trees (E), then a rounded hammerstone and a chert stone from the stream bank (chert also lies on limestone hills). Hold E at the water to drink.", 50.0],
	["2. Edges and tinder: right-click the chert stone onto rock or the ground, press E, choose Sharp flakes and strike it with the hammerstone. Peel birch bark with a flake (left click), lay it down and press E to shred it into tinder.", 60.0],
	["3. Fire: lay a dry stick down, press E and make a Fire drill (2 dry sticks). Right-click the tinder onto the ground, add 3 or 4 sticks, then hold left click on it with the drill. Sticks burn out in minutes: knap a hand axe and cut raw timber from a dead fallen log to last the night.", 70.0],
]


## Show the start tips in the HUD's tips box: the intro, then the steps when
## `steps` is on (the "Tips at the start" option).
static func show(hud: HUD, steps: bool) -> void:
	hud.tip(str(INTRO[0]), float(INTRO[1]))
	if not steps:
		return
	for s in STEPS:
		hud.tip(str(s[0]), float(s[1]))
