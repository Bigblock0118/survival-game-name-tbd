class_name SlotMarks
extends RefCounted
## The state a stack is in, marked on its slot so it reads without hovering
## (Block, 2026-12-28): wet or rotting wood in the lower corner, and a thin bar
## up the right side for work still waiting (damp clay, a soak part done) or for
## what a container holds, with a cap when it is lidded.

const GREEN_WOOD := "green"
const PUNKY := "punky"

## Damp clay or a soak still to go: the bar drains away, and gone is ready.
const WAIT := Color(0.55, 0.72, 0.85)
const COPPER := Color(0.86, 0.48, 0.26)
const BRONZE := Color(0.82, 0.66, 0.24)
const UNSAFE := Color(0.50, 0.54, 0.20)
## Contents by liquid kind (data/survival.json hydration "liquids"); one not
## listed here shows as OTHER.
const WATER_BLUE := Color(0.32, 0.64, 1.0)
const AMBER := Color(0.95, 0.66, 0.16)
const RED := Color(0.82, 0.24, 0.30)
const PALE := Color(0.95, 0.93, 0.86)
const BROWN := Color(0.62, 0.42, 0.24)
const OTHER := Color(0.75, 0.75, 0.70)
const LIQUIDS := {
	"water": WATER_BLUE, "birch_sap": Color(0.72, 0.88, 0.90), "brine": Color(0.66, 0.82, 0.80),
	"honey": AMBER, "comb_honey": AMBER, "mead": AMBER, "meadwort": AMBER, "flower_mead": AMBER, "flower_must": AMBER,
	"berry_juice": RED, "elderberry_juice": RED, "cherry_juice": RED, "cherry_wine": RED, "cherry_mead": RED,
	"berry_wine": RED, "berry_mead": RED, "berry_must": RED, "cherry_must": RED,
	"milk": PALE, "soured_milk": PALE, "curds_whey": PALE, "whey": PALE, "limewater": PALE, "rendered_fat": PALE,
	"broth": BROWN, "tan_liquor": Color(0.55, 0.30, 0.16), "spoiled_broth": UNSAFE, "spoiled_milk": UNSAFE,
}


## "green" (wood or peat too damp to burn well), "punky" (rotting) or "".
static func wood(st: Dictionary) -> String:
	var d := GameData.item(str(st["item"]))
	if str(d.get("category", "")) not in ["material", "part", "bulk"] or d.has("holds_water_l"):
		return ""
	var found := ""
	for p in (st.get("state", {}) as Dictionary).get("parts", []):
		var category := str(GameData.material(str(p.get("material", ""))).get("category", ""))
		if category != "wood" and category != "peat":
			continue
		if str(p.get("condition", "")) == PUNKY:
			return PUNKY
		if not Fires.piece_dry(p):
			found = GREEN_WOOD
	return found


## The share of the waiting still to do, 0 to 1: the damp left in unfired clay,
## or a soak taken out part way. -1 when there is nothing to wait for.
static func waiting(st: Dictionary) -> float:
	var left := -1.0
	if Pottery.is_greenware(str(st["item"])):
		left = MaterialLook.wetness(st)   # the same steps the model is drawn in, rain soak counted
	elif st.has("lime_h"):
		left = 1.0 - float(st["lime_h"]) / float(Liming.cfg()["soak_h"])
	elif st.has(SoakingJars.KEY_H):
		left = 1.0 - float(st[SoakingJars.KEY_H]) / float(SoakingJars.cfg()["tan_h"])
	elif st.has(BrineJars.KEY_SOAK):
		left = 1.0 - float(st[BrineJars.KEY_SOAK]) / float(BrineJars.cfg()["soak_h"])
	elif st.has(Pickling.KEY_SOAK) and not Pickling.is_pickled(st):
		left = 1.0 - float(st[Pickling.KEY_SOAK]) / float(Pickling.cfg()["soak_h"])
	return clampf(left, 0.0, 1.0) if left > 0.005 else -1.0


## What a container holds: {"share": 0 to 1, "color": Color, "lid": bool}, or {}
## for something that holds nothing and has no lid on.
static func holds(st: Dictionary) -> Dictionary:
	var d := GameData.item(str(st["item"]))
	if d.has("crucible"):
		var tin := float(st.get("sn_kg", 0.0))
		var metal := float(st.get("cu_kg", 0.0)) + tin
		if metal <= 0.0:
			return {}
		var room := float((d["crucible"] as Dictionary).get("holds_kg", 0.5))
		return {"share": clampf(metal / room, 0.0, 1.0), "color": BRONZE if tin > 0.0 else COPPER, "lid": false}
	if not d.has("holds_water_l"):
		return {}
	var lid := JarLids.has_lid(st)
	var kind := Liquids.kind(st)
	if kind == "":
		return {"share": 0.0, "color": OTHER, "lid": true} if lid else {}
	var color: Color = UNSAFE if bool(st.get("unsafe", false)) else LIQUIDS.get(kind, OTHER)
	return {"share": clampf(Liquids.amount(st) / Liquids.capacity(st), 0.0, 1.0), "color": color, "lid": lid}


## Draw this stack's marks on a slot `px` wide. `corner_y` is where the middle
## of the wood mark sits.
static func draw(c: CanvasItem, st: Dictionary, px: int, corner_y: float) -> void:
	match wood(st):
		GREEN_WOOD:
			_droplet(c, Vector2(12, corner_y))
		PUNKY:
			_crumbs(c, Vector2(12, corner_y))
	var held := holds(st)
	var wait := waiting(st)
	if held.is_empty() and wait < 0.0:
		return
	var track := Rect2(px - 7, 29, 4, px - 37)
	c.draw_rect(track.grow(1.0), Color(0, 0, 0, 0.65))
	var share: float = wait if held.is_empty() else held["share"]
	var color: Color = WAIT if held.is_empty() else held["color"]
	var h := track.size.y * share
	if share > 0.0:
		h = maxf(h, 2.0)
	c.draw_rect(Rect2(track.position.x, track.end.y - h, track.size.x, h), color)
	if not held.is_empty() and bool(held["lid"]):
		c.draw_rect(Rect2(track.position.x - 3, track.position.y - 5, track.size.x + 6, 4), Color(0, 0, 0, 0.65))
		c.draw_rect(Rect2(track.position.x - 2, track.position.y - 4, track.size.x + 4, 2), PALE)


static func _droplet(c: CanvasItem, at: Vector2) -> void:
	var tip := PackedVector2Array([at + Vector2(0, -9), at + Vector2(4.6, -1), at + Vector2(-4.6, -1)])
	c.draw_circle(at + Vector2(0, 1), 6.2, Color(0, 0, 0, 0.75))
	c.draw_colored_polygon(tip, Color(0.45, 0.88, 0.32))
	c.draw_circle(at + Vector2(0, 1), 4.8, Color(0.45, 0.88, 0.32))
	c.draw_circle(at + Vector2(-1.6, 0), 1.3, Color(0.85, 1.0, 0.75))


static func _crumbs(c: CanvasItem, at: Vector2) -> void:
	for p: Vector2 in [Vector2(-4, -3), Vector2(2, -5), Vector2(4, 1), Vector2(-2, 3), Vector2(-5, 2), Vector2(1, -1)]:
		c.draw_rect(Rect2(at + p - Vector2(2, 2), Vector2(4, 4)), Color(0, 0, 0, 0.75))
		c.draw_rect(Rect2(at + p - Vector2(1, 1), Vector2(2.4, 2.4)), Color(0.80, 0.66, 0.46))
