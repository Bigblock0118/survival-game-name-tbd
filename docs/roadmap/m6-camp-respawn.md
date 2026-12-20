# Camps as respawn points (asked for by Block, 2026-12-20; branch `claude/project-thread-bv7p37`)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block asked for a way to set where you respawn: "a certain level of camp based on what you've built, a little more than just a firepit, and you should be able to establish a camp, that camp then becomes your respawn point."

- **What a camp needs (decided by Block, 2026-12-20, on a card: "fire, bed and cover"):** a bedding piece, a fire pit within 6 m of it (any fire pit, lit or not), and a roof over the bed (something that covers within 3 blocks above it: a roof, rafters, a lean-to, overhanging rock).
  The other options were fire and bed only, and fire, bed, cover and storage.
- **Built (first draft; the rest of the design below is a first draft, open as questions 1230 to 1235):**
  - Hold E on the bed makes camp there (`HomeCamp.make`, `GameAuthority.request_make_camp`); a tap of E still lies down on it.
    If something is missing, it says what ("Not a camp yet: it needs a roof over the bed.").
    The crosshair box shows the hold-E line and what is missing.
  - After a death you wake on your camp's bed (`HomeCamp.respawn_at` in `PlayerSurvival.die`); the death screen says so.
  - The camp is checked again at death: if its bed, fire pit or roof is gone, the camp is forgotten and you wake at the start, with a line saying why.
  - One camp per player: making camp elsewhere moves it.
    The Tab Surroundings panel names your camp, how far it is and whether it still stands.
  - Co-op: each player has their own camp (`players[pid]["camp"]`, synced like the rest of the player); several players can make camp at the same fire or bed.
  - A generated abandoned camp counts when it has all three, so a player can claim one.
  - Field guide: the death and sleep pages say how.
- **Next step:** Block plays it; then questions 1230 to 1235.
