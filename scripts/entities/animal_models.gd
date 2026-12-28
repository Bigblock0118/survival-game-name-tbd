class_name AnimalModels
extends RefCounted

## Wildlife models, built from boxes in real metres in a chunky pixel style
## (Block's animal reference sheet, 2026-12-18). A model faces +Z with its
## feet at y 0 (a fish is centred on y 0, its swimming depth). Each species
## has its own pixel coat in the texture array (surface.coat_<species>, made
## by the generator's animal_coats.py: 4-pixel cells, so a tile is a 16 x 16
## grid); markings (bibs, socks, rump patches, wing bars, fins) are their own
## boxes in surface.pix, a neutral light mottle tinted per part, and a
## skinned or plucked carcass shows surface.flesh. Everything goes through
## surface_textured.gdshader; only eyes and noses are flat colours.
##
## build(e) takes an "animal" entity (live model with an AnimalRig that moves
## the legs, head and tail from how fast EntityViews moves it) or a
## "carcass" entity (lying on its side; skinned or plucked once its first
## butchery step is done, smaller once gutted, darker as it goes off).

const SURFACE_SHADER := "res://scripts/entities/surface_textured.gdshader"
const META := "survival_animal_model_materials"
const JELLY_SHADER := preload("res://scripts/entities/jelly.gdshader")
const PIX := "surface.pix"
## surface.pix averages about this grey, so part colours are divided by it.
const PIX_MEAN := 0.87
## Coats and LOOK colours are given as they should look; the game's daylight
## shows a surface about this much brighter, so tints are scaled by it.
const SEEN := 0.66
const SPECIES := ["hare", "grouse", "trout", "wolf", "pike", "perch", "eel", "duck", "goose", "beaver",
	"red_deer", "roe_deer", "boar", "fox", "goat", "sheep", "badger", "bear", "aurochs",
	"cod", "herring", "flounder", "edible_crab", "lobster",
	"salmon", "grayling", "roach", "bream", "tench", "burbot",
	"arctic_char", "chub", "dace", "minnow", "bullhead", "barbel", "rudd", "sturgeon", "eider", "gull", "puffin",
	"sand_eel", "stickleback", "sand_goby", "hermit_crab",   # ShoreLifeModels
	"harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "grey_seal", "harbour_seal", "walrus", "eurasian_otter", "orca", "lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus", "elk", "lynx", "capercaillie",
	"mute_swan", "young_mullet"]
## Drawn centred on y 0 at their swimming depth (or a hand over the sea bed:
## bottom species), like the fish; the crabs, lobster and flounder lie flat
## as carcasses instead of on their side.
const SWIMMERS := ["trout", "pike", "perch", "eel", "cod", "herring", "flounder", "edible_crab", "lobster",
	"orca", "lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"salmon", "grayling", "roach", "bream", "tench", "burbot",
	"harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale",
	"arctic_char", "chub", "dace", "minnow", "bullhead", "barbel", "rudd", "sturgeon", "young_mullet",
	"sand_eel", "stickleback", "sand_goby", "hermit_crab"]
## The stranded whale lies belly down on the beach, as they wash up.
const LIE_FLAT := ["flounder", "edible_crab", "lobster", "minke_whale", "common_stingray", "curled_octopus", "sand_goby", "hermit_crab"]

## Per species: the size of one coat pixel in metres (bigger animals have
## bigger pixels, like the reference models), the flat colour shown when the
## texture is missing, and the colours of its marking roles (pale: belly,
## muzzle, throat; dark: tips, socks, wings, fins; plus species extras).
const LOOK := {
	"hare": {"px": 0.016, "flat": Color(0.55, 0.47, 0.36),
		"pale": Color(0.82, 0.74, 0.62), "dark": Color(0.16, 0.13, 0.11), "white": Color(0.92, 0.9, 0.86)},
	"grouse": {"px": 0.012, "flat": Color(0.4, 0.32, 0.24),
		"pale": Color(0.78, 0.72, 0.62), "dark": Color(0.3, 0.22, 0.15)},
	"trout": {"px": 0.008, "flat": Color(0.62, 0.52, 0.24),
		"pale": Color(0.88, 0.8, 0.56), "dark": Color(0.5, 0.42, 0.2)},
	"wolf": {"px": 0.032, "flat": Color(0.48, 0.46, 0.42),
		"pale": Color(0.8, 0.75, 0.66), "dark": Color(0.22, 0.21, 0.2)},
	"pike": {"px": 0.016, "flat": Color(0.38, 0.44, 0.18),
		"pale": Color(0.84, 0.82, 0.6), "dark": Color(0.3, 0.34, 0.14)},
	"perch": {"px": 0.007, "flat": Color(0.56, 0.58, 0.26),
		"pale": Color(0.86, 0.84, 0.62), "dark": Color(0.24, 0.28, 0.12), "fin": Color(0.86, 0.32, 0.12)},
	"eel": {"px": 0.01, "flat": Color(0.3, 0.28, 0.16),
		"pale": Color(0.74, 0.68, 0.46), "dark": Color(0.18, 0.16, 0.1)},
	"duck": {"px": 0.015, "flat": Color(0.62, 0.6, 0.56),
		"pale": Color(0.86, 0.84, 0.8), "dark": Color(0.26, 0.22, 0.2), "chest": Color(0.4, 0.24, 0.16),
		"head": Color(0.1, 0.4, 0.2), "white": Color(0.94, 0.94, 0.92), "speculum": Color(0.18, 0.24, 0.6)},
	"goose": {"px": 0.02, "flat": Color(0.5, 0.47, 0.42),
		"pale": Color(0.84, 0.81, 0.76), "dark": Color(0.33, 0.3, 0.27), "white": Color(0.93, 0.92, 0.9)},
	# The lagoons' own (Kyle, 2026-12-28): the mute swan and the young grey mullet.
	"mute_swan": {"px": 0.025, "flat": Color(0.95, 0.95, 0.93),
		"pale": Color(0.97, 0.97, 0.95), "dark": Color(0.1, 0.1, 0.1), "bill": Color(0.9, 0.46, 0.16)},
	"young_mullet": {"px": 0.004, "flat": Color(0.62, 0.66, 0.66),
		"pale": Color(0.88, 0.9, 0.88), "dark": Color(0.34, 0.4, 0.42)},
	# Seabirds of the islands (Kyle, question 3510, 2026-12-23): the common
	# eider (the hen's coat is her barred brown; the drake white and black
	# with a green nape), the herring gull (white with a grey back and black
	# wingtips) and the puffin (black back, white face and front).
	"eider": {"px": 0.015, "flat": Color(0.5, 0.36, 0.22),
		"pale": Color(0.62, 0.48, 0.32), "dark": Color(0.1, 0.1, 0.1), "white": Color(0.95, 0.94, 0.9),
		"nape": Color(0.62, 0.78, 0.52), "chest": Color(0.93, 0.86, 0.72)},
	"gull": {"px": 0.015, "flat": Color(0.95, 0.95, 0.94),
		"pale": Color(0.96, 0.96, 0.95), "dark": Color(0.08, 0.08, 0.09), "grey": Color(0.66, 0.7, 0.74)},
	"puffin": {"px": 0.01, "flat": Color(0.1, 0.1, 0.11),
		"pale": Color(0.95, 0.95, 0.93), "dark": Color(0.08, 0.08, 0.09), "face": Color(0.86, 0.86, 0.84)},
	"beaver": {"px": 0.026, "flat": Color(0.5, 0.27, 0.14),
		"pale": Color(0.78, 0.62, 0.46), "dark": Color(0.2, 0.16, 0.14), "white": Color(0.95, 0.93, 0.84)},
	"red_deer": {"px": 0.05, "flat": Color(0.6, 0.3, 0.15),
		"pale": Color(0.86, 0.78, 0.64), "dark": Color(0.18, 0.13, 0.11)},
	"roe_deer": {"px": 0.035, "flat": Color(0.65, 0.35, 0.16),
		"pale": Color(0.88, 0.8, 0.68), "dark": Color(0.17, 0.12, 0.1), "white": Color(0.95, 0.93, 0.88)},
	"boar": {"px": 0.04, "flat": Color(0.28, 0.21, 0.15),
		"pale": Color(0.4, 0.31, 0.23), "dark": Color(0.14, 0.11, 0.09)},
	"fox": {"px": 0.022, "flat": Color(0.8, 0.36, 0.12),
		"pale": Color(0.95, 0.92, 0.86), "dark": Color(0.1, 0.08, 0.07)},
	# Q333 (Block, 2026-12-18): wild goat (grey-brown, dark stripe and beard)
	# and wild sheep (a mouflon: red-brown, pale saddle, muzzle and belly).
	"goat": {"px": 0.03, "flat": Color(0.48, 0.41, 0.32),
		"pale": Color(0.78, 0.72, 0.62), "dark": Color(0.2, 0.17, 0.14)},
	"sheep": {"px": 0.03, "flat": Color(0.58, 0.37, 0.22),
		"pale": Color(0.9, 0.86, 0.78), "dark": Color(0.2, 0.15, 0.12)},
	# Hive raiders (Block, 2026-12-21): the badger, grizzled grey with a black
	# and white striped face and black legs; the brown bear, dark brown with
	# a paler muzzle.
	"badger": {"px": 0.02, "flat": Color(0.52, 0.51, 0.48),
		"pale": Color(0.93, 0.92, 0.88), "dark": Color(0.09, 0.08, 0.08)},
	"bear": {"px": 0.05, "flat": Color(0.36, 0.25, 0.16),
		"pale": Color(0.6, 0.46, 0.32), "dark": Color(0.16, 0.11, 0.08)},
	# The aurochs (asked for by Kyle, 2026-12-23): black-brown, a pale stripe
	# down the spine, a pale ring round the muzzle, long pale horns, dark tips.
	"aurochs": {"px": 0.06, "flat": Color(0.16, 0.12, 0.1),
		"pale": Color(0.78, 0.7, 0.56), "dark": Color(0.08, 0.07, 0.06), "horn": Color(0.86, 0.8, 0.66)},
	# Cattle bred from aurochs (CattleModels): one pale coat, tinted.
	"cattle": {"px": 0.05, "flat": Color(0.8, 0.76, 0.7),
		"pale": Color(0.84, 0.72, 0.62), "dark": Color(0.12, 0.1, 0.09), "horn": Color(0.86, 0.8, 0.66)},
	# The taiga's animals (asked for by Kyle, 2026-12-24): the elk, dark
	# brown with pale grey-brown legs and palmate antlers; the lynx, sandy grey
	# with dark spots, a black-tipped stub tail and ear tufts; the
	# capercaillie cock, slate black with a green breast, white shoulder spot,
	# pale bill and red brow.
	"elk": {"px": 0.055, "flat": Color(0.24, 0.19, 0.15),
		"pale": Color(0.72, 0.66, 0.56), "dark": Color(0.12, 0.1, 0.08)},
	"lynx": {"px": 0.024, "flat": Color(0.62, 0.53, 0.42),
		"pale": Color(0.9, 0.86, 0.78), "dark": Color(0.1, 0.09, 0.08)},
	"capercaillie": {"px": 0.018, "flat": Color(0.17, 0.17, 0.18),
		"pale": Color(0.34, 0.32, 0.3), "dark": Color(0.08, 0.08, 0.09), "breast": Color(0.12, 0.3, 0.2),
		"white": Color(0.92, 0.92, 0.9)},
	# Sea life (asked for by Kyle, 2026-12-23): cod (olive-brown, speckled,
	# a pale lateral line and white belly), herring (blue-green back, silver
	# sides), flounder (mottled brown on top), the edible crab (red-brown
	# "pie crust" shell, black-tipped claws) and the lobster (blue-black,
	# rust-red antennae, cream underside).
	"cod": {"px": 0.014, "flat": Color(0.52, 0.48, 0.32),
		"pale": Color(0.88, 0.86, 0.76), "dark": Color(0.34, 0.32, 0.2)},
	"herring": {"px": 0.006, "flat": Color(0.72, 0.76, 0.78),
		"pale": Color(0.9, 0.92, 0.92), "dark": Color(0.2, 0.32, 0.38)},
	"flounder": {"px": 0.008, "flat": Color(0.5, 0.44, 0.32),
		"pale": Color(0.9, 0.88, 0.82), "dark": Color(0.32, 0.27, 0.18), "spot": Color(0.72, 0.42, 0.18)},
	"edible_crab": {"px": 0.006, "flat": Color(0.68, 0.4, 0.24),
		"pale": Color(0.9, 0.78, 0.58), "dark": Color(0.08, 0.07, 0.06)},
	"lobster": {"px": 0.008, "flat": Color(0.14, 0.18, 0.32),
		"pale": Color(0.78, 0.7, 0.5), "dark": Color(0.06, 0.08, 0.14), "red": Color(0.62, 0.26, 0.12)},
	# River and lake fish (asked for by Kyle, 2026-12-24): the Atlantic salmon
	# (steel-blue back, silver sides, black X spots), grayling (silver-grey,
	# purple-grey sail fin edged red), roach (silver, blue-green back, red
	# fins), bream (deep bronze body, dark fins), tench (olive green, dark
	# rounded fins) and burbot (mottled brown and yellow).
	"salmon": {"px": 0.014, "flat": Color(0.72, 0.74, 0.76),
		"pale": Color(0.93, 0.93, 0.92), "dark": Color(0.26, 0.34, 0.42)},
	"grayling": {"px": 0.007, "flat": Color(0.6, 0.6, 0.62),
		"pale": Color(0.88, 0.88, 0.86), "dark": Color(0.2, 0.2, 0.22), "sail": Color(0.72, 0.22, 0.3)},
	"roach": {"px": 0.006, "flat": Color(0.74, 0.76, 0.74),
		"pale": Color(0.92, 0.92, 0.9), "dark": Color(0.22, 0.34, 0.32), "fin": Color(0.86, 0.36, 0.16)},
	"bream": {"px": 0.01, "flat": Color(0.62, 0.52, 0.3),
		"pale": Color(0.86, 0.8, 0.62), "dark": Color(0.22, 0.2, 0.18)},
	"tench": {"px": 0.009, "flat": Color(0.36, 0.4, 0.2),
		"pale": Color(0.74, 0.7, 0.42), "dark": Color(0.16, 0.18, 0.1)},
	"burbot": {"px": 0.01, "flat": Color(0.44, 0.38, 0.22),
		"pale": Color(0.84, 0.8, 0.62), "dark": Color(0.2, 0.17, 0.1)},
	# Sea animals (asked for by Kyle, 2026-12-24): the harbour porpoise (dark
	# grey back, paler flanks, white belly, a small blunt head), the
	# white-beaked dolphin (near-black with a pale grey saddle and flank
	# patch, a short white beak), the basking shark (grey-brown, mottled, a
	# huge pale-rimmed mouth) and the minke whale (dark grey with a white
	# band on each flipper and a pale belly).
	"grey_seal": {"px": 0.035, "flat": Color(0.42, 0.42, 0.42),
		"pale": Color(0.72, 0.7, 0.66), "dark": Color(0.2, 0.2, 0.21)},
	"harbour_seal": {"px": 0.03, "flat": Color(0.5, 0.46, 0.4),
		"pale": Color(0.76, 0.72, 0.64), "dark": Color(0.24, 0.22, 0.2)},
	"walrus": {"px": 0.05, "flat": Color(0.58, 0.42, 0.34),
		"pale": Color(0.76, 0.6, 0.5), "dark": Color(0.3, 0.22, 0.18)},
	"eurasian_otter": {"px": 0.018, "flat": Color(0.32, 0.24, 0.18),
		"pale": Color(0.72, 0.64, 0.52), "dark": Color(0.18, 0.14, 0.11)},
	"harbour_porpoise": {"px": 0.03, "flat": Color(0.28, 0.29, 0.31),
		"pale": Color(0.84, 0.84, 0.82), "dark": Color(0.14, 0.15, 0.17)},
	"white_beaked_dolphin": {"px": 0.04, "flat": Color(0.16, 0.17, 0.19),
		"pale": Color(0.86, 0.87, 0.86), "dark": Color(0.08, 0.08, 0.09), "saddle": Color(0.56, 0.58, 0.6)},
	"basking_shark": {"px": 0.08, "flat": Color(0.36, 0.35, 0.32),
		"pale": Color(0.7, 0.68, 0.62), "dark": Color(0.2, 0.2, 0.19), "mouth": Color(0.5, 0.36, 0.34)},
	"minke_whale": {"px": 0.1, "flat": Color(0.22, 0.23, 0.25),
		"pale": Color(0.84, 0.83, 0.8), "dark": Color(0.12, 0.12, 0.14)},
	# Sea animals that hurt you (asked for by Kyle, 2026-12-24): the lion's
	# mane (a red-brown bell, a mane of orange-yellow tentacles), the moon
	# jellyfish (a clear bell with four pale lilac rings), the common stingray
	# (grey-brown above, white below, a dark whip tail) and the conger eel
	# (grey above, pale below, dark-edged fins).
	# The orca: black above, white below, a white patch behind each eye and
	# a grey saddle behind the tall dorsal fin.
	"orca": {"px": 0.09, "flat": Color(0.08, 0.08, 0.09),
		"pale": Color(0.9, 0.9, 0.88), "dark": Color(0.05, 0.05, 0.06), "saddle": Color(0.5, 0.5, 0.52)},
	"lions_mane_jellyfish": {"px": 0.02, "flat": Color(0.62, 0.3, 0.16),
		"pale": Color(0.92, 0.66, 0.34), "dark": Color(0.42, 0.16, 0.1)},
	"moon_jellyfish": {"px": 0.01, "flat": Color(0.82, 0.84, 0.88),
		"pale": Color(0.82, 0.7, 0.9), "dark": Color(0.6, 0.62, 0.7)},
	"common_stingray": {"px": 0.016, "flat": Color(0.46, 0.4, 0.32),
		"pale": Color(0.9, 0.88, 0.84), "dark": Color(0.2, 0.18, 0.15)},
	"conger_eel": {"px": 0.012, "flat": Color(0.36, 0.36, 0.34),
		"pale": Color(0.82, 0.8, 0.74), "dark": Color(0.12, 0.12, 0.12)},
	# Squid and octopus (asked for by Kyle, 2026-12-24): the veined squid
	# (pale pinkish, speckled red-brown, a pale fin), the curled octopus
	# (red-brown, a pale underside to its arms).
	"veined_squid": {"px": 0.008, "flat": Color(0.8, 0.62, 0.54),
		"pale": Color(0.92, 0.86, 0.82), "dark": Color(0.5, 0.26, 0.2)},
	"curled_octopus": {"px": 0.012, "flat": Color(0.62, 0.36, 0.26),
		"pale": Color(0.9, 0.8, 0.7), "dark": Color(0.36, 0.18, 0.12)},
	# More river and lake fish (asked for by Kyle, 2026-12-24, second round):
	# Arctic char (dark olive back with pale spots, red belly, white-edged
	# fins), chub (brassy, dark-edged scales, red lower fins), dace (slim,
	# silver, pale fins), minnow (tiny, olive with a dark blotched stripe),
	# bullhead (mottled brown, big fan fins), barbel (bronze-olive, reddish
	# fins), rudd (golden, bright red fins) and the Atlantic sturgeon (grey
	# back, pale belly, rows of bony plates).
	"arctic_char": {"px": 0.009, "flat": Color(0.4, 0.42, 0.34),
		"pale": Color(0.86, 0.8, 0.62), "dark": Color(0.16, 0.2, 0.18), "red": Color(0.82, 0.32, 0.14)},
	"chub": {"px": 0.009, "flat": Color(0.62, 0.6, 0.46),
		"pale": Color(0.88, 0.86, 0.76), "dark": Color(0.22, 0.24, 0.2), "fin": Color(0.8, 0.36, 0.2)},
	"dace": {"px": 0.006, "flat": Color(0.74, 0.76, 0.76),
		"pale": Color(0.93, 0.93, 0.9), "dark": Color(0.3, 0.36, 0.38), "fin": Color(0.86, 0.82, 0.66)},
	"minnow": {"px": 0.004, "flat": Color(0.5, 0.52, 0.36),
		"pale": Color(0.86, 0.84, 0.72), "dark": Color(0.16, 0.18, 0.12)},
	"bullhead": {"px": 0.006, "flat": Color(0.44, 0.38, 0.26),
		"pale": Color(0.78, 0.74, 0.6), "dark": Color(0.18, 0.15, 0.1)},
	"barbel": {"px": 0.012, "flat": Color(0.56, 0.5, 0.32),
		"pale": Color(0.86, 0.82, 0.66), "dark": Color(0.26, 0.26, 0.16), "fin": Color(0.66, 0.36, 0.22)},
	"rudd": {"px": 0.007, "flat": Color(0.72, 0.62, 0.34),
		"pale": Color(0.92, 0.86, 0.64), "dark": Color(0.3, 0.32, 0.2), "fin": Color(0.88, 0.2, 0.12)},
	"sturgeon": {"px": 0.02, "flat": Color(0.44, 0.46, 0.44),
		"pale": Color(0.86, 0.84, 0.78), "dark": Color(0.22, 0.24, 0.24), "plate": Color(0.8, 0.78, 0.7)},
}
const EYE := Color(0.05, 0.04, 0.03)
const NOSE := Color(0.1, 0.09, 0.08)
const WHITE := Color(0.78, 0.76, 0.72)
const COMB := Color(0.72, 0.16, 0.1)
const BEAK := Color(0.2, 0.18, 0.16)
const LEGS := Color(0.45, 0.4, 0.36)
const PLUCKED := Color(0.44, 0.33, 0.27)


static func has_model(species: String) -> bool:
	return species in SPECIES


## What a live animal's look depends on besides its size: a change means its
## model is built again (EntityViews), and one far mesh is shared per value
## (AnimalFar).
static func look_key(e: Dictionary) -> String:
	var sp := str(e.get("species", ""))
	var key := "%s|%s" % [sp, Husbandry.is_young(e)]
	if Leading.is_flock(e) and Leading.has_halter(e):
		key += "|halter"
	if Cattle.is_line(e):
		var g := Cattle.gear_of(e)
		key += "|%d|%s%s%s" % [Cattle.coat_of(e) if Cattle.is_cattle(e) else -1, g["halter"], g["yoke"], g["pulling"]]
		if g["saddle"]:
			key += "|saddle"
			for st in g["cargo"]:
				key += "|" + str((st as Dictionary).get("item", ""))
	return key


## The model for an "animal" or "carcass" entity, or null for a species
## without one. steps_total: the carcass's number of butchery steps (from
## Butchery.steps(e).size()), so its look follows the work done.
static func build(e: Dictionary, steps_total := 0) -> Node3D:
	var sp := String(e.get("species", ""))
	if not has_model(sp):
		return null
	var dead := String(e.get("type", "animal")) == "carcass"
	var step := int(e.get("step", 0)) if dead else 0
	var ctx := {
		"sp": sp,
		"skinned": dead and step >= 1,
		"gutted": dead and (step >= 2 or (steps_total > 0 and step >= steps_total)),
		"mul": Color.WHITE,
		# A young animal (Husbandry) has its own look, not a shrunk adult's:
		# down on chicks, stripes on piglets, no horns or tusks, a big head.
		# A young one's carcass keeps that look and its small size.
		"young": Husbandry.is_young(e),
		"halter": Leading.has_halter(e),
		"gear": Cattle.gear_of(e),
	}
	if dead:
		# Going off: duller and greyer-green, darker still once rotten.
		var spoil := clampf(float(e.get("spoil", 0.0)) - 0.6, 0.0, 1.4) / 1.4
		ctx["mul"] = Color.WHITE.lerp(Color(0.55, 0.58, 0.42), spoil)
	var root: Node3D
	if dead:
		root = Node3D.new()
	else:
		root = AnimalRig.new()
		(root as AnimalRig).jitter = float(int(e.get("id", 0)) % 97) * 0.37
	root.name = "Animal_" + sp
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var rig: AnimalRig = root as AnimalRig
	match sp:
		"hare":
			_hare(body, ctx, rig)
		"grouse":
			_grouse(body, ctx, rig)
		"trout":
			_trout(body, ctx, rig)
		"wolf":
			_wolf(body, ctx, rig)
		"pike":
			_pike(body, ctx, rig)
		"perch":
			_perch(body, ctx, rig)
		"eel":
			_eel(body, ctx, rig)
		"duck":
			if bool(ctx["young"]):
				_chick(body, ctx, rig, false)
			else:
				_duck(body, ctx, rig)
		"goose":
			if bool(ctx["young"]):
				_chick(body, ctx, rig, true)
			else:
				_goose(body, ctx, rig)
		"mute_swan":
			_swan(body, ctx, rig)
		"young_mullet":
			_mullet(body, ctx, rig)
		"eider":
			_eider(body, ctx, rig, int(e.get("id", 0)) % 2 == 1)
		"gull":
			_gull(body, ctx, rig)
		"puffin":
			_puffin(body, ctx, rig)
		"beaver":
			_beaver(body, ctx, rig)
		"red_deer", "roe_deer":
			_deer(body, ctx, rig, sp)
		"boar":
			_boar(body, ctx, rig)
		"fox":
			_fox(body, ctx, rig)
		"goat", "sheep":
			_caprine(body, ctx, rig, sp)
		"badger":
			_badger(body, ctx, rig)
		"bear":
			_bear(body, ctx, rig)
		"aurochs":
			if Cattle.is_cattle(e) or bool(ctx["young"]):
				ctx["sp"] = "cattle"
				var coat := Cattle.coat_of(e) if Cattle.is_cattle(e) else 0   # wild calves are red
				if bool(ctx["young"]):
					CattleModels.calf(body, ctx, rig, coat)
				else:
					CattleModels.grown(body, ctx, rig, coat)
			else:
				_aurochs(body, ctx, rig)
		"elk":
			_elk(body, ctx, rig)
		"lynx":
			_lynx(body, ctx, rig)
		"capercaillie":
			_capercaillie(body, ctx, rig)
		"cod":
			_cod(body, ctx, rig)
		"herring":
			_herring(body, ctx, rig)
		"flounder":
			_flounder(body, ctx, rig)
		"edible_crab":
			_crab(body, ctx, rig)
		"lobster":
			_lobster(body, ctx, rig)
		"salmon":
			_salmon(body, ctx, rig)
		"grayling":
			_grayling(body, ctx, rig)
		"roach":
			_roach(body, ctx, rig)
		"bream":
			_bream(body, ctx, rig)
		"tench":
			_tench(body, ctx, rig)
		"burbot":
			_burbot(body, ctx, rig)
		"harbour_porpoise":
			_cetacean(body, ctx, rig, 1.5, 0.0, 0.14)
		"white_beaked_dolphin":
			_cetacean(body, ctx, rig, 2.6, 0.1, 0.36)
		"minke_whale":
			_cetacean(body, ctx, rig, 7.5, 0.0, 0.32)
		"basking_shark":
			_basking_shark(body, ctx, rig)
		"grey_seal":
			_seal(body, ctx, rig, 2.2, 0.55, true)
		"harbour_seal":
			_seal(body, ctx, rig, 1.6, 0.42, false)
		"walrus":
			_walrus(body, ctx, rig)
		"eurasian_otter":
			_otter(body, ctx, rig)
		"orca":
			_cetacean(body, ctx, rig, 7.0, 0.0, 1.4)
		"lions_mane_jellyfish":
			_jellyfish(body, ctx, rig, true)
		"moon_jellyfish":
			_jellyfish(body, ctx, rig, false)
		"common_stingray":
			_stingray(body, ctx, rig)
		"conger_eel":
			_eel(body, ctx, rig)
			for c in body.get_children():   # the river eel's shape, twice as big
				(c as Node3D).position *= 2.0
				(c as Node3D).scale *= 2.0
		"veined_squid":
			_squid(body, ctx, rig)
		"curled_octopus":
			_octopus(body, ctx, rig)
		"arctic_char":
			_char(body, ctx, rig)
		"chub":
			_chub(body, ctx, rig)
		"dace":
			_dace(body, ctx, rig)
		"minnow":
			_minnow(body, ctx, rig)
		"bullhead":
			_bullhead(body, ctx, rig)
		"barbel":
			_barbel(body, ctx, rig)
		"rudd":
			_rudd(body, ctx, rig)
		"sturgeon":
			_sturgeon(body, ctx, rig)
		"sand_eel", "stickleback", "sand_goby", "hermit_crab":
			ShoreLifeModels.fill(body, sp, int(e.get("id", 0)), rig)   # beaches and tide pools (Kyle, 2026-12-28)
	if dead:
		_lay_down(body, sp, ctx)
		root.scale = Vector3.ONE * Husbandry.scale_of(e)   # as the live one was drawn
	return root


## Lay a carcass on its right side, resting on the ground.
static func _lay_down(body: Node3D, sp: String, ctx: Dictionary) -> void:
	var size: Vector3 = {"hare": Vector3(0.22, 0.3, 0.5), "grouse": Vector3(0.2, 0.3, 0.4),
		"trout": Vector3(0.08, 0.1, 0.35), "wolf": Vector3(0.35, 0.8, 1.1),
		"pike": Vector3(0.1, 0.12, 0.8), "perch": Vector3(0.05, 0.09, 0.25), "eel": Vector3(0.05, 0.05, 0.7),
		"duck": Vector3(0.25, 0.35, 0.5), "goose": Vector3(0.35, 0.65, 0.8), "beaver": Vector3(0.35, 0.35, 0.9),
		"red_deer": Vector3(0.5, 1.3, 1.9), "roe_deer": Vector3(0.3, 0.8, 1.1), "boar": Vector3(0.5, 0.9, 1.4),
		"fox": Vector3(0.2, 0.4, 0.7), "goat": Vector3(0.3, 0.8, 1.0), "sheep": Vector3(0.36, 0.8, 1.0),
		"badger": Vector3(0.3, 0.32, 0.75), "bear": Vector3(0.8, 1.1, 1.8),
		"mute_swan": Vector3(0.45, 0.3, 1.2), "young_mullet": Vector3(0.03, 0.035, 0.16),
		"eider": Vector3(0.28, 0.35, 0.6), "gull": Vector3(0.25, 0.4, 0.6), "puffin": Vector3(0.15, 0.3, 0.3),
		"aurochs": Vector3(0.8, 1.75, 2.9), "elk": Vector3(0.7, 1.9, 2.6),
		"lynx": Vector3(0.3, 0.6, 1.0), "capercaillie": Vector3(0.32, 0.5, 0.75),
		"cod": Vector3(0.12, 0.16, 0.7), "herring": Vector3(0.035, 0.06, 0.28), "flounder": Vector3(0.22, 0.03, 0.34),
		"edible_crab": Vector3(0.24, 0.08, 0.18), "lobster": Vector3(0.12, 0.08, 0.42),
		"salmon": Vector3(0.1, 0.17, 0.75), "grayling": Vector3(0.05, 0.1, 0.36), "roach": Vector3(0.036, 0.08, 0.24),
		"bream": Vector3(0.05, 0.22, 0.38), "tench": Vector3(0.07, 0.12, 0.4), "burbot": Vector3(0.08, 0.09, 0.5),
		"harbour_porpoise": Vector3(0.4, 0.36, 1.5), "white_beaked_dolphin": Vector3(0.6, 0.55, 2.6),
		"basking_shark": Vector3(1.2, 1.3, 7.0), "minke_whale": Vector3(1.8, 1.6, 7.5),
		"grey_seal": Vector3(0.62, 0.55, 2.2), "harbour_seal": Vector3(0.46, 0.42, 1.6),
		"walrus": Vector3(1.2, 0.95, 3.0), "eurasian_otter": Vector3(0.24, 0.26, 1.0),
		"orca": Vector3(1.6, 1.6, 7.0), "lions_mane_jellyfish": Vector3(0.5, 0.2, 0.5), "moon_jellyfish": Vector3(0.3, 0.08, 0.3),
		"common_stingray": Vector3(0.5, 0.05, 0.9), "conger_eel": Vector3(0.1, 0.1, 1.5),
		"veined_squid": Vector3(0.1, 0.1, 0.55), "curled_octopus": Vector3(0.5, 0.12, 0.5),
		"arctic_char": Vector3(0.07, 0.1, 0.42), "chub": Vector3(0.07, 0.11, 0.42), "dace": Vector3(0.03, 0.06, 0.22),
		"minnow": Vector3(0.014, 0.02, 0.08), "bullhead": Vector3(0.03, 0.03, 0.13), "barbel": Vector3(0.09, 0.11, 0.62),
		"rudd": Vector3(0.04, 0.1, 0.26), "sturgeon": Vector3(0.24, 0.26, 1.8),
		"sand_eel": Vector3(0.01, 0.015, 0.17), "stickleback": Vector3(0.009, 0.017, 0.066),
		"sand_goby": Vector3(0.012, 0.012, 0.078), "hermit_crab": Vector3(0.1, 0.056, 0.14)}[sp]
	if bool(ctx["young"]) and sp in ["duck", "goose"]:
		var k := 1.4 if sp == "goose" else 1.0   # the duckling or gosling (_chick)
		size = Vector3(0.16, 0.3, 0.2) * k
	var sc := Vector3(0.85, 0.85, 1.0) if bool(ctx["gutted"]) else Vector3.ONE
	if sp in LIE_FLAT:
		body.transform = Transform3D(Basis.from_scale(sc), Vector3(0.0, size.y * 0.5, 0.0))   # flat on the ground, the right way up
		return
	var centre_y := 0.0 if sp in SWIMMERS else size.y * 0.5
	var b := Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(sc)
	# Rotating about Z puts the old +Y along -X: shift the body's middle back
	# over the entity position and rest its side on the ground.
	body.transform = Transform3D(b, Vector3(centre_y, size.x * 0.5 * sc.x, 0.0))
	for c in body.get_children():
		if c.name.begins_with("LegF"):
			(c as Node3D).rotation.x = -0.45
		elif c.name.begins_with("LegH"):
			(c as Node3D).rotation.x = 0.45


# --- materials ---------------------------------------------------------------

static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## Coat texture repeats per metre for a species (16 cells to a tile).
static func _tiles(sp: String) -> float:
	return 1.0 / (16.0 * float(LOOK[sp]["px"]))


## The species' own coat, darker or lighter by shade; bare flesh (or a
## plucked skin) once the carcass is skinned.
static func _coat(ctx: Dictionary, shade := Color.WHITE) -> Material:
	var sp: String = ctx["sp"]
	if bool(ctx["skinned"]):
		return _bare(ctx, false)
	var look: Dictionary = LOOK[sp]
	var tint := shade * SEEN
	tint.a = 1.0
	return _tex("surface.coat_" + sp, look["flat"], tint * ctx["mul"], _tiles(sp))


## A marking part that is skin or fur (pale, dark and the species' extra
## roles): its colour in surface.pix, flesh once skinned.
static func _m(ctx: Dictionary, role: String) -> Material:
	if bool(ctx["skinned"]):
		return _bare(ctx, role == "dark")
	var look: Dictionary = LOOK[ctx["sp"]]
	return _part(ctx, look[role])


## A part that stays when skinned (bills, hooves, antlers, tusks, bird legs):
## colour c in surface.pix at the species' pixel size.
static func _part(ctx: Dictionary, c: Color) -> Material:
	var sp: String = ctx["sp"]
	var tint := c * (SEEN / PIX_MEAN)
	tint.a = 1.0
	return _tex(PIX, c, tint * ctx["mul"], _tiles(sp))


static func _bare(ctx: Dictionary, darker: bool) -> Material:
	var sp: String = ctx["sp"]
	if sp in ["grouse", "duck", "goose", "mute_swan", "eider", "gull", "puffin"]:
		return _part(ctx, PLUCKED * (0.85 if darker else 1.0))
	var tint := Color(0.6, 0.53, 0.5) if not darker else Color(0.48, 0.42, 0.4)
	return _tex("surface.flesh", Color(0.55, 0.3, 0.28), tint * ctx["mul"], 6.0)


static func _tex(key: String, flat: Color, tint: Color, tiles: float) -> Material:
	var cache := _cache()
	var layer := BlockTextures.entity_layer(key)
	if layer < 0:
		return _flat(flat * Color(tint.r, tint.g, tint.b).clamp())
	var ck := "t|%s|%s|%s|%d" % [key, tint.to_html(), tiles, BlockTextures.entity_rev()]
	if cache.has(ck):
		return cache[ck]
	var pages := BlockTextures.entity_texture_pages()
	var w := ShaderMaterial.new()
	w.shader = load(SURFACE_SHADER)
	BlockTextures.bind_entity_pages(w, pages)
	w.set_shader_parameter("layer", float(layer))
	w.set_shader_parameter("tint", tint)
	w.set_shader_parameter("flat_colour", flat)
	w.set_shader_parameter("tiles", tiles)
	cache[ck] = w
	return w


static func _flat(c: Color, gloss := false) -> Material:
	var cache := _cache()
	var ck := "f|%s|%s" % [c.to_html(), gloss]
	if cache.has(ck):
		return cache[ck]
	var sm := StandardMaterial3D.new()
	sm.albedo_color = c
	sm.roughness = 0.3 if gloss else 1.0
	cache[ck] = sm
	return sm


# --- parts -------------------------------------------------------------------

## An ellipsoid with semi-axes r centred at c, turned by rot (Euler, radians).
## The mesh is built at real size (only Z is scaled) so the fur texture keeps
## its density.
static func blob(parent: Node3D, c: Vector3, r: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var shape := Basis.from_scale(Vector3(1, 1, r.z / r.x))
	var radius := r.x
	var height := r.y * 2.0
	if r.z > r.y * 1.5:
		# Long along Z: build the length into the mesh (its Y turned onto Z)
		# so the fur isn't stretched, and squash only the cross-section.
		radius = r.y
		height = r.z * 2.0
		shape = Basis.from_scale(Vector3(r.x / r.y, 1, 1)) * Basis(Vector3.RIGHT, PI * 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere(radius, height)
	mi.material_override = m
	mi.transform = Transform3D(Basis.from_euler(rot) * shape, c)
	parent.add_child(mi)
	return mi


static func _pivot(parent: Node3D, at: Vector3, pname: String) -> Node3D:
	var n := Node3D.new()
	n.name = pname
	n.position = at
	parent.add_child(n)
	return n


static func _eyes(head: Node3D, x: float, y: float, z: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		blob(head, Vector3(x * s, y, z), Vector3(r, r, r), _flat(EYE, true))


static func _legs(rig: AnimalRig, pivots: Array[Node3D], phases: Array[float], stride: float, gait: String) -> void:
	if rig == null:
		return
	rig.gait = gait
	rig.stride_m = stride
	rig.legs = pivots
	rig.leg_phase = PackedFloat32Array(phases)


## A box part (the models are built from boxes, chunky and readable at a
## distance) of size sz centred at c, turned by rot. Built at real size so
## the fur keeps its density.
static func box(parent: Node3D, c: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box(sz)
	mi.material_override = m
	mi.transform = Transform3D(Basis.from_euler(rot), c)
	parent.add_child(mi)
	return mi


## The parts' meshes are shared, one per size (never changed once made):
## the renderer then draws the same part of every animal of a species in one
## instanced draw instead of a draw each. A herd in view made about half of
## the frame's draws at High (the draw call pass, 2026-12-21: 58 animals,
## about 2,000 draws with their shadows).
static func _box(sz: Vector3) -> BoxMesh:
	var cache := _cache()
	if not cache.has("box_meshes"):
		cache["box_meshes"] = {}
	var by: Dictionary = cache["box_meshes"]
	if not by.has(sz):
		var bm := BoxMesh.new()
		bm.size = sz
		by[sz] = bm
	return by[sz]


static func _sphere(radius: float, height: float) -> SphereMesh:
	var cache := _cache()
	if not cache.has("sphere_meshes"):
		cache["sphere_meshes"] = {}
	var by: Dictionary = cache["sphere_meshes"]
	var k := Vector2(radius, height)
	if not by.has(k):
		var sm := SphereMesh.new()
		sm.radial_segments = 14
		sm.rings = 8
		sm.radius = radius
		sm.height = height
		by[k] = sm
	return by[k]


## A pair of square eyes on the sides of a head box.
static func _box_eyes(head: Node3D, x: float, y: float, z: float, e: float) -> void:
	for s: float in [-1.0, 1.0]:
		box(head, Vector3(x * s, y, z), Vector3(e * 0.4, e, e), _flat(EYE, true))


## A leg hanging from a hip pivot: upper part, lower part (socks) and a foot
## or hoof, each in its own material, leg_l long down to the ground. lo_from
## is the share of the leg above the lower part.
static func _leg(b: Node3D, at: Vector3, pname: String, leg_l: float, w_up: float, w_lo: float,
		up_m: Material, lo_m: Material, foot_m: Material, foot_h: float, foot_len: float, lo_from := 0.5) -> Node3D:
	var leg := _pivot(b, at, pname)
	var up_l := leg_l * lo_from
	box(leg, Vector3(0, -up_l * 0.5, 0), Vector3(w_up, up_l, w_up * 1.15), up_m)
	var lo_l := leg_l - up_l - foot_h
	box(leg, Vector3(0, -up_l - lo_l * 0.5, 0), Vector3(w_lo, lo_l + 0.004, w_lo), lo_m)
	box(leg, Vector3(0, -leg_l + foot_h * 0.5, (foot_len - w_lo) * 0.5), Vector3(w_lo * 1.1, foot_h, foot_len), foot_m)
	return leg


# --- species -----------------------------------------------------------------

## Brown hare: long body, big haunches at the sides, long upright ears with
## black tips, pale muzzle and chest, long hind feet, white scut.
static func _hare(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.2, -0.03), Vector3(0.17, 0.16, 0.34), fur, Vector3(0.08, 0, 0))
	box(b, Vector3(0, 0.175, 0.13), Vector3(0.15, 0.13, 0.07), pale)
	box(b, Vector3(0, 0.122, -0.02), Vector3(0.14, 0.02, 0.26), pale)
	var head := _pivot(b, Vector3(0, 0.25, 0.15), "Head")
	box(head, Vector3(0, 0.04, 0.05), Vector3(0.11, 0.11, 0.12), fur)
	box(head, Vector3(0, 0.012, 0.12), Vector3(0.08, 0.06, 0.04), pale)
	box(head, Vector3(0, 0.032, 0.142), Vector3(0.03, 0.02, 0.006), _flat(NOSE * ctx["mul"]))
	_box_eyes(head, 0.056, 0.052, 0.065, 0.022)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.028 * s, 0.09, 0.03), "Ear")
		ear.rotation = Vector3(-0.1, 0, -0.1 * s)
		box(ear, Vector3(0, 0.08, 0), Vector3(0.038, 0.16, 0.02), fur)
		box(ear, Vector3(0, 0.075, 0.011), Vector3(0.022, 0.12, 0.004), pale)
		box(ear, Vector3(0, 0.17, 0), Vector3(0.04, 0.03, 0.022), dark)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, 0.235, -0.2), "Tail")
	box(tail, Vector3(0, 0, -0.02), Vector3(0.06, 0.06, 0.04), _m(ctx, "white"))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(0.045 * s, 0.13, 0.12), "LegF")
		box(fl, Vector3(0, -0.055, 0), Vector3(0.035, 0.12, 0.04), fur)
		box(fl, Vector3(0, -0.12, 0.012), Vector3(0.037, 0.02, 0.05), fur)
		box(fl, Vector3(0, -0.12, 0.036), Vector3(0.038, 0.021, 0.012), dark)
		legs.append(fl)
	for s: float in [-1.0, 1.0]:
		var hl := _pivot(b, Vector3(0.072 * s, 0.17, -0.11), "LegH")
		box(hl, Vector3(0, -0.055, 0.0), Vector3(0.05, 0.16, 0.16), fur)
		box(hl, Vector3(0, -0.155, 0.03), Vector3(0.042, 0.03, 0.16), fur)
		box(hl, Vector3(0, -0.155, 0.112), Vector3(0.043, 0.031, 0.014), dark)
		legs.append(hl)
	_legs(rig, legs, [0.0, 0.25, PI, PI + 0.25], 0.35, "bound")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Grouse: plump speckled body, wings at the sides, small head with a red
## brow and short dark beak, a tail fanned up behind, feathered legs.
static func _grouse(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var wing := _coat(ctx, Color(0.82, 0.78, 0.76))
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.165, -0.01), Vector3(0.16, 0.15, 0.25), fur, Vector3(-0.12, 0, 0))
	box(b, Vector3(0, 0.16, 0.11), Vector3(0.14, 0.13, 0.06), fur)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.088 * s, 0.17, -0.03), Vector3(0.025, 0.1, 0.2), wing, Vector3(-0.2, 0, 0))
	box(b, Vector3(0, 0.225, 0.11), Vector3(0.07, 0.07, 0.06), fur)
	var head := _pivot(b, Vector3(0, 0.255, 0.125), "Head")
	box(head, Vector3(0, 0.02, 0.015), Vector3(0.065, 0.06, 0.075), fur)
	box(head, Vector3(0, 0.01, 0.062), Vector3(0.024, 0.02, 0.025), _part(ctx, BEAK))
	_box_eyes(head, 0.034, 0.024, 0.03, 0.013)
	if not bool(ctx["skinned"]):
		for s: float in [-1.0, 1.0]:
			box(head, Vector3(0.033 * s, 0.041, 0.025), Vector3(0.006, 0.012, 0.032), _part(ctx, COMB))
	var tail := _pivot(b, Vector3(0, 0.19, -0.13), "Tail")
	if not bool(ctx["skinned"]):
		for i in 5:
			var fan := _pivot(tail, Vector3.ZERO, "Fan")
			fan.rotation = Vector3(-0.95, 0, (float(i) - 2.0) * 0.32)
			box(fan, Vector3(0, 0.07, 0), Vector3(0.036, 0.14, 0.012), dark if i % 2 == 0 else wing)
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.035 * s, 0.1, 0.02), "Leg")
		box(leg, Vector3(0, -0.045, 0), Vector3(0.03, 0.09, 0.03), pale)
		box(leg, Vector3(0, -0.094, 0.012), Vector3(0.045, 0.012, 0.05), _part(ctx, LEGS))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.12, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Brown trout: golden body with black and red spots, pale belly, blunt
## head, fins in the same spotted skin, and a tail that beats.
static func _trout(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.9, 0.86, 0.8))
	var pale := _m(ctx, "pale")
	box(b, Vector3(0, 0.005, 0.02), Vector3(0.06, 0.085, 0.18), fur)
	box(b, Vector3(0, -0.036, 0.02), Vector3(0.055, 0.016, 0.17), pale)
	box(b, Vector3(0, 0.0, 0.135), Vector3(0.052, 0.072, 0.06), fur)
	box(b, Vector3(0, -0.008, 0.172), Vector3(0.044, 0.05, 0.016), fur)
	box(b, Vector3(0, -0.014, 0.1805), Vector3(0.03, 0.004, 0.002), _flat(EYE))
	_box_eyes(b, 0.027, 0.012, 0.15, 0.013)
	box(b, Vector3(0, 0.06, 0.03), Vector3(0.008, 0.036, 0.05), fin)
	box(b, Vector3(0, 0.051, -0.06), Vector3(0.006, 0.014, 0.016), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.034 * s, -0.03, 0.1), Vector3(0.026, 0.006, 0.035), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.016 * s, -0.05, -0.02), Vector3(0.008, 0.022, 0.03), fin)
	box(b, Vector3(0, -0.05, -0.05), Vector3(0.008, 0.024, 0.03), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.07), "Tail")
	box(tail, Vector3(0, 0.0, -0.035), Vector3(0.035, 0.05, 0.07), fur)
	box(tail, Vector3(0, 0.0, -0.085), Vector3(0.008, 0.09, 0.035), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Grey wolf: mottled grey, deep chest and neck ruff, pale muzzle, chest,
## belly and socks, upright ears, long tail held down with a dark tip.
static func _wolf(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var pup := bool(ctx["young"])
	# A pup: darker, woollier coat, a big round head on a short muzzle,
	# big ears and paws, short legs and a short tail.
	var fur := _coat(ctx, Color(0.72, 0.68, 0.64) if pup else Color.WHITE)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.56, 0.14), Vector3(0.3, 0.32, 0.42), fur)
	box(b, Vector3(0, 0.57, -0.24), Vector3(0.26, 0.26, 0.4), fur)
	box(b, Vector3(0, 0.66, 0.31), Vector3(0.26, 0.26, 0.2), fur, Vector3(-0.5, 0, 0))
	box(b, Vector3(0, 0.5, 0.31), Vector3(0.2, 0.18, 0.1), pale)
	box(b, Vector3(0, 0.43, -0.02), Vector3(0.24, 0.03, 0.5), pale)
	var head := _pivot(b, Vector3(0, 0.74, 0.44), "Head")
	var snout := 0.55 if pup else 1.0
	box(head, Vector3(0, 0.0, 0.04), Vector3(0.2, 0.18, 0.18), fur)
	box(head, Vector3(0, -0.06, 0.06), Vector3(0.205, 0.06, 0.14), pale)
	box(head, Vector3(0, -0.035, 0.11 + 0.07 * snout), Vector3(0.1, 0.09, 0.14 * snout), pale)
	box(head, Vector3(0, -0.005, 0.11 + 0.14 * snout), Vector3(0.05, 0.04, 0.02), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, 0.1, 0.03, 0.1, 0.022)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.06 * s, 0.09, 0.02), "Ear")
		ear.rotation = Vector3(-0.15, 0, -0.12 * s)
		box(ear, Vector3(0, 0.045, 0), Vector3(0.06, 0.09, 0.025), fur)
		box(ear, Vector3(0, 0.085, 0), Vector3(0.05, 0.02, 0.026), dark)
		ears.append(ear)
	if pup:
		head.scale = Vector3.ONE * 1.45
		head.position = Vector3(0, 0.7, 0.42)
		for ear in ears:
			ear.scale = Vector3(1.15, 0.9, 1.0)
	var tail := _pivot(b, Vector3(0, 0.64, -0.43), "Tail")
	var hang := _pivot(tail, Vector3.ZERO, "Hang")
	hang.rotation.x = -0.8
	var tl := 0.5 if pup else 1.0
	box(hang, Vector3(0, 0, -0.14 * tl), Vector3(0.09, 0.09, 0.28 * tl), fur)
	box(hang, Vector3(0, 0, -0.28 * tl - 0.04), Vector3(0.085, 0.085, 0.09), dark)
	var legs: Array[Node3D] = []
	for z: float in [0.24, -0.33]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			var top := 0.46 if front else 0.5
			var paw := 1.3 if pup else 1.0
			legs.append(_leg(b, Vector3((0.095 if front else 0.09) * s, top, z), "LegF" if front else "LegH",
				top, (0.09 if front else 0.1) * paw, 0.07 * paw, fur, pale, pale, 0.035 * paw, 0.1 * paw, 0.45))
	_legs(rig, legs, [0.0, PI, PI, 0.0], 0.9, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


# --- M4.1 batch 5 species ----------------------------------------------------

const BILL_DUCK := Color(0.9, 0.78, 0.16)
const BILL_GOOSE := Color(0.92, 0.48, 0.16)
const LEGS_ORANGE := Color(0.94, 0.48, 0.12)
const HOOF := Color(0.16, 0.12, 0.1)
const TUSK := Color(0.9, 0.87, 0.76)
const ANTLER := Color(0.76, 0.66, 0.5)
const HORN := Color(0.42, 0.37, 0.3)


## Pike: long olive body with pale spots, a long flat duck-bill snout, the
## dorsal and anal fins far back by the tail.
static func _pike(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.92, 0.88, 0.8))
	var pale := _m(ctx, "pale")
	box(b, Vector3(0, 0.0, 0.03), Vector3(0.08, 0.1, 0.5), fur)
	box(b, Vector3(0, -0.042, 0.05), Vector3(0.072, 0.018, 0.46), pale)
	box(b, Vector3(0, -0.005, 0.33), Vector3(0.075, 0.08, 0.11), fur)
	box(b, Vector3(0, -0.018, 0.43), Vector3(0.068, 0.03, 0.1), fur)
	box(b, Vector3(0, -0.04, 0.425), Vector3(0.06, 0.014, 0.11), pale)
	box(b, Vector3(0, -0.032, 0.42), Vector3(0.0705, 0.004, 0.1), _flat(EYE))
	_box_eyes(b, 0.038, 0.018, 0.35, 0.017)
	box(b, Vector3(0, 0.068, -0.17), Vector3(0.01, 0.05, 0.09), fin)
	box(b, Vector3(0, -0.066, -0.17), Vector3(0.01, 0.04, 0.08), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.046 * s, -0.035, 0.24), Vector3(0.03, 0.006, 0.04), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.03 * s, -0.056, 0.02), Vector3(0.012, 0.022, 0.04), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.22), "Tail")
	box(tail, Vector3(0, 0, -0.05), Vector3(0.05, 0.065, 0.1), fur)
	box(tail, Vector3(0, 0, -0.12), Vector3(0.01, 0.13, 0.05), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Perch: deep green-gold body with dark bars, a spiny first dorsal fin
## tipped red, red-orange lower fins and tail.
static func _perch(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var bar := _m(ctx, "dark")
	var fin := _m(ctx, "fin")
	box(b, Vector3(0, 0.0, 0.0), Vector3(0.045, 0.09, 0.14), fur)
	box(b, Vector3(0, -0.039, 0.0), Vector3(0.042, 0.016, 0.13), pale)
	for i in 6:
		box(b, Vector3(0, 0.014, -0.06 + i * 0.024), Vector3(0.047, 0.062 - absf(float(i) - 2.5) * 0.006, 0.007), bar)
	box(b, Vector3(0, -0.004, 0.088), Vector3(0.04, 0.068, 0.04), fur)
	box(b, Vector3(0, -0.012, 0.113), Vector3(0.034, 0.04, 0.012), fur)
	_box_eyes(b, 0.021, 0.012, 0.095, 0.013)
	box(b, Vector3(0, 0.052, 0.03), Vector3(0.006, 0.016, 0.06), fur)
	for i in 5:
		var z := 0.055 - i * 0.013
		box(b, Vector3(0, 0.066, z), Vector3(0.005, 0.018, 0.008), fur)
		box(b, Vector3(0, 0.08, z), Vector3(0.0055, 0.012, 0.0085), fin)
	box(b, Vector3(0, 0.052, -0.035), Vector3(0.006, 0.02, 0.04), fur)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.025 * s, -0.01, 0.06), Vector3(0.02, 0.006, 0.025), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.012 * s, -0.052, 0.04), Vector3(0.008, 0.022, 0.02), fin)
	box(b, Vector3(0, -0.052, -0.04), Vector3(0.006, 0.022, 0.025), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.07), "Tail")
	box(tail, Vector3(0, 0, -0.025), Vector3(0.025, 0.04, 0.05), fur)
	box(tail, Vector3(0, 0, -0.06), Vector3(0.006, 0.066, 0.03), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Eel: a long chain of short boxes along an S curve, olive-brown above and
## pale below; the back half is the tail that beats.
static func _eel(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var wave := func(z: float) -> float: return 0.035 * sin(z * 9.0)
	var tail := _pivot(b, Vector3(wave.call(0.0), 0, 0.0), "Tail")
	for i in 9:
		var zc := 0.28 - i * 0.08
		var x: float = wave.call(zc)
		var yaw := atan(0.035 * 9.0 * cos(zc * 9.0))
		var w := 0.042 if i < 7 else (0.034 if i == 7 else 0.026)
		var parent: Node3D = b if zc > 0.0 else tail
		var at := Vector3(x, 0, zc) - (tail.position if parent == tail else Vector3.ZERO)
		box(parent, at, Vector3(w, w * 1.05, 0.084), fur, Vector3(0, yaw, 0))
		box(parent, at + Vector3(0, -w * 0.45, 0), Vector3(w * 0.92, w * 0.2, 0.082), pale, Vector3(0, yaw, 0))
	var tip := Vector3(wave.call(-0.4), 0, -0.4) - tail.position
	box(tail, tip, Vector3(0.006, 0.05, 0.06), fur)
	var head := _pivot(b, Vector3(wave.call(0.34), 0, 0.34), "Head")
	head.rotation.y = atan(0.035 * 9.0 * cos(0.34 * 9.0))
	box(head, Vector3(0, 0.0, 0.0), Vector3(0.04, 0.036, 0.05), fur)
	box(head, Vector3(0, -0.014, 0.0), Vector3(0.038, 0.01, 0.05), pale)
	box(head, Vector3(0, -0.006, 0.0), Vector3(0.041, 0.003, 0.04), _flat(EYE))
	_box_eyes(head, 0.02, 0.008, 0.005, 0.009)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Cod (sea life, Kyle, 2026-12-23): a long heavy body, speckled olive-brown
## above, a pale lateral line and white belly, a chin barbel, three dorsal
## fins and two anal fins, a square tail.
static func _cod(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.86, 0.84, 0.8))
	var pale := _m(ctx, "pale")
	box(b, Vector3(0, 0.0, 0.03), Vector3(0.11, 0.15, 0.36), fur)
	box(b, Vector3(0, -0.062, 0.04), Vector3(0.102, 0.028, 0.34), pale)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.0555 * s, 0.022, 0.03), Vector3(0.002, 0.007, 0.34), pale)
	box(b, Vector3(0, -0.005, 0.25), Vector3(0.1, 0.13, 0.1), fur)
	box(b, Vector3(0, -0.02, 0.315), Vector3(0.08, 0.085, 0.04), fur)
	box(b, Vector3(0, -0.05, 0.3365), Vector3(0.05, 0.006, 0.003), _flat(EYE))
	box(b, Vector3(0, -0.08, 0.295), Vector3(0.007, 0.03, 0.007), pale)
	_box_eyes(b, 0.05, 0.025, 0.275, 0.018)
	for z: float in [0.13, 0.01, -0.1]:
		box(b, Vector3(0, 0.09, z), Vector3(0.008, 0.035, 0.08), fin)
	for z: float in [0.0, -0.1]:
		box(b, Vector3(0, -0.085, z), Vector3(0.008, 0.03, 0.08), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.062 * s, -0.025, 0.17), Vector3(0.04, 0.008, 0.05), fin, Vector3(0, 0, 0.4 * s))
	var tail := _pivot(b, Vector3(0, 0, -0.15), "Tail")
	box(tail, Vector3(0, 0.0, -0.06), Vector3(0.06, 0.09, 0.12), fur)
	box(tail, Vector3(0, 0.0, -0.14), Vector3(0.01, 0.15, 0.05), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Porpoise, dolphin and whale (sea animals, Kyle, 2026-12-24): one body
## plan at length `l` metres, head toward +z. A smooth spindle of boxes,
## dark above and pale below, flippers, a dorsal fin `fin_h` metres tall
## (the porpoise's small triangle, the dolphin's tall hooked one, the
## minke's small fin far back), and horizontal flukes on the tail stock that
## beat up and down (the rig's "fluke" gait). `beak` is the dolphin's short
## beak, as a share of the length. The minke's flippers carry its white band.
static func _cetacean(b: Node3D, ctx: Dictionary, rig: AnimalRig, l: float, beak: float, fin_h: float) -> void:
	var sp: String = ctx["sp"]
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var w := l * (0.24 if sp == "minke_whale" else 0.25)
	var h := l * (0.21 if sp == "minke_whale" else 0.24)
	# The body: thickest a little ahead of the middle, tapering both ways.
	var segs := [[0.3, 0.86, 0.82], [0.12, 1.0, 1.0], [-0.06, 0.96, 0.95], [-0.22, 0.74, 0.76]]
	for sg in segs:
		# The dark upper two thirds over the pale belly, side by side, so
		# the belly shows from the side.
		var z := float(sg[0]) * l
		var sh := h * float(sg[2])
		box(b, Vector3(0, sh * 0.15, z), Vector3(w * float(sg[1]), sh * 0.7, l * 0.19), fur)
		box(b, Vector3(0, -sh * 0.35, z), Vector3(w * float(sg[1]) * 0.94, sh * 0.3, l * 0.19), pale)
	if sp == "white_beaked_dolphin":
		for sd: float in [-1.0, 1.0]:
			box(b, Vector3(w * 0.5 * sd, h * 0.02, -0.08 * l), Vector3(0.01, h * 0.34, l * 0.26), _m(ctx, "saddle"))
	if sp == "orca":
		# The white eye patch, the white flank lobe and the grey saddle.
		for sd: float in [-1.0, 1.0]:
			box(b, Vector3(w * 0.43 * sd, h * 0.18, 0.3 * l), Vector3(0.02, h * 0.18, l * 0.07), pale)
			box(b, Vector3(w * 0.49 * sd, -h * 0.12, -0.12 * l), Vector3(0.02, h * 0.26, l * 0.12), pale)
		box(b, Vector3(0, h * 0.52, -0.1 * l), Vector3(w * 0.5, 0.02, l * 0.08), _m(ctx, "saddle"))
	# The head: rounded for the porpoise, a tapering rostrum for the whale.
	var head_l := l * (0.2 if sp == "minke_whale" else 0.13)
	box(b, Vector3(0, -h * 0.04, l * 0.395 + head_l * 0.5 - l * 0.065), Vector3(w * 0.7, h * 0.7, head_l), fur)
	box(b, Vector3(0, -h * 0.28, l * 0.395 + head_l * 0.5 - l * 0.065), Vector3(w * 0.66, h * 0.2, head_l * 0.98), pale)
	var nose_z := l * 0.33 + head_l
	if beak > 0.0:
		box(b, Vector3(0, -h * 0.18, nose_z + beak * l * 0.5), Vector3(w * 0.28, h * 0.2, beak * l), pale)
	_box_eyes(b, w * 0.34, -h * 0.08, nose_z - head_l * 0.55, maxf(0.02, l * 0.012))
	# Flippers, swept back.
	for sd: float in [-1.0, 1.0]:
		var fl := box(b, Vector3(w * 0.62 * sd, -h * 0.3, l * 0.2), Vector3(w * 0.55, h * 0.05, l * 0.09), dark, Vector3(0, 0.5 * sd, -0.35 * sd))
		if sp == "minke_whale":
			box(fl, Vector3(0, h * 0.03, 0), Vector3(w * 0.3, h * 0.03, l * 0.092), pale)
	# The dorsal fin: further back on the whale.
	var fz := -0.12 * l if sp == "minke_whale" else -0.02 * l
	var fb := l * 0.1
	var hook := 0.15 if sp == "orca" else 1.0   # the orca's tall fin stands nearly straight up
	box(b, Vector3(0, h * 0.5 + fin_h * 0.3, fz), Vector3(w * 0.08, fin_h * 0.6, fb), fur, Vector3(0.25 * hook, 0, 0))
	box(b, Vector3(0, h * 0.5 + fin_h * 0.75, fz - fb * 0.25 * hook), Vector3(w * 0.06, fin_h * 0.4, fb * 0.6), fur, Vector3(0.45 * hook, 0, 0))
	# The tail stock and its flukes.
	var tail := _pivot(b, Vector3(0, 0, -0.31 * l), "Tail")
	box(tail, Vector3(0, 0.0, -0.06 * l), Vector3(w * 0.42, h * 0.46, 0.13 * l), fur)
	box(tail, Vector3(0, 0.0, -0.15 * l), Vector3(w * 0.22, h * 0.3, 0.08 * l), fur)
	box(tail, Vector3(0, 0.0, -0.2 * l), Vector3(w * 0.5, h * 0.05, 0.05 * l), dark)
	for sd: float in [-1.0, 1.0]:
		box(tail, Vector3(w * 0.45 * sd, 0.0, -0.215 * l), Vector3(w * 0.6, h * 0.05, 0.055 * l), dark, Vector3(0, -0.35 * sd, 0))
	if rig != null:
		rig.gait = "fluke"
		rig.tail = tail
		rig.stride_m = l


## Grey and harbour seals (sea animals, Kyle, 2026-12-24): a long, fat,
## tapering body lying on its belly, mottled coat over a paler belly, a
## round head (the grey seal's long "Roman" nose, the harbour seal's short
## dog-like face), whiskers, fore flippers at the sides and the hind
## flippers together at the back, which the rig sways as it humps along.
static func _seal(b: Node3D, ctx: Dictionary, rig: AnimalRig, l: float, h: float, grey: bool) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var w := l * 0.29
	var segs := [[0.24, 0.84, 0.86], [0.06, 1.0, 1.0], [-0.12, 0.92, 0.9], [-0.27, 0.66, 0.64]]
	for sg in segs:
		var z := float(sg[0]) * l
		var sh := h * float(sg[2])
		box(b, Vector3(0, sh * 0.56, z), Vector3(w * float(sg[1]), sh * 0.72, l * 0.19), fur)
		box(b, Vector3(0, sh * 0.12, z), Vector3(w * float(sg[1]) * 0.94, sh * 0.24, l * 0.19), pale)
	var head := _pivot(b, Vector3(0, h * 0.62, l * 0.36), "Head")
	var hw := w * (0.62 if grey else 0.66)
	box(head, Vector3(0, 0.0, l * 0.04), Vector3(hw, h * 0.56, l * 0.11), fur)
	# The muzzle: long and straight on the grey seal, short on the harbour seal.
	var ml := l * (0.075 if grey else 0.045)
	box(head, Vector3(0, -h * 0.08, l * 0.095 + ml * 0.5), Vector3(hw * 0.62, h * 0.34, ml), fur)
	box(head, Vector3(0, -h * 0.18, l * 0.095 + ml * 0.5), Vector3(hw * 0.58, h * 0.12, ml * 0.98), pale)
	box(head, Vector3(0, -h * 0.02, l * 0.095 + ml + 0.004), Vector3(hw * 0.3, h * 0.08, 0.01), _flat(NOSE * ctx["mul"], true))
	for sx: float in [-1.0, 1.0]:
		box(head, Vector3(hw * 0.3 * sx, -h * 0.1, l * 0.095 + ml * 0.7), Vector3(hw * 0.4, 0.006, 0.006), pale, Vector3(0, 0.3 * sx, 0))
	_box_eyes(head, hw * 0.42, h * 0.08, l * 0.08, maxf(0.018, l * 0.012))
	var legs: Array[Node3D] = []
	for sx: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(w * 0.5 * sx, h * 0.14, l * 0.16), "LegF")
		box(fl, Vector3(w * 0.12 * sx, -h * 0.06, l * 0.02), Vector3(w * 0.26, h * 0.08, l * 0.1), dark, Vector3(0, 0.4 * sx, 0))
		legs.append(fl)
	var tail := _pivot(b, Vector3(0, h * 0.2, -l * 0.36), "Tail")
	box(tail, Vector3(0, 0, -l * 0.04), Vector3(w * 0.42, h * 0.26, l * 0.1), fur)
	for sx: float in [-1.0, 1.0]:
		box(tail, Vector3(w * 0.16 * sx, -h * 0.04, -l * 0.12), Vector3(w * 0.3, h * 0.07, l * 0.1), dark, Vector3(0, -0.25 * sx, 0))
	if rig != null:
		rig.gait = "fluke"
		rig.tail = tail
		rig.head = head
		rig.stride_m = l * 0.5


## The walrus (sea animals, Kyle, 2026-12-24): a vast wrinkled pink-brown
## body, a broad square muzzle thick with pale whiskers, two long ivory
## tusks hanging down from the upper jaw, small eyes, broad flippers.
static func _walrus(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var l := 3.0
	var h := 0.95
	var w := 1.2
	var segs := [[0.2, 0.92, 0.92], [0.02, 1.0, 1.0], [-0.16, 0.86, 0.84], [-0.3, 0.58, 0.56]]
	for sg in segs:
		var z := float(sg[0]) * l
		var sh := h * float(sg[2])
		box(b, Vector3(0, sh * 0.5, z), Vector3(w * float(sg[1]), sh * 0.8, l * 0.19), fur)
		box(b, Vector3(0, sh * 0.06, z), Vector3(w * float(sg[1]) * 0.92, sh * 0.12, l * 0.19), dark)
	var head := _pivot(b, Vector3(0, h * 0.7, l * 0.33), "Head")
	box(head, Vector3(0, 0.0, 0.1), Vector3(0.62, 0.5, 0.34), fur)
	box(head, Vector3(0, -0.14, 0.3), Vector3(0.56, 0.3, 0.16), fur)   # the square muzzle
	box(head, Vector3(0, -0.17, 0.385), Vector3(0.54, 0.22, 0.02), pale)   # its whiskers
	for sx: float in [-1.0, 1.0]:
		box(head, Vector3(0.12 * sx, -0.44, 0.33), Vector3(0.06, 0.42, 0.06), _part(ctx, TUSK), Vector3(0.12, 0, 0.06 * sx))
	_box_eyes(head, 0.28, 0.08, 0.2, 0.025)
	var legs: Array[Node3D] = []
	for sx: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(w * 0.48 * sx, h * 0.14, l * 0.17), "LegF")
		box(fl, Vector3(w * 0.12 * sx, -h * 0.08, l * 0.03), Vector3(w * 0.3, 0.08, l * 0.12), dark, Vector3(0, 0.5 * sx, 0))
		legs.append(fl)
	var tail := _pivot(b, Vector3(0, h * 0.18, -l * 0.38), "Tail")
	box(tail, Vector3(0, 0, -l * 0.03), Vector3(w * 0.4, h * 0.26, l * 0.08), fur)
	for sx: float in [-1.0, 1.0]:
		box(tail, Vector3(w * 0.18 * sx, -h * 0.06, -l * 0.1), Vector3(w * 0.32, 0.08, l * 0.1), dark, Vector3(0, -0.35 * sx, 0))
	if rig != null:
		rig.gait = "fluke"
		rig.tail = tail
		rig.head = head
		rig.stride_m = l * 0.4


## The Eurasian otter (sea animals, Kyle, 2026-12-24): long, low and supple,
## dark brown with a pale throat, a flat broad head with small ears, short
## legs with webbed feet and a long thick tapering tail.
static func _otter(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var leg_l := 0.07
	var mid := leg_l + 0.09
	box(b, Vector3(0, mid, -0.04), Vector3(0.17, 0.16, 0.5), fur)
	box(b, Vector3(0, mid - 0.01, 0.2), Vector3(0.15, 0.14, 0.12), fur)
	var head := _pivot(b, Vector3(0, mid + 0.02, 0.28), "Head")
	box(head, Vector3(0, 0.0, 0.05), Vector3(0.13, 0.09, 0.11), fur)
	box(head, Vector3(0, -0.03, 0.05), Vector3(0.12, 0.04, 0.1), pale)   # the pale throat and chin
	box(head, Vector3(0, -0.01, 0.12), Vector3(0.08, 0.05, 0.05), fur)
	box(head, Vector3(0, 0.0, 0.147), Vector3(0.04, 0.025, 0.008), _flat(NOSE * ctx["mul"], true))
	for sx: float in [-1.0, 1.0]:
		box(head, Vector3(0.055 * sx, 0.045, 0.01), Vector3(0.02, 0.02, 0.012), fur)
	_box_eyes(head, 0.05, 0.02, 0.1, 0.012)
	var tail := _pivot(b, Vector3(0, mid - 0.02, -0.29), "Tail")
	box(tail, Vector3(0, 0, -0.08), Vector3(0.09, 0.07, 0.16), fur)
	box(tail, Vector3(0, -0.01, -0.22), Vector3(0.05, 0.04, 0.14), fur)
	var legs: Array[Node3D] = []
	for z: float in [0.16, -0.2]:
		for sx: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(0.075 * sx, leg_l + 0.02, z), "LegF" if front else "LegH",
				leg_l + 0.02, 0.05, 0.04, fur, dark, dark, 0.016, 0.06, 0.4))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 3.0, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail


## The basking shark (sea animals, Kyle, 2026-12-24): 7 m, grey-brown and
## mottled, a pointed snout over a huge pale gaping mouth, long gill slits,
## a tall triangular dorsal fin and the top lobe of its tail out of the
## water as it cruises at the surface, a tall crescent tail.
static func _basking_shark(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var l := 7.0
	var w := 1.1
	var h := 1.15
	for sg in [[0.26, 0.92, 0.9], [0.08, 1.0, 1.0], [-0.1, 0.86, 0.86], [-0.26, 0.6, 0.62]]:
		var z := float(sg[0]) * l
		var sh := h * float(sg[2])
		box(b, Vector3(0, sh * 0.11, z), Vector3(w * float(sg[1]), sh * 0.78, l * 0.19), fur)
		box(b, Vector3(0, -sh * 0.39, z), Vector3(w * float(sg[1]) * 0.94, sh * 0.22, l * 0.19), pale)
	# The head: a conical snout, the mouth wide open below it, gill slits.
	box(b, Vector3(0, 0.12, 0.42 * l), Vector3(w * 0.78, h * 0.62, 0.1 * l), fur)
	box(b, Vector3(0, 0.22, 0.49 * l), Vector3(w * 0.44, h * 0.32, 0.06 * l), fur)
	box(b, Vector3(0, -0.26, 0.44 * l), Vector3(w * 0.84, h * 0.4, 0.1 * l), _m(ctx, "mouth"))
	box(b, Vector3(0, -0.26, 0.445 * l), Vector3(w * 0.88, h * 0.06, 0.104 * l), pale)
	_box_eyes(b, w * 0.36, 0.22, 0.45 * l, 0.06)
	for i in 5:
		for sd: float in [-1.0, 1.0]:
			box(b, Vector3(w * 0.465 * sd, -0.02, (0.33 - i * 0.035) * l), Vector3(0.02, h * 0.86, 0.03), dark)
	# Fins: the tall first dorsal, pectorals, a small second dorsal.
	box(b, Vector3(0, h * 0.5 + 0.35, 0.02 * l), Vector3(0.1, 0.7, 0.9), fur, Vector3(0.3, 0, 0))
	box(b, Vector3(0, h * 0.5 + 0.8, -0.05 * l), Vector3(0.08, 0.4, 0.4), fur, Vector3(0.5, 0, 0))
	for sd: float in [-1.0, 1.0]:
		box(b, Vector3(w * 0.75 * sd, -h * 0.38, 0.18 * l), Vector3(0.9, 0.06, 0.6), dark, Vector3(0, 0.4 * sd, -0.3 * sd))
	box(b, Vector3(0, h * 0.3, -0.3 * l), Vector3(0.06, 0.24, 0.3), fur)
	var tail := _pivot(b, Vector3(0, 0, -0.34 * l), "Tail")
	box(tail, Vector3(0, 0.0, -0.06 * l), Vector3(w * 0.3, h * 0.32, 0.12 * l), fur)
	box(tail, Vector3(0, 0.55, -0.15 * l), Vector3(0.08, 1.2, 0.35), fur, Vector3(0.6, 0, 0))
	box(tail, Vector3(0, -0.4, -0.14 * l), Vector3(0.08, 0.8, 0.3), fur, Vector3(-0.6, 0, 0))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail
		rig.stride_m = l


## A see-through material for jellyfish: colour c at alpha, shared by colour.
## It is drawn after the water's surface (render_priority) and fades itself by
## the water over it (jelly.gdshader), so it never flickers between the two.
static func _glass(c: Color, alpha: float) -> Material:
	var cache := _cache()
	var ck := "g|%s|%s" % [c.to_html(), alpha]
	if cache.has(ck):
		return cache[ck]
	var m := ShaderMaterial.new()
	m.shader = JELLY_SHADER
	m.render_priority = 1
	m.set_shader_parameter("colour", Color(c.r, c.g, c.b, alpha))
	m.set_shader_parameter("surface_y", float(cache.get("sea_surface", -1000.0)))
	cache[ck] = m
	var all: Array = cache.get("glass", [])
	all.append(m)
	cache["glass"] = all
	return m


## Whether a part's material is a jellyfish's see-through one.
static func is_glass(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader == JELLY_SHADER


## Tell the jellyfish how high the sea's drawn surface stands (each frame,
## from StormSurge.show): with an eye in the air they fade by the water over
## them.
static func set_sea_surface(y: float) -> void:
	var cache := _cache()
	if float(cache.get("sea_surface", -1000.0)) == y:
		return
	cache["sea_surface"] = y
	for m: ShaderMaterial in cache.get("glass", []):
		m.set_shader_parameter("surface_y", y)


## Jellyfish: a domed bell of stacked boxes, see-through, that pulses (the
## "jelly" gait), with tentacles hanging under it. The lion's mane: a
## red-brown bell, frilly lobes round its rim and a mane of long
## orange-yellow tentacles; the moon jellyfish: a clear bell, four pale
## rings on top and a short fringe.
static func _jellyfish(b: Node3D, ctx: Dictionary, rig: AnimalRig, lion: bool) -> void:
	var look: Dictionary = LOOK[ctx["sp"]]
	var mul: Color = ctx["mul"]
	var bell_c: Color = look["flat"] * mul
	var pale_c: Color = look["pale"] * mul
	var w := 0.46 if lion else 0.28
	var bell_m := _glass(bell_c, 0.32 if lion else 0.12)   # four layers deep seen from above
	var bell := _pivot(b, Vector3(0, 0.0, 0), "Head")
	for i in 4:
		var k := 1.0 - i * 0.22
		box(bell, Vector3(0, i * w * (0.09 if lion else 0.12), 0), Vector3(w * k, w * (0.1 if lion else 0.13), w * k), bell_m)
	if lion:
		var lobe := _coat(ctx, Color(0.8, 0.7, 0.7))   # the rim's frilly lobes, the species' coat
		for j in 8:
			var ang := j * TAU / 8.0
			box(bell, Vector3(cos(ang) * w * 0.46, -w * 0.06, sin(ang) * w * 0.46), Vector3(w * 0.22, w * 0.08, w * 0.08), lobe, Vector3(0, -ang, 0))
	else:
		var ring := _coat(ctx, Color(1.0, 0.86, 1.12))   # the four rings, its coat tinted lilac
		for j in 4:
			var ang := j * TAU / 4.0 + PI / 4.0
			box(bell, Vector3(cos(ang) * w * 0.14, w * 0.29, sin(ang) * w * 0.14), Vector3(w * 0.12, w * 0.02, w * 0.12), ring)
	var tm := _glass(pale_c, 0.45 if lion else 0.2)
	# The stomach and the short column of the mouth under the bell's middle.
	for i in 3:
		box(b, Vector3(0, w * (0.08 - i * 0.07), 0), Vector3(w * (0.3 - i * 0.07), w * 0.06, w * (0.3 - i * 0.07)), tm)
	var tent := _pivot(b, Vector3(0, -w * 0.06, 0), "Tail")
	var n := 14 if lion else 10
	var long := 1.1 if lion else 0.06
	for j in n:
		var ang := j * TAU / float(n) + 0.3
		var r := w * (0.38 - 0.12 * float(j % 3) / 2.0) if lion else w * 0.46
		var ln := long * (0.6 + 0.4 * float((j * 7) % 5) / 4.0)
		box(tent, Vector3(cos(ang) * r, -ln * 0.5, sin(ang) * r), Vector3(0.012, ln, 0.012), tm)
	if lion:
		var arm := _glass(Color(0.9, 0.5, 0.3) * mul, 0.45)
		for j in 4:
			var ang := j * TAU / 4.0
			box(tent, Vector3(cos(ang) * w * 0.08, -0.14, sin(ang) * w * 0.08), Vector3(0.05, 0.28, 0.05), arm, Vector3(0.15 * cos(ang), 0, 0.15 * sin(ang)))
	if rig != null:
		rig.gait = "jelly"
		rig.head = bell
		rig.tail = tent


## Common stingray: a broad flat diamond disc, grey-brown above, white
## below, eyes on top behind the snout, a long dark whip tail with its spine
## half way down.
static func _stingray(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	for i in 7:
		var z := 0.18 - i * 0.06
		var half := 0.25 * (1.0 - absf(z - 0.02) / 0.26)
		box(b, Vector3(0, 0.0, z), Vector3(maxf(half * 2.0, 0.06), 0.03 + 0.012 * (1.0 - absf(z) / 0.2), 0.062), fur)
		box(b, Vector3(0, -0.018, z), Vector3(maxf(half * 2.0, 0.06) * 0.94, 0.006, 0.06), pale)
	box(b, Vector3(0, 0.012, 0.22), Vector3(0.05, 0.02, 0.04), fur)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.03 * s, 0.026, 0.12), Vector3(0.016, 0.012, 0.018), _flat(EYE, true))
		box(b, Vector3(0.03 * s, 0.024, 0.09), Vector3(0.014, 0.008, 0.014), dark)
	var tail := _pivot(b, Vector3(0, 0.0, -0.18), "Tail")
	box(tail, Vector3(0, 0.0, -0.12), Vector3(0.03, 0.02, 0.24), fur)
	box(tail, Vector3(0, 0.0, -0.4), Vector3(0.014, 0.012, 0.32), dark)
	box(tail, Vector3(0, 0.014, -0.26), Vector3(0.006, 0.006, 0.09), _part(ctx, Color(0.82, 0.78, 0.66)), Vector3(0.15, 0, 0))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Veined squid: a long tapering mantle with a diamond of fins at its rear
## end, a short head with big eyes, eight short arms and two longer
## tentacles reaching forward (+z). It swims fins first, so the mantle is the
## "tail" that sways; the arms are the "head".
static func _squid(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var fin := _coat(ctx, Color(1.1, 1.08, 1.06))
	var mantle := _pivot(b, Vector3(0, 0, 0.04), "Tail")
	for i in 5:
		var z := -0.04 - i * 0.055
		var w := 0.07 * (1.0 - float(i) * 0.15)
		box(mantle, Vector3(0, 0, z), Vector3(w, w * 0.95, 0.058), fur)
	for sd: float in [-1.0, 1.0]:
		box(mantle, Vector3(0.05 * sd, 0, -0.25), Vector3(0.06, 0.008, 0.1), fin, Vector3(0, 0.5 * sd, 0))
	box(b, Vector3(0, 0, 0.055), Vector3(0.055, 0.05, 0.072), fur)   # the head, from the mantle to the arms
	_box_eyes(b, 0.03, 0.008, 0.07, 0.016)
	var arms := _pivot(b, Vector3(0, 0, 0.09), "Head")
	for j in 8:
		var ang := float(j) * TAU / 8.0
		box(arms, Vector3(cos(ang) * 0.016, sin(ang) * 0.016, 0.04), Vector3(0.01, 0.01, 0.08), pale)
	for sd: float in [-1.0, 1.0]:
		box(arms, Vector3(0.008 * sd, -0.004, 0.09), Vector3(0.008, 0.008, 0.18), pale)
	if rig != null:
		rig.gait = "fish"
		rig.tail = mantle
		rig.head = arms


## Curled octopus: a rounded mantle above its eyes, and eight arms spread
## over the bed, each in three joints curling up at the tip. The arms are the
## rig's legs (the crab gait sways them about their roots).
static func _octopus(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var head := _pivot(b, Vector3(0, 0.02, 0), "Head")
	box(head, Vector3(0, 0.03, -0.03), Vector3(0.09, 0.08, 0.11), fur)
	box(head, Vector3(0, 0.07, -0.05), Vector3(0.07, 0.04, 0.08), fur)
	box(head, Vector3(0, -0.005, 0.0), Vector3(0.1, 0.04, 0.09), fur)
	_box_eyes(head, 0.046, 0.016, 0.02, 0.014)
	var legs: Array[Node3D] = []
	var phases: Array[float] = []
	for j in 8:
		var ang := float(j) * TAU / 8.0 + PI / 8.0
		var leg := _pivot(b, Vector3(cos(ang) * 0.04, 0.0, sin(ang) * 0.04), "Leg%d" % j)
		var fan := _pivot(leg, Vector3.ZERO, "Fan")   # its direction; the rig sways the leg pivot
		fan.rotation.y = -ang + PI * 0.5
		box(fan, Vector3(0, -0.006, 0.06), Vector3(0.026, 0.018, 0.09), fur)
		box(fan, Vector3(0, -0.012, 0.06), Vector3(0.022, 0.006, 0.088), pale)
		box(fan, Vector3(0, -0.004, 0.14), Vector3(0.018, 0.014, 0.08), fur)
		box(fan, Vector3(0, 0.012, 0.19), Vector3(0.012, 0.012, 0.03), dark, Vector3(-0.8, 0, 0))
		box(fan, Vector3(0, 0.026, 0.186), Vector3(0.01, 0.014, 0.012), dark)
		legs.append(leg)
		phases.append(float(j) * 0.8)
	var tail := _pivot(b, Vector3(0, 0.05, -0.06), "Tail")
	box(tail, Vector3(0, 0.0, 0.0), Vector3(0.05, 0.03, 0.04), fur)
	_legs(rig, legs, phases, 0.12, "crab")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Herring: small and slim, a blue-green back over silver sides, one dorsal
## fin and a forked tail. Few boxes: they come in schools.
static func _herring(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.0, 0.02), Vector3(0.034, 0.058, 0.16), fur)
	box(b, Vector3(0, 0.024, 0.02), Vector3(0.036, 0.014, 0.16), dark)
	box(b, Vector3(0, -0.004, 0.115), Vector3(0.03, 0.046, 0.04), fur)
	_box_eyes(b, 0.016, 0.004, 0.12, 0.01)
	box(b, Vector3(0, 0.04, 0.025), Vector3(0.004, 0.02, 0.035), dark)
	var tail := _pivot(b, Vector3(0, 0, -0.06), "Tail")
	box(tail, Vector3(0, 0.0, -0.025), Vector3(0.02, 0.03, 0.05), fur)
	for s: float in [-1.0, 1.0]:
		box(tail, Vector3(0, 0.016 * s, -0.062), Vector3(0.004, 0.024, 0.026), dark, Vector3(0.45 * s, 0, 0))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Young grey mullet: a slim blunt-headed fish a hand long, grey above with
## faint stripes along its silver side, two small fins on its back.
static func _mullet(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.0, 0.01), Vector3(0.024, 0.032, 0.09), fur)
	box(b, Vector3(0, 0.014, 0.01), Vector3(0.025, 0.008, 0.09), dark)
	box(b, Vector3(0, -0.001, 0.066), Vector3(0.023, 0.026, 0.026), fur)
	_box_eyes(b, 0.012, 0.004, 0.068, 0.006)
	for z: float in [0.025, -0.02]:
		box(b, Vector3(0, 0.024, z), Vector3(0.003, 0.012, 0.014), dark)
	var tail := _pivot(b, Vector3(0, 0, -0.035), "Tail")
	box(tail, Vector3(0, 0.0, -0.014), Vector3(0.012, 0.018, 0.03), fur)
	for s: float in [-1.0, 1.0]:
		box(tail, Vector3(0, 0.009 * s, -0.034), Vector3(0.003, 0.014, 0.016), dark, Vector3(0.45 * s, 0, 0))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Mute swan afloat (it never comes ashore yet): y 0 is its waterline, the
## white body riding high with the wings folded over it, a long neck held in
## a curve and the black-knobbed orange bill pointing down.
static func _swan(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var body := _coat(ctx)
	var wing := _coat(ctx, Color(0.94, 0.94, 0.95))
	var bill := _m(ctx, "bill")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.03, -0.04), Vector3(0.36, 0.2, 0.74), body)
	box(b, Vector3(0, 0.05, 0.36), Vector3(0.26, 0.17, 0.12), body)
	box(b, Vector3(0, 0.16, -0.08), Vector3(0.28, 0.08, 0.6), body)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.15 * s, 0.17, -0.12), Vector3(0.09, 0.16, 0.56), wing, Vector3(0.05, 0, -0.12 * s))
		box(b, Vector3(0.11 * s, 0.21, -0.43), Vector3(0.07, 0.07, 0.16), wing, Vector3(0.18, 0, 0))
	box(b, Vector3(0, 0.19, 0.37), Vector3(0.12, 0.16, 0.13), body, Vector3(0.35, 0, 0))
	box(b, Vector3(0, 0.32, 0.39), Vector3(0.09, 0.18, 0.1), body, Vector3(-0.15, 0, 0))
	box(b, Vector3(0, 0.47, 0.36), Vector3(0.08, 0.18, 0.085), body, Vector3(-0.12, 0, 0))
	var head := _pivot(b, Vector3(0, 0.57, 0.37), "Head")
	box(head, Vector3(0, 0.02, 0.02), Vector3(0.085, 0.085, 0.13), body)
	box(head, Vector3(0, -0.005, 0.125), Vector3(0.05, 0.035, 0.1), bill, Vector3(0.3, 0, 0))
	box(head, Vector3(0, 0.025, 0.088), Vector3(0.036, 0.034, 0.03), dark)
	_box_eyes(head, 0.043, 0.03, 0.055, 0.012)
	var tail := _pivot(b, Vector3(0, 0.1, -0.4), "Tail")
	box(tail, Vector3(0, 0.02, -0.07), Vector3(0.18, 0.05, 0.16), body, Vector3(0.2, 0, 0))
	var legs: Array[Node3D] = []   # black feet, paddling under the water
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.09 * s, -0.06, -0.12), "Leg")
		box(leg, Vector3(0, -0.07, 0), Vector3(0.025, 0.14, 0.025), dark)
		box(leg, Vector3(0, -0.145, 0.03), Vector3(0.09, 0.012, 0.11), dark)
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.5, "float")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Flounder: a flatfish lying on the bed, mottled brown on top with a few
## orange spots, a fringe of fin all round, both eyes on its upper side.
static func _flounder(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.8, 0.78, 0.74))
	var spot := _m(ctx, "spot")
	box(b, Vector3(0, 0.0, 0.01), Vector3(0.15, 0.03, 0.24), fur)
	box(b, Vector3(0, 0.0, 0.01), Vector3(0.19, 0.026, 0.17), fur)
	box(b, Vector3(0, -0.004, 0.01), Vector3(0.22, 0.012, 0.2), fin)
	box(b, Vector3(0, -0.004, 0.01), Vector3(0.17, 0.012, 0.27), fin)
	for p: Vector2 in [Vector2(0.04, 0.03), Vector2(-0.05, -0.02), Vector2(0.03, -0.06), Vector2(-0.02, 0.07), Vector2(0.06, -0.01)]:
		box(b, Vector3(p.x, 0.0155, p.y), Vector3(0.016, 0.002, 0.016), spot)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.012 * s + 0.01, 0.019, 0.105), Vector3(0.01, 0.01, 0.01), _flat(EYE, true))
	var tail := _pivot(b, Vector3(0, 0, -0.11), "Tail")
	box(tail, Vector3(0, 0.0, -0.025), Vector3(0.04, 0.02, 0.05), fur)
	box(tail, Vector3(0, -0.002, -0.06), Vector3(0.09, 0.01, 0.035), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Edible crab (Cancer pagurus): a broad oval red-brown shell domed in the
## middle, its front edge scalloped like a pie crust, a pale underside, four
## jointed legs a side bent down to the bed and fanned forward and back, and
## two heavy claws held in front with black-tipped pincers.
static func _crab(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var rim := _coat(ctx, Color(1.18, 1.1, 1.0))
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	# The shell: stacked boxes rounding an oval, domed.
	box(b, Vector3(0, -0.02, 0.0), Vector3(0.15, 0.01, 0.1), pale)
	for r: Vector2 in [Vector2(0.22, 0.09), Vector2(0.2, 0.125), Vector2(0.17, 0.15), Vector2(0.12, 0.165)]:
		box(b, Vector3(0, -0.008, 0.0), Vector3(r.x, 0.016, r.y), rim)
	for r: Vector2 in [Vector2(0.19, 0.1), Vector2(0.165, 0.13), Vector2(0.12, 0.145)]:
		box(b, Vector3(0, 0.008, -0.002), Vector3(r.x, 0.018, r.y), fur)
	box(b, Vector3(0, 0.022, -0.004), Vector3(0.13, 0.014, 0.11), fur)
	box(b, Vector3(0, 0.032, -0.006), Vector3(0.085, 0.01, 0.075), fur)
	for i in 9:
		var x := -0.08 + i * 0.02
		var zf := 0.083 * sqrt(maxf(0.0, 1.0 - pow(x / 0.115, 2.0)))
		box(b, Vector3(x, 0.0, zf), Vector3(0.012, 0.012, 0.012), rim)
	_box_eyes(b, 0.014, 0.004, 0.083, 0.007)
	var legs: Array[Node3D] = []
	var phases: Array[float] = []
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var leg := _pivot(b, Vector3(0.075 * s, -0.008, 0.035 - i * 0.026), "Leg%d%s" % [i, "L" if s < 0.0 else "R"])
			var fan := _pivot(leg, Vector3.ZERO, "Fan")
			fan.rotation.y = -(0.6 - i * 0.4) * s
			box(fan, Vector3(0.045 * s, 0.016, 0.0), Vector3(0.095, 0.014, 0.016), fur, Vector3(0, 0, 0.32 * s))
			box(fan, Vector3(0.104 * s, -0.008, 0.0), Vector3(0.07, 0.011, 0.012), fur, Vector3(0, 0, -1.1 * s))
			box(fan, Vector3(0.118 * s, -0.04, 0.0), Vector3(0.007, 0.014, 0.007), dark)
			legs.append(leg)
			phases.append(PI * float((i + (0 if s < 0.0 else 1)) % 2))
	var claws := _pivot(b, Vector3(0, -0.004, 0.06), "Head")
	for s: float in [-1.0, 1.0]:
		box(claws, Vector3(0.07 * s, 0.0, 0.0), Vector3(0.05, 0.02, 0.026), fur, Vector3(0, 0.5 * s, 0))
		box(claws, Vector3(0.075 * s, 0.002, 0.035), Vector3(0.03, 0.024, 0.03), fur)
		box(claws, Vector3(0.055 * s, 0.004, 0.062), Vector3(0.042, 0.036, 0.056), fur, Vector3(0, -0.3 * s, 0))
		box(claws, Vector3(0.055 * s, 0.023, 0.062), Vector3(0.03, 0.006, 0.044), rim, Vector3(0, -0.3 * s, 0))
		box(claws, Vector3(0.036 * s, -0.004, 0.104), Vector3(0.016, 0.014, 0.04), fur, Vector3(0, -0.55 * s, 0))
		box(claws, Vector3(0.024 * s, -0.004, 0.122), Vector3(0.012, 0.012, 0.014), dark, Vector3(0, -0.55 * s, 0))
		box(claws, Vector3(0.052 * s, 0.014, 0.104), Vector3(0.014, 0.012, 0.04), fur, Vector3(0, -0.1 * s, 0))
		box(claws, Vector3(0.05 * s, 0.014, 0.124), Vector3(0.011, 0.01, 0.012), dark, Vector3(0, -0.1 * s, 0))
	var tail := _pivot(b, Vector3(0, -0.024, -0.02), "Tail")
	box(tail, Vector3(0, 0.0, 0.0), Vector3(0.05, 0.006, 0.06), pale)
	_legs(rig, legs, phases, 0.12, "crab")
	if rig != null:
		rig.head = claws
		rig.tail = tail


## Lobster: blue-black, a jointed tail ending in a fan, two big claws (one
## heavier, the crusher), long rust-red feelers and four small legs a side.
static func _lobster(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var red := _m(ctx, "red")
	box(b, Vector3(0, 0.0, 0.04), Vector3(0.075, 0.07, 0.14), fur)
	box(b, Vector3(0, -0.03, 0.04), Vector3(0.07, 0.012, 0.13), pale)
	box(b, Vector3(0, 0.005, 0.125), Vector3(0.04, 0.04, 0.04), fur)
	_box_eyes(b, 0.016, 0.022, 0.13, 0.008)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.012 * s, 0.02, 0.24), Vector3(0.004, 0.004, 0.2), red, Vector3(0, 0.12 * s, 0))
	var legs: Array[Node3D] = []
	var phases: Array[float] = []
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var leg := _pivot(b, Vector3(0.035 * s, -0.025, 0.07 - i * 0.03), "Leg%d%s" % [i, "L" if s < 0.0 else "R"])
			box(leg, Vector3(0.025 * s, -0.012, 0.0), Vector3(0.05, 0.008, 0.008), red, Vector3(0, 0, -0.5 * s))
			legs.append(leg)
			phases.append(PI * float((i + (0 if s < 0.0 else 1)) % 2))
	var claws := _pivot(b, Vector3(0, -0.005, 0.12), "Head")
	for s: float in [-1.0, 1.0]:
		var k := 1.2 if s > 0.0 else 0.95   # the crusher claw is the heavier one
		box(claws, Vector3(0.045 * s, 0.0, 0.04), Vector3(0.022, 0.022, 0.07), fur, Vector3(0, -0.35 * s, 0))
		box(claws, Vector3(0.07 * s, 0.0, 0.12), Vector3(0.045 * k, 0.03 * k, 0.09 * k), fur)
		box(claws, Vector3(0.07 * s, 0.0, 0.175), Vector3(0.02, 0.016, 0.03), red)
	var tail := _pivot(b, Vector3(0, -0.005, -0.03), "Tail")
	for i in 4:
		var w := 0.068 - i * 0.008
		box(tail, Vector3(0, 0.0, -0.025 - i * 0.04), Vector3(w, 0.05 - i * 0.004, 0.04), fur)
		box(tail, Vector3(0, -0.026 + i * 0.002, -0.025 - i * 0.04), Vector3(w - 0.006, 0.006, 0.036), pale)
	box(tail, Vector3(0, -0.01, -0.19), Vector3(0.09, 0.008, 0.04), fur)
	_legs(rig, legs, phases, 0.1, "crab")
	if rig != null:
		rig.head = claws
		rig.tail = tail


## Mallard drake: green head over a white neck ring, yellow bill, chestnut
## breast, grey-white body, dark wing with a blue speculum, dark tail with a
## curl, orange legs and webbed feet.
static func _duck(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var body := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var white := _m(ctx, "white")
	var green := _m(ctx, "head")
	box(b, Vector3(0, 0.16, -0.02), Vector3(0.18, 0.14, 0.3), body)
	box(b, Vector3(0, 0.165, 0.125), Vector3(0.17, 0.13, 0.06), _m(ctx, "chest"))
	box(b, Vector3(0, 0.095, -0.01), Vector3(0.16, 0.02, 0.28), pale)
	box(b, Vector3(0, 0.17, -0.17), Vector3(0.15, 0.1, 0.04), dark)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.093 * s, 0.18, -0.04), Vector3(0.02, 0.08, 0.2), dark)
		box(b, Vector3(0.104 * s, 0.168, -0.03), Vector3(0.004, 0.024, 0.08), _m(ctx, "speculum"))
		box(b, Vector3(0.104 * s, 0.184, -0.03), Vector3(0.0045, 0.006, 0.09), white)
		box(b, Vector3(0.104 * s, 0.153, -0.03), Vector3(0.0045, 0.006, 0.09), white)
	box(b, Vector3(0, 0.25, 0.13), Vector3(0.06, 0.08, 0.06), green)
	box(b, Vector3(0, 0.226, 0.13), Vector3(0.064, 0.014, 0.064), white)
	var head := _pivot(b, Vector3(0, 0.29, 0.14), "Head")
	box(head, Vector3(0, 0.02, 0.01), Vector3(0.075, 0.075, 0.085), green)
	box(head, Vector3(0, 0.005, 0.078), Vector3(0.045, 0.018, 0.065), _part(ctx, BILL_DUCK))
	_box_eyes(head, 0.038, 0.035, 0.02, 0.012)
	var tail := _pivot(b, Vector3(0, 0.19, -0.19), "Tail")
	box(tail, Vector3(0, 0.01, -0.03), Vector3(0.09, 0.03, 0.07), dark, Vector3(-0.3, 0, 0))
	box(tail, Vector3(0, 0.04, -0.02), Vector3(0.015, 0.03, 0.015), dark)
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.045 * s, 0.1, 0.0), "Leg")
		box(leg, Vector3(0, -0.045, 0), Vector3(0.02, 0.09, 0.02), _part(ctx, LEGS_ORANGE))
		box(leg, Vector3(0, -0.094, 0.025), Vector3(0.055, 0.012, 0.065), _part(ctx, LEGS_ORANGE))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.12, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Common eider (Kyle, question 3510): a big, heavy sea duck with a long
## wedge of a bill running up the forehead. The drake is white above and
## black below, with a black cap, a pale green nape and a creamy breast; the
## hen is barred brown all over (her coat), with a darker bill.
static func _eider(b: Node3D, ctx: Dictionary, rig: AnimalRig, hen: bool) -> void:
	var body := _coat(ctx)
	var dark := _m(ctx, "dark")
	var white := _m(ctx, "white")
	var back := body if hen else white
	var belly := _coat(ctx, Color(0.8, 0.78, 0.76)) if hen else dark
	box(b, Vector3(0, 0.17, -0.03), Vector3(0.21, 0.15, 0.34), back)
	box(b, Vector3(0, 0.12, -0.03), Vector3(0.215, 0.07, 0.33), belly)
	box(b, Vector3(0, 0.175, 0.14), Vector3(0.19, 0.13, 0.06), body if hen else _m(ctx, "chest"))
	box(b, Vector3(0, 0.17, -0.2), Vector3(0.16, 0.09, 0.04), belly)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.108 * s, 0.19, -0.05), Vector3(0.02, 0.07, 0.22), body if hen else dark)
		if not hen:
			box(b, Vector3(0.118 * s, 0.205, -0.02), Vector3(0.004, 0.03, 0.12), white)
	box(b, Vector3(0, 0.26, 0.14), Vector3(0.075, 0.08, 0.07), body if hen else white)
	var head := _pivot(b, Vector3(0, 0.3, 0.15), "Head")
	box(head, Vector3(0, 0.02, 0.01), Vector3(0.085, 0.08, 0.09), body if hen else white)
	if not hen:
		box(head, Vector3(0, 0.063, 0.015), Vector3(0.088, 0.014, 0.085), dark)
		box(head, Vector3(0, 0.03, -0.035), Vector3(0.089, 0.035, 0.02), _m(ctx, "nape"))
	var bill := _part(ctx, Color(0.36, 0.38, 0.3) if hen else Color(0.62, 0.66, 0.46))
	box(head, Vector3(0, 0.008, 0.08), Vector3(0.042, 0.03, 0.075), bill)
	box(head, Vector3(0, 0.035, 0.06), Vector3(0.03, 0.02, 0.04), bill)
	_box_eyes(head, 0.044, 0.035, 0.02, 0.012)
	var tail := _pivot(b, Vector3(0, 0.2, -0.21), "Tail")
	box(tail, Vector3(0, 0.0, -0.03), Vector3(0.1, 0.03, 0.07), dark if not hen else body, Vector3(-0.2, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.05 * s, 0.1, 0.0), "Leg")
		box(leg, Vector3(0, -0.045, 0), Vector3(0.022, 0.09, 0.022), _part(ctx, Color(0.48, 0.5, 0.36)))
		box(leg, Vector3(0, -0.094, 0.025), Vector3(0.06, 0.012, 0.07), _part(ctx, Color(0.48, 0.5, 0.36)))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.12, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Herring gull (Kyle, question 3510): white head and body, a pale grey back
## and wings with black tips spotted white, a stout yellow bill with a red
## spot, pink legs; it stands taller than a duck.
static func _gull(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var body := _coat(ctx)
	var grey := _m(ctx, "grey")
	var dark := _m(ctx, "dark")
	var white := _m(ctx, "pale")
	box(b, Vector3(0, 0.22, -0.01), Vector3(0.16, 0.14, 0.3), body)
	box(b, Vector3(0, 0.29, -0.04), Vector3(0.17, 0.02, 0.26), grey)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.088 * s, 0.25, -0.06), Vector3(0.02, 0.08, 0.3), grey)
		box(b, Vector3(0.07 * s, 0.25, -0.24), Vector3(0.02, 0.05, 0.1), dark)
		box(b, Vector3(0.081 * s, 0.255, -0.27), Vector3(0.004, 0.015, 0.02), white)
	box(b, Vector3(0, 0.31, 0.12), Vector3(0.07, 0.09, 0.06), body)
	var head := _pivot(b, Vector3(0, 0.36, 0.14), "Head")
	box(head, Vector3(0, 0.02, 0.01), Vector3(0.075, 0.075, 0.09), body)
	box(head, Vector3(0, 0.008, 0.08), Vector3(0.028, 0.026, 0.065), _part(ctx, Color(0.96, 0.82, 0.18)))
	box(head, Vector3(0, -0.005, 0.098), Vector3(0.029, 0.01, 0.014), _part(ctx, Color(0.86, 0.18, 0.1)))
	_box_eyes(head, 0.039, 0.035, 0.02, 0.011)
	var tail := _pivot(b, Vector3(0, 0.23, -0.16), "Tail")
	box(tail, Vector3(0, 0.0, -0.04), Vector3(0.1, 0.025, 0.08), body, Vector3(-0.15, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.045 * s, 0.155, 0.0), "Leg")
		box(leg, Vector3(0, -0.07, 0), Vector3(0.018, 0.14, 0.018), _part(ctx, Color(0.9, 0.66, 0.62)))
		box(leg, Vector3(0, -0.147, 0.025), Vector3(0.055, 0.012, 0.065), _part(ctx, Color(0.9, 0.66, 0.62)))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.15, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Puffin (Kyle, question 3510): small and upright, black back, collar and
## crown, a pale grey-white face, white front, the tall striped bill (red,
## yellow and blue-grey in the nesting season) and orange feet.
static func _puffin(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var body := _coat(ctx)
	var white := _m(ctx, "pale")
	box(b, Vector3(0, 0.13, -0.02), Vector3(0.12, 0.16, 0.15), body, Vector3(-0.35, 0, 0))
	box(b, Vector3(0, 0.125, 0.038), Vector3(0.1, 0.14, 0.04), white, Vector3(-0.35, 0, 0))
	box(b, Vector3(0, 0.085, 0.0), Vector3(0.124, 0.07, 0.12), white, Vector3(-0.35, 0, 0))
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.064 * s, 0.14, -0.03), Vector3(0.014, 0.1, 0.12), body, Vector3(-0.35, 0, 0))
	box(b, Vector3(0, 0.225, 0.03), Vector3(0.07, 0.04, 0.06), body)
	var head := _pivot(b, Vector3(0, 0.255, 0.04), "Head")
	box(head, Vector3(0, 0.02, 0.0), Vector3(0.07, 0.065, 0.07), body)
	for s: float in [-1.0, 1.0]:
		box(head, Vector3(0.0355 * s, 0.015, 0.01), Vector3(0.002, 0.04, 0.045), _m(ctx, "face"))
	box(head, Vector3(0, 0.01, 0.048), Vector3(0.022, 0.045, 0.03), _part(ctx, Color(0.9, 0.34, 0.14)))
	box(head, Vector3(0, 0.012, 0.035), Vector3(0.023, 0.04, 0.008), _part(ctx, Color(0.95, 0.78, 0.2)))
	box(head, Vector3(0, 0.012, 0.03), Vector3(0.024, 0.042, 0.006), _part(ctx, Color(0.5, 0.56, 0.62)))
	_box_eyes(head, 0.036, 0.03, 0.02, 0.009)
	var tail := _pivot(b, Vector3(0, 0.07, -0.09), "Tail")
	box(tail, Vector3(0, 0.0, -0.02), Vector3(0.06, 0.02, 0.04), body, Vector3(0.2, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.03 * s, 0.05, 0.0), "Leg")
		box(leg, Vector3(0, -0.022, 0), Vector3(0.014, 0.045, 0.014), _part(ctx, LEGS_ORANGE))
		box(leg, Vector3(0, -0.046, 0.018), Vector3(0.04, 0.008, 0.05), _part(ctx, LEGS_ORANGE))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.06, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Greylag goose: grey-brown barred body, pale belly and white under the
## tail, long neck, orange bill and legs.
static func _goose(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var body := _coat(ctx)
	var wing := _coat(ctx, Color(0.78, 0.75, 0.72))
	var neck := _coat(ctx, Color(0.88, 0.86, 0.84))
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.27, -0.03), Vector3(0.28, 0.22, 0.5), body)
	box(b, Vector3(0, 0.155, -0.04), Vector3(0.26, 0.03, 0.46), _m(ctx, "pale"))
	box(b, Vector3(0, 0.24, -0.285), Vector3(0.22, 0.14, 0.04), _m(ctx, "white"))
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.146 * s, 0.3, -0.07), Vector3(0.025, 0.14, 0.36), wing)
	box(b, Vector3(0, 0.36, 0.2), Vector3(0.1, 0.1, 0.1), neck)
	box(b, Vector3(0, 0.5, 0.21), Vector3(0.075, 0.26, 0.075), neck)
	var head := _pivot(b, Vector3(0, 0.63, 0.21), "Head")
	box(head, Vector3(0, 0.02, 0.01), Vector3(0.085, 0.08, 0.1), neck)
	box(head, Vector3(0, 0.0, 0.095), Vector3(0.055, 0.03, 0.08), _part(ctx, BILL_GOOSE))
	box(head, Vector3(0, 0.0, 0.137), Vector3(0.04, 0.02, 0.006), _part(ctx, Color(0.88, 0.82, 0.72)))
	_box_eyes(head, 0.043, 0.035, 0.02, 0.014)
	var tail := _pivot(b, Vector3(0, 0.31, -0.28), "Tail")
	box(tail, Vector3(0, 0.01, -0.04), Vector3(0.16, 0.04, 0.08), dark, Vector3(-0.25, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.07 * s, 0.16, 0.0), "Leg")
		box(leg, Vector3(0, -0.07, 0), Vector3(0.035, 0.14, 0.035), _part(ctx, LEGS_ORANGE))
		box(leg, Vector3(0, -0.152, 0.04), Vector3(0.08, 0.016, 0.1), _part(ctx, LEGS_ORANGE))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.19, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## A duckling or gosling (Husbandry young): a round ball of down with a
## big head, a short neck, stubby wing buds and a small dark bill, no adult
## plumage. Ducklings are dark brown above with a yellow face and belly;
## goslings are olive-yellow all over, greyer on the back.
static func _chick(b: Node3D, ctx: Dictionary, rig: AnimalRig, goose: bool) -> void:
	var down_back := _part(ctx, Color(0.62, 0.6, 0.34) if goose else Color(0.42, 0.33, 0.18))
	var down := _part(ctx, Color(0.84, 0.8, 0.42) if goose else Color(0.93, 0.82, 0.38))
	var bill := _part(ctx, Color(0.24, 0.24, 0.22))
	var feet := _part(ctx, Color(0.42, 0.38, 0.3) if goose else Color(0.62, 0.52, 0.3))
	var k := 1.4 if goose else 1.0   # goslings are bigger birds
	box(b, Vector3(0, 0.15 * k, 0), Vector3(0.16, 0.13, 0.2) * k, down)
	box(b, Vector3(0, 0.205 * k, -0.01 * k), Vector3(0.165, 0.035, 0.19) * k, down_back)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.085 * s * k, 0.17 * k, -0.02 * k), Vector3(0.018, 0.06, 0.09) * k, down_back)
	var head := _pivot(b, Vector3(0, 0.25 * k, 0.09 * k), "Head")
	box(head, Vector3(0, 0.02 * k, 0.01 * k), Vector3(0.1, 0.095, 0.1) * k, down)
	box(head, Vector3(0, 0.06 * k, 0.0), Vector3(0.102, 0.03, 0.1) * k, down_back)
	if not goose:   # the duckling's dark eye stripe
		for s: float in [-1.0, 1.0]:
			box(head, Vector3(0.051 * s * k, 0.025 * k, 0.015 * k), Vector3(0.004, 0.012, 0.07) * k, down_back)
	box(head, Vector3(0, 0.005 * k, 0.075 * k), Vector3(0.04, 0.018, 0.04) * k, bill)
	_box_eyes(head, 0.05 * k, 0.03 * k, 0.025 * k, 0.014 * k)
	var tail := _pivot(b, Vector3(0, 0.17 * k, -0.1 * k), "Tail")
	box(tail, Vector3(0, 0.0, -0.015 * k), Vector3(0.06, 0.03, 0.03) * k, down_back, Vector3(-0.4, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.04 * s * k, 0.09 * k, 0.0), "Leg")
		box(leg, Vector3(0, -0.04 * k, 0), Vector3(0.02, 0.08, 0.02) * k, feet)
		box(leg, Vector3(0, -0.084 * k, 0.02 * k), Vector3(0.05, 0.012, 0.05) * k, feet)
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.1 * k, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Beaver: low heavy body, round head with a pale muzzle and two white
## incisors, tiny ears, dark webbed feet, a broad flat dark tail.
static func _beaver(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var feet := _part(ctx, LOOK["beaver"]["dark"])
	box(b, Vector3(0, 0.19, -0.02), Vector3(0.3, 0.26, 0.5), fur)
	var head := _pivot(b, Vector3(0, 0.22, 0.25), "Head")
	box(head, Vector3(0, 0.0, 0.06), Vector3(0.18, 0.16, 0.14), fur)
	box(head, Vector3(0, -0.035, 0.145), Vector3(0.12, 0.08, 0.05), pale)
	box(head, Vector3(0, -0.005, 0.172), Vector3(0.05, 0.03, 0.008), _flat(NOSE * ctx["mul"], true))
	for s: float in [-1.0, 1.0]:
		box(head, Vector3(0.012 * s, -0.085, 0.158), Vector3(0.02, 0.036, 0.012), _part(ctx, LOOK["beaver"]["white"]))
		box(head, Vector3(0.07 * s, 0.09, 0.03), Vector3(0.035, 0.03, 0.02), fur)
	_box_eyes(head, 0.09, 0.03, 0.09, 0.018)
	var tail := _pivot(b, Vector3(0, 0.08, -0.27), "Tail")
	box(tail, Vector3(0, -0.01, -0.17), Vector3(0.15, 0.03, 0.34), feet)
	var legs: Array[Node3D] = []
	for z: float in [0.14, -0.18]:
		for s: float in [-1.0, 1.0]:
			var hind := z < 0.0
			var leg := _pivot(b, Vector3(0.12 * s, 0.1, z), "LegH" if hind else "LegF")
			box(leg, Vector3(0, -0.04, 0), Vector3(0.07 if hind else 0.06, 0.08, 0.08 if hind else 0.07), fur)
			box(leg, Vector3(0, -0.088, 0.04 if hind else 0.03), Vector3(0.08 if hind else 0.06, 0.024, 0.12 if hind else 0.08), feet)
			legs.append(leg)
	_legs(rig, legs, [0.0, PI, PI, 0.0], 0.25, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Red deer stag and roe buck: red-brown coat, pale throat bib, belly stripe
## and rump patch (white on the roe), pale-tipped muzzle with a dark nose,
## ears out to the sides, dark hooves; branched antlers on the red deer,
## short three-tined ones on the roe.
static func _deer(b: Node3D, ctx: Dictionary, rig: AnimalRig, sp: String) -> void:
	var red := sp == "red_deer"
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var hoof := _part(ctx, HOOF)
	var L := 1.15 if red else 0.75
	var H := 0.5 if red else 0.34
	var W := 0.4 if red else 0.27
	var leg_l := 0.85 if red else 0.55
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur)
	box(b, Vector3(0, mid - H * 0.5 + 0.025, 0.0), Vector3(W + 0.004, 0.05, L * 0.7), pale)
	box(b, Vector3(0, mid + H * 0.05, -L * 0.5 - 0.012), Vector3(W * 0.75, H * 0.6, 0.025), pale if red else _m(ctx, "white"))
	var tail := _pivot(b, Vector3(0, mid + H * 0.32, -L * 0.5 - 0.02), "Tail")
	if red:
		box(tail, Vector3(0, -0.06, -0.02), Vector3(0.07, 0.14, 0.035), fur)
	var nl := 0.45 if red else 0.3
	var tilt := 0.3
	var neck_at := Vector3(0, mid + H * 0.2, L * 0.42)
	var neck := _pivot(b, neck_at, "Neck")
	neck.rotation.x = tilt
	box(neck, Vector3(0, nl * 0.5, 0), Vector3(W * 0.55, nl + H * 0.3, W * 0.55), fur)
	box(neck, Vector3(0, nl * 0.25, W * 0.28), Vector3(W * 0.45, nl * 0.6, 0.02), pale)
	var hl := 0.32 if red else 0.22
	var head := _pivot(b, neck_at + Basis(Vector3.RIGHT, tilt) * Vector3(0, nl, 0) + Vector3(0, 0, 0.02), "Head")
	box(head, Vector3(0, 0, hl * 0.25), Vector3(W * 0.5, hl * 0.55, hl * 0.6), fur)
	box(head, Vector3(0, -hl * 0.1, hl * 0.6), Vector3(W * 0.3, hl * 0.35, hl * 0.3), fur)
	box(head, Vector3(0, -hl * 0.12, hl * 0.76), Vector3(W * 0.31, hl * 0.32, hl * 0.06), pale)
	box(head, Vector3(0, -hl * 0.04, hl * 0.795), Vector3(W * 0.2, hl * 0.14, 0.012), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, W * 0.25, hl * 0.08, hl * 0.35, maxf(0.014, hl * 0.07))
	var ears: Array[Node3D] = []
	var ek := 1.0 if red else 1.3
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(W * 0.2 * s, hl * 0.22, hl * 0.05), "Ear")
		ear.rotation = Vector3(-0.1, 0, -0.9 * s)
		box(ear, Vector3(0, hl * 0.2 * ek, 0), Vector3(hl * 0.18 * ek, hl * 0.4 * ek, 0.025), fur)
		box(ear, Vector3(0, hl * 0.2 * ek, 0.014), Vector3(hl * 0.12 * ek, hl * 0.3 * ek, 0.006), pale)
		ears.append(ear)
	if not bool(ctx["skinned"]):
		var am := _part(ctx, ANTLER)
		for s: float in [-1.0, 1.0]:
			var ant := _pivot(head, Vector3((0.06 if red else 0.035) * s, hl * 0.3, hl * 0.15), "Antler")
			if red:
				ant.rotation = Vector3(-0.25, 0, -0.35 * s)
				box(ant, Vector3(0, 0.22, 0), Vector3(0.035, 0.44, 0.035), am)
				box(ant, Vector3(0, 0.07, 0.065), Vector3(0.025, 0.025, 0.13), am, Vector3(-0.5, 0, 0))
				box(ant, Vector3(0, 0.2, 0.06), Vector3(0.025, 0.025, 0.12), am, Vector3(-0.6, 0, 0))
				box(ant, Vector3(0, 0.48, 0.03), Vector3(0.025, 0.14, 0.025), am, Vector3(0.35, 0, 0))
				box(ant, Vector3(0, 0.48, -0.03), Vector3(0.025, 0.14, 0.025), am, Vector3(-0.35, 0, 0))
				box(ant, Vector3(0, 0.36, 0.05), Vector3(0.022, 0.022, 0.1), am, Vector3(-0.8, 0, 0))
			else:
				ant.rotation = Vector3(-0.1, 0, -0.12 * s)
				box(ant, Vector3(0, 0.012, 0), Vector3(0.032, 0.024, 0.032), _part(ctx, LOOK[sp]["dark"]))
				box(ant, Vector3(0, 0.09, 0), Vector3(0.022, 0.18, 0.022), am)
				box(ant, Vector3(0, 0.12, 0.03), Vector3(0.016, 0.016, 0.06), am, Vector3(-0.9, 0, 0))
				box(ant, Vector3(0, 0.16, -0.025), Vector3(0.016, 0.016, 0.05), am, Vector3(0.9, 0, 0))
	var legs: Array[Node3D] = []
	for z: float in [L * 0.4, -L * 0.38]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			var w_up := (0.11 if red else 0.075) * (1.0 if front else 1.15)
			legs.append(_leg(b, Vector3(W * 0.3 * s, leg_l + 0.03, z), "LegF" if front else "LegH",
				leg_l + 0.03, w_up, 0.06 if red else 0.045, fur, fur, hoof, 0.07 if red else 0.05, 0.075 if red else 0.055))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Wild boar: deep body high at the shoulders with a bristle crest, big
## wedge head, long snout with a flat dark disc, white tusks, dark hooves.
static func _boar(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var piglet := bool(ctx["young"])
	# A piglet: warm brown with pale stripes along its sides (a wild boar's
	# young), no crest and no tusks, a bigger head and a short snout.
	var fur := _coat(ctx, Color(1.3, 1.08, 0.88) if piglet else Color.WHITE)
	var crest := _coat(ctx, Color(0.82, 0.8, 0.78))
	var L := 0.95
	var H := 0.5
	var W := 0.42
	var leg_l := 0.36
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid + 0.03, L * 0.15), Vector3(W, H + 0.08, L * 0.6), fur)
	box(b, Vector3(0, mid - 0.01, -L * 0.27), Vector3(W * 0.94, H * 0.9, L * 0.42), fur)
	if piglet and not bool(ctx["skinned"]):
		var stripe := _part(ctx, Color(0.78, 0.64, 0.44))
		for s: float in [-1.0, 1.0]:
			for k in 3:
				var y := mid + H * (0.32 - k * 0.24)
				box(b, Vector3((W * 0.5 + 0.004) * s, y, -0.02), Vector3(0.012, 0.045, L * 0.86), stripe)
		box(b, Vector3(0, mid + H * 0.5 + 0.044, -0.02), Vector3(0.05, 0.012, L * 0.86), stripe)
	elif not bool(ctx["skinned"]):
		box(b, Vector3(0, mid + H * 0.5 + 0.1, 0.05), Vector3(W * 0.5, 0.08, L * 0.62), crest)
	var head := _pivot(b, Vector3(0, mid + 0.02, L * 0.45), "Head")
	box(head, Vector3(0, 0, 0.1), Vector3(W * 0.8, H * 0.75, 0.24), fur)
	var sn := 0.55 if piglet else 1.0   # snout length
	box(head, Vector3(0, -0.07, 0.21 + 0.08 * sn), Vector3(W * 0.42, 0.14, 0.16 * sn), fur)
	box(head, Vector3(0, -0.07, 0.21 + 0.165 * sn), Vector3(W * 0.44, 0.15, 0.016), _part(ctx, Color(0.12, 0.1, 0.09)))
	for s: float in [-1.0, 1.0]:
		box(head, Vector3(0.03 * s, -0.07, 0.218 + 0.166 * sn), Vector3(0.022, 0.032, 0.004), _flat(EYE))
		if not piglet:
			box(head, Vector3(W * 0.23 * s, -0.03, 0.33), Vector3(0.03, 0.1, 0.03), _part(ctx, TUSK), Vector3(0.2, 0, 0))
	_box_eyes(head, W * 0.4, 0.05, 0.14, 0.022)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(W * 0.28 * s, H * 0.38, 0.02), "Ear")
		ear.rotation = Vector3(-0.3, 0, -0.2 * s)
		box(ear, Vector3(0, 0.05, 0), Vector3(0.09, 0.1, 0.035), fur)
		box(ear, Vector3(0, 0.11, 0), Vector3(0.05, 0.03, 0.03), fur)
		ears.append(ear)
	if piglet:
		head.scale = Vector3.ONE * 1.3
	var tail := _pivot(b, Vector3(0, mid + H * 0.25, -L * 0.48 - 0.01), "Tail")
	box(tail, Vector3(0, -0.07, -0.02), Vector3(0.035, 0.14, 0.035), fur)
	var hoof := _part(ctx, LOOK["boar"]["dark"])
	var legs: Array[Node3D] = []
	for z: float in [L * 0.32, -L * 0.36]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.3 * s, leg_l + 0.04, z), "LegF" if front else "LegH",
				leg_l + 0.04, 0.12, 0.095, fur, fur, hoof, 0.07, 0.11))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Red fox: slim orange body, white throat, chest, cheeks and belly, black
## nose, black-tipped ears, black socks, a long bushy tail with a white tip.
static func _fox(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var L := 0.5
	var H := 0.2
	var W := 0.16
	var leg_l := 0.26
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur)
	box(b, Vector3(0, mid - H * 0.5 + 0.012, 0.03), Vector3(W + 0.004, 0.025, L * 0.6), pale)
	box(b, Vector3(0, mid - 0.02, L * 0.5 + 0.006), Vector3(W * 0.8, H * 0.8, 0.014), pale)
	var tilt := 0.35
	var neck_at := Vector3(0, mid + H * 0.2, L * 0.44)
	var neck := _pivot(b, neck_at, "Neck")
	neck.rotation.x = tilt
	box(neck, Vector3(0, 0.06, 0), Vector3(W * 0.75, 0.16, W * 0.75), fur)
	box(neck, Vector3(0, 0.04, W * 0.38), Vector3(W * 0.6, 0.12, 0.012), pale)
	var head := _pivot(b, neck_at + Basis(Vector3.RIGHT, tilt) * Vector3(0, 0.13, 0), "Head")
	box(head, Vector3(0, 0.0, 0.03), Vector3(0.13, 0.11, 0.12), fur)
	box(head, Vector3(0, -0.035, 0.05), Vector3(0.134, 0.04, 0.1), pale)
	box(head, Vector3(0, -0.02, 0.12), Vector3(0.06, 0.05, 0.08), fur)
	box(head, Vector3(0, -0.04, 0.12), Vector3(0.062, 0.014, 0.08), pale)
	box(head, Vector3(0, -0.012, 0.162), Vector3(0.03, 0.025, 0.01), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, 0.066, 0.015, 0.06, 0.014)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.04 * s, 0.055, 0.0), "Ear")
		ear.rotation = Vector3(-0.1, 0, -0.1 * s)
		box(ear, Vector3(0, 0.035, 0), Vector3(0.05, 0.07, 0.02), fur)
		box(ear, Vector3(0, 0.03, 0.011), Vector3(0.03, 0.04, 0.004), pale)
		box(ear, Vector3(0, 0.075, 0), Vector3(0.042, 0.02, 0.021), dark)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, mid + H * 0.2, -L * 0.5), "Tail")
	var hang := _pivot(tail, Vector3.ZERO, "Hang")
	hang.rotation.x = -0.6
	box(hang, Vector3(0, 0, -0.17), Vector3(0.1, 0.1, 0.32), fur)
	box(hang, Vector3(0, 0, -0.36), Vector3(0.094, 0.094, 0.07), pale)
	var legs: Array[Node3D] = []
	for z: float in [L * 0.38, -L * 0.38]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.32 * s, leg_l + 0.03, z), "LegF" if front else "LegH",
				leg_l + 0.03, 0.055, 0.042, fur, dark, dark, 0.025, 0.06, 0.45))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Wild goat and wild sheep (Q333, Block): a short deep body on stocky legs,
## dark hooves. The goat has a dark stripe down its back, a beard and horns
## swept back; the sheep (a mouflon) a thick fleece, pale saddle patches,
## muzzle and belly, and horns curled down beside its head.
static func _caprine(b: Node3D, ctx: Dictionary, rig: AnimalRig, sp: String) -> void:
	var goat := sp == "goat"
	# A kid or lamb: no horns (a kid shows two small buds), no beard and no
	# ram's mane, a big head and long legs for its body.
	var young := bool(ctx["young"])
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var hoof := _part(ctx, HOOF)
	var skinned := bool(ctx["skinned"])
	var L := 0.66 if goat else 0.7
	var H := 0.3 if goat else 0.34
	var W := 0.26 if goat else 0.32
	var leg_l := 0.45 if goat else 0.4
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur)
	box(b, Vector3(0, mid - H * 0.5 + 0.02, 0.0), Vector3(W + 0.004, 0.04, L * 0.7), pale)
	if not skinned:
		if goat:
			box(b, Vector3(0, mid + H * 0.5 + 0.01, 0), Vector3(0.05, 0.025, L * 0.9), dark)
		elif young:
			pass
		else:
			box(b, Vector3(0, mid + 0.02, 0), Vector3(W + 0.07, H + 0.07, L * 0.92), fur)
			for s: float in [-1.0, 1.0]:
				box(b, Vector3((W * 0.5 + 0.04) * s, mid + 0.04, -L * 0.05), Vector3(0.012, H * 0.45, L * 0.4), pale)
	var tail := _pivot(b, Vector3(0, mid + H * 0.35, -L * 0.5 - 0.02), "Tail")
	box(tail, Vector3(0, -0.03, -0.015), Vector3(0.04, 0.08 if goat else 0.1, 0.03), dark if goat else fur)
	var nl := 0.22 if goat else 0.16
	var tilt := 0.35
	var neck_at := Vector3(0, mid + H * 0.15, L * 0.42)
	var neck := _pivot(b, neck_at, "Neck")
	neck.rotation.x = tilt
	box(neck, Vector3(0, nl * 0.5, 0), Vector3(W * 0.55, nl + H * 0.3, W * 0.6), fur)
	var hl := 0.18 if goat else 0.17
	var head := _pivot(b, neck_at + Basis(Vector3.RIGHT, tilt) * Vector3(0, nl, 0) + Vector3(0, 0, 0.02), "Head")
	box(head, Vector3(0, 0, hl * 0.25), Vector3(W * 0.55, hl * 0.6, hl * 0.65), fur)
	box(head, Vector3(0, -hl * 0.1, hl * 0.65), Vector3(W * 0.36, hl * 0.4, hl * 0.4), fur)
	box(head, Vector3(0, -hl * 0.12, hl * 0.86), Vector3(W * 0.37, hl * 0.36, hl * 0.06), pale)
	box(head, Vector3(0, -hl * 0.02, hl * 0.895), Vector3(W * 0.22, hl * 0.14, 0.012), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, W * 0.28, hl * 0.1, hl * 0.4, maxf(0.014, hl * 0.08))
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(W * 0.28 * s, hl * 0.15, hl * 0.05), "Ear")
		ear.rotation = Vector3(-0.1, 0, -1.3 * s)
		box(ear, Vector3(0, hl * 0.22, 0), Vector3(hl * 0.22, hl * 0.45, 0.022), fur)
		ears.append(ear)
	if young:
		head.scale = Vector3.ONE * 1.4
		for ear in ears:
			ear.scale = Vector3(1.1, 1.1, 1.0)
		if goat:
			for s: float in [-1.0, 1.0]:
				box(head, Vector3(0.035 * s, hl * 0.33, hl * 0.12), Vector3(0.018, 0.022, 0.018), _part(ctx, HORN))
	elif not skinned:
		var hm := _part(ctx, HORN)
		for s: float in [-1.0, 1.0]:
			var horn := _pivot(head, Vector3(0.035 * s if goat else 0.06 * s, hl * 0.3, hl * 0.12), "Horn")
			if goat:
				horn.rotation = Vector3(-0.9, 0, -0.12 * s)
				box(horn, Vector3(0, 0.08, 0), Vector3(0.025, 0.16, 0.03), hm)
				box(horn, Vector3(0, 0.17, -0.025), Vector3(0.02, 0.06, 0.02), hm, Vector3(-0.6, 0, 0))
			else:
				horn.rotation = Vector3(-1.1, 0, -0.35 * s)
				box(horn, Vector3(0, 0.06, 0), Vector3(0.04, 0.12, 0.05), hm)
				box(horn, Vector3(0.02 * s, 0.1, 0.06), Vector3(0.035, 0.05, 0.1), hm, Vector3(1.1, 0, 0))
				box(horn, Vector3(0.03 * s, 0.03, 0.1), Vector3(0.03, 0.08, 0.035), hm, Vector3(0.3, 0, 0))
		if goat:
			box(head, Vector3(0, -hl * 0.42, hl * 0.62), Vector3(0.04, 0.09, 0.04), dark)   # beard
	if bool(ctx.get("halter", false)):
		CattleModels.small_halter(ctx, head, W, hl)
	var legs: Array[Node3D] = []
	if young:
		# Long legs under a short body: lift the body, legs reach the ground.
		for c in b.get_children():
			if c is Node3D:
				(c as Node3D).position.y += leg_l * 0.3
		leg_l *= 1.3
	for z: float in [L * 0.36, -L * 0.36]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.3 * s, leg_l + 0.03, z), "LegF" if front else "LegH",
				leg_l + 0.03, 0.075, 0.05, fur, pale if not goat else fur, hoof, 0.05, 0.06))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Badger (a hive raider, Block 2026-12-21): a low, wide, wedge-shaped body
## on short black legs, grizzled grey back, a white head with a black stripe
## through each eye, small white-edged ears, a short pale tail and long
## digging claws.
static func _badger(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var L := 0.62
	var H := 0.22
	var W := 0.3
	var leg_l := 0.12
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid + 0.01, -0.03), Vector3(W, H, L * 0.7), fur)
	box(b, Vector3(0, mid - 0.01, L * 0.27), Vector3(W * 0.86, H * 0.86, L * 0.3), fur)
	box(b, Vector3(0, mid - H * 0.5 + 0.015, 0.0), Vector3(W * 0.9, 0.03, L * 0.8), dark)   # black belly
	var head := _pivot(b, Vector3(0, mid, L * 0.45), "Head")
	box(head, Vector3(0, 0.0, 0.06), Vector3(0.15, 0.12, 0.13), pale)
	box(head, Vector3(0, -0.015, 0.16), Vector3(0.08, 0.07, 0.1), pale)   # tapering snout
	for sx: float in [-1.0, 1.0]:
		# The black stripe from the nose back over each eye to the ear.
		box(head, Vector3(0.045 * sx, 0.01, 0.08), Vector3(0.036, 0.124, 0.2), dark)
	box(head, Vector3(0, -0.012, 0.213), Vector3(0.04, 0.03, 0.012), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, 0.064, 0.02, 0.11, 0.012)
	var ears: Array[Node3D] = []
	for sx: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.06 * sx, 0.06, 0.0), "Ear")
		box(ear, Vector3(0, 0.015, 0), Vector3(0.04, 0.03, 0.018), dark)
		box(ear, Vector3(0, 0.032, 0), Vector3(0.042, 0.008, 0.02), pale)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, mid + H * 0.25, -L * 0.38), "Tail")
	box(tail, Vector3(0, -0.01, -0.05), Vector3(0.07, 0.05, 0.1), fur)
	var claw := _part(ctx, Color(0.72, 0.68, 0.6))
	var legs: Array[Node3D] = []
	for z: float in [L * 0.28, -L * 0.28]:
		for sx: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.36 * sx, leg_l + 0.02, z), "LegF" if front else "LegH",
				leg_l + 0.02, 0.07, 0.06, dark, dark, claw if front else dark, 0.02, 0.08, 0.4))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 2.4, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Brown bear (a hive raider, Block 2026-12-21): a big heavy body with the
## shoulder hump, thick legs with pale claws, a broad head with a paler,
## longer muzzle, small round ears and a stub of a tail.
static func _bear(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var muzzle := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var L := 1.5
	var H := 0.68
	var W := 0.66
	var leg_l := 0.5
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid, -0.12), Vector3(W, H, L * 0.62), fur)
	box(b, Vector3(0, mid + 0.04, L * 0.28), Vector3(W * 0.96, H + 0.08, L * 0.32), fur)
	box(b, Vector3(0, mid + H * 0.5 + 0.1, L * 0.24), Vector3(W * 0.6, 0.14, L * 0.24), fur)   # shoulder hump
	box(b, Vector3(0, mid - H * 0.5 + 0.02, -0.05), Vector3(W * 0.9, 0.04, L * 0.8), dark)
	var head := _pivot(b, Vector3(0, mid + 0.08, L * 0.46), "Head")
	box(head, Vector3(0, 0.0, 0.12), Vector3(0.4, 0.34, 0.3), fur)
	box(head, Vector3(0, -0.06, 0.34), Vector3(0.2, 0.17, 0.18), muzzle)
	box(head, Vector3(0, -0.03, 0.435), Vector3(0.1, 0.07, 0.02), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, 0.14, 0.05, 0.27, 0.028)
	var ears: Array[Node3D] = []
	for sx: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.15 * sx, 0.19, 0.06), "Ear")
		box(ear, Vector3(0, 0.03, 0), Vector3(0.09, 0.08, 0.05), fur)
		box(ear, Vector3(0, 0.03, 0.026), Vector3(0.05, 0.05, 0.004), dark)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, mid + H * 0.3, -L * 0.43), "Tail")
	box(tail, Vector3(0, -0.02, -0.04), Vector3(0.1, 0.09, 0.08), fur)
	var claw := _part(ctx, Color(0.78, 0.74, 0.66))
	var legs: Array[Node3D] = []
	for z: float in [L * 0.3, -L * 0.33]:
		for sx: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.32 * sx, leg_l + 0.06, z), "LegF" if front else "LegH",
				leg_l + 0.06, 0.24, 0.2, fur, dark, claw, 0.06, 0.24, 0.5))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.5, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


# --- River and lake fish (asked for by Kyle, 2026-12-24) --------------------

const EYE_RED := Color(0.78, 0.2, 0.1)


## Eyes with a red ring round the pupil (roach and tench).
static func _ring_eyes(b: Node3D, x: float, y: float, z: float, e: float, ring: Color) -> void:
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(x * s, y, z), Vector3(e * 0.3, e * 1.5, e * 1.5), _flat(ring, true))
		box(b, Vector3((x + e * 0.1) * s, y, z), Vector3(e * 0.3, e * 0.8, e * 0.8), _flat(EYE, true))


## A forked tail fin: two blades swept up and down from the tail stem.
static func _fork(tail: Node3D, z: float, h: float, l: float, m: Material) -> void:
	for s: float in [-1.0, 1.0]:
		box(tail, Vector3(0, h * 0.42 * s, z), Vector3(0.008, h * 0.62, l), m, Vector3(0.42 * s, 0, 0))


## Atlantic salmon: a long, deep-bodied fish, steel-blue back over bright
## silver sides with black X-shaped spots above the lateral line, a small
## pointed head, the little adipose fin before a broad, slightly forked tail.
static func _salmon(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.82, 0.84, 0.86))
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.0, 0.03), Vector3(0.1, 0.14, 0.42), fur)
	box(b, Vector3(0, 0.058, 0.03), Vector3(0.09, 0.028, 0.4), dark)
	box(b, Vector3(0, -0.058, 0.04), Vector3(0.094, 0.026, 0.38), pale)
	box(b, Vector3(0, 0.002, 0.28), Vector3(0.088, 0.112, 0.1), fur)
	box(b, Vector3(0, 0.04, 0.28), Vector3(0.08, 0.034, 0.1), dark)
	box(b, Vector3(0, -0.012, 0.35), Vector3(0.066, 0.07, 0.05), fur)
	box(b, Vector3(0, -0.03, 0.3755), Vector3(0.044, 0.005, 0.003), _flat(EYE))
	_box_eyes(b, 0.045, 0.012, 0.305, 0.016)
	var spots := [Vector2(0.03, 0.2), Vector2(0.045, 0.13), Vector2(0.022, 0.08), Vector2(0.04, 0.02),
		Vector2(0.028, -0.06), Vector2(0.034, 0.25), Vector2(0.05, -0.02)]
	for s: float in [-1.0, 1.0]:
		for p: Vector2 in spots:
			box(b, Vector3(0.0505 * s, p.x, p.y), Vector3(0.002, 0.008, 0.01), _flat(EYE))
	box(b, Vector3(0, 0.1, 0.08), Vector3(0.01, 0.06, 0.08), fin)
	box(b, Vector3(0, 0.082, -0.15), Vector3(0.008, 0.02, 0.025), fin)
	box(b, Vector3(0, -0.085, -0.12), Vector3(0.008, 0.04, 0.06), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.055 * s, -0.04, 0.22), Vector3(0.04, 0.008, 0.05), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.03 * s, -0.08, -0.01), Vector3(0.01, 0.03, 0.045), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.18), "Tail")
	box(tail, Vector3(0, 0.0, -0.06), Vector3(0.05, 0.075, 0.12), fur)
	_fork(tail, -0.145, 0.17, 0.06, fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Grayling: a slim silver-grey river fish with a few dark spots behind the
## head, a small mouth, and the great sail of a dorsal fin, purple-grey with
## a red edge; adipose fin and a forked tail.
static func _grayling(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.8, 0.74, 0.86))
	var pale := _m(ctx, "pale")
	var sail := _m(ctx, "sail")
	box(b, Vector3(0, 0.0, 0.02), Vector3(0.05, 0.075, 0.2), fur)
	box(b, Vector3(0, -0.032, 0.025), Vector3(0.046, 0.014, 0.19), pale)
	box(b, Vector3(0, -0.004, 0.14), Vector3(0.044, 0.06, 0.06), fur)
	box(b, Vector3(0, -0.012, 0.178), Vector3(0.03, 0.034, 0.02), fur)
	_box_eyes(b, 0.023, 0.004, 0.155, 0.012)
	for p: Vector2 in [Vector2(0.01, 0.1), Vector2(-0.006, 0.085), Vector2(0.016, 0.07), Vector2(0.0, 0.115)]:
		for s: float in [-1.0, 1.0]:
			box(b, Vector3(0.0255 * s, p.x, p.y), Vector3(0.002, 0.006, 0.006), _flat(EYE))
	for i in 7:
		var z := 0.095 - i * 0.017
		var h := 0.028 + i * 0.006
		box(b, Vector3(0, 0.037 + h * 0.5, z), Vector3(0.005, h, 0.018), fin)
		box(b, Vector3(0, 0.04 + h, z), Vector3(0.0055, 0.008, 0.018), sail)
	box(b, Vector3(0, 0.045, -0.07), Vector3(0.005, 0.01, 0.014), fin)
	box(b, Vector3(0, -0.048, -0.05), Vector3(0.006, 0.022, 0.03), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.027 * s, -0.022, 0.11), Vector3(0.022, 0.005, 0.03), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.014 * s, -0.045, 0.01), Vector3(0.007, 0.02, 0.025), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.08), "Tail")
	box(tail, Vector3(0, 0.0, -0.03), Vector3(0.026, 0.038, 0.06), fur)
	_fork(tail, -0.07, 0.085, 0.035, fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Roach: a small, fairly deep silver fish with a blue-green back, a red
## eye and red-orange belly fins and anal fin; a forked grey tail.
static func _roach(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var fin := _m(ctx, "fin")
	var grey := _coat(ctx, Color(0.7, 0.72, 0.72))
	box(b, Vector3(0, 0.0, 0.0), Vector3(0.036, 0.075, 0.13), fur)
	box(b, Vector3(0, 0.03, 0.0), Vector3(0.033, 0.016, 0.125), dark)
	box(b, Vector3(0, -0.032, 0.0), Vector3(0.033, 0.012, 0.12), pale)
	box(b, Vector3(0, -0.004, 0.08), Vector3(0.032, 0.056, 0.035), fur)
	box(b, Vector3(0, -0.008, 0.103), Vector3(0.026, 0.032, 0.012), fur)
	_ring_eyes(b, 0.0165, 0.006, 0.088, 0.01, EYE_RED)
	box(b, Vector3(0, 0.05, 0.01), Vector3(0.005, 0.03, 0.04), grey)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.02 * s, -0.022, 0.06), Vector3(0.016, 0.005, 0.022), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.01 * s, -0.045, 0.012), Vector3(0.006, 0.02, 0.02), fin)
	box(b, Vector3(0, -0.045, -0.04), Vector3(0.006, 0.022, 0.028), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.065), "Tail")
	box(tail, Vector3(0, 0.0, -0.02), Vector3(0.02, 0.032, 0.04), fur)
	_fork(tail, -0.05, 0.07, 0.03, grey)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Common bream: a deep, flat-sided, hump-backed bronze fish with a small
## down-turned mouth, dark grey fins, a long anal fin and a deeply forked
## tail. Feeds head-down on the bottom in shoals.
static func _bream(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.0, 0.0), Vector3(0.05, 0.16, 0.2), fur)
	box(b, Vector3(0, 0.09, 0.01), Vector3(0.042, 0.03, 0.14), fur)
	box(b, Vector3(0, -0.07, 0.0), Vector3(0.046, 0.02, 0.18), pale)
	box(b, Vector3(0, 0.0, 0.12), Vector3(0.046, 0.11, 0.05), fur)
	box(b, Vector3(0, -0.018, 0.155), Vector3(0.036, 0.06, 0.025), fur)
	box(b, Vector3(0, -0.04, 0.17), Vector3(0.018, 0.016, 0.012), pale)
	_box_eyes(b, 0.023, 0.008, 0.13, 0.013)
	box(b, Vector3(0, 0.13, 0.02), Vector3(0.006, 0.05, 0.05), dark)
	box(b, Vector3(0, -0.095, -0.05), Vector3(0.006, 0.035, 0.11), dark)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.028 * s, -0.04, 0.09), Vector3(0.022, 0.006, 0.03), dark, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.014 * s, -0.085, 0.03), Vector3(0.007, 0.03, 0.025), dark)
	var tail := _pivot(b, Vector3(0, 0, -0.1), "Tail")
	box(tail, Vector3(0, 0.0, -0.03), Vector3(0.024, 0.045, 0.06), fur)
	_fork(tail, -0.075, 0.15, 0.045, dark)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Tench: a thick, slimy olive-green fish with tiny scales, a red eye, a
## small barbel at each corner of the mouth, rounded dark fins and a broad
## square tail on a thick tail stem.
static func _tench(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.0, 0.02), Vector3(0.07, 0.1, 0.22), fur)
	box(b, Vector3(0, -0.043, 0.025), Vector3(0.064, 0.018, 0.2), pale)
	box(b, Vector3(0, -0.004, 0.15), Vector3(0.062, 0.08, 0.06), fur)
	box(b, Vector3(0, -0.014, 0.19), Vector3(0.044, 0.046, 0.022), fur)
	_ring_eyes(b, 0.031, 0.01, 0.165, 0.012, EYE_RED)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.018 * s, -0.035, 0.196), Vector3(0.004, 0.004, 0.018), dark, Vector3(0.6, 0, 0))
	box(b, Vector3(0, 0.07, 0.01), Vector3(0.008, 0.04, 0.05), dark)
	box(b, Vector3(0, -0.062, -0.06), Vector3(0.008, 0.03, 0.04), dark)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.04 * s, -0.03, 0.11), Vector3(0.03, 0.007, 0.035), dark, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.024 * s, -0.06, 0.02), Vector3(0.01, 0.03, 0.04), dark)
	var tail := _pivot(b, Vector3(0, 0, -0.09), "Tail")
	box(tail, Vector3(0, 0.0, -0.04), Vector3(0.042, 0.065, 0.08), fur)
	box(tail, Vector3(0, 0.0, -0.095), Vector3(0.01, 0.12, 0.04), dark)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Burbot: the freshwater cod, long and eel-like behind, mottled brown and
## yellow, a broad flat head with one barbel under the chin, a short first
## dorsal and long second dorsal and anal fins running to a rounded tail.
static func _burbot(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var fin := _coat(ctx, Color(0.86, 0.84, 0.8))
	var pale := _m(ctx, "pale")
	box(b, Vector3(0, 0.0, 0.06), Vector3(0.075, 0.08, 0.26), fur)
	box(b, Vector3(0, -0.035, 0.07), Vector3(0.07, 0.014, 0.24), pale)
	box(b, Vector3(0, -0.004, 0.22), Vector3(0.08, 0.06, 0.08), fur)
	box(b, Vector3(0, -0.012, 0.275), Vector3(0.066, 0.036, 0.04), fur)
	box(b, Vector3(0, -0.026, 0.2955), Vector3(0.05, 0.005, 0.003), _flat(EYE))
	box(b, Vector3(0, -0.045, 0.27), Vector3(0.005, 0.028, 0.005), pale, Vector3(-0.4, 0, 0))
	_box_eyes(b, 0.034, 0.016, 0.245, 0.012)
	box(b, Vector3(0, 0.05, 0.13), Vector3(0.007, 0.02, 0.04), fin)
	box(b, Vector3(0, 0.048, -0.01), Vector3(0.007, 0.018, 0.16), fin)
	box(b, Vector3(0, -0.048, -0.02), Vector3(0.007, 0.018, 0.14), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.042 * s, -0.022, 0.17), Vector3(0.03, 0.006, 0.035), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.012 * s, -0.045, 0.2), Vector3(0.006, 0.02, 0.02), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.07), "Tail")
	box(tail, Vector3(0, 0.0, -0.06), Vector3(0.05, 0.06, 0.12), fur)
	box(tail, Vector3(0, 0.035, -0.07), Vector3(0.006, 0.014, 0.1), fin)
	box(tail, Vector3(0, -0.035, -0.07), Vector3(0.006, 0.014, 0.1), fin)
	box(tail, Vector3(0, 0.0, -0.14), Vector3(0.008, 0.07, 0.05), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## A plain fish body in the style of the others: the flank with a darker
## back and a paler belly, from z0 (tail end) to z1 (head end), w wide and
## h deep, centred on y 0. Returns nothing; parts go on b.
static func _flank(b: Node3D, z0: float, z1: float, w: float, h: float, fur: Material, back: Material, belly: Material) -> void:
	var zl := z1 - z0
	var zc := (z0 + z1) * 0.5
	box(b, Vector3(0, 0, zc), Vector3(w, h, zl), fur)
	box(b, Vector3(0, h * 0.4, zc), Vector3(w * 0.9, h * 0.2, zl * 0.96), back)
	box(b, Vector3(0, -h * 0.42, zc), Vector3(w * 0.92, h * 0.16, zl * 0.94), belly)


## Arctic char: a trout-shaped fish of cold, deep lakes, dark olive back
## with small pale spots, the belly orange-red (bright in its autumn spawning
## dress), and the pectoral, belly and anal fins red with a white leading
## edge; adipose fin and a shallow-forked tail.
static func _char(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var red := _m(ctx, "red")
	var pale := _m(ctx, "pale")
	var white := _flat(Color(0.92, 0.9, 0.86))
	_flank(b, -0.13, 0.13, 0.065, 0.09, fur, dark, red)
	box(b, Vector3(0, -0.03, 0.01), Vector3(0.067, 0.02, 0.22), red)
	box(b, Vector3(0, -0.004, 0.16), Vector3(0.058, 0.074, 0.06), fur)
	box(b, Vector3(0, 0.026, 0.16), Vector3(0.052, 0.022, 0.06), dark)
	box(b, Vector3(0, -0.012, 0.2), Vector3(0.044, 0.046, 0.024), fur)
	_box_eyes(b, 0.03, 0.008, 0.175, 0.012)
	for p: Vector2 in [Vector2(0.02, 0.1), Vector2(0.03, 0.04), Vector2(0.012, -0.02), Vector2(0.026, -0.07),
			Vector2(0.008, 0.06), Vector2(0.018, -0.1)]:
		for s: float in [-1.0, 1.0]:
			box(b, Vector3(0.0332 * s, p.x, p.y), Vector3(0.002, 0.007, 0.007), pale)
	box(b, Vector3(0, 0.065, 0.03), Vector3(0.007, 0.04, 0.06), dark)
	box(b, Vector3(0, 0.05, -0.1), Vector3(0.006, 0.014, 0.018), dark)
	box(b, Vector3(0, -0.058, -0.07), Vector3(0.007, 0.026, 0.035), red)
	box(b, Vector3(0, -0.058, -0.052), Vector3(0.0075, 0.026, 0.006), white)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.038 * s, -0.03, 0.12), Vector3(0.03, 0.006, 0.035), red, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.038 * s, -0.03, 0.137), Vector3(0.031, 0.0065, 0.006), white, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.02 * s, -0.058, 0.0), Vector3(0.008, 0.026, 0.03), red)
		box(b, Vector3(0.0205 * s, -0.058, 0.016), Vector3(0.0085, 0.026, 0.005), white)
	var tail := _pivot(b, Vector3(0, 0, -0.13), "Tail")
	box(tail, Vector3(0, 0.0, -0.04), Vector3(0.034, 0.05, 0.08), fur)
	_fork(tail, -0.095, 0.11, 0.045, dark)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Chub: a thick, round-bodied river fish with a broad blunt head and wide
## mouth, brassy-silver with every scale edged dark (a net pattern), the
## belly and anal fins orange-red, the anal fin rounded, a dark forked tail.
static func _chub(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "fin")
	_flank(b, -0.13, 0.12, 0.07, 0.1, fur, dark, pale)
	box(b, Vector3(0, -0.004, 0.15), Vector3(0.066, 0.082, 0.06), fur)
	box(b, Vector3(0, 0.03, 0.15), Vector3(0.06, 0.022, 0.06), dark)
	box(b, Vector3(0, -0.012, 0.19), Vector3(0.056, 0.05, 0.026), fur)
	box(b, Vector3(0, -0.026, 0.2035), Vector3(0.046, 0.005, 0.003), _flat(EYE))
	_box_eyes(b, 0.034, 0.008, 0.17, 0.012)
	box(b, Vector3(0, 0.07, 0.02), Vector3(0.007, 0.04, 0.05), dark)
	box(b, Vector3(0, -0.064, -0.07), Vector3(0.007, 0.03, 0.04), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.04 * s, -0.03, 0.11), Vector3(0.03, 0.006, 0.034), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.02 * s, -0.062, 0.0), Vector3(0.008, 0.026, 0.03), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.13), "Tail")
	box(tail, Vector3(0, 0.0, -0.04), Vector3(0.036, 0.054, 0.08), fur)
	_fork(tail, -0.095, 0.12, 0.045, dark)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Dace: a slim, small-headed silver fish of fast clear water, the back
## grey-blue, the fins pale yellowish, the anal fin cut in (concave) and the
## tail deeply forked; quick and restless, in shoals near the surface.
static func _dace(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "fin")
	_flank(b, -0.065, 0.065, 0.03, 0.05, fur, dark, pale)
	box(b, Vector3(0, -0.003, 0.08), Vector3(0.027, 0.04, 0.03), fur)
	box(b, Vector3(0, -0.006, 0.1), Vector3(0.02, 0.024, 0.012), fur)
	_box_eyes(b, 0.014, 0.004, 0.088, 0.008)
	box(b, Vector3(0, 0.035, 0.01), Vector3(0.004, 0.022, 0.03), fin)
	box(b, Vector3(0, -0.032, -0.035), Vector3(0.004, 0.016, 0.02), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.017 * s, -0.016, 0.06), Vector3(0.014, 0.004, 0.018), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.009 * s, -0.03, 0.005), Vector3(0.005, 0.014, 0.016), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.065), "Tail")
	box(tail, Vector3(0, 0.0, -0.02), Vector3(0.016, 0.024, 0.04), fur)
	_fork(tail, -0.05, 0.06, 0.028, fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Minnow: a tiny fish of clear, shallow streams in big shoals, olive-gold
## with a row of dark blotches down each side and a dark spot at the tail;
## the males' bellies turn red in spring.
static func _minnow(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	_flank(b, -0.024, 0.024, 0.012, 0.016, fur, dark, pale)
	box(b, Vector3(0, -0.001, 0.03), Vector3(0.011, 0.013, 0.012), fur)
	_box_eyes(b, 0.0058, 0.002, 0.032, 0.004)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			box(b, Vector3(0.0062 * s, 0.0, 0.016 - i * 0.01), Vector3(0.001, 0.004, 0.005), dark)
	box(b, Vector3(0, 0.011, -0.002), Vector3(0.002, 0.008, 0.01), dark)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.007 * s, -0.006, 0.02), Vector3(0.006, 0.002, 0.007), pale, Vector3(0, 0, 0.4 * s))
	var tail := _pivot(b, Vector3(0, 0, -0.024), "Tail")
	box(tail, Vector3(0, 0.0, -0.008), Vector3(0.006, 0.008, 0.016), fur)
	box(tail, Vector3(0, 0.0, -0.012), Vector3(0.0065, 0.005, 0.005), dark)
	_fork(tail, -0.02, 0.02, 0.01, fur)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Bullhead (miller's thumb): a small, scaleless fish of stony streams with a
## big flat head wider than its body, a wide mouth and eyes on top, mottled
## brown, two dorsal fins, and great fan-like pectoral fins it props itself
## on along the bed; hides under stones by day.
static func _bullhead(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	box(b, Vector3(0, 0.0, -0.01), Vector3(0.024, 0.024, 0.07), fur)
	box(b, Vector3(0, -0.01, -0.01), Vector3(0.022, 0.006, 0.066), pale)
	box(b, Vector3(0, 0.0, 0.04), Vector3(0.036, 0.024, 0.036), fur)
	box(b, Vector3(0, -0.003, 0.062), Vector3(0.032, 0.016, 0.012), fur)
	box(b, Vector3(0, -0.009, 0.0685), Vector3(0.026, 0.003, 0.002), _flat(EYE))
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.008 * s, 0.0125, 0.05), Vector3(0.006, 0.003, 0.006), _flat(EYE, true))
	box(b, Vector3(0, 0.016, 0.015), Vector3(0.003, 0.008, 0.018), dark)
	box(b, Vector3(0, 0.017, -0.02), Vector3(0.003, 0.009, 0.036), dark)
	box(b, Vector3(0, -0.016, -0.02), Vector3(0.003, 0.008, 0.03), fur)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.026 * s, -0.004, 0.03), Vector3(0.022, 0.003, 0.026), dark, Vector3(0, 0, 0.15 * s))
	var tail := _pivot(b, Vector3(0, 0, -0.045), "Tail")
	box(tail, Vector3(0, 0.0, -0.01), Vector3(0.012, 0.014, 0.02), fur)
	box(tail, Vector3(0, 0.0, -0.028), Vector3(0.003, 0.024, 0.018), dark)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Barbel: a long river fish with a flat belly for lying on gravel against
## the current, the mouth underneath with four thick barbels, bronze-olive
## with a paler belly, reddish lower fins and tail lobe.
static func _barbel(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "fin")
	_flank(b, -0.2, 0.18, 0.085, 0.1, fur, dark, pale)
	box(b, Vector3(0, -0.006, 0.22), Vector3(0.074, 0.08, 0.08), fur)
	box(b, Vector3(0, 0.026, 0.22), Vector3(0.068, 0.024, 0.08), dark)
	box(b, Vector3(0, -0.018, 0.275), Vector3(0.05, 0.044, 0.04), fur)
	box(b, Vector3(0, -0.03, 0.3), Vector3(0.034, 0.024, 0.016), fur)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.014 * s, -0.046, 0.296), Vector3(0.004, 0.022, 0.004), pale, Vector3(-0.3, 0, 0))
		box(b, Vector3(0.022 * s, -0.04, 0.27), Vector3(0.004, 0.022, 0.004), pale, Vector3(-0.3, 0, 0))
	_box_eyes(b, 0.032, 0.012, 0.25, 0.012)
	box(b, Vector3(0, 0.08, 0.06), Vector3(0.008, 0.06, 0.06), dark)
	box(b, Vector3(0, -0.068, -0.12), Vector3(0.008, 0.036, 0.04), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.05 * s, -0.04, 0.17), Vector3(0.036, 0.007, 0.04), fin, Vector3(0, 0, 0.3 * s))
		box(b, Vector3(0.026 * s, -0.062, 0.0), Vector3(0.01, 0.028, 0.034), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.2), "Tail")
	box(tail, Vector3(0, 0.0, -0.05), Vector3(0.04, 0.05, 0.1), fur)
	for sy: float in [-1.0, 1.0]:
		var m := fin if sy < 0.0 else dark
		box(tail, Vector3(0, 0.055 * sy, -0.12), Vector3(0.008, 0.08, 0.05), m, Vector3(0.42 * sy, 0, 0))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Rudd: a deep, golden-bronze fish of weedy still water with a gold eye, a
## sharply upturned mouth for feeding at the surface, and bright blood-red
## fins; the dorsal fin set well back behind the belly fins.
static func _rudd(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "fin")
	_flank(b, -0.07, 0.07, 0.04, 0.09, fur, dark, pale)
	box(b, Vector3(0, 0.0, 0.085), Vector3(0.036, 0.064, 0.035), fur)
	box(b, Vector3(0, 0.008, 0.108), Vector3(0.028, 0.03, 0.012), fur)
	box(b, Vector3(0, 0.02, 0.1145), Vector3(0.02, 0.004, 0.002), _flat(EYE))
	_ring_eyes(b, 0.0185, 0.008, 0.092, 0.01, Color(0.86, 0.66, 0.18))
	box(b, Vector3(0, 0.058, -0.02), Vector3(0.005, 0.03, 0.04), fin)
	box(b, Vector3(0, -0.055, -0.04), Vector3(0.006, 0.024, 0.03), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.022 * s, -0.026, 0.065), Vector3(0.018, 0.005, 0.024), fin, Vector3(0, 0, 0.4 * s))
		box(b, Vector3(0.012 * s, -0.05, 0.015), Vector3(0.006, 0.022, 0.022), fin)
	var tail := _pivot(b, Vector3(0, 0, -0.07), "Tail")
	box(tail, Vector3(0, 0.0, -0.02), Vector3(0.022, 0.036, 0.04), fur)
	_fork(tail, -0.055, 0.08, 0.034, fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Atlantic sturgeon: a huge, ancient-looking fish, long and slender, with no
## scales but five rows of pale bony plates (one along the back, two down
## each side), a long pointed snout with four barbels and a toothless mouth
## underneath, and a shark-like tail whose upper lobe runs far past the lower.
static func _sturgeon(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var dark := _m(ctx, "dark")
	var pale := _m(ctx, "pale")
	var plate := _m(ctx, "plate")
	box(b, Vector3(0, 0.0, 0.05), Vector3(0.22, 0.2, 0.8), fur)
	box(b, Vector3(0, 0.08, 0.05), Vector3(0.18, 0.05, 0.78), dark)
	box(b, Vector3(0, -0.09, 0.05), Vector3(0.2, 0.03, 0.76), pale)
	box(b, Vector3(0, -0.01, 0.55), Vector3(0.18, 0.15, 0.2), fur)
	box(b, Vector3(0, -0.02, 0.7), Vector3(0.11, 0.08, 0.12), fur)
	box(b, Vector3(0, -0.03, 0.8), Vector3(0.06, 0.04, 0.1), fur)
	box(b, Vector3(0, -0.06, 0.62), Vector3(0.07, 0.02, 0.04), pale)
	for s: float in [-1.0, 1.0]:
		for z: float in [0.68, 0.71]:
			box(b, Vector3(0.016 * s, -0.07, z), Vector3(0.006, 0.04, 0.006), pale)
	_box_eyes(b, 0.09, 0.02, 0.6, 0.016)
	for i in 12:
		var z := 0.42 - i * 0.07
		box(b, Vector3(0, 0.11, z), Vector3(0.03, 0.03, 0.04), plate)
		for s: float in [-1.0, 1.0]:
			box(b, Vector3(0.112 * s, 0.02, z), Vector3(0.012, 0.024, 0.036), plate)
			box(b, Vector3(0.09 * s, -0.08, z), Vector3(0.024, 0.016, 0.034), plate)
	box(b, Vector3(0, 0.14, -0.4), Vector3(0.012, 0.08, 0.1), dark)
	box(b, Vector3(0, -0.13, -0.42), Vector3(0.012, 0.07, 0.08), dark)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.13 * s, -0.08, 0.4), Vector3(0.1, 0.012, 0.1), dark, Vector3(0, 0, 0.3 * s))
		box(b, Vector3(0.08 * s, -0.11, -0.2), Vector3(0.04, 0.012, 0.06), dark, Vector3(0, 0, 0.3 * s))
	var tail := _pivot(b, Vector3(0, 0, -0.35), "Tail")
	box(tail, Vector3(0, 0.01, -0.2), Vector3(0.11, 0.11, 0.4), fur)
	box(tail, Vector3(0, 0.07, -0.2), Vector3(0.03, 0.03, 0.36), plate)
	box(tail, Vector3(0, 0.1, -0.5), Vector3(0.016, 0.07, 0.32), dark, Vector3(-0.35, 0, 0))
	box(tail, Vector3(0, -0.06, -0.42), Vector3(0.014, 0.12, 0.1), dark, Vector3(0.4, 0, 0))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Aurochs, the wild ox: far bigger than a red deer, 1.75 m at the shoulder.
## A deep chest and high shoulders sloping to lighter hindquarters, long
## legs, a long head carried low on a thick neck, and long horns that sweep out, forward
## and up, pale with dark tips. Black-brown with a pale stripe down the
## spine and a pale ring round the muzzle.
static func _aurochs(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var hoof := _part(ctx, LOOK["aurochs"]["dark"])
	var L := 2.1
	var H := 0.85
	var W := 0.7
	var leg_l := 0.92
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid + 0.04, L * 0.24), Vector3(W, H + 0.1, L * 0.5), fur)            # chest and shoulders
	box(b, Vector3(0, mid - 0.02, -L * 0.24), Vector3(W * 0.9, H * 0.86, L * 0.5), fur)     # barrel and hindquarters
	box(b, Vector3(0, mid + H * 0.5 + 0.13, L * 0.3), Vector3(W * 0.5, 0.12, L * 0.3), fur)  # withers
	if not bool(ctx["skinned"]):
		box(b, Vector3(0, mid + H * 0.5 + 0.196, L * 0.3), Vector3(0.09, 0.014, L * 0.3), pale)   # the stripe down the spine
		box(b, Vector3(0, mid + H * 0.41 + 0.004, -L * 0.2), Vector3(0.09, 0.014, L * 0.58), pale)
	var neck := _pivot(b, Vector3(0, mid + H * 0.22, L * 0.47), "Neck")
	neck.rotation.x = 0.4
	box(neck, Vector3(0, 0.06, 0.2), Vector3(W * 0.6, H * 0.66, 0.52), fur)
	box(neck, Vector3(0, -H * 0.36, 0.14), Vector3(W * 0.18, 0.16, 0.4), fur)                # dewlap
	var head := _pivot(b, Vector3(0, mid + H * 0.44, L * 0.47 + 0.44), "Head")
	head.rotation.x = 0.4
	box(head, Vector3(0, 0.0, 0.14), Vector3(0.34, 0.34, 0.34), fur)
	box(head, Vector3(0, -0.04, 0.42), Vector3(0.26, 0.24, 0.3), fur)
	box(head, Vector3(0, -0.05, 0.585), Vector3(0.27, 0.22, 0.05), pale)                    # the pale muzzle ring
	box(head, Vector3(0, -0.03, 0.616), Vector3(0.2, 0.12, 0.014), _flat(NOSE * ctx["mul"], true))
	box(head, Vector3(0, 0.19, 0.08), Vector3(0.3, 0.06, 0.2), dark)                        # the curly forelock
	_box_eyes(head, 0.172, 0.05, 0.24, 0.03)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.17 * s, 0.06, 0.0), "Ear")
		ear.rotation = Vector3(0, 0, -1.3 * s)
		box(ear, Vector3(0, 0.09, 0), Vector3(0.1, 0.18, 0.035), fur)
		ears.append(ear)
		# Horns: out from the poll, then forward, then the tips up and in.
		var hm := _part(ctx, LOOK["aurochs"]["horn"])
		var horn := _pivot(head, Vector3(0.13 * s, 0.17, 0.02), "Horn")
		box(horn, Vector3(0.15 * s, 0.03, 0.02), Vector3(0.32, 0.11, 0.11), hm, Vector3(0, 0, 0.2 * s))
		box(horn, Vector3(0.31 * s, 0.1, 0.17), Vector3(0.095, 0.095, 0.36), hm, Vector3(-0.25, -0.25 * s, 0))
		box(horn, Vector3(0.27 * s, 0.23, 0.37), Vector3(0.075, 0.24, 0.075), hm, Vector3(0.5, 0, 0.3 * s))
		box(horn, Vector3(0.23 * s, 0.36, 0.43), Vector3(0.055, 0.1, 0.055), _part(ctx, LOOK["aurochs"]["dark"]), Vector3(0.5, 0, 0.3 * s))
	var tail := _pivot(b, Vector3(0, mid + H * 0.36, -L * 0.49), "Tail")
	box(tail, Vector3(0, -0.36, -0.03), Vector3(0.05, 0.72, 0.05), fur)
	box(tail, Vector3(0, -0.8, -0.03), Vector3(0.09, 0.18, 0.09), dark)
	var legs: Array[Node3D] = []
	for z: float in [L * 0.36, -L * 0.4]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.31 * s, leg_l + 0.05, z), "LegF" if front else "LegH",
				leg_l + 0.05, 0.2 if front else 0.22, 0.11, fur, fur, hoof, 0.1, 0.15))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.5, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears
	CattleModels.gear(ctx, b, head, mid, Vector3(W, H, L))


## Elk (asked for by Kyle, 2026-12-24): the deer's build made huge and
## front-heavy, a shoulder hump, long legs paler below, a long head with a
## heavy overhanging muzzle, a dewlap under the throat and broad palmate
## antlers with points along their rims.
static func _elk(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var hoof := _part(ctx, HOOF)
	var L := 1.45
	var H := 0.62
	var W := 0.5
	var leg_l := 1.08
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur)
	box(b, Vector3(0, mid + H * 0.5 + 0.08, L * 0.25), Vector3(W * 0.7, 0.18, L * 0.38), fur)   # the hump
	box(b, Vector3(0, mid + H * 0.5 + 0.17, L * 0.28), Vector3(W * 0.2, 0.05, L * 0.3), dark)   # the mane on it
	box(b, Vector3(0, mid - H * 0.5 + 0.03, 0.0), Vector3(W + 0.004, 0.06, L * 0.7), dark)
	var tail := _pivot(b, Vector3(0, mid + H * 0.3, -L * 0.5 - 0.02), "Tail")
	box(tail, Vector3(0, -0.05, -0.02), Vector3(0.08, 0.1, 0.04), fur)
	var nl := 0.4
	var tilt := 0.55
	var neck_at := Vector3(0, mid + H * 0.25, L * 0.44)
	var neck := _pivot(b, neck_at, "Neck")
	neck.rotation.x = tilt
	box(neck, Vector3(0, nl * 0.5, 0), Vector3(W * 0.6, nl + H * 0.35, W * 0.62), fur)
	box(neck, Vector3(0, nl * 0.55, W * 0.36), Vector3(0.05, 0.22, 0.08), fur)   # the dewlap
	var hl := 0.52
	var head := _pivot(b, neck_at + Basis(Vector3.RIGHT, tilt) * Vector3(0, nl, 0) + Vector3(0, 0, 0.02), "Head")
	head.rotation.x = 0.35   # carried low, nose forward
	box(head, Vector3(0, 0, hl * 0.2), Vector3(W * 0.5, hl * 0.42, hl * 0.5), fur)
	box(head, Vector3(0, -hl * 0.06, hl * 0.62), Vector3(W * 0.36, hl * 0.36, hl * 0.42), fur)
	box(head, Vector3(0, -hl * 0.1, hl * 0.85), Vector3(W * 0.4, hl * 0.34, hl * 0.1), dark)   # the heavy muzzle
	box(head, Vector3(0, -hl * 0.06, hl * 0.905), Vector3(W * 0.26, hl * 0.12, 0.012), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, W * 0.25, hl * 0.06, hl * 0.25, 0.026)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(W * 0.22 * s, hl * 0.18, -hl * 0.02), "Ear")
		ear.rotation = Vector3(-0.2, 0, -1.0 * s)
		box(ear, Vector3(0, 0.09, 0), Vector3(0.08, 0.18, 0.03), fur)
		box(ear, Vector3(0, 0.09, 0.016), Vector3(0.05, 0.13, 0.006), pale)
		ears.append(ear)
	if not bool(ctx["skinned"]):
		var am := _part(ctx, ANTLER)
		for s: float in [-1.0, 1.0]:
			var ant := _pivot(head, Vector3(0.08 * s, hl * 0.2, hl * 0.02), "Antler")
			ant.rotation = Vector3(0.15, 0, -0.95 * s)
			box(ant, Vector3(0, 0.11, 0), Vector3(0.06, 0.22, 0.06), am)   # the beam
			box(ant, Vector3(0, 0.42, -0.04), Vector3(0.05, 0.42, 0.52), am)   # the palm
			for i in 6:
				box(ant, Vector3(0, 0.67, -0.27 + float(i) * 0.092), Vector3(0.035, 0.1, 0.03), am)   # its points
			box(ant, Vector3(0, 0.26, 0.26), Vector3(0.035, 0.035, 0.16), am, Vector3(-0.5, 0, 0))   # the brow tine
	var legs: Array[Node3D] = []
	for z: float in [L * 0.4, -L * 0.38]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			var w_up := 0.13 * (1.0 if front else 1.15)
			legs.append(_leg(b, Vector3(W * 0.3 * s, leg_l + 0.03, z), "LegF" if front else "LegH",
				leg_l + 0.03, w_up, 0.07, fur, pale, hoof, 0.08, 0.09, 0.45))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Lynx (asked for by Kyle, 2026-12-24): a short body high on long legs with
## big paws, a short black-tipped tail, a round head with a pale ruff of
## cheek fur and tall ears with black tufts.
static func _lynx(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _coat(ctx)
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var L := 0.62
	var H := 0.26
	var W := 0.22
	var leg_l := 0.42
	var mid := leg_l + H * 0.5
	box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur, Vector3(-0.06, 0, 0))   # higher at the hind end
	box(b, Vector3(0, mid - H * 0.5 + 0.015, 0.02), Vector3(W + 0.004, 0.03, L * 0.65), pale)
	var neck_at := Vector3(0, mid + H * 0.2, L * 0.44)
	var neck := _pivot(b, neck_at, "Neck")
	neck.rotation.x = 0.4
	box(neck, Vector3(0, 0.06, 0), Vector3(W * 0.8, 0.16, W * 0.8), fur)
	var head := _pivot(b, neck_at + Basis(Vector3.RIGHT, 0.4) * Vector3(0, 0.13, 0), "Head")
	box(head, Vector3(0, 0.0, 0.04), Vector3(0.16, 0.14, 0.13), fur)
	box(head, Vector3(0, -0.035, 0.11), Vector3(0.09, 0.06, 0.05), pale)
	box(head, Vector3(0, -0.012, 0.136), Vector3(0.03, 0.022, 0.01), _flat(NOSE * ctx["mul"], true))
	for s: float in [-1.0, 1.0]:
		box(head, Vector3(0.09 * s, -0.04, 0.02), Vector3(0.05, 0.08, 0.08), pale, Vector3(0, 0, 0.35 * s))   # the ruff
	_box_eyes(head, 0.081, 0.02, 0.07, 0.018)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.05 * s, 0.07, 0.0), "Ear")
		ear.rotation = Vector3(-0.1, 0, -0.08 * s)
		box(ear, Vector3(0, 0.04, 0), Vector3(0.05, 0.08, 0.02), fur)
		box(ear, Vector3(0, 0.03, 0.011), Vector3(0.03, 0.05, 0.004), pale)
		box(ear, Vector3(0, 0.1, 0), Vector3(0.012, 0.05, 0.012), dark)   # the tuft
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, mid + H * 0.25, -L * 0.5), "Tail")
	var hang := _pivot(tail, Vector3.ZERO, "Hang")
	hang.rotation.x = -0.5
	box(hang, Vector3(0, 0, -0.06), Vector3(0.06, 0.06, 0.12), fur)
	box(hang, Vector3(0, 0, -0.14), Vector3(0.058, 0.058, 0.05), dark)
	var legs: Array[Node3D] = []
	for z: float in [L * 0.38, -L * 0.38]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(_leg(b, Vector3(W * 0.32 * s, leg_l + 0.03, z), "LegF" if front else "LegH",
				leg_l + 0.03, 0.07, 0.055, fur, fur, fur, 0.035, 0.09, 0.45))
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Capercaillie cock (asked for by Kyle, 2026-12-24): the grouse built 1.9
## times as big, slate black, with a glossy green breast, a white spot at the
## bend of each wing, a pale bill and a dark beard.
static func _capercaillie(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var big := _pivot(b, Vector3.ZERO, "Big")
	big.scale = Vector3.ONE * 1.9
	_grouse(big, ctx, rig)
	if rig != null:
		rig.stride_m *= 1.9
	if bool(ctx["skinned"]):
		return
	var k := 1.9
	box(b, Vector3(0, 0.15, 0.142) * k, Vector3(0.12, 0.09, 0.012) * k, _m(ctx, "breast"))
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.101 * s, 0.215, 0.05) * k, Vector3(0.006, 0.025, 0.025) * k, _m(ctx, "white"))   # the wing spots
	var head := big.get_node("Head") as Node3D
	box(head, Vector3(0, 0.0, 0.07), Vector3(0.026, 0.022, 0.024), _part(ctx, Color(0.86, 0.84, 0.74)))   # the pale bill
	box(b, Vector3(0, 0.255 - 0.028, 0.125 + 0.03) * k, Vector3(0.05, 0.02, 0.03) * k, _m(ctx, "dark"))   # the beard
