"""Download CC0 Poly Haven models (FBX, 1k textures) and tree card textures into the Unity project."""
import json
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

MODELS = """street_lamp_01 street_lamp_02 fire_hydrant metal_trash_can painted_wooden_bench modular_street_seating
utility_box_01 utility_box_02 exterior_aircon_unit security_camera_01 power_box_01 modular_electricity_poles
modular_fire_escape modular_chainlink_fence concrete_road_barrier water_manhole_cover shrub_01 shrub_02 shrub_03 shrub_04
covered_car propane_tank rollershutter_door steel_frame_shelves_01 steel_frame_shelves_02 CashRegister_01 potted_plant_01
potted_plant_02 old_tyre wooden_crate_01 cardboard_box_01 plastic_crate_01 Barrel_01 lifebuoy modular_wooden_pier
security_light flood_lights grass_medium_01 mounted_fluorescent_lights hanging_industrial_lamp metal_office_desk
WoodenChair_01 Sofa_01 Television_01 wooden_picnic_table overhead_crane metal_jerrycan portable_generator
industrial_storage_cart drawer_cabinet dining_table dining_chair_02 old_bed_frame electric_stove vintage_microwave
ceiling_fan bar_chair_round_01 wooden_display_shelves_01 standing_chalkboard_01 metal_tool_chest tool_cart
ladder_sectioned_01 trashbag korean_public_payphone_01 outdoor_table_chair_set_01 planter_box_01
grass_medium_02 grass_bermuda_01 dandelion_01 nettle_plant celandine_01 periwinkle_plant moss_01 dry_branches_medium_01
bark_debris_01 root_cluster_01""".split()
# ground cover is seen up close: fetch its textures at 2k
HIRES = {"grass_medium_01", "grass_medium_02", "grass_bermuda_01", "dandelion_01", "nettle_plant", "celandine_01",
         "periwinkle_plant", "moss_01", "dry_branches_medium_01", "bark_debris_01", "root_cluster_01"}
TREE_TEXTURES = ["tree_small_02", "fir_tree_01"]
UA = {"User-Agent": "dnwm-asset-fetch/1.0"}


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def download(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".part"
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=300) as r, open(tmp, "wb") as f:
        while True:
            chunk = r.read(1 << 20)
            if not chunk:
                break
            f.write(chunk)
    os.replace(tmp, path)


def fetch(root, name, with_fbx):
    res = "2k" if name in HIRES else "1k"
    fbx = get_json(f"https://api.polyhaven.com/files/{name}")["fbx"][res]["fbx"]
    folder = os.path.join(root, name)
    if with_fbx:
        download(fbx["url"], os.path.join(folder, f"{name}.fbx"))
    for rel, info in fbx.get("include", {}).items():
        if "_disp_" in rel:
            continue
        download(info["url"], os.path.join(folder, rel))
    return name


if __name__ == "__main__":
    root = sys.argv[1]
    with ThreadPoolExecutor(6) as pool:
        jobs = [pool.submit(fetch, os.path.join(root, "Models"), n, True) for n in MODELS]
        jobs += [pool.submit(fetch, os.path.join(root, "TreeCards"), n, False) for n in TREE_TEXTURES]
        for j in jobs:
            try:
                print("ok", j.result(), flush=True)
            except Exception as e:
                print("FAIL", e, flush=True)
