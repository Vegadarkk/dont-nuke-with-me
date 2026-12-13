// Renders control screenshots of the built city to <repo>/docs/screenshots (batch mode friendly).
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering.Universal;

namespace DNWM.EditorTools
{
    public static class Shots
    {
        static readonly (string name, Vector3 target, float yaw, float pitch, float dist, float fov)[] Views =
        {
            ("01_game_view_spawn", new Vector3(-35.4f, 0f, 11.55f), 45f, 48f, 46f, 30f),
            ("02_main_st_east", new Vector3(10f, 0f, 5f), 45f, 48f, 70f, 30f),
            ("03_overview", new Vector3(-50f, 0f, -60f), 45f, 55f, 330f, 30f),
            ("04_police_hospital", new Vector3(28f, 3f, 14f), 200f, 22f, 45f, 40f),
            ("05_dock_st_shops", new Vector3(-20f, 3f, -31f), 160f, 18f, 42f, 45f),
            ("06_lincoln_fire", new Vector3(10f, 3f, -67f), 170f, 25f, 75f, 40f),
            ("07_hill_houses", new Vector3(-140f, 4f, -150f), 30f, 35f, 70f, 35f),
            ("08_fuel_mall", new Vector3(-50f, 2f, -130f), 20f, 32f, 110f, 35f),
            ("09_harbor", new Vector3(95f, 6f, -10f), 250f, 22f, 110f, 40f),
            ("10_street_level", new Vector3(-45f, 1.7f, -2f), 100f, 4f, 14f, 55f),
        };

        /// <summary>Batch: open the saved city scene, print prop diagnostics and capture the shots.</summary>
        public static void BatchShots()
        {
            EditorSceneManager.OpenScene(CityBuilder.ScenePath);
            foreach (var id in new[] { "street_lamp_01", "fire_hydrant", "metal_trash_can", "shrub_01", "painted_wooden_bench" })
            {
                var pf = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/DNWM/Generated/Props/" + id + ".prefab");
                if (pf == null) { Debug.Log("[DNWM] diag missing prefab " + id); continue; }
                var b = Props.BoundsOf(pf);
                Debug.Log($"[DNWM] diag {id} center {b.center} size {b.size} renderers {pf.GetComponentsInChildren<Renderer>().Length}");
            }
            var props = GameObject.Find("Props");
            Debug.Log("[DNWM] diag props children " + (props ? props.transform.childCount : -1));
            CaptureCity();
            EditorApplication.Exit(0);
        }

        [MenuItem("DNWM/Capture City Screenshots")]
        public static void CaptureCity() => Capture("", Views);

        public static void Capture(string sub, (string name, Vector3 target, float yaw, float pitch, float dist, float fov)[] views)
        {
            var dir = Path.GetFullPath(Path.Combine(Application.dataPath, "../../docs/screenshots", sub));
            Directory.CreateDirectory(dir);
            // batch mode never computes the skybox ambient probe on its own: without this, shadowed sides go black
            DynamicGI.UpdateEnvironment();
            // the first frames of a batch session still show placeholder (white) textures and shaders
            if (Application.isBatchMode) UnityEditor.EditorSettings.asyncShaderCompilation = false;
            QualitySettings.streamingMipmapsActive = false;
            var go = new GameObject("Shot Camera");
            var cam = go.AddComponent<Camera>();
            cam.allowHDR = true;
            cam.allowMSAA = true;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 15000f;
            var data = go.AddComponent<UniversalAdditionalCameraData>();
            data.renderPostProcessing = true;
            data.antialiasing = AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            data.antialiasingQuality = AntialiasingQuality.High;
            const int w = 1920, h = 1080;
            var rt = new RenderTexture(w, h, 24, RenderTextureFormat.ARGB32) { antiAliasing = 4 };
            var tex = new Texture2D(w, h, TextureFormat.RGB24, false);
            foreach (var v in views)
            {
                var rot = Quaternion.Euler(v.pitch, v.yaw, 0);
                cam.transform.SetPositionAndRotation(v.target - rot * Vector3.forward * v.dist, rot);
                cam.fieldOfView = v.fov;
                cam.targetTexture = rt;
                for (int warm = 0; warm < 3; warm++) cam.Render();
                RenderTexture.active = rt;
                tex.ReadPixels(new Rect(0, 0, w, h), 0, 0);
                tex.Apply();
                RenderTexture.active = null;
                File.WriteAllBytes(Path.Combine(dir, v.name + ".png"), tex.EncodeToPNG());
                Debug.Log("[DNWM] shot " + v.name);
            }
            cam.targetTexture = null;
            Object.DestroyImmediate(go);
            Object.DestroyImmediate(rt);
        }
    }
}
