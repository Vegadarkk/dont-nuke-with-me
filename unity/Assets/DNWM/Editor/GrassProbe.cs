// Diagnostics for the instanced ground cover (batch only).
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace DNWM.EditorTools
{
    public static class GrassProbe
    {
        public static void Batch()
        {
            EditorSceneManager.OpenScene(TerrainBuilder.ScenePath);
            var p = new Vector3(341.45f, 105.22f, 279.07f);
            foreach (var t in Object.FindObjectsByType<Terrain>(FindObjectsSortMode.None))
            {
                var b = new Bounds(t.transform.position + t.terrainData.size / 2, t.terrainData.size);
                b.Expand(new Vector3(0, 1000, 0));
                if (!b.Contains(p)) continue;
                var td = t.terrainData;
                Debug.Log($"[GP] {t.name} protos={td.detailPrototypes.Length} res={td.detailResolution} mode={td.detailScatterMode} dist={t.detailObjectDistance} dens={t.detailObjectDensity} drawFoliage={t.drawTreesAndFoliage}");
                int ci = (int)((p.x - t.transform.position.x) / td.size.x * td.detailResolution);
                int cj = (int)((p.z - t.transform.position.z) / td.size.z * td.detailResolution);
                for (int k = 0; k < td.detailPrototypes.Length; k++)
                {
                    var l = td.GetDetailLayer(ci - 20, cj - 20, 40, 40, k);
                    long s = 0; foreach (var v in l) s += v;
                    var pr = td.detailPrototypes[k];
                    Debug.Log($"[GP] layer {k} {pr.prototype?.name} inst={pr.useInstancing} valid={pr.Validate(out var err)} {err} sum40x40={s}");
                }
            }
            var go = new GameObject("cam");
            var cam = go.AddComponent<Camera>();
            var rot = Quaternion.Euler(50, 45, 0);
            cam.transform.SetPositionAndRotation(p + new Vector3(-6, 0, 4) - rot * Vector3.forward * 12f, rot);
            cam.fieldOfView = 40;
            var rt = new RenderTexture(1280, 720, 24);
            cam.targetTexture = rt;
            var tex = new Texture2D(1280, 720, TextureFormat.RGB24, false);
            foreach (int n in new[] { 3, 60 })
            {
                for (int i = 0; i < n; i++) cam.Render();
                RenderTexture.active = rt;
                tex.ReadPixels(new Rect(0, 0, 1280, 720), 0, 0);
                RenderTexture.active = null;
                File.WriteAllBytes(Path.Combine(Application.dataPath, $"../../docs/perf/grass_{n}.png"), tex.EncodeToPNG());
            }
            EditorApplication.Exit(0);
        }
    }
}
