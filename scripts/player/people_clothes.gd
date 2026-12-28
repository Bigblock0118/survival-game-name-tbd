class_name PeopleClothes
extends RefCounted
## Which layers of the rigged people (PeopleRig) each worn item puts on, and
## the look each slot of a layer takes. A new garment is a layer drawn in
## tools/players/rig/people_shapes.py and a line here.


## The layers for a worn item, inner first: [layer, {slot: look}]. material_id
## is what it was sewn from (Clothing.worn_materials), "" for the usual.
static func layers_of(id: String, material_id := "") -> Array:
	var P := PlayerModel
	match id:
		"rough_fibre_tunic":
			return [["tunic_fibre", {"cloth": P.FIBRE}], ["tie_cord", {"cord": P.CORD}]]
		"leather_tunic":
			return [["tunic_leather", {"cloth": P.leather_look(material_id)}], ["tie_thong", {"lace": P.HIDE_DARK}]]
		"cloth_tunic":
			return [["tunic_cloth", {"cloth": P.cloth_look(material_id)}], ["tie_cloth", {"braid": BRAID, "knot": KNOT}]]
		"padded_tunic":
			var look := P.cloth_look(material_id)
			return [["tunic_padded", {"cloth": look, "seam": P.cloth_dark(look), "cord": P.CORD}]]
		"hide_armour":
			var look := P.leather_look(material_id)
			var coat := [look[0], (look[1] as Color).darkened(0.25), (look[2] as Color) * 0.72]
			return [["armour_hide", {"hide": coat, "plate": look, "cord": P.CORD}]]
		"rough_fibre_leggings":
			return [["leggings_fibre", {"cloth": P.FIBRE_DARK, "band": P.FIBRE}]]
		"leather_leggings":
			return [["leggings_leather", {"cloth": P.leather_look(material_id), "band": P.HIDE_DARK}]]
		"cloth_leggings":
			var look := P.cloth_look(material_id)
			return [["leggings_cloth", {"cloth": look, "band": P.cloth_dark(look), "cord": P.CORD}]]
		"fur_cloak":
			return [["cloak_fur", {"fur": P.fur_look(material_id, P.FUR_WOLF), "thong": P.HIDE_DARK, "bone": P.BONE}]]
		"grass_rain_cape":
			return [["cape_grass", {"cape": P.GRASS, "cord": P.CORD}]]
		"bark_rain_cape":
			return [["cape_bark", {"cape": P.BIRCH, "edge": P.HIDE_DARK, "cord": P.CORD}]]
		"cloth_cloak":
			var look := P.cloth_look(material_id)
			return [["cloak_cloth", {"cloth": look, "trim": P.cloth_dark(look), "bone": P.BONE}]]
		"rough_fibre_wraps":
			return [["wraps_fibre", {"cloth": P.FIBRE, "cord": P.CORD}]]
		"foot_wraps":
			return [["wraps_fur", {"fur": P.fur_look(material_id, P.FUR_HARE), "band": P.HIDE_DARK, "cord": P.CORD}]]
		"moccasins":
			return [["moccasins", {"hide": P.leather_look(material_id), "lace": P.HIDE_DARK}]]
		"fur_mitts":
			return [["mitts", {"fur": P.fur_look(material_id, P.FUR_HARE), "hide": P.HIDE, "dark": P.HIDE_DARK, "cord": P.CORD}]]
		"fur_hat":
			return [["hat_fur", {"fur": P.fur_look(material_id, P.FUR_LOOKS["beaver_hide"]), "cord": P.CORD}]]
	return ClassClothes.layers_of(id)


## The cloth tunic's braided leather-brown belt (Block's reference sheet, 2026-12-18).
const BRAID := ["surface.player_cord", Color(0.36, 0.23, 0.13), Color(0.52, 0.36, 0.24)]
const KNOT := ["surface.player_cord", Color(0.26, 0.16, 0.09), Color(0.38, 0.26, 0.17)]
