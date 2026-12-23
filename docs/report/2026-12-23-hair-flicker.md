# Hair and brow flicker on the player head (2026-12-23)

Block saw a flickering strip on the player's forehead under the fringe (z-fighting).

- Cause: the hair's cap had its front face exactly in the plane of the head's face, so between the fringe and the crown the skin and the hair fought for the same pixels.
  The uneven fringe locks shared their front plane with the main fringe, the fringe's sides with the cap's sides, and with a fur hat on, the fringe's front and the back hair's back shared the hat's planes.
  A 2 mm gap between the back hair and the cap also let a line of skin show from behind.
- Fix (`PlayerModel._body`, numbers only): the cap's front stands 5 mm off the face, the fringe 3 mm before the cap and 2 mm behind the hat's front, the uneven locks 3 mm before the fringe; the fringe and back hair are 4 mm narrower than the cap, and the back hair reaches up into the cap and sits 2 mm inside the hat's back.
- Check: `smoke_player_look` now looks at every pair of faces under the neck (male, female, and male in the fur hat) and fails when two face the same way in one plane and overlap.
  On main before the fix it failed all three heads.
