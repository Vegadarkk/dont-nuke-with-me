// Rough frame-cost probe of the built Tacoma scene from game-like iso viewpoints (batch mode friendly).
// Each frame is rendered at 1920x1080 with post-processing, then one pixel is read back so the GPU work is
// included in the timing. The editor adds overhead, so a standalone player runs somewhat faster.
// Batch: -executeMethod DNWM.EditorTools.PerfProbe.Batch   Output: <repo>/docs/perf/perf.txt
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering.Universal;
using Debug = UnityEngine.Debug;

namespace DNWM.EditorTools
{
    public static class PerfProbe
    {
        public static void Batch()
        {
            try { Run(); EditorApplication.Exit(0); }
            catch (System.Exception e) { Debug.LogException(e); EditorApplication.Exit(1); }
        }

        /// <summary>Batch: rewrite the tracked materials and scenes in text form (after a serialization mode change).</summary>
        public static void Reserialize()
        {
            var paths = AssetDatabase.FindAssets("", new[] { "Assets/DNWM/Materials", "Assets/DNWM/Scenes" })
                .Select(AssetDatabase.GUIDToAssetPath).Where(p => p.EndsWith(".mat") || p.EndsWith(".unity")).ToArray();
            AssetDatabase.ForceReserializeAssets(paths);
            Debug.Log("[DNWM] reserialized " + paths.Length);
            EditorApplication.Exit(0);
        }

        /// <summary>Interactive: open the Tacoma scene and frame the Lincoln District in the Scene view, iso angle.</summary>
        [MenuItem("DNWM/Open Tacoma (Lincoln)")]
        public static void OpenForViewing()
        {
            EditorSceneManager.OpenScene(TerrainBuilder.ScenePath, OpenSceneMode.Single);
            EditorApplication.delayCall += () =>
            {
                var sv = SceneView.lastActiveSceneView ?? EditorWindow.GetWindow<SceneView>();
                sv.LookAt(At(600, 30), Quaternion.Euler(45f, 45f, 0), 160f, false, true);
                sv.Repaint();
            };
        }

        static Vector3 At(float x, float z) => new Vector3(x, Mathf.Max(0f, TerrainBuilder.Elevation(x, z)), z);

        static void Run()
        {
            EditorSceneManager.OpenScene(TerrainBuilder.ScenePath, OpenSceneMode.Single);
            DynamicGI.UpdateEnvironment();
            EditorSettings.asyncShaderCompilation = false;
            QualitySettings.vSyncCount = 0;
            // game camera: 45 deg pitch, 30 deg fov; near (street play) and far (max zoom out)
            var spots = new (string name, Vector3 target)[]
            {
                ("lincoln_strip", At(600, 30)), ("lincoln_houses", At(350, 300)), ("i5_bridges", At(900, 600)),
                ("downtown", At(1100, 3300)), ("tacoma_dome", At(1712, 1562)), ("port", At(2800, 4700)),
                ("mall", At(-1628, -767)), ("south_end", At(-1500, -2500)), ("forest_edge", At(-3000, 1500)),
            };
            var dists = new[] { 60f, 150f, 350f };
            var go = new GameObject("Perf Camera");
            var cam = go.AddComponent<Camera>();
            cam.allowHDR = true;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 15000f;
            cam.fieldOfView = 30f;
            var data = go.AddComponent<UniversalAdditionalCameraData>();
            data.renderPostProcessing = true;
            data.antialiasing = AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            data.renderShadows = true;
            var rt = new RenderTexture(1920, 1080, 24, RenderTextureFormat.ARGB32);
            cam.targetTexture = rt;
            var px = new Texture2D(1, 1, TextureFormat.RGB24, false);
            var lines = new List<string> { $"GPU: {SystemInfo.graphicsDeviceName}, {SystemInfo.graphicsMemorySize} MB; 1920x1080, post on, shadows on", "spot\tdist_m\tavg_ms\tp95_ms\tfps" };
            var all = new List<float>();
            foreach (var s in spots)
                foreach (var d in dists)
                {
                    var rot = Quaternion.Euler(45f, 45f, 0);
                    var times = new List<float>();
                    for (int f = 0; f < 70; f++)
                    {
                        // slow pan so culling and streaming change between frames
                        var t = s.target + new Vector3(f * 0.6f, 0, f * 0.3f);
                        cam.transform.SetPositionAndRotation(t - rot * Vector3.forward * d, rot);
                        var sw = Stopwatch.StartNew();
                        DNWM.InstancedBuildings.DrawCalls = 0; DNWM.InstancedBuildings.DrawnInstances = 0;
            cam.Render();
                        RenderTexture.active = rt;
                        px.ReadPixels(new Rect(0, 0, 1, 1), 0, 0);
                        RenderTexture.active = null;
                        sw.Stop();
                        if (f >= 10) times.Add((float)sw.Elapsed.TotalMilliseconds);
                    }
                    times.Sort();
                    float avg = times.Average(), p95 = times[(int)(times.Count * 0.95f)];
                    all.AddRange(times);
                    lines.Add($"{s.name}\t{d}\t{avg:0.0}\t{p95:0.0}\t{1000f / avg:0}");
                }
            // what costs what, at the heaviest kind of spot (dense houses and trees)
            var spot = At(350, 300);
            var terrains = Object.FindObjectsByType<Terrain>(FindObjectsSortMode.None);
            var houses = Object.FindObjectsByType<DNWM.InstancedBuildings>(FindObjectsSortMode.None);
            var sun = Object.FindObjectsByType<Light>(FindObjectsSortMode.None).FirstOrDefault(l => l.type == LightType.Directional);
            var city = GameObject.Find("Tacoma City");
            float Probe()
            {
                var rot = Quaternion.Euler(45f, 45f, 0);
                var ts = new List<float>();
                for (int f = 0; f < 50; f++)
                {
                    cam.transform.SetPositionAndRotation(spot + new Vector3(f * 0.6f, 0, f * 0.3f) - rot * Vector3.forward * 150f, rot);
                    var sw = Stopwatch.StartNew();
                    DNWM.InstancedBuildings.DrawCalls = 0; DNWM.InstancedBuildings.DrawnInstances = 0;
            cam.Render();
                    RenderTexture.active = rt;
                    px.ReadPixels(new Rect(0, 0, 1, 1), 0, 0);
                    RenderTexture.active = null;
                    if (f >= 10) ts.Add((float)sw.Elapsed.TotalMilliseconds);
                }
                return ts.Average();
            }
            lines.Add($"breakdown at lincoln_houses 150 m: full {Probe():0.0} ms");
            foreach (var h in houses)
            {
                int combos = 0;
                lines.Add($"  {h.name}: {h.Count} instances, {h.templates.Length} templates, {h.walls.Length} walls, {h.roofs.Length} roofs, " +
                          $"submeshes avg {h.templates.Where(t => t.mesh).Select(t => t.mesh.subMeshCount).DefaultIfEmpty(0).Average():0.0}, " +
                          $"tris avg {h.templates.Where(t => t.mesh).Select(t => (float)t.mesh.triangles.Length / 3).DefaultIfEmpty(0).Average():0}{combos}");
            }
            DNWM.InstancedBuildings.DrawCalls = 0; DNWM.InstancedBuildings.DrawnInstances = 0;
            cam.Render();
            lines.Add($"  instanced draw calls per render (all components, last one counted): {DNWM.InstancedBuildings.DrawCalls}, instances {DNWM.InstancedBuildings.DrawnInstances}");
            foreach (var t in terrains) t.drawTreesAndFoliage = false;
            lines.Add($"  no terrain trees {Probe():0.0} ms");
            foreach (var t in terrains) t.drawTreesAndFoliage = true;
            foreach (var h in houses) h.enabled = false;
            lines.Add($"  no instanced houses/props {Probe():0.0} ms");
            foreach (var h in houses) h.enabled = true;
            if (city) { city.SetActive(false); lines.Add($"  no city meshes (roads, big buildings) {Probe():0.0} ms"); city.SetActive(true); }
            if (sun) { var sh = sun.shadows; sun.shadows = LightShadows.None; lines.Add($"  no sun shadows {Probe():0.0} ms"); sun.shadows = sh; }
            data.renderPostProcessing = false;
            lines.Add($"  no post-processing {Probe():0.0} ms");
            data.renderPostProcessing = true;
            foreach (var t in terrains) t.drawTreesAndFoliage = false;
            foreach (var h in houses) h.enabled = false;
            if (city) city.SetActive(false);
            lines.Add($"  terrain only {Probe():0.0} ms");
            all.Sort();
            lines.Add($"ALL\t-\t{all.Average():0.0}\t{all[(int)(all.Count * 0.95f)]:0.0}\t{1000f / all.Average():0}");
            var dir = Path.GetFullPath(Path.Combine(Application.dataPath, "../../docs/perf"));
            Directory.CreateDirectory(dir);
            File.WriteAllLines(Path.Combine(dir, "perf.txt"), lines);
            foreach (var l in lines) Debug.Log("[DNWM] perf " + l);
            cam.targetTexture = null;
            Object.DestroyImmediate(go);
            Object.DestroyImmediate(rt);
        }
    }
}
