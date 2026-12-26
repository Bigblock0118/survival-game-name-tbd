# Shellfish farming: mussel poles and oyster beds (2026-12-24)

Asked for by Kyle ("maybe add the ability to farm some type of shellfish like muscle farms"); question 93716, mussel poles and oyster beds.
Built on the sea biomes pull request 772, which adds the sea mussels, oysters and oyster shells it uses.

- `ShellfishFarms` (registered in `Systems`): a stake right-clicked onto the shallow sea bed becomes a mussel pole; four oyster shells become an oyster bed.
- Two plant species with where `farmed` (never generated): `mussel_pole` (14 days of growing weather, 8 sea mussels and a shell) and `oyster_cultch` (21 days, 5 oysters and a shell); they grow back after picking.
- `Uprooting` gives back a species' `uproot.gives`, so pulling a pole or bed up returns the stake or the four shells.
- Art: young and grown models for both, far sprites, guide paragraph on the Sea life page.
- Checks in `tests/smoke_sea_life.gd` (`_farms`): set-out, refusals, growth, picking, regrowth, pulling up gives back no more than went in, never generated.
- No save version change: they are plant entities.
