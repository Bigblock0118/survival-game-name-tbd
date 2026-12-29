# Action animations (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Action animations (asked for by Block, first draft): `ActionMotions` (`scripts/player/action_motions.gd`) picks a motion for each action (`pick(item, kind, action)`: the result's action, then `by_item`, the tool's `form`, then the kind: swing, scoop, place, throw, shoot, eat, drink, map, spin, gather, join, grind, turn, haul) and samples its keyframes from `data/motions.json` (validated by `GameData`).
  First person, `ActionFeedback.play_motion` / `on_swing` pose the held tool's pivot each frame from the render clock (no tween); third person, `ActionMotions.pose(model, motion, t)` turns `PlayerModel` joints from their rest rotations (`hips_pos` moves the hips, `held` turns the tool in the hand) and `RemotePlayers.act` plays the motion of a co-op player's action over their stance (`PlayerRig`, `data/motions.json` "stances": walk and run cycle from their speed, idle breath, swim, sitting by a burning fire, crouching after working a workpiece; Block, question 176; climbing a rope ladder hand over hand, Block, question 1745).
  Every strike, crossing and coil is now made in the world (the crafting window is gone, Block, question 782): a strike plays the held tool's motion and a crossing or coil the hands' gather motion (`player._do_work_cell`; Block, question 177).
  Held actions stop when their job is done (Block's Stone Age playtest, findings 7, 18 and 23, 2026-12-24; vault task T-0137): a refusal that holding left click or E won't change (the fire is already burning or needs another step first, nothing to do with that item, no room for what you dig) comes back with `"stop": true` (`GameAuthority._fail_stop`), and `HeldStop` sends nothing more for that key, so the message shows once and the hands go back to rest (`ActionFeedback.on_swing` plays no motion for it).
  It works again when the key is let go and pressed again, or another item is taken in hand; a refusal that can change while held (too far away, still working) stays a plain `_fail` and repeats.
  On a co-op client the host's answer carries the stop (`Player.held_stopped`, from `main._on_net_result`).
  A new refusal of that kind uses `_fail_stop`; first draft on main (pull request 848).
  A held left click or E also stops when the aim moves on to another thing (second Stone Age playtest, 2026-12-24: the drill went on to "You can't dig grass" x43 once the aim slid off a lit fire, and pulling a yarrow went on to drilling the fire pit behind it): `HeldStop.moved` keeps the thing the hold first worked on (an entity by its id, any block or water as the ground), and a different one stops the hold until the key is pressed again.
  Ground to ground (digging along) and a workpiece's cells keep going, and looking at nothing for a moment changes nothing; first draft on main (pull request 855).
  Player code emits `acted(method, res, target)` for placing, throwing, eating, drinking and map strokes, and `NetSession.ACTIONS` carries them (eat and drink included) to other players.
  A new action needs its kind there and a motion in the data.
  First person also draws your own hands (`FpHands`, Block, question 175): the right fist and forearm round the held item, the left hand up a two-handed tool's shaft, in skin or worn mitts' fur, under the tool's pivot so they follow every motion (numbers in `data/motions.json` "fp_hands").
  Visual only: nothing reads game state.
  The forearms stay joined to the fists (Block, 2026-12-27, from the promo clips: "the hand doesn't look attached to the arm in fpov"): in a hand-made motion each elbow follows only part of the pivot's move (`FpHands.shoulder_follow`, "shoulder_follow" 0.5), as if on the shoulder, instead of swinging round the grip with the tool; first draft on main (pull request 989).
  In every motion, baked ones too, `FpHands.in_view` keeps each elbow in front of the eye and below its wrist ("view": front_m, drop_m), so a forearm runs on from its fist out of the bottom of the view and never points at the camera.
  An empty hand sits a little higher ("loose"), so its forearm shows.
  Each forearm's box starts "sink_m" back inside its fist, so no gap or end face shows at the wrist from any side (Block circled them on the first pictures, 2026-12-27).
  The fist is the forearm's end, turned with it, the way other blocky games draw a first-person arm (Block, 2026-12-27: "the hand and arm should connect more realistically", "use othe blocky art style games as reference"): hand and forearm stay one straight limb with a slight narrowing at the wrist (`FpHands._limb`, `_turn_fist`), so a swing moves the elbow, not the wrist, and the forearm runs on "past_m" beyond the elbow so it always leaves the view.
  Whatever is held shows in the hands (Block, 2026-12-27: the parts weren't visible while combining them): a part that isn't a tool (a haft, an axe head, cord, a part-built piece) is drawn from its voxel model in the fist (`HeldModels.in_hand`, `FpHands.item_model`), a long thin part standing up through the fist and a small one sitting on it ("item_m", "long_m", "face_deg"), and a part-built piece shows as the tool it becomes (`ItemDefs.look_id`).
  The off-hand draws its item the same way in a left fist with its forearm (`FpHands.build_off`, "off"), and while it holds something a two-handed tool's left hand isn't also drawn on the shaft.
  Holding R to join parts plays the "join" motion (kind "join"), and `ActionFeedback._pose_join` brings both hands up in front of the chest towards each other ("fp_join"), keeping them there between joins and easing back down after the last.
  Block's motion pack (v03, first draft): `tools/animation/bake_motion_pack.gd` bakes the GLB clips in `tools/animation/pack_v03/` onto these rigs into `data/motion_pack.json` (never edit it by hand: re-run `godot --headless --path . -s res://tools/animation/bake_motion_pack.gd`); its motions (chop, dig, knap, drill, throw, eat) replace motions.json's of the same name.
  Baked motions (`"baked": true`) hold quaternion keys from each joint's rest and slerp linearly (`ActionMotions.is_baked`); their first-person keys also carry `arm_r`/`arm_l` (where each forearm reaches) and `hand_l` (the left fist), read by `ActionMotions.fp_arms` and applied by `FpHands.aim` from `ActionFeedback._aim_arms`.
  The bake reads `RemotePlayers.HELD_POS`/`HELD_ROT`, `ActionFeedback.TOOL_ROOT`, `FpHands` and `HeldModels`' tilt: when those change, re-run the bake.
  Held axes face forward in first person (Kyle, 2026-12-22: the axe was held with its head off to the left until it was swung).
  The axe and mallet models hold their head out to the side (the copper axe's blade to the right, the others' to the left), and the baked chop turns the tool forward itself at its start and back at its end.
  `ActionMotions.turn_head` turns the first-person model about its shaft by `data/motions.json` "fp_head_turn" degrees, so the head faces forward at rest; racks, fires and other players keep the model as built.
  `ActionMotions.unturn` takes the pack's turn ("fp_turn", 90 degrees for chop) back out of the baked keys, fading it in with how far the pack has turned, so the chop still starts and ends at rest and mid-swing the axe sits exactly where the pack swings it.
  A new axe-like tool whose head isn't forward at rest gets an "fp_head_turn" entry.

- A blow lands when the tool does (Block, 2026-12-28: tool swings felt weightless; first draft on main, pull request 1152; `HitFeel`, `scripts/player/hit_feel.gd`, numbers in `data/motions.json` "impact_feel").
  A swing's sounds and chips wait for the motion's "impact" instead of firing at the click (`ActionFeedback.on_swing`; a co-op host's answer joins the swing in `answer`, another player's blow is timed to their body by `later`).
  A hand move on a piece, a fire or bow drill and a grindstone answer at once, since the piece changes as the hand passes or there is no blow.
  On solid contact, never a miss, the held tool stops for "stop_ms" and the view dips and rolls by "dip_deg" and "roll_deg" and springs back; the aim leaves the dip out (`Player.look_dir`).
  A soft swoosh sounds as the tool comes down.
  Hand-made motions marked "snap" (strike, till, stab) speed up into the blow; baked motions keep the motion pack's timing.
  The world still changes at the click: the authority has already answered, so a finished cell or tree goes then.
  A new motion that strikes sets "impact" at its contact and, unless "default" suits it, a row in "impact_feel"; one with no blow needs a row of zeros.

- Throwing by hand (Block, 2026-12-28: "spear throwing needs animation"; before it, the spear vanished from the hand on the click and was never seen to fly).
  Right click with a throwing stick or spear draws the arm back (`ThrowWindup`, `scripts/player/throw_windup.gd`), it waits there while the button is held, and it goes when the button is let go, so a quick click draws back and throws in one.
  `request_throw` is sent at the moment it leaves the hand, aimed where you look then; the throw's own rules are unchanged (`Hunting.throw`).
  Switching item, opening a menu, falling asleep or another action lowers the arm again, throwing nothing.
  Others see the arm go up and down through `request_throw_ready`, which changes nothing in the world; a walking player keeps their stride under the raised spear.
  The hand is empty as the arm follows through (`ActionFeedback.loose`, `RemotePlayers._let_fly`).
  The flight is drawn by `ThrownViews` from the throw's result ("thrown", "fly_end", "land", "landed"): a spear point first on a shallow arc, a throwing stick turning over, and the item on the ground is not drawn until it gets there (`EntityViews.set_in_flight`).
  A harpoon on a line keeps `HarpoonLineViews`' cast; bows and spear-throwers shoot on the click as before, and their arrows and darts are not yet drawn in the air.
  First person has its own keys for this motion (motions.json "fp_override"), since the motion pack's left the throw hard to read from the eye; third person is still the pack's.
  Numbers: motions.json "throw_windup" and "throw_flight".

- Player visual polish (Block, 2026-12-22; first draft on main, pull request 511, carried on from Codex's PR 500): `PlayerRig` uses a render-only 0.24 s smoothstep crossfade from the last displayed stance to the live target, including swim tilt and root lift; a large position correction resets its stride rather than playing a sprint.
  Walking and running add a small pelvis/torso counter-turn, head counter-turn, arm flex and lateral weight shift (`stances.gait` in `data/motions.json`).
  Action motions retain the base stance at their start and end without changing mid-clip authored keys, game timing or network state.
  The v03 eat clip's two abrupt third-person forearm turns are smoothed in the bake (question 473); the local held pivot is compensated to keep its authored world rotation.
  Action-to-action transitions blend from the last displayed pose for up to 0.12 s (at most one fifth of the new clip), on the render clock; the baked data, action duration and impact times stay unchanged.
  First-person arm endpoints ease to the selected grip at both ends, and the hands use the same pixel-textured skin and fur material as the body.
  Rebuilding a remote body for clothing or character appearance retains its motion phase, stance state, joint offsets, facing and emote, with the new body's own scale.
  All five other baked clips and the first-person eat clip are unchanged.

- The hands between swings, first person (asked for by Block, 2026-12-28; first draft on main, pull request 1152; `HandCarry`, `scripts/player/hand_carry.gd`, numbers in `data/motions.json` "fp_carry").
  They breathe at rest, bob in a figure of eight with each pair of steps on the ground, and the tool drops lower at a sprint.
  They lag 1 to 3 degrees behind a turn of the head, more for a heavier item, and a new item in the main hand comes up from below in 0.18 s.
  While a piece is held up and worked place by place they stay still, so the hand stays on the piece.
  Options → Accessibility → "Camera motion" turns down the walking bob and the lag, and the view's dip and roll on a blow ([comfort-options.md](comfort-options.md)).
  The camera itself does not bob, and other players don't see any of this.
- Hands working a piece, first person (asked for by Block, 2026-12-28; first draft on main, pull request 1182; `CraftStance`, `scripts/player/craft_stance.gd`, numbers in `data/motions.json` "fp_craft").
  While a piece is worked, the working hand comes in from the side, both hands come up to it and a free left hand steadies it.
  Each stroke flicks the way the work moved and makes the hand move's own gesture in place of the tool's swing: a cut tilts and draws back and drops shavings, a tie loops, a fit presses and twists, a mix smears.
  A hammer's strike keeps the tool's swing.
  The struck piece jolts a few millimetres.
  A piece held up (R) makes the same gestures without reaching down.
  Looks only: times, materials and results are unchanged.

- Held jobs run on and a finished craft is lifted (asked for by Block, 2026-12-28, spec approved by Block; first draft on main, pull request 1281; `MotionFlow`, `scripts/player/motion_flow.gd`).
  Grinding, turning a great wheel and hauling a harpoon line have their own motions (`grind`, `turn`, `haul`), for you and for other players.
  In first person a motion named in `data/motions.json` "loops" goes round that stretch while its button is held and strokes keep coming, instead of starting from rest each stroke (grind, turn, haul, spin, the two drills, eating), then plays on to its end.
  When a craft's result says what was made, the hands lift that thing once the last stroke is done, then take up what you held again; any new action cuts it short.

- Friends are seen working (asked for by Block, 2026-12-28, spec approved by Block; first draft on main, pull request 1297; `WorkPose`, `scripts/gameplay/work_pose.gd`, numbers in `data/motions.json` "work_poses").
  The authority puts the kind of work and the height of the piece's top on a swing, strike or weave's result (`work_pose`, `work_y`), and other players take its stance and motion (`scrape`, `hammer`, `pound`, `rub`).
  Their body always goes down to the height of the piece (asked for by Block, 2026-12-29; `WorkFit`, `scripts/player/work_fit.gd`): right down for work on the ground, part way for an anvil or a block, standing with the arms raised for work higher than that, feet kept on the ground.
  A looping motion goes round on their screens too while the strokes keep coming.
  Their head and back lean toward where they look, up to 25° (`LookPitch`, `scripts/net/look_pitch.gd`; "look_lean"): the camera pitch goes with the position, is never saved, and is not shown while asleep, swimming or climbing.
  First person is unchanged.
