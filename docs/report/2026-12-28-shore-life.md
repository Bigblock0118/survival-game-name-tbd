# Small fish on the beaches and hermit crabs in the tide pools

Asked for by Kyle, 2026-12-28; pull request 1103.

- New animals: sand eel, three-spined stickleback, sand goby and hermit crab, with models, sounds, carcasses, trap catches and a field guide page ("Life on the beach").
- Sand eels bury themselves in the sand when frightened and at night; hermit crabs draw into their shells when you come close.
- Changed on purpose: a tide pool no longer counts as fresh water for fish, so no trout or minnow can turn up in one.
- A first-time tip points to the page once the player carries a sea shell, winkles or a beach seine.
- Bug fixed: `FishHabits.bed_kind` took every sand and gravel bed for mud, because it compared lower-case words with the materials' display names.
  Sand eels could not bury themselves, and edible crabs, lobsters and barbel were kept off sand and gravel beds they should live on, so edible crabs now turn up on sandy sea beds too.
- `TidePools.pool_in_cell` was split out of `pool_depth`; the pools it lays are the same.
- No change to the save format or to what a seed generates.
- Design: [docs/design/shore-life.md](../design/shore-life.md); open questions: [110301 to 110304](../questions/q110300-shore-life.md).
