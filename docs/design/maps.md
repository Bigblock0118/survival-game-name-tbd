# Maps (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Maps (asked for by Block, first draft): four Stone Age tiers in `data/maps.json` (crude stone, birch bark, wooden slab, bound wooden map).
  A map's pages live on its stack (`map`): each page is anchored where first marked, sized by quality, with a grid of what the ground was (open, forest, water, rock, height), when each square was marked (bark fades), marks (fires, storage, traps) and every player's last arrow (`seen`, by player id, in their colour).
  Hold R with a map in hand to mark it (`Maps.stroke`, needs a marking tool and the off-hand free); M reads it (`MapPanel`, `MapCanvas`); the wooden slab in the off-hand marks itself as you walk and shows as a minimap (`Maps.step_live`, `HUD.set_minimap`).
  The bound map's four pages turn by hand.
  Sight and strokes scale with tier (Block).
  Stone and bark maps wear with age (`wear`, settled lazily from the stack's `worn_h`; `q_made` is the quality to restore) and Shift+R touches them up (`Maps.touch_stroke`); the slab and bound maps don't age but lose `death_q_loss` for good when you die carrying them (`Maps.on_death`).
  The slab and bound maps also draw worn trails (`trails` record, `Maps._record_trails` from `Trails` wear into the page's `tr`; Block, Q72).
  Held models: `MapModels` (through `HeldModels`), also drawn in the left hand from the off-hand.
