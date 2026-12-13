"""Extract the Tacoma play area from a Washington OSM extract into compact JSON in local metres.

Local frame: UTM 10N metres minus the origin (Lincoln District, S 38th St & S Yakima Ave),
x = east, z = north. Output: roads, rails, waterways (lines); buildings, areas (polygons); pois, trees (points).
Usage: python osm_extract.py <washington.osm.pbf> <out.json>
"""
import json
import sys

import osmium
from pyproj import Transformer

ORIGIN = (541579.0, 5230059.0)
BBOX = (537500 - ORIGIN[0], 5225500 - ORIGIN[1], 547740 - ORIGIN[0], 5235740 - ORIGIN[1])
LL = (-122.5051, 47.1819, -122.3688, 47.2734)
T = Transformer.from_crs(4326, 32610, always_xy=True)


def xy(lon, lat):
    x, y = T.transform(lon, lat)
    return round(x - ORIGIN[0], 2), round(y - ORIGIN[1], 2)


def inside(lon, lat):
    return LL[0] <= lon <= LL[2] and LL[1] <= lat <= LL[3]


KEEP_AREA = ("landuse", "natural", "leisure", "amenity", "parking", "water", "man_made", "aeroway")


class H(osmium.SimpleHandler):
    def __init__(self):
        super().__init__()
        self.out = {"origin_utm10n": ORIGIN, "bbox": BBOX, "roads": [], "rails": [], "waterways": [],
                    "buildings": [], "areas": [], "pois": [], "trees": []}

    def node(self, n):
        if not n.location.valid() or not inside(n.location.lon, n.location.lat):
            return
        t = n.tags
        if t.get("natural") == "tree":
            self.out["trees"].append(xy(n.location.lon, n.location.lat))
        elif "shop" in t or "amenity" in t:
            self.out["pois"].append({"p": xy(n.location.lon, n.location.lat), "shop": t.get("shop"),
                                     "amenity": t.get("amenity"), "name": t.get("name")})

    def way(self, w):
        t = w.tags
        kind = "roads" if "highway" in t else "rails" if "railway" in t else "waterways" if "waterway" in t else None
        if not kind:
            return
        try:
            pts = [(nd.lon, nd.lat) for nd in w.nodes]
        except osmium.InvalidLocationError:
            return
        if not any(inside(*p) for p in pts):
            return
        rec = {"pts": [xy(*p) for p in pts], "name": t.get("name")}
        if kind == "roads":
            rec.update(hw=t.get("highway"), lanes=t.get("lanes"), oneway=t.get("oneway"), bridge=t.get("bridge"),
                       tunnel=t.get("tunnel"), layer=t.get("layer"), surface=t.get("surface"), width=t.get("width"),
                       sidewalk=t.get("sidewalk"), ref=t.get("ref"))
        elif kind == "rails":
            rec.update(rail=t.get("railway"), bridge=t.get("bridge"), tunnel=t.get("tunnel"))
        else:
            rec.update(ww=t.get("waterway"), tunnel=t.get("tunnel"))
        self.out[kind].append(rec)

    def area(self, a):
        t = a.tags
        is_b = "building" in t
        if not is_b and not any(k in t for k in KEEP_AREA):
            return
        try:
            rings = []
            for outer in a.outer_rings():
                ring = [(n.lon, n.lat) for n in outer]
                if not any(inside(*p) for p in ring):
                    continue
                holes = [[xy(n.lon, n.lat) for n in inner] for inner in a.inner_rings(outer)]
                rings.append({"outer": [xy(*p) for p in ring], "holes": holes})
        except osmium.InvalidLocationError:
            return
        if not rings:
            return
        if is_b:
            self.out["buildings"].append({"rings": rings, "b": t.get("building"), "levels": t.get("building:levels"),
                                          "h": t.get("height"), "name": t.get("name"), "shop": t.get("shop"),
                                          "amenity": t.get("amenity"), "roof": t.get("roof:shape"),
                                          "addr": t.get("addr:street")})
        else:
            tags = {k: t.get(k) for k in KEEP_AREA + ("name", "surface", "sport") if t.get(k)}
            self.out["areas"].append({"rings": rings, "tags": tags})


if __name__ == "__main__":
    h = H()
    h.apply_file(sys.argv[1], locations=True, idx="flex_mem")
    with open(sys.argv[2], "w", encoding="utf-8") as f:
        json.dump(h.out, f, separators=(",", ":"))
    print({k: len(v) for k, v in h.out.items() if isinstance(v, list)})
