"""Copy Poly Haven texture sets from the local CC0 library into the Unity project, converting ARM to URP maps.
Usage: python import_library_textures.py <library_textures_dir> <project_textures_dir> set1 set2 ...
Writes <set>_diff.jpg, <set>_nor_gl.jpg, <set>_ms.png (R metal, A smoothness) and <set>_ao.png."""
import os, shutil, sys
from PIL import Image

lib, out = sys.argv[1], sys.argv[2]
for s in sys.argv[3:]:
    src, dst = os.path.join(lib, s), os.path.join(out, s)
    os.makedirs(dst, exist_ok=True)
    files = os.listdir(src)
    pick = lambda key: next((f for f in files if f"_{key}_" in f), None)
    for key, name in (("diff", "_diff.jpg"), ("nor_gl", "_nor_gl.jpg")):
        f = pick(key)
        if f:
            shutil.copyfile(os.path.join(src, f), os.path.join(dst, s + name))
    arm = pick("arm")
    if arm:
        a = Image.open(os.path.join(src, arm)).convert("RGB")
        ao, r, m = a.split()
        smooth = r.point(lambda v: 255 - v)
        Image.merge("RGBA", (m, m, m, smooth)).save(os.path.join(dst, s + "_ms.png"))
        Image.merge("RGB", (ao, ao, ao)).save(os.path.join(dst, s + "_ao.png"))
    print("ok", s)
