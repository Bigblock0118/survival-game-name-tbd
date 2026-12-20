# Questions 890 to 899

Raised by the grass and plant fade (asked for by Block, 2026-12-19: "another fix we need to add is the grass and plant pop in currently instead of a smooth transition").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

890. **How far tall grass reaches:** built so clumps start to thin 34 m from the camera and none are left past 46 m (it used to end in a blocky outline anywhere from 36 to about 70 m away, depending on the direction and where you stood in your chunk, so some grass used to show further off than it does now).
     Options: (a) **keep 34 to 46 m** (recommended until the frame rate is checked: about the same number of clumps drawn as before, and a clump is 1,800 to 5,000 triangles); (b) push it out to about 50 to 64 m, which hides the edge better on open ground but draws roughly twice the clumps; (c) make it a Graphics option (grass distance) with these as Medium and High.
     **Answered by Block (2026-12-20): (a), keep 34 to 46 m.**
     Later the same day Block asked "Can we render distant grass more without hurting fps": built as distant tufts out to 92 m at no more draw calls or main-thread time than the 46 m took (see `docs/design/tall-grass.md`), so this answer stands for the laid-out tufts' cost and the reach itself is question 1274.
891. **Trees and ground at the view distance:** plant sprites and ground items now thin out over the last 24 m before the view distance, but trees still end with their 64 m tile and the ground with its 16 m chunk.
     Options: (a) **leave them** until someone sees them pop in play (recommended: the fog covers most of it at the default view distance); (b) fade the trees' far views the same way; (c) fade trees and the ground's chunks, which needs the ground's shader changed.
     **Answered by Block (2026-12-20): (a), leave trees and ground as they are until someone sees them pop in play.**
892. **How a faded plant looks part way:** built as an ordered dither (the trees' hand-over), which shows a fine dot pattern for the few metres a plant is part way in.
     Options: (a) **keep the dither** (recommended: no sorting cost, and it works with shadows and anti-aliasing as they are); (b) true see-through fading, which is smoother up close but costs more to draw and can sort wrongly where plants overlap.
     **Answered by Block (2026-12-20): (a), keep the dither.**
