"""Surface parking lot outlines for the Unity paved-lot meshes.

Input : C:/AI/datasets/osm/tacoma_street.txt (A|parking rings from osm_barriers.py)
        C:/AI/datasets/osm/tacoma_local.json (areas, including multipolygon lots)
Output: C:/AI/datasets/osm/tacoma_paved.txt, one ring per line as "x,z;x,z;..." in local metres.
"""
import json

STREET = "C:/AI/datasets/osm/tacoma_street.txt"
LOCAL = "C:/AI/datasets/osm/tacoma_local.json"
OUT = "C:/AI/datasets/osm/tacoma_paved.txt"


def centroid(r):
    return (sum(p[0] for p in r) / len(r), sum(p[1] for p in r) / len(r))


def main():
    rings = []
    with open(STREET, encoding="utf-8") as f:
        for line in f:
            if line.startswith("A|"):
                rings.append([tuple(map(float, q.split(","))) for q in line.strip().split("|")[3].split(";")])
    cents = [centroid(r) for r in rings]
    added = 0
    data = json.load(open(LOCAL, encoding="utf-8"))
    for area in data["areas"]:
        t = area.get("tags") or {}
        if not (t.get("amenity") == "parking" or t.get("landuse") == "garages"):
            continue
        if t.get("parking") in ("underground",):
            continue
        for ring in area["rings"]:
            outer = [tuple(p[:2]) for p in ring["outer"]]
            if len(outer) < 3:
                continue
            c = centroid(outer)
            if any((c[0] - a[0]) ** 2 + (c[1] - a[1]) ** 2 < 4 for a in cents):
                continue  # same lot as an A| ring
            rings.append(outer)
            cents.append(c)
            added += 1
    with open(OUT, "w", encoding="utf-8") as f:
        for r in rings:
            f.write(";".join("%.2f,%.2f" % p for p in r) + "\n")
    print(len(rings), "lots,", added, "from multipolygons")


if __name__ == "__main__":
    main()
