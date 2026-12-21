# Freezes after loading and when beaver ponds fill (2026-12-21)

From Block's F10 runs (2026-12-20, thread "Reduce in-game lag"); Block chose to fix the freezes next.
Branch `claude/load-freezes` (on top of `claude/camp-stamp-index`).

- **2 to 3 s freeze a few seconds after loading on High:** `main._ready_regions` made the regions within `keep_m` + 128 m behind the loading screen, but `keep_m` (which follows the view distance) was set later, by `apply_graphics`. With High's 300 m view the first region check wanted more regions and built them, plus the background region it was making, in one frame.
  `keep_m` is now set from the view distance (`main.keep_m_for`) before the first regions are made; a longer view chosen while playing makes its regions on the settings change.
- **3.3 s freeze in "water flow, dams, mining":** every beaver dam a new region laid had its pond filled at once (`Dams.settle_new`, up to 16 flood fills each). `Dams.settle_some` now fills them a pool step at a time against `SEED_BUDGET_US` (2 ms) a frame, ending the same.

Measured with the headless walk probe on High (4-core cloud CPU): standing after load 36 to 17 ms a frame, worst frame 2.3 s to 56 ms; no frame over 100 ms in the run.

Tests: `tests/smoke_beaver_dams.gd` (a pond filled a step a frame stands at the dam's top as when filled at once), boot test (the first region check finds nothing left to make).
