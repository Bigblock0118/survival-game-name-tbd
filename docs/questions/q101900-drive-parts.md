# Questions 101901 to 101999

Raised by automation step 2, the drive parts (asked for by Block, 2026-12-28; pull request 1019, `docs/roadmap/automation.md`, `docs/design/drive-parts.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

101901. **How long a flywheel carries the drive through a lull:** a network with flywheels runs on the mean of its sources' power over the last `smooth_h` hours for each flywheel, up to `max_flywheels`, read at `smooth_samples` points (`data/survival.json`, `power.parts`).
      Built at 0.15 game hours (9 game minutes) a flywheel, up to 3 (27 minutes), read at 4 points: long enough to ride out a gust's gap or a short lull, short enough that a calm still stops the line.
      **As built until a playtest (Block's rule, 2026-12-24).**
101902. **When a full-bin trip throws:** it throws out when its store is `full_share` full (every slot's stack against its limit, averaged) and back in at `resume_share` (`power.parts`).
      Built at 0.95 and 0.75: nearly full before it stops, and a quarter emptied before it starts again, so it doesn't throw in and out at every batch.
      **As built until a playtest (Block's rule, 2026-12-24).**
101903. **How much a leather drive belt loses:** `belt.loss_by_item.leather_drive_belt` against rope's `belt.loss`.
      Built at 2% against rope's 5% (Block's question 1525 (c) said only that leather belts lose less).
      **As built until a playtest (Block's rule, 2026-12-24).**
101904. **How much power a treadwheel gives:** `walk_w` while someone walks it, `tired_share` of that once they are too tired to sprint (`power.tread`).
      Built at 90 W and half: a steady day's work for a person is about 75 to 100 W, enough for a quern, a conveyor or a stamp mill at a crawl, not a saw.
      **As built until a playtest (Block's rule, 2026-12-24).**
101905. **How tiring walking a treadwheel is:** it counts as the survival activity named in `power.tread.activity`.
      Built as `sprint`, the hardest the meters know, since walking a wheel uphill all the time is hard work.
      **As built until a playtest (Block's rule, 2026-12-24).**

## Step 3 and power through the ages (Gemini's design questions, 2026-12-28)

Gemini asked Block these questions about the next step of automation (2026-12-28); each answer below is the option Block chose, as Gemini wrote it, copied from that chat by the coordinator.
They are numbered here so the plan can point at them; what each decided is in `docs/roadmap/automation.md`.

101906. **How should the four ages gate the drive tiers and step 3 machines?**
      **Answered by Block (2026-12-28, Gemini's questions): Stone: chutes, hoppers, wood shafts, hand or treadle grindstone; Copper: water and wind mills, copper drives, conveyors and elevators, powered grindstone, edge runner, pole lathe; Bronze: bronze drives, powered lathe, fulling mill, water lifter (noria), powered winch, overshot wheel; Iron: iron drives, deep-mine chain pump, furnace and kiln auto-feeders.**
101907. **How should the water lifter, using real water blocks, avoid perpetual-motion loops and keep frames short on Low?**
      **Answered by Block (2026-12-28, Gemini's questions): a bounded spout and strict energy loss: lifting water takes more power than a wheel can ever get back, it pulls from a stream or flooded sump at its intake, and runs in slow bucket pulses at the curing pass's rate, drying up when the power stops.**
101908. **What progression slice should this design target?**
      **Answered by Block (2026-12-28, Gemini's questions): it spans several ages, a simple early version and deeper upgrades later.**
101909. **How should the settled design be recorded?**
      **Answered by Block (2026-12-28, Gemini's questions): one master vault design note in `notes/` summarising every settled decision, the pull-request-sized slices after pull request 1019, the art preview list and any open numbers or questions, ready to turn into board tasks.**
101910. **Do multi-input machines and fuel-and-charge feeding need new chute or sorter pieces, or slot filtering?**
      **Answered by Block (2026-12-28, Gemini's questions): keep step 1's one-item sorting gate; multi-input machines (the edge runner) and kilns and furnaces take only matching items into their own fuel and charge slots, so one shared hopper or chute line routes them; a simple 50/50 splitter chute later if playtests want it.**
101911. **How should the edge runner's two-ingredient mixing and its liquid linseed oil work?**
      **Answered by Block (2026-12-28, Gemini's questions): dry inputs go in by hopper or hand, mixing takes both clay and grog from its hopper slots; pressed linseed oil collects in a catch pot or vessel at its spout, or stays in a small built-in pan to scoop out.**
101912. **How should the lathe progress from early to later ages?**
      **Answered by Block (2026-12-28, Gemini's questions): first a foot-driven pole lathe (copper chisel) that crafts faster with a small quality bonus on bowls, handles and shafts; later a drive pulley on it, or the heavy powered lathe, for continuous hopper-fed turning.**
101913. **How should the fulling mill get water, and what does it make?**
      **Answered by Block (2026-12-28, Gemini's questions): it sits beside water or a channel to stay wet by itself, or water is poured (or fed from a water lifter) into its trough anywhere; it makes a new fulled wool cloth item for warmer winter clothes.**
101914. **How should the water lifter and the powered winch behave in the world?**
      **Answered by Block (2026-12-28, Gemini's questions): the water lifter moves real water (from a source or mine floor up to an upper channel or cistern spout, draining flooded blocks as it runs); the powered winch has a top lever and a pull cord hanging down the shaft, so one player can call or ride the hoist from either end.**
101915. **Which slice should be designed in detail?**
      **Answered by Block (2026-12-28, Gemini's questions): both the step 3 machines and how drive and power tiers scale across the four ages (the feature picked: automation and mechanical power, the next step).**
101916. **How far should automation reach into fires, kilns, bloomeries and furnaces?**
      **Answered by Block (2026-12-28, Gemini's questions): hoppers and chutes can feed fuel and charge and take finished outputs; lighting and tending stay hands-on.**
101917. **Should sharpening at the grindstone stay hands-on or be fed by hopper?**
      **Answered by Block (2026-12-28, Gemini's questions): hands-on while powered: hold a worn tool and hold E or right-click on the turning stone to sharpen it fast, no hopper sharpening, plus a crank or treadle grindstone before mills.**
101918. **How should upkeep and wear work for shafts, gears, belts and machines?**
      **Answered by Block (2026-12-28, Gemini's questions): no upkeep needed, with optional tallow or oil greasing for less power loss or more speed.**
101919. **What should a higher tier of drive piece change?**
      **Answered by Block (2026-12-28, Gemini's questions): both a higher power cap and less friction loss per piece (wood, copper, bronze, iron), and heavier late machines need bronze or iron drives.**
101920. **How should greasing with tallow or linseed oil work without becoming tedious?**
      **Answered by Block (2026-12-28, Gemini's questions): right-click tallow or linseed oil onto any drive piece to grease its whole joined run (or a machine) for a few game days, halving friction loss until it dries back.**
101921. **Which heat stations should chutes and hoppers load and unload?**
      **Answered by Block (2026-12-28, Gemini's questions): kilns, bloomeries, shaft furnaces and forges: fuel and ore or clay in, cold finished goods out; lighting, bellows and heat tending and hot iron work stay hands-on.**
101922. **Should mines flood? The iron-age chain pump only makes sense if they do.**
      **Answered by Block (2026-12-28): "yes deep mines": deep mines flood, shallow ones don't; how deep, how fast and the cost on frames are worked out in the flooding slice.**
101923. **Should chutes feed kilns before the Iron Age?**
      **Answered by Block (2026-12-28): "keep til iron": chutes and hoppers load kilns, bloomeries, shaft furnaces and forges only from the iron tier.**
