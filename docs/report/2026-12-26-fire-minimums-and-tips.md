# Fire minimums, start tips without the old hints, a shelter step

From Block's answers to the 2026-12-26 playtest (items 1 to 3 of the progression list).

- The old early tips are removed: the hint ladder no longer has the steps up to the first fire, which the start steps cover (`ProgressHints.hint`), and it waits while a start step shows or is pending, including the 45 seconds of controls where the leftover digging-stick tip showed (`StartTips.pending`, `main.gd`). A player who turns the start steps off gets no guidance to the first fire.
- Fixed minimums for fires (`fire.json`, `Fires.kindling_enough`, `Fires.firing_refusal`): fuel needs 3 pieces of kindling first, and a pit with pots or a kiln with a load isn't lit until the wood on it burns for the whole firing. Questions 91801 to 91803 record the numbers as built until a playtest.
- The first-fire tips say one number (5 dry sticks, 3 of them laid on the tinder), that only dry wood lights, and that timber is the long burn.
- Step 6 asks for a shelter before night 3 and is done when you stand in one.
- Smoke tests that laid 2 sticks before logs now lay 3, on purpose; `tests/smoke_fire_minimums.gd` is new.
- No save version change.
