# Questions 133401 to 133403

Numbered 118601 to 118603 in Codex's pull request 1186 and renumbered for this carry.

Playtest values for [drive tiers](../design/drive-tiers.md) in pull request 1186 (carried as pull request 1334), following Block's decisions on 101918 to 101920.

133401. **Capacity and friction** for wood, copper, bronze and iron drives.
     The draft uses 3, 15, 30 and 60 kW respectively so the first two keep their existing limits and each later tier doubles capacity.
     Each piece loses 100%, 75%, 50% or 25% of the corresponding wooden piece's loss so each upgrade helps even on a lightly loaded run.
     **As built until a playtest (Block's rule, 2026-12-24).**
133402. **Greasing duration** for a joined run or a machine.
     Three game days lets one tallow or one dose of linseed oil cover several working days while keeping the benefit temporary.
     **As built until a playtest (Block's rule, 2026-12-24).**
133403. **Which machines need a bronze or iron drive?**
     The draft made the powered lathe, fulling mill, noria and winch need bronze, and let the overshot wheel feed only bronze or better, though the winch draws at most 1.5 kW and the overshot wheel was built to turn wooden shafts.
     Options: (a) only machines that draw more than a wooden run carries (recommended); (b) keep the draft's list; (c) no minimums until the iron-age machines.
     **Answered by Block (2026-12-30, on a card): (a), only machines too strong for wood.** A machine needs the first tier whose capacity covers its kind's greatest draw (`DriveTrain.minimum`), so none built so far needs more than wood, and the overshot wheel keeps working with wooden shafts.
     Upright shafts, crown gears, flywheels and bin trips come only in wood: they cap a run's power by their own capacity but don't count toward its tier.
