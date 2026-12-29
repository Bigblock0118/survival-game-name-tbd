class_name LandModels
extends RefCounted
## The small-voxel models of the land animals Kyle picked (2026-12-28; docs/design/more-wild-animals.md): which look an
## animal wears, how it moves, and the poses that aren't a walk (wings spread
## in the air, a squirrel head up on a trunk). The shapes are sculpted by
## tools/animals/land_animals_voxel.py into assets/models/land; SeaModels reads
## and draws them like the sea's. Look only; nothing here touches game state.

const DIR := "res://assets/models/land/"
## As SeaModels.RIG: gait, metres a stride, the phase of each leg.
const RIG := {
	"raven": ["bird", 0.3, [0.0, PI]],
	"white_tailed_eagle": ["bird", 0.45, [0.0, PI]],
	"adder": ["snake", 0.35],
	"wolverine": ["quad", 0.75, [0.0, PI, PI, 0.0]],
	"pine_marten": ["bound", 0.6, [0.0, 0.4, PI, PI + 0.4]],
	"mountain_hare": ["bound", 0.8, [0.0, 0.4, PI, PI + 0.4]],
	"mountain_hare_white": ["bound", 0.8, [0.0, 0.4, PI, PI + 0.4]],
	"red_squirrel": ["bound", 0.35, [0.0, 0.4, PI, PI + 0.4]],
	"pond_turtle": ["quad", 0.12, [0.0, PI, PI, 0.0]],
}
## Species whose pose follows their state each frame (`pose`).
const POSED := ["raven", "white_tailed_eagle", "red_squirrel", "pine_marten"]
## Flown high over the player, so always seen from afar: these keep their
## moving parts at any distance (AnimalFar), as only a few are ever about.
const FLIERS := ["raven", "white_tailed_eagle"]


## The model an animal or carcass wears: its species', or its winter coat's.
static func look(e: Dictionary) -> String:
	var sp := str(e.get("species", ""))
	if bool(e.get("white", false)) and RIG.has(sp + "_white"):
		return sp + "_white"
	return sp


## Set the rig's pose from the animal's state (EntityViews, each frame).
static func pose(rig: AnimalRig, e: Dictionary) -> void:
	rig.flying = WildFliers.in_air(e)
	rig.climbing = Climbers.on_trunk(e)
