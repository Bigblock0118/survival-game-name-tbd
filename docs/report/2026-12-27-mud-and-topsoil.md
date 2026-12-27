# Mud and topsoil over subsoil (pull request 988)

Built on branch `claude/project-thread-uiwbl5` for Block (item 5 of the six terrain additions approved 2026-12-27), while Kyle is away.

- New blocks `subsoil`, `loose_subsoil`, `mud`, `loose_mud`, `mud_half`, `mud_bed_half`, items `subsoil` and `mud`, nine textures and icons (`tools/ground/mud_subsoil_textures.py`).
- The generator lays the lowest block of soil three or more deep as subsoil (not a floodplain's silt), mud on pond and lake floors, low shores and estuary flats.
- Mud is soft ground like the bog; bare subsoil can be tilled and starts a poorer plot.
- Five recipes (cob, daub and mud bricks from subsoil or mud), a guide page "Soil layers and mud".
- Mud always takes a footprint, loose subsoil tamps into packed earth, and the bogbean and fen checks accept mud at the fen lake's edge (the pond edge there is now mud).
- The save version went from 95 to 96 and the generation golden was written again, because the seed now lays subsoil, mud and pond-edge mud, which changes the start area's blocks and the plants round ponds.
