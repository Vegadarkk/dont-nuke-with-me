"""Blender (background) script: turns Poly Haven ground-cover models into light terrain-detail clumps.

Each mesh object of a model becomes one clump: decimated to a triangle budget, origin moved to the centre of its
base, transforms applied, and exported alone as <out>/<model>_<n>.fbx (Y up) for Unity terrain details.
Usage: blender -b --factory-startup -P ground_cover_clumps.py -- <PolyHaven/Models dir> <out dir>
"""
import os
import sys

import bpy
from mathutils import Vector

# model -> triangle budget per clump
MODELS = {"grass_medium_01": 420, "grass_medium_02": 420, "celandine_01": 450, "dandelion_01": 500,
          "nettle_plant": 600, "periwinkle_plant": 600}

src, out = sys.argv[-2], sys.argv[-1]
os.makedirs(out, exist_ok=True)
for name, budget in MODELS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(src, name, name + ".fbx"))
    # one clump per plant: the lightest artist LOD within 1.5x the budget, else the last LOD decimated
    plants = {}
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        base, _, lod = o.name.rpartition("_LOD")
        plants.setdefault(base if lod.isdigit() else o.name, []).append((int(lod) if lod.isdigit() else 0, o))
    picks = []
    for base in sorted(plants):
        lods = sorted(plants[base], key=lambda t: t[0])
        ok = [o for _, o in lods if sum(len(p.vertices) - 2 for p in o.data.polygons) <= budget * 1.5]
        picks.append(ok[0] if ok else lods[-1][1])
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and o not in picks:
            bpy.data.objects.remove(o)
    for i, o in enumerate(picks):
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        o.parent = None
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        if tris > budget:
            m = o.modifiers.new("dec", "DECIMATE")
            m.ratio = budget / tris
            m.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier="dec")
        # foliage normals pointing up: clumps light like the ground they stand on (no black back faces)
        o.data.normals_split_custom_set_from_vertices([(0.0, 0.0, 1.0)] * len(o.data.vertices))
        # origin at the centre of the base, then the clump at the world origin
        ws = [o.matrix_world @ v.co for v in o.data.vertices]
        base = Vector(((min(v.x for v in ws) + max(v.x for v in ws)) / 2,
                       (min(v.y for v in ws) + max(v.y for v in ws)) / 2, min(v.z for v in ws)))
        bpy.context.scene.cursor.location = base
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        o.location = (0, 0, 0)
        path = os.path.join(out, f"{name}_{i:02d}.fbx")
        bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, apply_unit_scale=True,
                                 apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y",
                                 bake_space_transform=True, mesh_smooth_type="OFF", path_mode="STRIP",
                                 embed_textures=False)
        print("CLUMP", name, i, sum(len(p.vertices) - 2 for p in o.data.polygons), tuple(round(d, 2) for d in o.dimensions))
