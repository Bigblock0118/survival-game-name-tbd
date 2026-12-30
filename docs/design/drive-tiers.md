# Drive tiers and greasing

[Mechanical power](mechanical-power.md) uses the weakest shaft, gear box, clutch or pulley in the connected run to cap power.
An open clutch splits the run.
A machine needs the first tier whose capacity covers its kind's greatest draw (`max_w` in the machine settings), so only a machine too strong for wood needs bronze or iron (Block, question 118603); a `min_tier` field on the entity overrides it.
No machine built so far draws more than a wooden run carries, and the overshot wheel feeds any drive.
Upright shafts, crown gears, flywheels and bin trips come only in wood: they cap a run's power by their own capacity but don't count toward its tier.
The target box explains a shortfall and the machine draws no power.
A short side belt still loses its own share of power.

## As built until a playtest (Block's rule, 2026-12-24)

The first draft for questions 101918 to 101920 uses these values in data/survival.json under power.

| Material | Capacity | Fraction of wooden friction |
| --- | ---: | ---: |
| Wood | 3 kW | 100% |
| Copper | 15 kW | 75% |
| Bronze | 30 kW | 50% |
| Iron | 60 kW | 25% |

Forge the new pieces from bronze or wrought iron bars at an anvil.
Right-click a drive piece with one tallow or a dose of linseed oil to halve each joined piece's friction for three game days.
Right-click a machine to halve its incoming loss for that machine alone.
Grease is optional and dries out at the game hour saved on the placed piece.
Taking the piece up returns its original kit and leaves the grease behind.
