# F6 fog switch (asked for by Kyle, 2026-12-26)

- A switch on the F6 Player page, beside God mode: "Fog", on by default (`DebugMenu._fog_row`).
- It turns the world's fog off and on for this player's view only (`WorldLighting.fog_wanted`, set from `main` by the `fog_on` and `fog_off` actions).
- Off hides every kind of fog at once: the distance haze, sea fog, the morning mist and the murk under water (`docs/design/underwater-view.md`).
- It is a view setting, not game state: nothing is saved, nothing goes through `GameAuthority`, and every new session starts with fog on.
- Its use is looking at far land and sea without the haze, for example when hunting drawing faults like the sea water bugs in `docs/report/2026-12-27-kyle-water-bug-notes.md`.
- Checked by `tests/smoke_fog_switch.gd`.
