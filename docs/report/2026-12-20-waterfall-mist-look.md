# Waterfall mist made visible (2026-12-20)

Asked for by Kyle (2026-12-20): a rendered preview of the new waterfall mist and plunge pool (question 644, built in PR 289 without being looked at).
Branch `claude/project-thread-t218pr`.

## What the preview showed

- The plunge pool reads well: the bed steps down under the fall.
- The mist could not be seen at all and the spray was a few specks.
  Each puff's alpha (0.16 at its middle, less over most of its life) was far too low, and the damping (which is in m/s²) stopped the puffs within a second, so they never rose.

## What changed (`FallMist` only)

- Mist puffs are thicker (alpha 0.42, a fuller middle, a longer time at full strength) and rise the whole way (no damping, almost no gravity; `MIST_RISE` 0.6 of the drop plus 1.5 m).
- Spray drops are bigger (0.18 to 0.45 m) and there are more of them (14 a metre of width).
- At night the mist and spray take a blue tint as well as dimming: plain grey read as tan against the moonlit water.

## How it was tested

- Rendered in the real game at a 5 m fall, by day (pictures in `docs/previews/waterfalls/`) and at night (before the blue tint; the tint itself was not re-rendered).
- `tests/smoke_basins.gd` passes unchanged.

## Left open

- Seen close up the spray drops are soft round blobs; a streak or splash texture would look better (first draft).
