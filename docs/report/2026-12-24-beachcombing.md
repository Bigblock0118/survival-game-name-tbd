# Beachcombing and salt pans (2026-12-24)

Asked for by Kyle: the first of four pull requests for the coast survival features he picked (questions 4700 to 4709).

## What was built

- After a gale blows itself out, each stretch of sea shore a player comes near gets one wash: driftwood, green sticks, bladderwrack, kelp, sometimes a bone and now and then a barkless log, laid along the tide line from the seed, the shore square and the gale alone (`Flotsam`).
- `driftwood`, a fuel piece that comes in soaked and dries in a woodpile.
- `shell_fishhook` and `shell_hook_line` (ground from a mussel shell on sandstone; a catch between the gorge's and the bone hook's), `shell_bead` and `shell_bead_string` (a new `ornaments` kind of trade goods).
- The salt pan: coiled, pit-fired, holds 4 l, boils off twice as fast as a pot, and dried by the summer sun when set down in the open (`SaltPans`).
- Voxel art for the seven new items (`tools/items/coast_art.py`), field guide paragraphs on "The sea" and a source line for each item.

## Cost

- The wash runs in the curing pass, once every 5 real seconds per player near a shore: at most 72 weather samples and 60 spot checks, only in land already filled, and nothing at all away from the sea.
- Salt pans are looked for through the ground item index round each player.
- No save version change: the wash's record lives in the saved work map, and no generation changed.

## Tests

- New smoke step `smoke_coast_finds`: data, the shell hook's catch, the salt pan's boil rate, a wash on the real generated beach (where it lies, what it holds, once per gale), and a pan of sea water dried by the sun into two portions of salt.
