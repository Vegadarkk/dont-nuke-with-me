using System.Collections.Generic;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace DNWM.EditorTools
{
    // Converts imported built-in pipeline materials (Standard, Standard Specular, Autodesk Interactive,
    // Mobile and Legacy diffuse) to URP Lit, keeping their textures and colours.
    // Batch: -executeMethod DNWM.EditorTools.MaterialFix.Batch
    public static class MaterialFix
    {
        static readonly HashSet<string> Convertible = new HashSet<string>
        {
            "Standard", "Standard (Specular setup)", "Autodesk Interactive", "Mobile/Diffuse", "Mobile/Bumped Diffuse",
            "Mobile/VertexLit (Only Directional Lights)", "Legacy Shaders/Diffuse", "Legacy Shaders/Bumped Diffuse",
            "Legacy Shaders/Specular", "Legacy Shaders/Bumped Specular", "Legacy Shaders/Transparent/Cutout/Diffuse",
            "Legacy Shaders/Transparent/Cutout/Bumped Diffuse", "Legacy Shaders/Transparent/Diffuse", "Legacy Shaders/VertexLit",
            "Nature/Tree Soft Occlusion Bark", "Nature/Tree Soft Occlusion Leaves",
            "LowPolyShaders/LowPolyPBRShader", "LowPolyShaders/LowPolyUnlitShader", "Custom/FoliageShader",
        };

        [MenuItem("DNWM/Convert Imported Materials To URP")]
        public static void Run()
        {
            var lit = Shader.Find("Universal Render Pipeline/Lit");
            int n = 0;
            foreach (var guid in AssetDatabase.FindAssets("t:Material"))
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                if (!path.StartsWith("Assets/") || path.StartsWith("Assets/DNWM") || path.StartsWith("Assets/TextMesh Pro")) continue;
                var m = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (m == null || m.shader == null) continue;
                var sn = m.shader.name;
                bool broken = sn == "Hidden/InternalErrorShader" || sn.StartsWith("HDRP/") || sn.Contains("Tree Creator")
                    || (sn == "Universal Render Pipeline/Lit" && m.GetTexture("_BaseMap") == null && SavedTex(m, "_BaseColorMap", "_MainTex") != null);
                if (!Convertible.Contains(sn) && !broken) continue;
                Convert(m, sn, lit);
                EditorUtility.SetDirty(m);
                n++;
            }
            AssetDatabase.SaveAssets();
            Debug.Log("[DNWM] converted materials: " + n);
        }

        public static void Batch()
        {
            Run();
            EditorApplication.Exit(0);
        }

        // Reads the material's serialized texture slots, which survive a missing or switched shader.
        static Texture SavedTex(Material m, params string[] names)
        {
            var so = new SerializedObject(m);
            var envs = so.FindProperty("m_SavedProperties.m_TexEnvs");
            foreach (var n in names)
                for (int i = 0; i < envs.arraySize; i++)
                {
                    var e = envs.GetArrayElementAtIndex(i);
                    if (e.FindPropertyRelative("first").stringValue != n) continue;
                    var t = e.FindPropertyRelative("second.m_Texture").objectReferenceValue as Texture;
                    if (t != null) return t;
                }
            return null;
        }

        static float SavedFloat(Material m, string name, float fallback)
        {
            var so = new SerializedObject(m);
            var fl = so.FindProperty("m_SavedProperties.m_Floats");
            for (int i = 0; i < fl.arraySize; i++)
            {
                var e = fl.GetArrayElementAtIndex(i);
                if (e.FindPropertyRelative("first").stringValue == name) return e.FindPropertyRelative("second").floatValue;
            }
            return fallback;
        }

        static Texture Tex(Material m, params string[] names)
        {
            foreach (var n in names) if (m.HasProperty(n) && m.GetTexture(n) != null) return m.GetTexture(n);
            return SavedTex(m, names);
        }

        static void Convert(Material m, string from, Shader lit)
        {
            var main = Tex(m, "_MainTex", "_BaseMap", "_BaseColorMap", "_Albedo", "_AlbedoMap", "_Diffuse");
            var mainST = m.HasProperty("_MainTex") ? new Vector4(m.mainTextureScale.x, m.mainTextureScale.y, m.mainTextureOffset.x, m.mainTextureOffset.y) : new Vector4(1, 1, 0, 0);
            var color = m.HasProperty("_Color") ? m.GetColor("_Color") : Color.white;
            var normal = Tex(m, "_BumpMap", "_NormalMap", "_Normal");
            if (!m.HasProperty("_Color") && SavedTex(m, "_BaseColorMap") != null) color = Color.white;
            var bumpScale = m.HasProperty("_BumpScale") ? m.GetFloat("_BumpScale") : 1f;
            var metalMap = Tex(m, "_MetallicGlossMap", "_MetallicMap");
            var specMap = Tex(m, "_SpecGlossMap", "_SpecularMap");
            var occ = Tex(m, "_OcclusionMap", "_AO");
            var emisMap = Tex(m, "_EmissionMap");
            var emis = m.HasProperty("_EmissionColor") ? m.GetColor("_EmissionColor") : Color.black;
            var metallic = m.HasProperty("_Metallic") ? m.GetFloat("_Metallic") : 0f;
            var gloss = m.HasProperty("_Glossiness") ? m.GetFloat("_Glossiness") : (m.HasProperty("_Shininess") ? m.GetFloat("_Shininess") * 0.5f : 0.3f);
            var glossScale = m.HasProperty("_GlossMapScale") ? m.GetFloat("_GlossMapScale") : gloss;
            float mode = m.HasProperty("_Mode") ? m.GetFloat("_Mode") : 0f;
            var lname = m.name.ToLowerInvariant();
            bool cutout = from.Contains("Cutout") || from.Contains("Leaves") || mode == 1f || SavedFloat(m, "_AlphaCutoffEnable", 0f) > 0.5f
                || lname.Contains("leaf") || lname.Contains("leaves") || lname.Contains("foliage") || lname.Contains("branch") || lname.Contains("needle");
            bool transparent = (from.Contains("Transparent") && !cutout) || mode >= 2f;
            var cutoff = m.HasProperty("_Cutoff") ? m.GetFloat("_Cutoff") : 0.5f;
            bool spec = from.Contains("Specular");

            m.shader = lit;
            if (main) m.SetTexture("_BaseMap", main);
            m.SetTextureScale("_BaseMap", new Vector2(mainST.x, mainST.y));
            m.SetTextureOffset("_BaseMap", new Vector2(mainST.z, mainST.w));
            m.SetColor("_BaseColor", color);
            if (normal) { m.SetTexture("_BumpMap", normal); m.SetFloat("_BumpScale", bumpScale); m.EnableKeyword("_NORMALMAP"); }
            if (spec)
            {
                m.SetFloat("_WorkflowMode", 0f);
                if (specMap) { m.SetTexture("_SpecGlossMap", specMap); m.EnableKeyword("_METALLICSPECGLOSSMAP"); }
                m.EnableKeyword("_SPECULAR_SETUP");
            }
            else
            {
                m.SetFloat("_WorkflowMode", 1f);
                m.SetFloat("_Metallic", metallic);
                if (metalMap) { m.SetTexture("_MetallicGlossMap", metalMap); m.EnableKeyword("_METALLICSPECGLOSSMAP"); }
            }
            m.SetFloat("_Smoothness", metalMap || specMap ? glossScale : gloss);
            if (occ) { m.SetTexture("_OcclusionMap", occ); m.EnableKeyword("_OCCLUSIONMAP"); }
            if (emisMap || emis.maxColorComponent > 0.01f)
            {
                if (emisMap) m.SetTexture("_EmissionMap", emisMap);
                m.SetColor("_EmissionColor", emis);
                m.EnableKeyword("_EMISSION");
                m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.BakedEmissive;
            }
            if (cutout)
            {
                m.SetFloat("_AlphaClip", 1f);
                m.SetFloat("_Cutoff", cutoff);
                m.EnableKeyword("_ALPHATEST_ON");
                m.SetFloat("_Cull", (float)CullMode.Off);
                m.renderQueue = (int)RenderQueue.AlphaTest;
            }
            else if (transparent)
            {
                m.SetFloat("_Surface", 1f);
                m.SetFloat("_Blend", 0f);
                m.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
                m.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
                m.SetFloat("_ZWrite", 0f);
                m.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                m.renderQueue = (int)RenderQueue.Transparent;
            }
        }
    }
}
