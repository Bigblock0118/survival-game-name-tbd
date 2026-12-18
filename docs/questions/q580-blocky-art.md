# Questions 580-589: making every model blocky

Part of the open questions in `ROADMAP.md`.
Block decided on 2026-12-18 that every model and texture uses a blocky voxel style; an audit found 175 smooth model files on main (see `docs/roadmap/art-and-textures.md`).

- **580. How do the smooth models become blocky?** Answered by Block, 2026-12-18: (c) both.
  Then changed by Block the same day: automatic conversion (tried at 32, 24, 20, 16 and 12 cells across) was too fine or lost the details he wants, so models are hand-built in the style of his sheet 12 ground models instead, the 32 pack tools first (no sheet covers them).
  (a) Claude converts each smooth model to blocks, keeping its shape and colours, and shows about 10 for approval before the rest.
  (b) Block remakes sheets 01-06 and the packs as voxel sheets like 15 and 16; meanwhile Claude builds the tools' ground look from boxes.
  (c) Both: converted models now as stand-ins, replaced by Block's sheets as they arrive (Claude's recommendation).
