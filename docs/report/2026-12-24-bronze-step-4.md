# Bronze step 4: socketed axes (2026-12-24)

Built for Block (2026-12-24: "yes" to starting step 4; questions 3960 to 3962; pull request 677).
Design: `docs/design/copper-working.md`; plan: `docs/roadmap/later-ages.md`.

- A two-piece mould for a socketed axe, chipped from two sandstone slabs or pressed in clay and fired (question 3960).
- Clay cores, three from a lump of clay, dried and fired; each pour into the two-piece mould uses up one core and one cord to bind the halves (`mould.needs`, checked in `Smelting.pour` before any metal moves).
- The mould takes bronze only, and a head takes a third of a kilogram, so a kilogram of bronze casts three (question 3962).
- A knee haft, carved from a stick (question 3961).
- The bronze socketed axe: the core broken out, the edge hammered and ground, the head driven onto the knee haft and lashed through its side loop; it outlasts the flat axe, swings a little faster and is lighter.
- Icons, ground models and the held model (`CopperModels`), and a field guide page, "The socketed axe".
- New smoke step `smoke_socketed_axe`.
- No save format change: the mould, core and axe are new items, and a pour's needs are read from the data.
