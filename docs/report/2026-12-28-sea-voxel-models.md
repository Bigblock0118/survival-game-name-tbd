# Better sea life models and bigger shells (Kyle, 2026-12-28; pull request 1108)

Kyle: "we need better models for a lot of the sea life", then "make all the shellfish and shells bigger".
The sea's animals were plain boxes in a pixel coat; the shellfish were life size and hard to see.

- Eighteen sea animals are small-voxel models sculpted from the real animal's proportions and markings: cod, herring, flounder, stingray, conger, edible crab, lobster, squid, octopus, porpoise, white-beaked dolphin, orca, minke whale, basking shark, grey and harbour seal, walrus and otter.
- They move with the same gaits as before and keep their sizes, so hunting, aiming and butchering are the same.
- The dolphin, basking shark, seals and walrus were worked over a second time after Kyle's notes.
- The whales that surface offshore were a plain grey cone (Kyle: "the model is horrible"); they are now the new minke whale and a fin whale model of its own, and only their backs and fins come out of the water.
- Mussel, oyster, periwinkle, scallop, clam, whelk, cockle and razor clam beds, farmed mussels and oysters, shells on the beach and all their items are about twice as big and have rounder shapes without holes; each bed has fewer of them.
- What a bed gives, where beds grow and what the seed makes are unchanged.

No save change.
Design: `docs/design/textures-and-models.md`, `docs/design/sea-life.md`; tests: `tests/smoke_sea_models.gd`.
The shapes are drawn from general knowledge of the animals, not measured from photos.
Not seen on a real graphics card yet, and frame time there is not measured.
The old pixel coats of these animals (`surface.coat_<species>`) are no longer drawn and can be removed later.
