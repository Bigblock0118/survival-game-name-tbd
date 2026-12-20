# Death screen (2026-12-20)

Asked for by Kyle (2026-12-20): "we need to make a death screen".
Branch `claude/project-thread-6lu1cu`.

## What the player sees

- When you die the screen fades to a dark red shade with a panel: "You died", what killed you ("Of the cold (hypothermia)."), how long that life lasted ("You lasted 2 days and 5 hours."), and where your things lie from where you wake ("about 140 m to the north-east of where you wake", in metres or feet by the units setting).
- A line says your clothes stay on you, a count shows once you have died more than once in that world, and a short tip for that cause suggests how to avoid it next time.
- Buttons: **Get up** (play on at the spawn point), **Load last save** (only playing alone with a save to load) and **Main menu** (saves first, like Esc → Main menu).
- Playing alone the world waits while the screen is up; online it doesn't, like the Esc menu.
- Keys (Tab, Esc, G, M and so on) do nothing while it is up.
- The field guide's death page describes the screen.

## How it works

- `DeathScreen` (new, `scripts/ui/death_screen.gd`), held by the HUD as `hud.death`; main opens it on `GameAuthority.player_died` for the local player (`main._on_died`), which co-op clients already get from the host.
- The authority still respawns you at once (`PlayerSurvival.die`); the screen only covers it, so nothing changed for co-op or the authority gateway.
- `PlayerSurvival.die` now keeps `life_start_h` and `last_life_h` on the player, for the time lived; the cause words moved to `PlayerSurvival.cause_text`.
  A save from before this knows the time lived only for a first death; later it is left out. No save version change: the keys are optional.
- `main._quickload` now says whether it loaded, so the death screen's Load closes only on success.

## Tests

- Smoke step `test_death_screen`: time lived from the start and from the last respawn, days-and-hours wording, distance and direction, the screen's words for a burn death, unknown cause and time left out, every cause has words and a tip, the screen opens without a Load button when there's no save.
- Boot test: dying opens the screen and pauses the world; Get up closes it and play goes on.

## Open questions

1060 to 1062 in `docs/questions/q1060-death-screen.md` (pausing, what's behind the dark, a one-life option).
