# World generation, phase 3: caves (asked for by Block, 2026-12-18)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

## Plan

- **Placed by Block (2026-12-17, question 34):** caves come with M8 mining and cave-ins, using the lighting built in M5; true mountains need a taller world and are not part of this step.
  The taller world (320 blocks) and mountain ranges are their own part of the plan since 2026-12-23: `world-height-and-mountains.md`.
- **Started by Block (2026-12-18):** "Start on caves", after mining and crushing (PR 233, now on main).
- **Which caves (decided by Block, 2026-12-18, question 660):** karst plus small fissure caves: solution caves in the limestone, plus narrow cracks and shallow rock shelters in sandstone and granite.
- **Fissures and shelters in other rock (decided by Block, 2026-12-18, question 665):** they prefer sandstone and granite, and otherwise form in any natural rock.
- **Cave air (decided by Block, 2026-12-18, question 664):** steady like a cellar: near the deep ground's temperature at the latitude, out of the wind, and food stored deep inside keeps as in a cellar.
- **Darkness (decided by Block, 2026-12-18, question 661):** dark past the entrance; deeper in, only a torch, lamp or fire lights the rock.
- **How common (decided by Block, 2026-12-18, question 662):** a few karst systems (2 to 4) per 512 m region where there is limestone.
- **Contents (decided by Block, 2026-12-18, question 663):** formations plus finds: bones, ochre, chert, and bat roosts once bats exist.
- **Digging in natural caves (decided by Block, 2026-12-18, question 667):** the same cave-in rule as mines (question 600): widening a natural chamber past the rock's span brings warning dust, then a fall.
- **Cave camps (asked for by Kyle, 2026-12-23):** "little camps in the caves, with cave paintings", and "make them rare".
  Block answered where they go (question 2520), how rare (2521), which paintings (2522) and painting scenes yourself (2523) (`docs/questions/q2520-cave-camps.md`).
- **Cave water (decided by Block, 2026-12-18, question 666):** pools plus cave springs: still pools in low spots of cave floors, and a small stream out of some cave mouths that joins the drainage basins (built).

## Status

- **First draft on main (PR 243, merged 2026-12-18); pools and springs on `claude/project-thread-jg8w1u` in a follow-up PR:**
  - Karst systems: 2 to 4 per region, each from a mouth on a limestone hillside, winding into the hill along the beds with side passages and chambers.
  - Fissures along each region's fault line, open to the sky, and rock shelters cut into steep hillsides.
  - Stalagmites, stalactites and clay patches; bones, red ochre seams and chert stones on cave floors.
  - Darkness that fades from the openings, cave air near the deep ground's temperature, out of wind and rain.
  - Still pools on some cave floors and springs running from some cave mouths down to the drainage basins' water (question 666; follow-up PR, save version 37).
  - Save version 36.
- **Cave sounds (asked for by Block, 2026-12-18; branch `claude/project-thread-lkugvp`, first draft):** underground the sky's sounds fade, a low still-air loop plays, water drips steadily from a few spots in the roof (into a cave pool when one is near, quicker after rain), and a reverb on the Effects and Ambient buses makes the cave ring, longer in a big chamber.
  Player-dug mines sound like caves too (decided by Block, 2026-12-18, question 710), and the echo stays subtle (decided by Block, 2026-12-18, question 711).
- **Cave camps (Kyle, 2026-12-23): first draft on main (pull request 534):** rare camps under rock shelters cut for them and in deep karst chambers, with a cold hearth holding charcoal, a leaf bed, a few things left and two or three paintings on the rock that copy into the journal (`docs/design/cave-camps.md`).
  First draft of painting copied scenes on `codex/copied-paintings` for review (Q2523).
  The extra scenes in Q2522 and Block's picture review are still ahead.
- **Not yet:** bat roosts (question 663, waits for bats), co-op checks of cave darkness on clients, and remeshing nearby chunks when a dug pit lets daylight in (only the dug chunk is remeshed).
- **Next step for whoever picks it up:** bat roosts once bats exist (with their squeaks for the cave sounds).
