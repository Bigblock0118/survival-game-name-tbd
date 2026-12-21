# Questions 1370 to 1379: decayed old camps

Raised while building the decayed old camps (asked for by Block, 2026-12-21, as the answer to question 1211; branch `claude/project-thread-rirafi`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1370. **How many camps are in each state?** First draft, per camp but the first (weights in `data/discovery.json` "camps" "decay"): whole 15%, weathered 25%, sagging 25%, fallen 20%, ruin 15%.
      Options: (a) **keep these** (recommended: whole ones are rare, as you asked, and most are fallen in somewhere); (b) more ruins and fewer whole ones; (c) fewer ruins, so a lean-to worth repairing is easier to find.
     **Answered by Block (2026-12-21): (a) keep these shares: whole 15%, weathered 25%, sagging 25%, fallen 20%, ruin 15%.**
1371. **Should fallen timbers be weathered too?** The posts, panels, beam and thatch lying about a fallen-in lean-to are as good as a new one's (same quality, same durability) and the same as the pieces still standing.
      Options: (a) **keep it** (recommended: no new rules; questions 1210 and 1212 may still decide on weathered pieces for every camp); (b) the fallen ones are a little worse (for example 0.8 times quality); (c) rotted: thatch spoils and timber starts part-rotted.
     **Answered by Block (2026-12-21): (a) keep as new: fallen timbers have the same quality and durability as standing ones.**
1372. **Does a weathered lean-to count as a camp?** The bed's head lies under the middle thatch, so once that has gone a lean-to is not a camp (`HomeCamp`, "a roof over the bed") until a player thatches it again or builds a roof over the bed.
      Options: (a) **keep it** (recommended: it gives the player something to mend); (b) a beam over the bed also counts as a roof; (c) any decayed lean-to counts as long as its bed stands.
     **Answered by Block (2026-12-21): (a) keep: a weathered lean-to is not a camp until it has a roof over the bed again.**
1373. **Is the leaf bed spared?** A leaf bed lies in every state but a ruin (where it rotted away and its leaf litter lies on the ground).
      Options: (a) **keep it** (recommended); (b) the bed rots first, so older camps have none; (c) the bed rots by state, thinner for the older ones.
     **Answered by Block (2026-12-21): (a) keep: the leaf bed lies in every state except a ruin.**
1374. **Do loot amounts keep varying?** The camps' current items are the baseline (Block, 2026-12-21): the first camp has exactly that, every other camp rolls each stack (`loot_vary`): 25% bigger by 1 to 2, 20% smaller (more the more fallen in), tools lost 15%, and 30% of camps have 1 or 2 extras by the fire (firewood, cordage, bark, flakes or withies).
      Options: (a) **keep these chances** (recommended for now); (b) fewer extras and no lost tools, so a camp always has its fire drill; (c) more generous, with a camp's loot growing with its age.
     **Answered by Block (2026-12-21): (a) keep these chances for loot variation in old camps.**
1375. **Should old camps tell you what they were?** A fallen-in lean-to has no thought or journal line of its own yet; the existing camp journal entry and field guide page cover all of them.
      Options: (a) **leave it** (recommended: the pile of timbers speaks for itself); (b) an inspect thought for a fallen lean-to ("Someone built here once, and the winter was long").
     **Answered by Block (2026-12-21): (a) leave it: the pile of timbers speaks for itself.**
