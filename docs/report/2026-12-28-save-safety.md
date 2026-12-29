# Three save fixes (2026-12-28)

Asked for by Block (2026-12-28), from two audits Block shared.

- An autosave moves the older ones along only once the new one is written whole, so a full disk no longer pushes them out.
- A one-life world is closed only once its last save worked; until then each later save tries again.
- A save with a damaged inventory is refused before anything changes, instead of failing halfway through the load.
- No save version or protocol change.
- Checks: `tests/smoke_save_safety.gd`.
