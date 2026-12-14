// Diagnostics: lists the mesh parts of Poly Haven models (batch only).
using UnityEditor;
using UnityEngine;

namespace DNWM.EditorTools
{
    public static class ModelProbe
    {
        public static void Batch()
        {
            foreach (var id in new string[0])
            {
                var m = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/DNWM/PolyHaven/Models/" + id + "/" + id + ".fbx");
                if (m == null) { Debug.Log("[MP] missing " + id); continue; }
                foreach (var mf in m.GetComponentsInChildren<MeshFilter>())
                {
                    var b = mf.sharedMesh.bounds;
                    var c = mf.transform.TransformPoint(b.center);
                    var s = Vector3.Scale(b.size, mf.transform.lossyScale);
                    Debug.Log($"[MP] {id} | {mf.name} | tris {mf.sharedMesh.triangles.Length / 3} | c {c:F2} | s {s:F2}");
                }
            }
            foreach (var path in new[] { "Assets/ZNS3D/FREE_VEGETATION_PACK/PREFABS/Shrub.prefab", "Assets/SurrounDead - Free Sample/Prefabs/trashCan01.prefab",
                "Assets/SurrounDead - Free Sample/Prefabs/fireHydrant.prefab", "Assets/SurrounDead - Free Sample/Prefabs/power_pole02_B.prefab",
                "Assets/SurrounDead - Free Sample/Prefabs/power_pole02_10m.prefab", "Assets/Old Sign Roads/Prefabs/road_sign_stop_1.prefab",
                "Assets/Old Sign Roads/Prefabs/road_sign_metal_pole.prefab" })
            {
                var g = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (g == null) { Debug.Log("[MP] missing " + path); continue; }
                var b = Props.BoundsOf(g);
                int tris = 0; foreach (var mf in g.GetComponentsInChildren<MeshFilter>()) if (mf.sharedMesh) tris += mf.sharedMesh.triangles.Length / 3;
                var mats = string.Join(",", System.Linq.Enumerable.Select(g.GetComponentsInChildren<Renderer>(), r => string.Join("/", System.Linq.Enumerable.Select(r.sharedMaterials, m => m ? m.shader.name : "null"))));
                Debug.Log($"[MP] {path} | tris {tris} | c {b.center:F2} | s {b.size:F2} | {mats}");
            }
            EditorApplication.Exit(0);
        }
    }
}
