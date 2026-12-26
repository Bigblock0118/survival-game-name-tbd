"""Merge the boat ground models written by boat_cells.gd into
assets/models/voxelized.json, keeping the file's one-line, sorted form.
python3 tools/items/boat_cells.py /tmp/boat_cells.json"""
import json
import sys

CELLS = "assets/models/voxelized.json"
new = json.load(open(sys.argv[1] if len(sys.argv) > 1 else "/tmp/boat_cells.json"))
d = json.load(open(CELLS))
for k, v in new.items():
    v["o"] = [round(x, 3) for x in v["o"]]
    v["c"] = [[int(n) for n in c] for c in v["c"]]
    d[k] = v
about = d.pop("_about")
out = {"_about": about}
for k in sorted(d):
    out[k] = d[k]
open(CELLS, "w").write(json.dumps(out, separators=(",", ":")))
print("merged", ", ".join(sorted(new)))
