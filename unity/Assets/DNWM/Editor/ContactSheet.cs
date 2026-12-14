using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace DNWM.EditorTools
{
    // Renders a grid of prefab thumbnails so models can be picked by eye.
    // Input: tools/sheet_<name>.txt (one prefab path per line). Output: docs/sheets/<name>.png
    // Batch: -executeMethod DNWM.EditorTools.ContactSheet.Batch (renders every tools/sheet_*.txt)
    public static class ContactSheet
    {
        const int Cell = 256, Cols = 8;

        public static void Batch()
        {
            var tools = Path.GetFullPath(Path.Combine(Application.dataPath, "../../tools"));
            var only = System.Environment.GetEnvironmentVariable("DNWM_SHEET"); // optional: render one sheet
            foreach (var f in Directory.GetFiles(tools, "sheet_*.txt"))
                if (string.IsNullOrEmpty(only) || Path.GetFileNameWithoutExtension(f) == "sheet_" + only)
                Render(Path.GetFileNameWithoutExtension(f).Substring(6), File.ReadAllLines(f).Where(l => l.Trim().Length > 0).ToList());
            EditorApplication.Exit(0);
        }

        static void Render(string name, List<string> paths)
        {
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var sun = new GameObject("Sun").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.intensity = 1.6f;
            sun.shadows = LightShadows.Soft;
            sun.transform.rotation = Quaternion.Euler(45, 135, 0);
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.65f, 0.7f, 0.8f);
            RenderSettings.ambientEquatorColor = new Color(0.5f, 0.5f, 0.5f);
            RenderSettings.ambientGroundColor = new Color(0.3f, 0.28f, 0.25f);
            var cam = new GameObject("Cam").AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.78f, 0.82f, 0.86f);
            cam.fieldOfView = 30f;
            cam.gameObject.AddComponent<UniversalAdditionalCameraData>();
            var rt = new RenderTexture(Cell, Cell, 24, RenderTextureFormat.ARGB32) { antiAliasing = 4 };
            cam.targetTexture = rt;
            int rows = Mathf.CeilToInt(paths.Count / (float)Cols);
            var sheet = new Texture2D(Cols * Cell, Mathf.Max(1, rows) * Cell, TextureFormat.RGB24, false);
            for (int i = 0; i < paths.Count; i++)
            {
                // "ph:<id>" = a Poly Haven model, turned into a URP prefab first
                var prefab = paths[i].StartsWith("ph:") ? Props.Prefab(paths[i].Substring(3)) : AssetDatabase.LoadAssetAtPath<GameObject>(paths[i]);
                if (prefab == null) continue;
                var go = (GameObject)Object.Instantiate(prefab);
                var rs = go.GetComponentsInChildren<Renderer>().Where(r => !(r is ParticleSystemRenderer)).ToArray();
                if (rs.Length == 0) { Object.DestroyImmediate(go); continue; }
                var b = rs[0].bounds;
                foreach (var r in rs) b.Encapsulate(r.bounds);
                float radius = Mathf.Max(0.1f, b.extents.magnitude);
                var dir = Quaternion.Euler(20, -35, 0) * Vector3.back;
                cam.transform.position = b.center - dir * (radius / Mathf.Sin(cam.fieldOfView * 0.5f * Mathf.Deg2Rad));
                cam.transform.LookAt(b.center);
                cam.nearClipPlane = radius * 0.05f;
                cam.farClipPlane = radius * 10f;
                cam.Render();
                RenderTexture.active = rt;
                int col = i % Cols, row = rows - 1 - i / Cols;
                sheet.ReadPixels(new Rect(0, 0, Cell, Cell), col * Cell, row * Cell);
                RenderTexture.active = null;
                Object.DestroyImmediate(go);
            }
            sheet.Apply();
            var outDir = Path.GetFullPath(Path.Combine(Application.dataPath, "../../docs/sheets"));
            Directory.CreateDirectory(outDir);
            File.WriteAllBytes(Path.Combine(outDir, name + ".png"), sheet.EncodeToPNG());
            Debug.Log($"[DNWM] sheet {name}: {paths.Count}");
        }
    }
}
