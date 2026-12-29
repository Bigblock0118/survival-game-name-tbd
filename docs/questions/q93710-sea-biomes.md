# Open questions 93711–93719: sea biomes and shellfish

Unanswered questions here are open as issue #1268: answer there.

Part of the open questions in `ROADMAP.md`; the plan is in `docs/roadmap/ocean-and-coasts.md` and the design in `docs/design/sea-life.md`.
Claimed by the sea biomes branch (Claude Code, 2026-12-24).

- **93711. Which biomes come next (answered by Kyle, 2026-12-28).** Built first: kelp forests on rocky reefs, seagrass meadows and mussel beds (chosen for Kyle from his ask for several sea biomes).
  Options: a) maerl and shell gravel beds with scallops; b) deep muddy sea floor with langoustines and whelks; c) salt marsh and estuary mudflats (Block's shore biomes plan, `docs/roadmap/biomes.md`); d) none for now.
  Recommendation: a) next, then c) with Block.
  Kyle picked three others from a new list: fishing banks, boulder reefs and lagoons (pull request 1045, `docs/design/sea-places.md`); a) to c) stay as ideas.
- **93712. Which shellfish to add in clusters (answered by Kyle, 2026-12-24).** Kyle asked for "more shell fish you can eat", "clams" and "clusters", and OK'd the pictures of oyster clusters, periwinkles, whelks, queen scallops and soft-shell clams ("build it"); built.
- **93713. Sea mussels' own look (answered by Kyle, 2026-12-24).** Their own model of blue-black mussel clumps on a rock, in the same pictures ("build it"); built.
- **93714. How many kelp stands (open, Kyle).** A coast now holds about seven times the kelp it did, all in the forests.
  Options: a) keep it, watch frame times on his graphics card; b) halve it.
  Recommendation: a).
  **As built until a playtest (Block's rule, 2026-12-24).**
- **93715. Kelp in deeper water with the deep sea (open, Kyle).** Kelp grows to 24 m deep; real kelp in the murky North Atlantic stops at about 20 to 30 m, so with the deep sea (pull request 663) the far reefs are bare.
  Options: a) keep 24 m; b) reefs past 24 m grow sea fans and sponges instead (later).
  Recommendation: a).
- **93716. Shellfish farming (answered for Kyle, 2026-12-24: a).** Kyle asked: "maybe add the ability to farm some type of shellfish like muscle farms".
  Options: a) mussel poles: stakes driven into the low-water sand that wild mussel spat settles on, ready to pick after a season or two, and oyster beds you clear and lay shells on for spat; b) mussel poles only; c) later.
  Mussel poles and oyster beds were chosen in the project chat while Kyle was away, on the recommendation; Kyle can still change it.
  First draft on branch `claude/shellfish-farms-1798105946` (built on the sea biomes pull request 772): see `docs/design/sea-life.md`.
  Grow times (two weeks of growing weather for a pole, three for a bed), yields (8 mussels, 5 oysters) and the depths are first guesses for playtest.
