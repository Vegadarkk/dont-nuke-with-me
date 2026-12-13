// Lighting, sky, post-processing and render-pipeline settings shared by every map scene.
using System.IO;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace DNWM.EditorTools
{
    public static class Env
    {
        const string HdriDay = "Assets/DNWM/PolyHaven/HDRI/kloofendal_48d_partly_cloudy_puresky_2k.hdr";
        const string HdriOvercast = "Assets/DNWM/PolyHaven/HDRI/kloofendal_overcast_puresky_2k.hdr";

        /// <summary>Pipeline quality for a large isometric city: long soft shadows, Forward+ for many lamps.</summary>
        public static void ConfigurePipeline()
        {
            var rp = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>("Assets/Settings/PC_RPAsset.asset");
            var so = new SerializedObject(rp);
            void Set(string p, float v)
            {
                var prop = so.FindProperty(p);
                if (prop == null) { Debug.LogWarning("URP property missing: " + p); return; }
                if (prop.propertyType == SerializedPropertyType.Integer || prop.propertyType == SerializedPropertyType.Enum) prop.intValue = (int)v;
                else if (prop.propertyType == SerializedPropertyType.Boolean) prop.boolValue = v > 0.5f;
                else prop.floatValue = v;
            }
            Set("m_ShadowDistance", 160);
            Set("m_ShadowCascadeCount", 4);
            Set("m_MainLightShadowmapResolution", 4096);
            Set("m_AdditionalLightsPerObjectLimit", 8);
            Set("m_SoftShadowsSupported", 1);
            Set("m_SoftShadowQuality", 3);
            Set("m_MSAA", 4);
            Set("m_SupportsHDR", 1);
            Set("m_ShadowDepthBias", 0.6f);
            Set("m_ShadowNormalBias", 0.6f);
            so.ApplyModifiedPropertiesWithoutUndo();
            QualitySettings.SetQualityLevel(1, true); // "PC"
            EditorUtility.SetDirty(rp);
            ConfigureRenderer();
        }

        // contact shadows (SSAO) strong enough to ground cars, kerbs and walls; screen-space reflections for
        // paint, glass and wet asphalt
        static void ConfigureRenderer()
        {
            const string path = "Assets/Settings/PC_Renderer.asset";
            var data = AssetDatabase.LoadAssetAtPath<UniversalRendererData>(path);
            if (data == null) { Debug.LogWarning("PC_Renderer missing"); return; }
            var ssao = data.rendererFeatures.Find(f => f is ScreenSpaceAmbientOcclusion);
            if (ssao != null)
            {
                var so = new SerializedObject(ssao);
                void S(string p, float v)
                {
                    var prop = so.FindProperty("m_Settings." + p);
                    if (prop == null) { Debug.LogWarning("SSAO property missing: " + p); return; }
                    if (prop.propertyType == SerializedPropertyType.Boolean) prop.boolValue = v > 0.5f;
                    else if (prop.propertyType == SerializedPropertyType.Integer || prop.propertyType == SerializedPropertyType.Enum) prop.intValue = (int)v;
                    else prop.floatValue = v;
                }
                S("Intensity", 1.1f);
                S("Radius", 0.9f);
                S("DirectLightingStrength", 0.35f);
                S("Downsample", 0);
                S("AfterOpaque", 0);
                S("Source", 1);          // depth + normals
                S("BlurQuality", 0);     // high
                S("Samples", 0);         // high
                so.ApplyModifiedPropertiesWithoutUndo();
                ssao.SetActive(true);
            }
            if (!data.rendererFeatures.Exists(f => f is ScreenSpaceReflectionRendererFeature))
            {
                var ssr = ScriptableObject.CreateInstance<ScreenSpaceReflectionRendererFeature>();
                ssr.name = "ScreenSpaceReflection";
                AssetDatabase.AddObjectToAsset(ssr, data);
                var so = new SerializedObject(data);
                var list = so.FindProperty("m_RendererFeatures");
                var map = so.FindProperty("m_RendererFeatureMap");
                list.arraySize++;
                list.GetArrayElementAtIndex(list.arraySize - 1).objectReferenceValue = ssr;
                map.arraySize++;
                AssetDatabase.TryGetGUIDAndLocalFileIdentifier(ssr, out _, out long id);
                map.GetArrayElementAtIndex(map.arraySize - 1).longValue = id;
                so.ApplyModifiedPropertiesWithoutUndo();
            }
            data.SetDirty();
            EditorUtility.SetDirty(data);
            AssetDatabase.SaveAssetIfDirty(data);
        }

        static Cubemap Sky(string path)
        {
            var imp = (TextureImporter)AssetImporter.GetAtPath(path);
            if (imp.textureShape != TextureImporterShape.TextureCube)
            {
                imp.textureShape = TextureImporterShape.TextureCube;
                imp.generateCubemap = TextureImporterGenerateCubemap.AutoCubemap;
                imp.mipmapEnabled = true;
                imp.SaveAndReimport();
            }
            return AssetDatabase.LoadAssetAtPath<Cubemap>(path);
        }

        public static Light Setup(bool overcast = false, float sunYaw = 232f, float sunPitch = 38f)
        {
            // sky
            var skyMat = new Material(Shader.Find("Skybox/Cubemap"));
            skyMat.SetTexture("_Tex", Sky(overcast ? HdriOvercast : HdriDay));
            skyMat.SetFloat("_Exposure", overcast ? 1.0f : 0.9f);
            skyMat.SetFloat("_Rotation", 40f);
            Directory.CreateDirectory("Assets/DNWM/Materials");
            AssetDatabase.DeleteAsset("Assets/DNWM/Materials/Sky.mat");
            AssetDatabase.CreateAsset(skyMat, "Assets/DNWM/Materials/Sky.mat");
            RenderSettings.skybox = skyMat;
            RenderSettings.ambientMode = AmbientMode.Skybox;
            RenderSettings.ambientIntensity = 1.0f;
            RenderSettings.defaultReflectionMode = DefaultReflectionMode.Custom;
            // reflections come from the overcast sky: the clear HDRI's sun disc (huge HDR values) blew out
            // every rough surface facing it as white smears
            RenderSettings.customReflectionTexture = Sky(HdriOvercast);
            RenderSettings.reflectionIntensity = 0.8f;
            // light atmospheric haze (Puget Sound air), kept subtle for the iso camera
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogColor = overcast ? new Color(0.66f, 0.7f, 0.74f) : new Color(0.68f, 0.76f, 0.84f);
            // the iso camera sits 300-900 m from the ground: haze only on the far city
            RenderSettings.fogStartDistance = 900f;
            RenderSettings.fogEndDistance = 6000f;

            // sun (late-September afternoon, from the south-west)
            var sunGo = new GameObject("Sun");
            var sun = sunGo.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = overcast ? new Color(0.92f, 0.94f, 1f) : new Color(1f, 0.93f, 0.82f);
            sun.intensity = overcast ? 1.1f : 1.7f;
            sun.shadows = LightShadows.Soft;
            sun.shadowStrength = overcast ? 0.55f : 0.9f;
            sunGo.transform.rotation = Quaternion.Euler(sunPitch, sunYaw, 0);
            var add = sunGo.AddComponent<UniversalAdditionalLightData>();
            add.usePipelineSettings = true;
            RenderSettings.sun = sun;

            // post-processing
            var profile = ScriptableObject.CreateInstance<VolumeProfile>();
            var ton = profile.Add<Tonemapping>(true);
            ton.mode.value = TonemappingMode.ACES;
            var bloom = profile.Add<Bloom>(true);
            bloom.threshold.value = 1.1f;
            bloom.intensity.value = 0.35f;
            bloom.scatter.value = 0.65f;
            var ca = profile.Add<ColorAdjustments>(true);
            ca.postExposure.value = overcast ? 0.25f : 0.1f;
            ca.contrast.value = 12f;
            ca.saturation.value = overcast ? -8f : 2f;
            var wb = profile.Add<WhiteBalance>(true);
            wb.temperature.value = overcast ? -6f : 4f;
            var smh = profile.Add<ShadowsMidtonesHighlights>(true);
            smh.shadows.value = new Vector4(0.96f, 0.98f, 1.06f, 0f);
            smh.highlights.value = new Vector4(1.04f, 1.01f, 0.97f, 0f);
            var ssrv = profile.Add<ScreenSpaceReflectionVolumeSettings>(true);
            ssrv.mode.Override(ScreenSpaceReflectionVolumeSettings.ReflectionMode.OpaquesOnly);
            ssrv.reflectionStrength.Override(1f);
            ssrv.minimumSmoothness.Override(0.35f);
            ssrv.smoothnessFadeStart.Override(0.5f);
            var vig = profile.Add<Vignette>(true);
            vig.intensity.value = 0.22f;
            vig.smoothness.value = 0.5f;
            AssetDatabase.DeleteAsset("Assets/DNWM/Settings/CityVolume.asset");
            Directory.CreateDirectory("Assets/DNWM/Settings");
            AssetDatabase.CreateAsset(profile, "Assets/DNWM/Settings/CityVolume.asset");
            foreach (var c in profile.components) AssetDatabase.AddObjectToAsset(c, profile);
            var volGo = new GameObject("Global Volume");
            var vol = volGo.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;
            DynamicGI.UpdateEnvironment();
            return sun;
        }

        /// <summary>Isometric game camera matching the Spark draft (pitch 48, yaw 45), perspective with a narrow FOV.</summary>
        public static Camera GameCamera(Vector3 target, float distance = 42f)
        {
            var go = new GameObject("Main Camera");
            go.tag = "MainCamera";
            var cam = go.AddComponent<Camera>();
            cam.fieldOfView = 30f;
            cam.nearClipPlane = 0.5f;
            cam.farClipPlane = 1500f;
            cam.allowHDR = true;
            cam.allowMSAA = true;
            var data = go.AddComponent<UniversalAdditionalCameraData>();
            data.renderPostProcessing = true;
            data.antialiasing = AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            data.antialiasingQuality = AntialiasingQuality.High;
            go.AddComponent<AudioListener>();
            var iso = go.AddComponent<DNWM.IsoViewCamera>();
            iso.target = target;
            iso.distance = distance;
            iso.Apply();
            return cam;
        }

        public static void ReflectionProbe(Vector3 center, Vector3 size, string name)
        {
            var go = new GameObject(name);
            go.transform.position = center;
            var p = go.AddComponent<ReflectionProbe>();
            p.mode = ReflectionProbeMode.Realtime;
            p.refreshMode = ReflectionProbeRefreshMode.OnAwake;
            p.timeSlicingMode = ReflectionProbeTimeSlicingMode.IndividualFaces;
            p.size = size;
            p.resolution = 256;
            p.boxProjection = false;
            p.hdr = true;
            p.importance = 1;
        }
    }
}
