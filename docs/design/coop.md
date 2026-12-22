# Co-op and emotes (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Co-op for the M6 playtest (asked for by Block, first draft): a listen server for 2–4 players over ENet (`NetSession`, node `Main/Net`; Esc → Co-op..., or `-- --host` / `-- --join=ADDRESS --name=NAME`).
  The host plays as player 1 and runs the only real `GameAuthority`; a client runs a `ReplicaAuthority` that mirrors the host's state and forwards every `request_*` (and the F6 debug calls) from the allow-list `ReplicaAuthority.FORWARDED`, getting a pending result now and the host's answer later (`NetSession.result_arrived`).
  Player ids come from names (`NetSync.join_player`), not ENet peers; a player who leaves is kept in the authority's `away` (saved) until the same name rejoins.
  Joining sends `SaveSystem.snapshot`; then `NetSync` sends deltas: entities by id (signals plus a rolling hash sweep), dirty chunks (`VoxelWorld.net_dirty`), players, shared state (work, grass, trails, beams, climate, dams, one_life: `NetSync.shared_part` builds only the keys due a check; dams go through `Dams.mirror`), and fast unreliable positions, animals and the clock (`NetSync.fast(pid)`: animals within `FAST_ANIMAL_M` of that player as packed ids and floats, `FAST_ANIMALS` a packet so none goes over the MTU; any other change to an animal goes reliably, `NetSync.note_animals`).
  Sending less (question 1604, Block: before full co-op; built early, 2026-12-21):
  - Shared state that grows with the land walked (`NetSync.DELTA_KEYS`: trails, tall grass, dams) is sent whole once, then only as changes (`state_d`, made by `StateDelta.diff` against a copy of what was last sent); a client keeps the whole form it was sent (authority meta `net_state`), patches it (`NetSync.mirror_state`) and reads it as before.
  - Players go the same way (`players_d`, without `NetSync.PLAYER_SKIP`; the client's copy is authority meta `net_players`, `NetSync.mirror_players`), and a player sent as changes keeps where they stand from the fast channel.
  - A player joining makes the host send all of these whole again to everyone (`NetSync.resend_whole`), since the newcomer has them only from the snapshot; `NetSession.PROTOCOL` is 2 since this.
  - Entity and chunk changes go to a client only within `NetInterest.NEAR_M` (448 m: the longest view distance and the renderer's margin) of its player; the rest is kept for that player in 64 m squares (entities by id, chunks as last changed; animals checked wherever they have walked) and sent when the player comes near (`NetInterest.take`, from `NetSession.flush`).
    Removals, players, shared state and the clock go to everyone at once; clients that get the same share one packed message.
  - Trail wear goes by place too (question 1661, Block, 2026-12-21: split it now): in a trails change, a worn column ("wear", "tracks" and "was" of the trails state, `NetInterest.TRAIL_PARTS`) farther than `NEAR_M` from a client's player is kept for it in the same 64 m squares, and sent as the host has it then (or dropped, if it faded away there) when the player comes near (`NetInterest._split_trails`, `_release_trails`; `NetSession.flush` passes the host's trails state).
    The rest of the trails state (when fading last ran, which land has its game trails laid) still goes to everyone.
    Trails sent whole (the first send, and once after a player joins) carry every column and clear what was kept; a joining player gets every column in the snapshot.
    A client's map shows the wear near where its player has been as of the last time they were near; the trail looks themselves are in the chunks, held back by place as before.
  - Starting to host hashes no entities; the first player to join does (`NetSync.baseline`, before the snapshot), and the sweep for changes made without a signal starts then.
  A load on the host that changes only the entities that differ (`EntityManager.entities_reloaded`) rebases `NetSync` like `entities_reset` does.
  Other players are drawn by `RemotePlayers` (their held item in the right hand; `NetSession.acted` plays the action's motion on their body, `RemotePlayers.act`, and the hit's sounds for the others).
  `main.gd` reads its own player as `local_pid` (1 solo and on the host).
  Joining from the start screen (Join a co-op game) or from Esc → Co-op... starts `main.tscn` as a client; leaving, or losing the host, goes back to the start screen with the reason shown there (`main._back_to_menu`).
  A join that gets no answer says what to check for the address typed (`JoinHelp.failed`, after Kyle's "Could not connect", 2026-12-22): `127.0.0.1` is this computer, a home network address works only in the host's house, a port goes in the Port box, and otherwise the host pressed Host this game, forwarded UDP port 7777 (not TCP) to their PC and let the game through the Windows Firewall.
  An address that can't be read (a name that doesn't resolve, a port typed into it) goes straight back to the start screen with that message instead of leaving the loading screen waiting.
  The host's line and the Co-op panel name the port as UDP and give the host's home network addresses (`JoinHelp.lan_addresses`, `NetSession.lan_addresses`), and the Join page says which address to type.
  Words only: how the game connects didn't change; opening the port from the game (UPnP) and the address box's default are questions 2080 to 2082.
  Esc → Main menu or Quit game while hosting stops hosting first (the others are kept in `away`), then saves.
  When a link drops, each side logs why it may have (`NetSession.link_report`, asked for by Kyle, 2026-12-20): when it last heard from the other side, its longest frame in the last 30 s, and ENet's round trip and packet loss (sampled each second); a frame over a second while online is logged as it happens.
  The long-frame time is real time between polls (the engine caps the frame delta it reports).
  Both sides wait `NetSession.LINK_WAIT_MS` (60 s) for a silent link (`_patient`, ENet's `set_timeout`): a joining client is silent for seconds while it makes the host's world, and ENet's own limit of about 5 s dropped it before it could play (Kyle's playtest, 2026-12-20).
  A client keeps a chunk the host changed in land it hasn't filled (`VoxelWorld.net_late`, `net_take_chunk`) and writes it when it fills that column; the join snapshot does the same (`SaveSystem.apply_snapshot(..., mirror)`).
  Before, each such chunk built the whole far region on the client, about 3 s a time, whenever the host stood far from it.
  Only the host saves; online, a player's own Esc doesn't pause the world, but the host's Esc menu can pause it for everyone (`NetSession.set_world_paused`; the others see who paused it, and the host refuses their calls meanwhile).
  Emotes (asked for by Block, first draft): hold B for `EmoteWheel` (eight gestures round the crosshair, pick by pointing or number; main's `_can_emote` says when it may open; the wheel sets anchors *and* offsets to full rect in `_ready`, since `set_anchors_preset` alone keeps the empty rect it had and left it off-centre once the UI scale resized the view, Block 2026-12-21); the pick calls `Player.emote` → `GameAuthority.request_emote` (`Emotes.request`: known id, awake, `emote_gap_s` apart by real time kept in the authority's meta, nothing saved), in `ReplicaAuthority.FORWARDED` and `NetSession.ACTIONS`; `RemotePlayers.act` plays its `emote_*` motion for the motion's `max_s` and shows its `says` words under the name tag.
  The list (`emotes`: id, name, says, motion; at most 9) is in `data/motions.json`, checked by `Emotes.validate`.
- Others' things (Block, Q530, 2026-12-18): everything is shared like one camp, and the owner is told (`Ownership`).
  Anyone can finish, take apart or pick up another player's workpiece, empty or take up their trap, take from or pick up their storage, and kill their kept animals; whoever does it gets what comes of it (taking a piece apart gives them every part, whoever put it in).
  Workpieces, traps and placed storage record who set them as `by`; kept animals keep their `owner`; things from before have none, and nobody is told about them.
  `Ownership.tell_owner` sends the owner a message naming who did what ("Kyle emptied your snare: hare."), or keeps it in their player dict as `news` (at most `NEWS_MAX`, saved with `away`) while they are away; `GameAuthority.tick` hands it over once they are back (`Ownership.deliver`).
  Taking from storage is told per move (`Storage.peek_take` before the move, `Storage.touched` after); putting things in tells nobody.

## What runs only on the host

Written after the second code review (asked for by Block, 2026-12-18).
The host's `GameAuthority` is the only thing that simulates; a client's `ReplicaAuthority.tick` only clears its edit lists, and its `cure_now` and `survive_now` do nothing.
Everything below runs on the host and reaches clients only through `NetSync`:

- Every frame (`GameAuthority.tick`): animals (`Animals.step_all`, with `AnimalSenses`, `AnimalGroups`, `Predators`, `Husbandry`), population (`Animals.queue_population` every `check_s`, `spawn_queued` each frame), curing cells (`Gathering.cure_some`), game trails (`Trails.seed_some`), regions built and unloaded (`VoxelWorld.ensure_regions_near`, `queue_regions_near`, `step_regions`, `unload_far`), water flow (`WaterFlow`), dams (`Dams`), warned roofs falling (`Mining.step`), floating items (`FloatingItems`), live maps (`Maps.step_live`), slumping waves (`Settling`), lake ice (`Ice.refresh`), owner news (`Ownership.deliver`).
- Regions made in the background (`VoxelWorld.queue_regions_near`, `step_regions`) and their entities joining over frames (`GeneratedEntities.join_some`) run from the host's tick only; a client makes each region at once when it needs it and takes its entities in whole.
- Letting go of far regions' untouched generated entities (`FarEntities`, question 1602) runs on the host only and sends nothing (`NetSync._on_unloaded`): every client keeps its own seed copy, and the host takes them back as the baseline when they join again.
- Every game minute (`PlayerSurvival.step_all`): survival meters, weather on players, wet clothes, gear wear, shelters, the journal, fires (`Fires.step_all`, which steps wild fire spread, `FireSpread`), hot stones and everything cooking or boiling on a fire.
- Wild goats and sheep shut in a closed pen become the nearest player's kept animals from the host's animal step (`Herding.pen_wild`); a pit's live catch is hauled out through the ordinary E on a trap (`Herding.haul_out`), so clients need nothing new.
- Every cure pass (`GameAuthority._cure_pass`, every `CURE_INTERVAL`): plant growth and spread (`PlantSpread`), curing, souring and fermenting, sap, weirs, embers burning out, carried animals' needs, trail fading, mills grinding (`Mills.step`), powered machines working (`Machines.step`, their power shared by `DriveTrain`).
- The clock, the weather and the climate (`Climate`, `Weather`, `Wind`) are read from the host's state (`NetSync.shared_state()`: `climate`, `weather`), so every player sees the same rain and season.

## Checklist for a new system (co-op)

- Every change goes through a `request_*` on `GameAuthority` (or a helper it forwards to); the client never edits the world, an entity or an inventory itself.
- A new `request_*`, or a debug call the F6 panel makes, gets its entry in `ReplicaAuthority.FORWARDED` (argument types after the player id) and an override in `ReplicaAuthority` if the client should show something at once; the smoke test fails if a `request_*` is missing from `FORWARDED`.
- Anything that changes over time is stepped from the host's tick, survival step or cure pass above, from game time (`clock.hours`), never from the frame clock or `Time`, so a client that joins late sees the same thing.
- State clients must see lives in entities, chunks, the player dict, or `NetSync.shared_state()`; a new kind of shared authority state gets its key there.
  A key that grows with the land walked or the time played also goes in `NetSync.DELTA_KEYS`, so it is sent as changes; an entity has a `pos`, or it goes to every client wherever it is (`NetInterest`).
- UI and player code read the local player as `main.local_pid` or a panel's `pid`, never a literal `1`.
- In a one-life world a dead player is out (`OneLife.is_out`): a system that looks for players near a spot, steps them or lets animals see them skips an out player, and the host refuses an out client's calls (see `docs/design/survival.md`).
- Things players own record who set them (`by`) and tell the owner through `Ownership.tell_owner` when someone else takes or kills them (question 530).
- Test it with a client: at least a smoke check that the call is forwarded, and, for anything a client sees change over time, a check through `NetSync` (see `_test_coop` in `tests/smoke_test.gd` and `tests/smoke_coop_workpieces.gd`).
