"""Copy ambientCG (CC0) texture sets into the Unity project in the same layout as the Poly Haven sets.

Each set lands in unity/Assets/DNWM/PolyHaven/Textures/acg_<name>/ as
  acg_<name>_diff.jpg   colour
  acg_<name>_nor_gl.jpg OpenGL normal map
  acg_<name>_ao.png     ambient occlusion (when the set has one)
  acg_<name>_ms.png     URP metallic/smoothness: R = metalness (0 unless the set has one), A = 1 - roughness
so Mats.PBR("acg_<name>", ...) loads them like any other set.

Usage: python tools/import_ambientcg.py Grass001 Road012A ...   (zips from C:/AI/datasets/ambientcg/materials)
"""
import io
import sys
import zipfile
from pathlib import Path

from PIL import Image

SRC = Path("C:/AI/datasets/ambientcg/materials")
DST = Path(__file__).resolve().parent.parent / "unity/Assets/DNWM/PolyHaven/Textures"


def member(z, suffix):
    for n in z.namelist():
        if n.endswith(suffix):
            return n
    return None


def load(z, name):
    return Image.open(io.BytesIO(z.read(name)))


def main(names):
    for name in names:
        zp = SRC / f"{name}_2K-JPG.zip"
        if not zp.exists():
            print("missing", zp)
            continue
        out = DST / f"acg_{name.lower()}"
        out.mkdir(parents=True, exist_ok=True)
        base = out / f"acg_{name.lower()}"
        with zipfile.ZipFile(zp) as z:
            col = member(z, "_Color.jpg")
            nrm = member(z, "_NormalGL.jpg")
            rough = member(z, "_Roughness.jpg")
            ao = member(z, "_AmbientOcclusion.jpg")
            metal = member(z, "_Metalness.jpg")
            (Path(str(base) + "_diff.jpg")).write_bytes(z.read(col))
            if nrm:
                (Path(str(base) + "_nor_gl.jpg")).write_bytes(z.read(nrm))
            if ao:
                load(z, ao).convert("L").save(str(base) + "_ao.png")
            if rough:
                r = load(z, rough).convert("L")
                smooth = r.point(lambda v: 255 - v)
                m = load(z, metal).convert("L") if metal else Image.new("L", r.size, 0)
                Image.merge("RGBA", (m, m, m, smooth)).save(str(base) + "_ms.png")
        print("ok", name, "->", out.name)


if __name__ == "__main__":
    main(sys.argv[1:])
