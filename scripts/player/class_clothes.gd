class_name ClassClothes
extends RefCounted
## The starting tunics of the classes (Classes; Block chose that each class
## starts in its own rough clothes, 2026-12-23): a tunic in the class's cloth
## with one piece of its trade on top, as layers of the rigged body (PeopleRig). Rough and not craftable, like the rough fibre tunic they replace, and
## as warm (data/items.json "starting": {"class": ...}).
##
## hunter_vest: a hide tunic with a fur collar. forager_tunic: a bast tunic
## with a grass cape over the shoulders. toolmaker_tunic: the fibre tunic
## with a leather apron. firekeeper_tunic: a soot-dark tunic with a hide
## mantle. herder_vest: the fibre tunic with an open fleece vest.
## potter_tunic: a clay-stained tunic with a clay-stained apron.

const BAST := ["surface.player_fibre", Color(0.56, 0.52, 0.36), Color(0.95, 0.97, 0.8)]
const SOOT := ["surface.player_fibre", Color(0.36, 0.33, 0.29), Color(0.6, 0.58, 0.55)]
const CLAY := ["surface.player_fibre", Color(0.62, 0.5, 0.4), Color(1.04, 0.9, 0.78)]
const CLAY_DARK := ["surface.player_fibre", Color(0.54, 0.4, 0.3), Color(0.92, 0.72, 0.58)]
const FLOUR := ["surface.player_fibre", Color(0.8, 0.77, 0.7), Color(1.3, 1.26, 1.18)]
const FLOUR_DARK := ["surface.player_fibre", Color(0.66, 0.62, 0.55), Color(1.06, 1.0, 0.92)]
const FLEECE := ["surface.player_fur", Color(0.84, 0.8, 0.7), Color(1.3, 1.24, 1.12)]

const SHIRTS := ["hunter_vest", "forager_tunic", "toolmaker_tunic", "firekeeper_tunic", "herder_vest", "potter_tunic",
	"smith_tunic", "miller_tunic", "carpenter_tunic"]


## The layers of a class's tunic as PeopleClothes.layers_of gives them, [] for
## anything else. Each is tied at the waist with a cord.
static func layers_of(id: String) -> Array:
	var P := PlayerModel
	var tunic: Array = []
	match id:
		"hunter_vest":
			tunic = [["vest_leather", {"cloth": P.HIDE}], ["over_collar", {"over": P.FUR_HARE}]]
		"forager_tunic":
			tunic = [["tunic_fibre", {"cloth": BAST}], ["over_grass", {"over": P.GRASS}]]
		"toolmaker_tunic":
			tunic = [["tunic_fibre", {"cloth": P.FIBRE}], ["over_apron", {"over": P.HIDE_DARK, "cord": P.CORD}]]
		"firekeeper_tunic":
			tunic = [["tunic_fibre", {"cloth": SOOT}], ["over_mantle", {"over": P.HIDE}]]
		"herder_vest":
			tunic = [["tunic_fibre", {"cloth": P.FIBRE}], ["over_fleece", {"over": FLEECE}]]
		"potter_tunic":
			tunic = [["tunic_fibre", {"cloth": CLAY}], ["over_apron", {"over": CLAY_DARK, "cord": P.CORD}]]
		"smith_tunic":
			tunic = [["tunic_fibre", {"cloth": SOOT}], ["over_apron", {"over": P.HIDE_DARK, "cord": P.HIDE_DARK}]]
		"miller_tunic":
			tunic = [["tunic_fibre", {"cloth": FLOUR}], ["over_apron", {"over": FLOUR_DARK, "cord": P.CORD}]]
		"carpenter_tunic":
			tunic = [["tunic_fibre", {"cloth": P.FIBRE}], ["over_strap", {"over": P.HIDE_DARK}]]
		_:
			return []
	tunic.append(["tie_cord", {"cord": P.CORD}])
	return tunic
