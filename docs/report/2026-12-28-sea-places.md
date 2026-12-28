# Fishing banks, boulder reefs and lagoons (2026-12-28)

Asked for by Kyle, who found the sea empty and picked three places from a list; pull request 1045.

## What is new

- Fishing banks far out: a shallow rise with a rocky, kelp-grown knoll, crowded with cod, herring, squid, porpoises, dolphins and seals, with gannets circling and diving over a turning shoal.
- Boulder reefs a little way out: big boulders covered in anemones, sponges and sea fans, with many more lobsters, conger eels and octopus.
- Lagoons behind a pebble bar on the shore: still salt water, warm in summer, with a pair of swans, schools of young mullet, eels, flounder, eelgrass and cockles.
- New items: raw and roasted anemones and the sea sponge.
- F6 has a "Sea" row that jumps to each place, and the field guide has a page on them.

How it works is in `docs/design/sea-places.md`; open questions are 104501 to 104504.

## Smoother flying over a reef

Kyle tried it on a graphics card (2026-12-28) and found the boulder reef "a little laggy when i fly around", and good when swimming.
Every 6 m the camera moved, the game worked out all of some 800 near plants again in one frame.
Now each plant's look is kept (`PlantLooks`), and reef growth past 14 m is drawn with lighter models.
In the same headless flight at 30 m/s the long frames of "trees and things" fell from about 44 ms to 11 ms, and the triangles that cast shadows by nearly half.
This also helps any other place crowded with plants.

## Save version

What the seed generates changes, so worlds made before it are refused; the version goes up in the last merge of main before the pull request is marked ready.
