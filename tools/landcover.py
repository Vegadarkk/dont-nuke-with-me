"""Rasterize OpenStreetMap land cover for the Tacoma terrain splat maps.

Input : C:/AI/datasets/osm/tacoma_local.json (tools/osm_extract.py, local metres, x east, z north)
Output: C:/AI/datasets/osm/tacoma_landcover_2p5m.u8 (4096 x 4096 bytes, row 0 = south, 2.5 m per pixel,
        same extent as the DEM: south-west corner at (-4079, -4559), 10240 m wide)
        plus a colour preview PNG next to it.
Classes: 0 lawn, 1 meadow/scrub, 2 forest floor, 3 bare soil, 4 sand, 5 asphalt, 6 gravel/industrial,
         7 rock (never written here: the Unity builder adds it from slope), 8 building footprint, 255 = water.
"""
import json
import sys

from PIL import Image, ImageDraw

SRC = "C:/AI/datasets/osm/tacoma_local.json"
OUT = "C:/AI/datasets/osm/tacoma_landcover_2p5m.u8"
N, CELL = 4096, 2.5
X0, Z0 = -4079.0, -4559.0

LAWN, MEADOW, FOREST, SOIL, SAND, ASPHALT, GRAVEL, ROCK, BUILDING, WATER = 0, 1, 2, 3, 4, 5, 6, 7, 8, 255

ROAD_WIDTH = {
    "motorway": 15, "trunk": 13, "primary": 12, "secondary": 10, "tertiary": 9, "residential": 8,
    "unclassified": 7, "living_street": 6, "motorway_link": 7, "trunk_link": 7, "primary_link": 7,
    "secondary_link": 7, "tertiary_link": 6, "service": 4.5, "pedestrian": 5,
}


def px(p):
    return ((p[0] - X0) / CELL, (p[1] - Z0) / CELL)


def area_class(t):
    lu, nat, lei, am = t.get("landuse"), t.get("natural"), t.get("leisure"), t.get("amenity")
    if nat == "water" or lu in ("basin", "reservoir"):
        return WATER
    if nat == "wood" or lu == "forest":
        return FOREST
    if nat in ("scrub", "heath", "grassland", "wetland") or lu in ("meadow", "greenfield", "farmland"):
        return MEADOW
    if nat in ("sand", "beach"):
        return SAND
    if lu in ("construction", "landfill", "quarry"):
        return SOIL
    if lu in ("industrial", "railway", "harbour", "brownfield", "military") or t.get("man_made") == "breakwater":
        return GRAVEL
    if am in ("parking",) or lu == "garages":
        return ASPHALT
    if lu in ("grass", "cemetery", "recreation_ground", "allotments") or lei in ("park", "garden", "pitch", "playground"):
        return LAWN
    return None


# drawing order: later wins
ORDER = [MEADOW, FOREST, LAWN, GRAVEL, SOIL, SAND, ASPHALT, WATER]


def main():
    d = json.load(open(SRC, encoding="utf-8"))
    img = Image.new("L", (N, N), LAWN)
    dr = ImageDraw.Draw(img)
    byclass = {c: [] for c in ORDER}
    for a in d["areas"]:
        c = area_class(a.get("tags") or {})
        if c is not None:
            byclass[c].append(a)
    for c in ORDER:
        for a in byclass[c]:
            for ring in a["rings"]:
                outer = [px(p) for p in ring["outer"]]
                if len(outer) >= 3:
                    dr.polygon(outer, fill=c)
                for hole in ring.get("inner", []) or []:
                    if len(hole) >= 3:
                        dr.polygon([px(p) for p in hole], fill=LAWN)
    for b in d["buildings"]:
        for ring in b["rings"]:
            if len(ring["outer"]) >= 3:
                dr.polygon([px(p) for p in ring["outer"]], fill=BUILDING)
    for r in d["rails"]:
        if r.get("bridge") or r.get("tunnel"):
            continue
        dr.line([px(p) for p in r["pts"]], fill=GRAVEL, width=max(1, round(5 / CELL)))
    for r in sorted(d["roads"], key=lambda r: ROAD_WIDTH.get(r["hw"], 0)):
        w = ROAD_WIDTH.get(r["hw"])
        if w is None or r["bridge"] or r["tunnel"]:
            continue
        pts = [px(p) for p in r["pts"]]
        wpx = max(1, round(w / CELL))
        dr.line(pts, fill=ASPHALT, width=wpx, joint="curve")
        for p in (pts[0], pts[-1]):
            rr = wpx / 2
            dr.ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=ASPHALT)
    for r in d["roads"]:
        if r["hw"] in ("path", "track", "footway") and not r["bridge"] and not r["tunnel"] and r.get("surface") in ("dirt", "ground", "unpaved", "gravel", "earth", None) and r["hw"] != "footway":
            dr.line([px(p) for p in r["pts"]], fill=SOIL, width=1)
    img.tobytes()
    with open(OUT, "wb") as f:
        f.write(img.tobytes())
    pal = {LAWN: (96, 150, 70), MEADOW: (150, 160, 90), FOREST: (40, 80, 40), SOIL: (130, 100, 70), SAND: (220, 200, 150),
           ASPHALT: (60, 60, 64), GRAVEL: (150, 145, 135), BUILDING: (200, 90, 60), WATER: (40, 80, 140)}
    prev = Image.new("RGB", (N, N))
    prev.putdata([pal.get(v, (255, 0, 255)) for v in img.get_flattened_data()])
    prev.transpose(Image.FLIP_TOP_BOTTOM).resize((2048, 2048)).save(OUT.replace(".u8", "_preview.png"))
    print("written", OUT)


if __name__ == "__main__":
    sys.exit(main())
