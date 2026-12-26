# Fish frames, stockfish and the beach seine (current design)

Asked for by Kyle (2026-12-24, picks 6 and 7 of the ocean list): fish drying racks to keep a big catch through winter, and a beach seine two players drag through the shallows together.
First draft; every number is in `data/fire.json` (`fish_frames`, `fish_frame`) and `data/animals.json` (`seine`) and open to change (questions 90001 to 90006).

## Fish frames

- Three pole frames, each a rack item: `fish_frame_small` (one bar, 20 fish), `fish_frame` (two bars, 40) and `fish_frame_tall` (three bars, 60), carved from poles and lashed with spruce root (Kyle, 2026-12-24, "All four ideas").
- A frame is a `rack` entity (`DryingRacks`), keyed by its item and turned to face the player who set it up (`yaw`); `FishFrames` holds what differs.
  It takes only fish (`fish_frame.hangs`), checks the air along its whole bar, and its box runs along the bar (`FishFrameViews.aabb`).
- Fish dry on it as on the drying rack, and smoke there when a fire is beside it (`Smoking`).
- **Split fish:** a blade held with nothing aimed at, and a raw fish in the off hand, splits the fish open (`FishFrames.use`, two seconds, wears the blade).
  A split fish dries in 0.6 of the time (`split_dry_mult`); the flag is a stack key, `split`, like `Salting.KEY`.
- **Species kept:** raw fish from butchery carry their species (stack key `fish`), shown in their name ("Raw fish (brown trout, split)") and drawn on the frame by species (`FishFrameVoxels.SPECIES`).
  Dried and smoked fish lose the key when taken off, so they stack as before.
- **Stockfish:** hours a fish spends drying in air between -3 and 6 °C (`stockfish.min_c`, `max_c`) with no fire beside it count as cold hours (`cold_h`); cold drying takes 0.55 of the time, less with more wind.
  When at least 0.6 of its drying hours were cold the fish comes off as `stockfish`, which keeps about 100 days (`keeps_h` 2400) and boils into boiled fish.
- **Looks:** the frame is poles with one, two or three bars (`FishFrameVoxels.frame`); big fish hang in pairs, back to back, and small fish (herring, roach) in strings of four, each a little different in size and angle by its slot (`FishFrameViews.build`).
  Meshes are cached by species, cure and split (`VoxelShapes.cached`).

## The beach seine

- `beach_seine` (8 kg, 20 m long, 1.8 m deep), from twine, bark floats, hammerstone sinkers and two pole staffs; a registered system, `Seines` (type `seine`).
- Right-click on the bank sets it out: the first end is staked where you aim, and you hold the other.
- A held end follows its player (`Seines.step_all` from the authority's tick), never further than the net's length from the other end; a player who walks too far lets go (`let_go_m`).
- E on a staked end takes it up; E while holding stakes it where you stand; a free end can be taken by another player.
  Two players each hold an end; one player alone stakes one end on the bank and sweeps round it.
- As the ends move, the area swept is summed (the quad the ends draw), times the share of the water the net reaches top to bottom; rock beds count apart.
- When enough water has been swept (`min_m2`) and both ends are ashore, the net is hauled: fish that live there (`FishHabits`, `Traps.lives_here`, active now, in depth reach) land as carcasses by the swept area, each species' `catch` odds and the local stock (`WildStocks`), up to 24.
  Fish escape over rock (`rock_escape`), and the haul thins the stock (`stock_share`).
- Each haul wears the net, rock beds three times as much; a worn-out net tears and is gone.
- Hold E to roll it up when no one else holds an end and the ends are close.
- Drawn as a sagging line of net pieces between two staffs, floats on the surface, trailing away from the way it was swept (`SeineViews`).

## Where it lives

- `scripts/gameplay/fish_frames.gd` (`FishFrames`), `scripts/gameplay/seines.gd` (`Seines`), `scripts/entities/fish_frame_voxels.gd`, `fish_frame_views.gd`, `seine_views.gd`, `scripts/ui/target_hints/seine_hints.gd`.
- Checks: `tests/smoke_fish_frames.gd` (step `smoke_fish_frames`).
- Icons and ground models: `tools/items/fish_frames_art.py`.
