using System.IO;
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEngine;

namespace DNWM.EditorTools
{
    // Writes tools/asset_catalog.tsv: every third-party prefab with its size, triangle count and shaders,
    // so the builders can pick models by real dimensions. Batch: -executeMethod DNWM.EditorTools.AssetCatalog.Batch
    public static class AssetCatalog
    {
        public static void Batch()
        {
            var sb = new StringBuilder("path\tsx\tsy\tsz\ttris\tlods\tshaders\n");
            foreach (var guid in AssetDatabase.FindAssets("t:Prefab t:Model"))
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                if (path.StartsWith("Assets/DNWM") || !path.StartsWith("Assets/")) continue;
                var go = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (go == null) continue;
                var rs = go.GetComponentsInChildren<Renderer>(true);
                if (rs.Length == 0) continue;
                var b = new Bounds();
                bool init = false;
                long tris = 0;
                foreach (var mf in go.GetComponentsInChildren<MeshFilter>(true))
                {
                    if (mf.sharedMesh == null) continue;
                    var wb = Transform(mf.sharedMesh.bounds, go.transform.worldToLocalMatrix * mf.transform.localToWorldMatrix);
                    if (!init) { b = wb; init = true; } else b.Encapsulate(wb);
                    tris += mf.sharedMesh.triangles.Length / 3;
                }
                foreach (var sm in go.GetComponentsInChildren<SkinnedMeshRenderer>(true))
                {
                    if (sm.sharedMesh == null) continue;
                    if (!init) { b = sm.bounds; init = true; } else b.Encapsulate(sm.bounds);
                    tris += sm.sharedMesh.triangles.Length / 3;
                }
                var lods = go.GetComponentInChildren<LODGroup>(true) != null ? 1 : 0;
                var shaders = string.Join(",", rs.SelectMany(r => r.sharedMaterials).Where(m => m != null && m.shader != null)
                    .Select(m => m.shader.name).Distinct().Take(4));
                var s = b.size;
                sb.Append($"{path}\t{s.x:0.##}\t{s.y:0.##}\t{s.z:0.##}\t{tris}\t{lods}\t{shaders}\n");
            }
            File.WriteAllText(Path.GetFullPath(Path.Combine(Application.dataPath, "../../tools/asset_catalog.tsv")), sb.ToString());
            Debug.Log("[DNWM] catalog written");
            EditorApplication.Exit(0);
        }

        static Bounds Transform(Bounds b, Matrix4x4 m)
        {
            var c = m.MultiplyPoint3x4(b.center);
            var e = b.extents;
            var x = m.MultiplyVector(new Vector3(e.x, 0, 0));
            var y = m.MultiplyVector(new Vector3(0, e.y, 0));
            var z = m.MultiplyVector(new Vector3(0, 0, e.z));
            var ext = new Vector3(Mathf.Abs(x.x) + Mathf.Abs(y.x) + Mathf.Abs(z.x),
                                  Mathf.Abs(x.y) + Mathf.Abs(y.y) + Mathf.Abs(z.y),
                                  Mathf.Abs(x.z) + Mathf.Abs(y.z) + Mathf.Abs(z.z));
            return new Bounds(c, ext * 2);
        }
    }
}
