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
