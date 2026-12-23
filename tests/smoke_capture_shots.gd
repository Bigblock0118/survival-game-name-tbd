extends RefCounted
## Smoke check for the trailer capture tool (tests/capture/capture_shots.gd;
## asked for by Block, 2026-12-23): its shot list reads and every shot can be
## filmed, and the camera path maths starts and ends on the first and last
## keys and eases smoothly. The tool itself boots the whole game and is run by
## hand (docs/design/capture-tool.md), so this keeps its list and maths from
## breaking unseen. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const CapturePath := preload("res://tests/capture/capture_path.gd")
const Shots := preload("res://tests/capture/capture_shots.gd")


static func run(t) -> void:
	print("-- capture tool: shot list and camera paths")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Shots.LIST))
	t.check(data is Dictionary and data.get("shots") is Array, "the capture shot list reads")
	if not (data is Dictionary) or not (data.get("shots") is Array):
		return
	var names := {}
	for sh: Dictionary in data["shots"]:
		var bad := CapturePath.check_shot(sh, Shots.SPOTS)
		t.check(bad == "", "capture shot %s can be filmed%s" % [str(sh.get("name", "?")), "" if bad == "" else ": " + bad])
		t.check(not names.has(sh.get("name")), "capture shot name %s is used once" % str(sh.get("name", "?")))
		names[sh.get("name")] = true
	t.check(names.size() >= 6, "the shot list has the first batch (%d shots)" % names.size())
	var pts: Array = [Vector3(0, 0, 0), Vector3(10, 2, 0), Vector3(20, 0, 5)]
	t.check(CapturePath.curve(pts, 0.0).is_equal_approx(pts[0]), "a path starts on its first key")
	t.check(CapturePath.curve(pts, 1.0).is_equal_approx(pts[2]), "a path ends on its last key")
	t.check(CapturePath.curve(pts, 0.5).is_equal_approx(pts[1]), "a path passes through its middle key")
	t.check(absf(CapturePath.eased(0.5) - 0.5) < 0.001 and CapturePath.eased(0.0) == 0.0 and CapturePath.eased(1.0) == 1.0, "easing keeps the ends and the middle")
	t.check(CapturePath.eased(0.02) < 0.02 * 0.5, "easing starts slowly")
	var o := CapturePath.orbit_keys({"r": 5.0, "deg": 90.0, "steps": 3})
	t.check(o.size() == 3 and is_equal_approx(float(o[0]["f"]), -5.0) and is_equal_approx(float(o[2]["s"]), 5.0), "an orbit starts behind the spot and turns to its right")
	t.check(CapturePath.side_of(Vector3(0, 0, -1)).is_equal_approx(Vector3(1, 0, 0)), "right of forward (-z) is +x")
	t.check(CapturePath.check_shot({"name": "x", "spot": "nowhere", "seconds": 1, "keys": [{}]}, Shots.SPOTS) != "", "an unknown spot is refused")
