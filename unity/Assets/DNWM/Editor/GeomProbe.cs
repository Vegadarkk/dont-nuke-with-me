// Diagnostics: prints sidewalk triangles near a point (batch only).
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace DNWM.EditorTools
{
    public static class GeomProbe
    {
        public static void Batch()
        {
            EditorSceneManager.OpenScene(TerrainBuilder.ScenePath);
            var p = new Vector2(574f, 75f);
            foreach (var mf in Object.FindObjectsByType<MeshFilter>(FindObjectsSortMode.None))
            {
                var m = mf.sharedMesh;
                if (m == null || !m.bounds.Intersects(new Bounds(new Vector3(p.x, 105, p.y), new Vector3(50, 400, 50)))) continue;
                var mr = mf.GetComponent<MeshRenderer>();
                var v = m.vertices;
                for (int s = 0; s < m.subMeshCount; s++)
                {
                    var mat = mr.sharedMaterials[s];
                    if (mat == null || !mat.name.Contains("paving")) continue;
                    var t = m.GetTriangles(s);
                    for (int i = 0; i < t.Length; i += 3)
                    {
                        var a = mf.transform.TransformPoint(v[t[i]]);
                        var c = (a + mf.transform.TransformPoint(v[t[i + 1]]) + mf.transform.TransformPoint(v[t[i + 2]])) / 3;
                        if ((new Vector2(c.x, c.z) - p).magnitude > 22f) continue;
                        Debug.Log($"[GEO] {mf.name}/{s} tri " + string.Join(" ", new[] { t[i], t[i + 1], t[i + 2] }).ToString() + " : "
                            + mf.transform.TransformPoint(v[t[i]]).ToString("F2") + mf.transform.TransformPoint(v[t[i + 1]]).ToString("F2") + mf.transform.TransformPoint(v[t[i + 2]]).ToString("F2"));
                    }
                }
            }
            EditorApplication.Exit(0);
        }
    }
}
