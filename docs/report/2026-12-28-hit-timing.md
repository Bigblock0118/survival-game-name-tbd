# Hit timing (2026-12-28, pull request 1152)

The first step of Block's animation notes: a blow lands when the tool does.

- `ActionFeedback.on_swing` holds a swing's result until the motion's "impact", then calls `effects`, which is unchanged.
- `HitFeel` (`scripts/player/hit_feel.gd`) says which results wait and which stop the tool, the view's spring and the swoosh.
- Co-op: `main._on_net_result` calls `feedback.answer`, and `_on_net_acted` calls `feedback.later` with the time `RemotePlayers.act` returns.
- `Player.look_dir` leaves the view's dip out, so the aim doesn't move with it.
- The notes' claim that every hand-made key eases symmetrically was right for the hand-made motions; chop, dig and knap are baked from the motion pack and were not changed.

Checks are in `tests/smoke_hit_feel.gd`.
