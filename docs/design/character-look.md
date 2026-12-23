# Character customization (first draft)

Asked for by Block (2026-12-23): "we need to add character customization".
Open questions 3100 to 3102 (`docs/questions/q3100-character-look.md`); the first draft builds the recommended options of 3100 and 3101 until Block or Kyle answers.

## What a look is

- A player's look is kept in `players[pid]["look"]`: `skin` (0 to 5), `hair` (0 to 5), `style` (`short`, `long`, `tied`, `cropped`, or `""` for the body's own), `beard` (`none`, `short`, `full`) and `eyes` (0 to 3) (`PlayerLook`).
- The body (male or female, Block, Q62) stays in `players[pid]["body"]` and its own request (`request_set_body`).
- `PlayerLook.sanitize` cleans any look (numbers clamped, unknown names dropped); `PlayerLook.of(player)` folds the body in and fills the style from the body (short for male, long for female, the old hair).
- With no look the body keeps the old look: medium skin, brown hair, dark brown eyes, no beard.
- Skin tones (Fair, Light, Medium, Olive, Brown, Dark) and hair colours (Black, Dark brown, Brown, Auburn, Blond, Grey) are tints on the `surface.player_skin` and `surface.player_hair` layers: the target colour over the layer's mean colour, per channel (`PlayerLook.skin_look`, `hair_look`); eyes are flat colours (`eye_look`).

## Drawing it

- `PlayerModel.build(worn, mat, body, look)` swaps the `SKIN`, `HAIR` and `EYES` looks for the player's own wherever a part asks for them, so garments that show skin follow too.
- `PlayerHair.build` makes the hair and beard under the neck pivot: `hair` (every style), `long_hair` (long), `tail` (tied back: a bun, left off under a hat, a tail and a cord) and `beard` (a moustache, chin and jaw; the full beard hangs lower).
- The model carries `get_meta("look")`, `PlayerLook.key(look)`; `RemotePlayers` and `EquipmentView` redraw when the key changes.
- Your first-person hands are drawn in your skin tone (`FpHands.look_of(inv, skin)`).

## Setting it

- `GameAuthority.request_set_look(pid, look)` (forwarded by `PlayerLook.request`; `ReplicaAuthority.FORWARDED` has it, so a co-op client's look reaches the host) and `look_of(pid)`.
- In a world: Tab → **Change look** under the body opens the pickers (`LookPicker`: body, skin, hair, style, beard, eyes).
- On the start screen: **Character** opens `CharacterPage`, the body in the starting clothes beside the same pickers; what is picked is kept in `user://settings.cfg` (section `character`, `PlayerLook.set_profile`), never in a save.
- Entering a world (`main.gd` after opening it, and after joining a host) calls `PlayerLook.apply_profile`: a player with no `look` in that world (a new world, a first join, a save from before looks) takes the start screen's look, and its body unless one was already chosen there.
- The look is saved with the player and sent to co-op clients with the rest of the player dict (`NetSync.player_lite`), so no save version change was needed: an older save simply has no `look`.

## Tests and art

- `tests/smoke_character_look.gd`.
- Preview: `/mnt/project-files/previews/player/customization/character_looks_v1.png` (shot script beside it, rendered with Vulkan on lavapipe).
