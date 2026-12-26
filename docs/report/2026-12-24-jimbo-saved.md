# 2026-12-24: the Jimbo switch is saved with the world

Built Block's answer (b) to question 2901: the F6 Jimbo debuff switch is saved with the world, so it stays on after loading.

- `GameAuthority.to_save` writes "jimbo" (`Jimbo.to_save`), and `from_save` reads it back (`Jimbo.from_save`); a save from before has no key and loads with it off.
- No save version change: an older build reading a newer save ignores the key, and a newer build reading an older one gets the switch off, as it was.
- Co-op is unchanged: it stays the host's switch, and a joining player still gets it through the welcome snapshot's "jimbo" and NetSync's shared state "debug".
- Smoke step `smoke_jimbo` gains save checks: on, saved and loaded it is still on; off it loads off; a save with no "jimbo" key loads off.
