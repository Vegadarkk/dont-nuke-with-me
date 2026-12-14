"""Extract street furniture lines and points for the Tacoma play area (same local frame as osm_extract.py).

Lines : barrier=fence|hedge|wall|retaining_wall|guard_rail (with fence_type, material), power=line|minor_line.
Areas : amenity=parking (closed ways, surface parking only) as A|parking|parking=*|ring.
Points: power=pole|tower, emergency=fire_hydrant, amenity=waste_basket|bench|post_box, highway=street_lamp|stop.
Usage: python osm_barriers.py <washington.osm.pbf> <out.txt>
Output lines: L|kind|subtype|x,z;x,z;...   P|kind|subtype|x,z
"""
import sys

import osmium

from osm_extract import inside, xy

LINE = {"fence", "hedge", "wall", "retaining_wall", "guard_rail"}


class H(osmium.SimpleHandler):
    def __init__(self, f):
        super().__init__()
        self.f = f
        self.n = {"L": 0, "P": 0}

    def node(self, n):
        if not n.location.valid() or not inside(n.location.lon, n.location.lat):
            return
        t = n.tags
        kind = None
        if t.get("power") in ("pole", "tower"):
            kind, sub = "power_" + t.get("power"), ""
        elif t.get("emergency") == "fire_hydrant":
            kind, sub = "hydrant", t.get("fire_hydrant:type", "")
        elif t.get("amenity") in ("waste_basket", "bench", "post_box", "recycling"):
            kind, sub = t.get("amenity"), ""
        elif t.get("highway") in ("street_lamp", "stop", "traffic_signals", "bus_stop"):
            kind, sub = t.get("highway"), ""
        if kind:
            x, z = xy(n.location.lon, n.location.lat)
            self.f.write(f"P|{kind}|{sub}|{x},{z}\n")
            self.n["P"] += 1

    def way(self, w):
        t = w.tags
        b, p = t.get("barrier"), t.get("power")
        if t.get("amenity") == "parking" and w.is_closed() and t.get("parking", "surface") in ("surface", "lane"):
            try:
                pts = [(nd.lon, nd.lat) for nd in w.nodes]
            except osmium.InvalidLocationError:
                return
            if any(inside(*q) for q in pts):
                self.f.write(f"A|parking|{t.get('parking', '')}|" + ";".join("%s,%s" % xy(*q) for q in pts) + "\n")
                self.n["A"] = self.n.get("A", 0) + 1
            return
        if b in LINE:
            kind, sub = b, t.get("fence_type") or t.get("material") or ""
        elif p in ("line", "minor_line"):
            kind, sub = "power_" + p, ""
        else:
            return
        try:
            pts = [(nd.lon, nd.lat) for nd in w.nodes]
        except osmium.InvalidLocationError:
            return
        if not any(inside(*q) for q in pts):
            return
        self.f.write(f"L|{kind}|{sub.replace('|', ' ')}|" + ";".join("%s,%s" % xy(*q) for q in pts) + "\n")
        self.n["L"] += 1


if __name__ == "__main__":
    with open(sys.argv[2], "w", encoding="utf-8") as f:
        h = H(f)
        h.apply_file(sys.argv[1], locations=True)
    print(h.n)
