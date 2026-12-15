// Inspection helper for the Map 1 station (cartoon/TLDOE branch): opens a pack demo scene,
// logs its hierarchy with world bounds, and captures overview shots. Places nothing.
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace DNWM.EditorTools
{
    public static class StationProbe
    {
        public static Bounds WorldBounds(GameObject go)
        {
            var rs = go.GetComponentsInChildren<Renderer>();
            if (rs.Length == 0) return new Bounds(go.transform.position, Vector3.zero);
            var b = rs[0].bounds;
            foreach (var r in rs) b.Encapsulate(r.bounds);
            return b;
        }

        static string Arg(string name, string def)
        {
            var a = System.Environment.GetCommandLineArgs();
            int i = System.Array.IndexOf(a, name);
            return i >= 0 && i + 1 < a.Length ? a[i + 1] : def;
        }

        /// <summary>Batch: lists every shader used in a scene, with a sample object and material, to find pink ones.</summary>
        public static void ShaderAudit()
        {
            var scene = EditorSceneManager.OpenScene(Arg("-scene", StationBuilder.ScenePath));
            var seen = new System.Collections.Generic.Dictionary<string, string>();
            foreach (var root in scene.GetRootGameObjects())
            foreach (var r in root.GetComponentsInChildren<Renderer>(true))
            foreach (var m in r.sharedMaterials)
            {
                var sn = m == null ? "<null material>" : (m.shader == null ? "<null shader>" : m.shader.name);
                bool ok = m != null && m.shader != null && m.shader.isSupported && sn != "Hidden/InternalErrorShader";
                var key = sn + (ok ? "" : " !!BROKEN");
                var src = PrefabUtility.GetCorrespondingObjectFromOriginalSource(r.gameObject);
                var info = (src ? AssetDatabase.GetAssetPath(src) : r.name) + " | " + (m ? AssetDatabase.GetAssetPath(m) + ":" + m.name : "");
                if (!seen.ContainsKey(key)) seen[key] = info;
                else if (!ok && seen[key].Length < 3000 && !seen[key].Contains(info)) seen[key] += "\n      " + info;
            }
            foreach (var kv in seen) Debug.Log("[DNWM] shader " + kv.Key + " <- " + kv.Value);
            EditorApplication.Exit(0);
        }

        /// <summary>Batch: -scene Assets/....unity -shots subfolder</summary>
        public static void Batch()
        {
            var path = Arg("-scene", "Assets/Tyuris/Low_Poly_Industrial_Pack_Lite/Scenes/Demo1.unity");
            var sub = Arg("-shots", "cartoon/probe");
            var scene = EditorSceneManager.OpenScene(path);
            var sb = new StringBuilder();
            Bounds all = new Bounds();
            bool first = true;
            foreach (var root in scene.GetRootGameObjects())
            {
                var b = WorldBounds(root);
                if (b.size != Vector3.zero) { if (first) { all = b; first = false; } else all.Encapsulate(b); }
                sb.AppendLine($"ROOT {root.name} pos {root.transform.position} center {b.center} size {b.size} children {root.transform.childCount}");
                foreach (Transform c in root.transform)
                {
                    var src = PrefabUtility.GetCorrespondingObjectFromSource(c.gameObject);
                    var cb = WorldBounds(c.gameObject);
                    sb.AppendLine($"   {c.name} pos {c.position} rot {c.eulerAngles} size {cb.size} prefab {(src ? AssetDatabase.GetAssetPath(src) : "-")}");
                }
            }
            sb.AppendLine($"ALL center {all.center} size {all.size}");
            System.IO.File.WriteAllText(System.IO.Path.Combine(Application.dataPath, "../../docs/screenshots/cartoon/probe_" + System.IO.Path.GetFileNameWithoutExtension(path) + ".txt"), sb.ToString());
            var c0 = all.center;
            float d = Mathf.Max(all.size.x, all.size.z);
            Shots.Capture(sub, new[]
            {
                ("overview_iso", c0, 45f, 50f, d * 1.3f, 35f),
                ("overview_top", c0, 0f, 89f, d * 1.2f, 40f),
                ("close_iso", c0, 225f, 40f, d * 0.6f, 35f),
            });
            EditorApplication.Exit(0);
        }
    }
}
