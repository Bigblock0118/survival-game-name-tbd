# Oxbow plants (pull request 967, carried as pull request 1328)

Block's answer 3435 extends pond reed and rush placement to still floodplain water. Sphagnum stays beside listed ponds. The generator places different plants beyond the starting map for the same seed, so save version 106 follows 105. The starting region fingerprint changes only on its version line. The smoke_oxbow_plants step checks both species beside still water in a separate floodplain region.

Still-water searches stay inside the bank’s 512 m region. The test compares plant positions with the eastern neighbour built first and last.
