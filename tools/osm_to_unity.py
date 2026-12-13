"""Flatten tools/osm_extract.py output into a line-based file that Unity's C# reads without a JSON library.

Input : C:/AI/datasets/osm/tacoma_local.json
Output: C:/AI/datasets/osm/tacoma_city.txt, one feature per line, '|' separated, coordinates "x,z;x,z;..." in metres:
  B|building|levels|landuse|name|shop|amenity|outer ring
  R|highway|bridge|tunnel|layer|lanes|width|oneway|name|points
  L|railway|bridge|tunnel|layer|points
  P|shop|amenity|name|x,z
Landuse for a building is the landuse polygon containing its first vertex (residential, commercial, industrial...).
"""
import json

SRC = "C:/AI/datasets/osm/tacoma_local.json"
OUT = "C:/AI/datasets/osm/tacoma_city.txt"


def pts(p):
    return ";".join(f"{x:.2f},{z:.2f}" for x, z in p)


def clean(s):
    return (s or "").replace("|", "/").replace("\n", " ")


def inside(pt, poly):
    x, z = pt
    c = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > z) != (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi + 1e-12) + xi:
            c = not c
        j = i
    return c


def main():
    d = json.load(open(SRC, encoding="utf-8"))
    # landuse polygons in a coarse grid for lookup
    cell = 250.0
    grid = {}
    for a in d["areas"]:
        lu = (a.get("tags") or {}).get("landuse")
        if not lu:
            continue
        for ring in a["rings"]:
            o = ring["outer"]
            xs = [p[0] for p in o]
            zs = [p[1] for p in o]
            for gx in range(int(min(xs) // cell), int(max(xs) // cell) + 1):
                for gz in range(int(min(zs) // cell), int(max(zs) // cell) + 1):
                    grid.setdefault((gx, gz), []).append((lu, o))

    def landuse(p):
        for lu, o in grid.get((int(p[0] // cell), int(p[1] // cell)), []):
            if inside(p, o):
                return lu
        return ""

    with open(OUT, "w", encoding="utf-8") as f:
        for b in d["buildings"]:
            o = b["rings"][0]["outer"]
            if len(o) < 3:
                continue
            f.write("|".join(["B", clean(b.get("b")), clean(str(b.get("levels") or "")), landuse(o[0]), clean(b.get("name")),
                              clean(b.get("shop")), clean(b.get("amenity")), pts(o)]) + "\n")
        for r in d["roads"]:
            f.write("|".join(["R", r["hw"] or "", "1" if r["bridge"] else "", "1" if r["tunnel"] else "", r["layer"] or "",
                              r["lanes"] or "", r["width"] or "", r["oneway"] or "", clean(r["name"]), pts(r["pts"])]) + "\n")
        for r in d["rails"]:
            f.write("|".join(["L", clean(r.get("rail") or "rail"), "1" if r.get("bridge") else "",
                              "1" if r.get("tunnel") else "", str(r.get("layer") or ""), pts(r["pts"])]) + "\n")
        for p in d["pois"]:
            f.write("|".join(["P", clean(p.get("shop")), clean(p.get("amenity")), clean(p.get("name")), pts([p["p"]])]) + "\n")
    print("written", OUT)


if __name__ == "__main__":
    main()
