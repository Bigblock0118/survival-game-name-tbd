# Mud and topsoil over subsoil (pull request 988)

Built on branch `claude/project-thread-uiwbl5` for Block (item 5 of the six terrain additions approved 2026-12-27), while Kyle is away.

- New blocks `subsoil`, `loose_subsoil`, `mud`, `loose_mud`, `mud_half`, `mud_bed_half`, items `subsoil` and `mud`, nine textures and icons (`tools/ground/mud_subsoil_textures.py`).
- The generator lays the lowest block of soil three or more deep as subsoil (not a floodplain's silt), mud on pond and lake floors, low shores and estuary flats.
- Mud is soft ground like the bog; bare subsoil can be tilled and starts a poorer plot.
- Five recipes (cob, daub and mud bricks from subsoil or mud), a guide page "Soil layers and mud".
- Save version and the generation golden are taken only just before the pull request is marked ready; this report says why when it happens.
