"""Mirror the free CC0 libraries into a local asset library (outside the Unity project).

Poly Haven: every model (FBX, 1k textures), every texture (2k diffuse / normal GL / ARM / rough), every HDRI (2k .hdr).
ambientCG: every material as 2K-JPG zip.
Usage: python fetch_library.py <library_root> [polyhaven|ambientcg|all]
Resumable: files already present are skipped.
"""
import json
import os
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor

UA = {"User-Agent": "dnwm-asset-library/1.0"}


def get_json(url):
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=90) as r:
                return json.load(r)
        except Exception:
            if i == 3:
                raise
            time.sleep(2 ** i)


def download(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".part"
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=600) as r, open(tmp, "wb") as f:
                while True:
                    chunk = r.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
            os.replace(tmp, path)
            return
        except Exception:
            if i == 3:
                raise
            time.sleep(2 ** i)


def ph_model(root, name):
    files = get_json(f"https://api.polyhaven.com/files/{name}")
    fbx = files.get("fbx", {}).get("1k", {}).get("fbx")
    if not fbx:
        return name + " (no fbx)"
    folder = os.path.join(root, "models", name)
    download(fbx["url"], os.path.join(folder, f"{name}.fbx"))
    for rel, info in fbx.get("include", {}).items():
        if "_disp_" in rel:
            continue
        download(info["url"], os.path.join(folder, rel))
    return name


def ph_texture(root, name):
    files = get_json(f"https://api.polyhaven.com/files/{name}")
    folder = os.path.join(root, "textures", name)
    for key in ("Diffuse", "nor_gl", "arm", "Rough", "AO"):
        entry = files.get(key, {}).get("2k", {})
        f = entry.get("jpg") or entry.get("png")
        if f:
            download(f["url"], os.path.join(folder, os.path.basename(f["url"])))
    return name


def ph_hdri(root, name):
    files = get_json(f"https://api.polyhaven.com/files/{name}")
    f = files["hdri"]["2k"]["hdr"]
    download(f["url"], os.path.join(root, "hdris", f"{name}_2k.hdr"))
    return name


def acg_material(root, asset):
    aid = asset["assetId"]
    zips = asset.get("downloadFolders", {}).get("default", {}).get("downloadFiletypeCategories", {}).get("zip", {}).get("downloads", [])
    pick = next((d for d in zips if d.get("attribute") == "2K-JPG"), None)
    if not pick:
        return aid + " (no 2K-JPG)"
    download(pick["downloadLink"], os.path.join(root, "materials", f"{aid}_2K-JPG.zip"))
    return aid


def run(jobs, label):
    ok = fail = 0
    with ThreadPoolExecutor(8) as pool:
        for fut in [pool.submit(*j) for j in jobs]:
            try:
                fut.result()
                ok += 1
            except Exception as e:
                fail += 1
                print("FAIL", label, e, flush=True)
            if (ok + fail) % 25 == 0:
                print(label, ok + fail, "/", len(jobs), flush=True)
    print("DONE", label, "ok", ok, "fail", fail, flush=True)


def polyhaven(root):
    root = os.path.join(root, "polyhaven")
    models = list(get_json("https://api.polyhaven.com/assets?t=models").keys())
    textures = list(get_json("https://api.polyhaven.com/assets?t=textures").keys())
    hdris = list(get_json("https://api.polyhaven.com/assets?t=hdris").keys())
    print("polyhaven", len(models), "models,", len(textures), "textures,", len(hdris), "hdris", flush=True)
    run([(ph_model, root, n) for n in models], "ph-models")
    run([(ph_texture, root, n) for n in textures], "ph-textures")
    run([(ph_hdri, root, n) for n in hdris], "ph-hdris")


def ambientcg(root):
    root = os.path.join(root, "ambientcg")
    assets, offset = [], 0
    while True:
        page = get_json(f"https://ambientcg.com/api/v2/full_json?type=Material&include=downloadData&limit=250&offset={offset}")
        found = page.get("foundAssets", [])
        assets += found
        if len(found) < 250:
            break
        offset += 250
    print("ambientcg", len(assets), "materials", flush=True)
    run([(acg_material, root, a) for a in assets], "acg-materials")


if __name__ == "__main__":
    lib = sys.argv[1]
    what = sys.argv[2] if len(sys.argv) > 2 else "all"
    if what in ("polyhaven", "all"):
        polyhaven(lib)
    if what in ("ambientcg", "all"):
        ambientcg(lib)
