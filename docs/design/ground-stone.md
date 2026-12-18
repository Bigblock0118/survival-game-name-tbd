# Ground stone axes and adzes (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Ground stone axes and adzes (M5 leftovers, first draft): sandstone slabs lie on the ford gravel bars (`GroundStone.place_slabs`, last in world generation); a slab right-clicked down is the `sandstone_slab` shape, and a workpiece laid on it lies on the "sandstone" surface (`GroundStone.slab_spot`), the only surface of `grind_axe_head` and `grind_adze_head`.
  A laid piece only auto-picks recipes its surface allows.
  Ground heads haft into the ground stone axe and the stone adze (form `adze`); hewing is the `hew` tool action (axes and the adze; the skill kind stays "chop", Hewing).
