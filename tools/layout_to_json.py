"""Convert spark/scene/SCENE_LAYOUT.lua (text tables) into JSON for the Unity map builder.

Usage: python tools/layout_to_json.py spark/scene/SCENE_LAYOUT.lua unity/Assets/DNWM/Data/scene_layout.json
"""
import json
import re
import sys

VEC = r"\(\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(-?[\d.]+)\)"
ROW = re.compile(r"^\s*(.+?) \| " + VEC + r" \| " + VEC + r" \| " + VEC + r" \| (" + VEC + r"|-)(.*)$")
SECTION = re.compile(r"^(ROOTS|STRUCTURES|ROADS|INTERACTION POINTS|SPAWNS(?: AND EXITS)?) \(\d+\)")


def vec(m, i):
    return [float(m.group(i)), float(m.group(i + 1)), float(m.group(i + 2))]


def parse(path):
    scenes = []
    scene = None
    section = None
    group = None
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            if line.startswith("SCENE: "):
                name = line[7:].split(" (")[0].strip()
                scene = {"name": name, "title": line[7:].strip(), "roots": [], "structures": [], "roads": [],
                         "points": [], "spawns": []}
                scenes.append(scene)
                section = None
                continue
            sm = SECTION.match(line)
            if sm and scene is not None:
                key = sm.group(1)
                section = {"ROOTS": "roots", "STRUCTURES": "structures", "ROADS": "roads",
                           "INTERACTION POINTS": "points"}.get(key, "spawns")
                group = None
                continue
            if section is None:
                continue
            gm = re.match(r"^  \[(.+)\]\s*$", line)
            if gm:
                group = gm.group(1)
                continue
            m = ROW.match(line)
            if not m:
                continue
            row = {"name": m.group(1).strip(), "pos": vec(m, 2), "rot": vec(m, 5), "scale": vec(m, 8)}
            if m.group(11) != "-":
                row["size"] = vec(m, 12)
            rest = m.group(15).strip()
            if section == "points":
                parts = [p.strip() for p in rest.lstrip("|").split("|")]
                if len(parts) >= 3:
                    row["kind"], row["locationId"] = parts[0], parts[1]
                    try:
                        row["radius"] = float(parts[2])
                    except ValueError:
                        pass
            cm = re.search(r"\[children (\d+)\]", rest)
            if cm:
                row["children"] = int(cm.group(1))
            if section == "structures" and group:
                row["group"] = group
            scene[section].append(row)
    return scenes


if __name__ == "__main__":
    data = {"source": "spark/scene/SCENE_LAYOUT.lua", "scenes": parse(sys.argv[1])}
    with open(sys.argv[2], "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1)
    for s in data["scenes"]:
        print(s["name"], {k: len(s[k]) for k in ("roots", "structures", "roads", "points", "spawns")})
