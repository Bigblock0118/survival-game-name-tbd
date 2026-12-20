# Camp lean-tos (2026-12-20)

Asked for by Block (2026-12-20): the camps that spawn with the wattle panels should spawn as a simple lean-to structure.
Branch `claude/project-thread-r9dcok`.
Preview: `previews/camp-lean-to/` in the project files, shown to Block before this went in.

## What the player sees

- A camp with a lean-to now has a whole one, open toward its cold fire pit two blocks away: two posts at each front corner carry a hewn beam 2 m up, a thatched rafter leans from the ground at the back up to the beam on each side with grass thatch between them, a wattle panel closes each side under the roof, and a bed of leaf litter lies inside.
  Before, the lean-to was two posts and a wattle panel standing in a row, with the poles, withies and cord to finish it lying by; those still lie beside it as spares.
- Every piece is a real placed piece: a swing takes a thatched piece's thatch off, then its rafter, the beam a block at a time, the posts, panels and bed as usual, each giving back its item.
  Pieces settle like a player's: take the post out from under the beam and that end comes down.
- The field guide's "Old camps" line says what a lean-to is and that it can be slept in, mended or taken apart.

## How it works

- `Camps.lean_to_blocks(site)` lists the pieces as [block, kind, state]; `Camps.stamp` lays them as before (generator output, chunks left unmodified, a half-height block under a ground-level piece filled), keeping the stack from `lean_to_pieces` in `data/discovery.json` "camps" in each block's per-block data.
  The roof covering is whatever `roof_cover` item `lean_to_pieces` "roof" names (grass thatch, two bundles a block).
- A site now needs the lean-to's whole 3 by 3 footprint level with the fire and clear of trees (`Camps.lean_to_footprint`).
- The lean-to's runs have no run record in the authority's `beams` (records are for player-built runs), so each block is a lone piece.
  `Beams.lone_stacks` gives such a block's covering and one timber of its frame (before, a thatched rafter without a record gave back only one thatch bundle and lost the rafter), and `Beams._lone_held` keeps a lone beam block up while the beam block beside it rests on something.
- `GameData` checks `lean_to_pieces` names known items and that its roof is a roof covering.
- Nothing in the save format changes.
  An old save keeps whatever camp blocks it saved; columns it never changed are generated again with the new lean-to.

## Tests

- `smoke_camps`: the lean-to has four posts, a beam, six thatched pieces, two wattle walls and a leaf bed, each keeping its item; it opens toward the fire, its roof rising from the ground at the back to the beam; each upper rafter rests on its wattle wall; a thatched rafter piece gives back its rafter and its thatch; the beam's middle holds past the posts; the middle row of thatch is held by the rafters beside it.

## Open

- Questions 1210 to 1212: what a camp lean-to is roofed with, whether some should be fallen in, and whether one is too generous a find.
