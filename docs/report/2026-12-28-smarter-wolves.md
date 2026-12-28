# Smarter wolves, and a trial of LimboAI (2026-12-28)

Asked for by Kyle: try the LimboAI plugin on the wolves, so that they plan, surround you and back off.
Built in pull request 1096 on `main` as of cc6a5987.

## What changed

- New helper `WolfPacks`: wolves follow a player, surround them, strike one at a time from where the player isn't looking, and back off after a bite, a hit or a rush that was seen (`docs/design/wolf-packs.md`).
  Before, a pack closed in at once, one wolf stood and bit for five seconds while the others circled, then the next.
- `AnimalGroups.is_lunger` and `circle_spot` and the numbers `turn_s` and `circle_turn_s` are gone: nothing used them any more.
- The "Hunting" field guide text on wolves, a paragraph on being hunted, and crosshair words for each tactic.

## LimboAI

Version 1.9.0, the GDExtension for Godot 4.8 (MIT licence; its logo is CC BY 4.0), in a throwaway copy of the game; nothing of it is committed.
The MIT licence lets it go in a game that is sold, on Steam too, as long as its copyright and licence text ship with the game; godot-cpp, built into its library, is MIT as well.

- It loads in Godot 4.8 stable on Linux, headless, and the game imports and runs with it.
- The same wolf plan was run both ways, with LimboAI's behaviour tree choosing the tactic and with a plain list of checks in our code.
  Time for one wolf's step, two runs each, on a cloud machine:

  | Wolves | `main` before | Our code | LimboAI |
  |---|---|---|---|
  | 5 | 70 to 73 us | 50 us | 54 to 55 us |
  | 25 | 79 to 82 us | 65 to 72 us | 62 to 84 us |
  | 100 | 87 to 88 us | 83 to 84 us | 93 us |

  Most of a step is walking over the ground, which is ours either way; choosing the tactic is only about 6 us of it.
- It needs a `Node` for every animal that thinks. Ours are dictionaries in the entity list, so each wolf needed a stand-in node made, kept in step and freed.
- Scripts that use it don't compile without its library: with the library file missing, a chain of the game's scripts failed to compile. The library would have to ship for every system the game runs on (about 13 MB for Windows and Linux).
- The co-op build check hashes `data/` only, so it would not notice one player having the plugin and the other not.
- Not tried: Windows, an exported build, and its editor and debugger windows, which are its real strength and would show what an animal is thinking.

So the wolves are in our own code (decided by Kyle, 2026-12-28: "use are own code for now"). LimboAI is worth another look if an enemy's behaviour grows too tangled to read as a list of checks.
