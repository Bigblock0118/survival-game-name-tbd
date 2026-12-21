# The hole in the clouds overhead (2026-12-21)

Reported by Kyle, with a screenshot: looking up showed a round "dome" of plain sky with the clouds cut off sharply at its edge.

The clouds are drawn on a hemisphere around the camera, meant to sit just inside the camera's far plane.
A Godot `SphereMesh` with `is_hemisphere` on takes `height` as the top above the base, not as the full sphere's height.
`WeatherView` gave it 2.0 with a radius of 1.0, so its top reached 1.7 times the far plane, and the graphics card cut away everything past the far plane: a round hole straight up.

The height is now 1.0.
The clouds' shape, cover, colours and drift are unchanged, because the shader works from the direction looked in, not from the mesh's size.
A new check in `tests/smoke_wind.gd` measures the farthest point of the deck against the far plane.
