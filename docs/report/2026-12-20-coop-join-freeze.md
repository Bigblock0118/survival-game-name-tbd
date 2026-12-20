# Co-op: joiner froze and was dropped (2026-12-20)

Asked for by Kyle: joining a hosted world on his PC showed a half-built world, froze and lost the link, in an old world and in a new one.
Reproduced headless with a host that had travelled 2.7 km and a client joining at spawn; the drop reports from the last co-op change named each cause.

- **ENet gave up after about 5 s of silence.** A joining client makes the host's world from its seed (7 to 9 s here) before it can answer, so the host dropped it ("nothing heard yet").
  Both sides now set each peer's timeout to 60 s (`NetSession._patient`, `LINK_WAIT_MS`).
- **Every far chunk change built a far region on the client.** `NetSync.apply` wrote each changed chunk through `chunk_at`, which fills the column and so builds its whole region: about 3 s for each delta from where the host stood.
  A client now keeps such chunks (`VoxelWorld.net_late`) and writes them when it fills the column (`net_take_chunk`, `_finish_fill`); the join snapshot does the same for edited chunks in unfilled columns.
- **The drop report's "longest frame" was capped** at about 0.15 s, because the engine caps the frame delta; it now measures real time between polls.
- **Shader instance buffer raised.** Kyle's joining window logged "Too many instances using shader instance variables" 474 times (`ModelMeshes.mesh` from `EntityViews._rebuild_models`).
  `project.godot` sets `rendering/limits/global_shader_variables/buffer_size` to 262144 (default 65536, about 4096 instances with instance uniforms).
  Not checked on a GPU here (headless); whether something leaks those slots is open.

Smoke: four new checks in `test_coop` (far chunk kept, written on fill, timeouts set).

Still open: making the host's world on the client takes seconds on the main thread at join (the loading screen is up, the window doesn't answer); the host's region checks took 2 to 8 s a frame while flying at 40 m/s in the test (debug flight only).
