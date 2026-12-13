"""Download CC0 PBR textures and HDRIs from Poly Haven (2k jpg/hdr) into the Unity project.

Writes <dest>/<asset>/<asset>_diff.jpg, _nor_gl.jpg, _arm.jpg, and converts ARM into URP maps:
_ms.png (R = metallic, A = smoothness = 1 - roughness) and _ao.png (occlusion).
"""
import json
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

TEXTURES = [
    # streets and ground
    "asphalt_02", "worn_asphalt", "concrete_pavement", "square_concrete_pavers", "concrete_floor_02",
    "gravel_road", "leafy_grass", "forest_floor",
    # facades and roofs
    "red_brick", "brick_wall_02", "painted_brick", "concrete_wall_008", "concrete_panels",
    "weathered_plank_siding", "white_planks_clean", "grey_roof_01", "tarred_gravel",
    "corrugated_iron_02", "rusty_metal_02", "metal_plate",
    # interiors
    "laminate_floor_02", "wood_floor", "floor_tiles_06", "concrete_floor_painted", "dirty_carpet",
    "interior_tiles", "marble_tiles", "garage_floor", "painted_plaster_wall", "beige_wall_001",
    "concrete_block_wall", "square_tiled_wall", "dark_wooden_planks", "oak_wood_planks",
]
HDRIS = ["kloofendal_48d_partly_cloudy_puresky", "kloofendal_overcast_puresky"]
UA = {"User-Agent": "dnwm-asset-fetch/1.0"}


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def download(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return
    tmp = path + ".part"
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=300) as r, open(tmp, "wb") as f:
        while True:
            chunk = r.read(1 << 20)
            if not chunk:
                break
            f.write(chunk)
    os.replace(tmp, path)


def fetch_texture(dest, name):
    files = get_json(f"https://api.polyhaven.com/files/{name}")
    folder = os.path.join(dest, name)
    os.makedirs(folder, exist_ok=True)
    for key, suffix in (("Diffuse", "diff"), ("nor_gl", "nor_gl"), ("arm", "arm")):
        download(files[key]["2k"]["jpg"]["url"], os.path.join(folder, f"{name}_{suffix}.jpg"))
    ms_path = os.path.join(folder, f"{name}_ms.png")
    ao_path = os.path.join(folder, f"{name}_ao.png")
    if not (os.path.exists(ms_path) and os.path.exists(ao_path)):
        ao, rough, metal = Image.open(os.path.join(folder, f"{name}_arm.jpg")).convert("RGB").split()
        smooth = rough.point(lambda v: 255 - v)
        black = Image.new("L", ao.size, 0)
        Image.merge("RGBA", (metal, black, black, smooth)).save(ms_path)
        ao.save(ao_path)
    os.remove(os.path.join(folder, f"{name}_arm.jpg"))
    return name


def fetch_hdri(dest, name):
    files = get_json(f"https://api.polyhaven.com/files/{name}")
    os.makedirs(dest, exist_ok=True)
    download(files["hdri"]["2k"]["hdr"]["url"], os.path.join(dest, f"{name}_2k.hdr"))
    return name


if __name__ == "__main__":
    root = sys.argv[1]
    with ThreadPoolExecutor(6) as pool:
        jobs = [pool.submit(fetch_texture, os.path.join(root, "Textures"), n) for n in TEXTURES]
        jobs += [pool.submit(fetch_hdri, os.path.join(root, "HDRI"), n) for n in HDRIS]
        for j in jobs:
            try:
                print("ok", j.result(), flush=True)
            except Exception as e:  # report and keep going
                print("FAIL", e, flush=True)
