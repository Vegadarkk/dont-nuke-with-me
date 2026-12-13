// Material library for the map builders: URP Lit materials from the CC0 Poly Haven texture sets
// (Assets/DNWM/PolyHaven/Textures/<set>/<set>_diff.jpg, _nor_gl.jpg, _ms.png, _ao.png) plus plain,
// glass and emissive materials. Meshes use world-metre UVs, so a material's tiling = 1 / tile size in metres.
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace DNWM.EditorTools
{
    public static class Mats
    {
        const string TexRoot = "Assets/DNWM/PolyHaven/Textures/";
        const string OutRoot = "Assets/DNWM/Materials/";
        static readonly Dictionary<string, Material> Cache = new Dictionary<string, Material>();
        static Shader lit;

        static Shader Lit => lit ? lit : (lit = Shader.Find("Universal Render Pipeline/Lit"));

        public static void Reset() => Cache.Clear();

        // Fix importer settings of every Poly Haven texture set once (normal maps, linear masks, aniso).
        public static void PrepareTextures()
        {
            AssetDatabase.StartAssetEditing();
            try
            {
                foreach (var guid in AssetDatabase.FindAssets("t:Texture2D", new[] { "Assets/DNWM/PolyHaven" }))
                {
                    var path = AssetDatabase.GUIDToAssetPath(guid);
                    var imp = AssetImporter.GetAtPath(path) as TextureImporter;
                    if (imp == null) continue;
                    var file = Path.GetFileNameWithoutExtension(path).ToLowerInvariant();
                    bool changed = false;
                    bool isNormal = file.Contains("_nor_gl");
                    bool isLinear = file.EndsWith("_ms") || file.EndsWith("_ao") || file.Contains("_rough") ||
                                    file.Contains("_metal") || file.Contains("_alpha") || file.Contains("_opacity") ||
                                    file.Contains("_mask");
                    if (isNormal && imp.textureType != TextureImporterType.NormalMap)
                    {
                        imp.textureType = TextureImporterType.NormalMap;
                        changed = true;
                    }
                    if (!isNormal && isLinear && imp.sRGBTexture)
                    {
                        imp.sRGBTexture = false;
                        changed = true;
                    }
                    if (imp.anisoLevel < 8)
                    {
                        imp.anisoLevel = 8;
                        changed = true;
                    }
                    if (imp.maxTextureSize != 2048)
                    {
                        imp.maxTextureSize = 2048;
                        changed = true;
                    }
                    if (file.Contains("leaves_diff") || file.Contains("twig_diff") || file.Contains("opacity"))
                    {
                        if (!imp.alphaIsTransparency)
                        {
                            imp.alphaIsTransparency = true;
                            changed = true;
                        }
                    }
                    if (changed) imp.SaveAndReimport();
                }
            }
            finally
            {
                AssetDatabase.StopAssetEditing();
            }
        }

        static Material Save(Material m, string name)
        {
            Directory.CreateDirectory(OutRoot);
            var path = OutRoot + name + ".mat";
            var existing = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (existing != null)
            {
                existing.shader = m.shader;
                existing.CopyPropertiesFromMaterial(m);
                existing.shaderKeywords = m.shaderKeywords;
                EditorUtility.SetDirty(existing);
                Object.DestroyImmediate(m);
                return existing;
            }
            AssetDatabase.CreateAsset(m, path);
            return m;
        }

        static Texture2D Tex(string path) => AssetDatabase.LoadAssetAtPath<Texture2D>(path);

        /// <summary>Poly Haven PBR set. tileM = metres covered by one texture repeat.</summary>
        public static Material PBR(string set, float tileM, Color tint, float smooth = 1f, float normal = 1f,
            string variant = "")
        {
            var key = $"{set}_{tileM:0.##}_{ColorUtility.ToHtmlStringRGB(tint)}_{smooth:0.##}{variant}";
            if (Cache.TryGetValue(key, out var cached)) return cached;
            var dir = TexRoot + set + "/" + set;
            var m = new Material(Lit) { name = key };
            m.SetTexture("_BaseMap", Tex(dir + "_diff.jpg"));
            m.SetColor("_BaseColor", tint);
            var nrm = Tex(dir + "_nor_gl.jpg");
            if (nrm)
            {
                m.SetTexture("_BumpMap", nrm);
                m.SetFloat("_BumpScale", normal);
                m.EnableKeyword("_NORMALMAP");
            }
            var ms = Tex(dir + "_ms.png");
            if (ms)
            {
                m.SetTexture("_MetallicGlossMap", ms);
                m.SetFloat("_SmoothnessTextureChannel", 0);
                m.SetFloat("_Smoothness", smooth);
                m.EnableKeyword("_METALLICSPECGLOSSMAP");
            }
            var ao = Tex(dir + "_ao.png");
            if (ao)
            {
                m.SetTexture("_OcclusionMap", ao);
                m.SetFloat("_OcclusionStrength", 1f);
                m.EnableKeyword("_OCCLUSIONMAP");
            }
            var s = new Vector2(1f / tileM, 1f / tileM);
            m.SetTextureScale("_BaseMap", s);
            m.enableInstancing = true;
            return Cache[key] = Save(m, "PH_" + Sanitize(key));
        }

        public static Material Plain(string name, Color c, float smooth = 0.3f, float metal = 0f)
        {
            var key = "plain_" + name;
            if (Cache.TryGetValue(key, out var cached)) return cached;
            var m = new Material(Lit) { name = name };
            m.SetColor("_BaseColor", c);
            m.SetFloat("_Smoothness", smooth);
            m.SetFloat("_Metallic", metal);
            m.enableInstancing = true;
            return Cache[key] = Save(m, "M_" + Sanitize(name));
        }

        public static Material Emissive(string name, Color baseC, Color emission, float intensity)
        {
            var key = "emis_" + name;
            if (Cache.TryGetValue(key, out var cached)) return cached;
            var m = new Material(Lit) { name = name };
            m.SetColor("_BaseColor", baseC);
            m.SetFloat("_Smoothness", 0.6f);
            m.SetColor("_EmissionColor", emission * intensity);
            m.EnableKeyword("_EMISSION");
            m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            return Cache[key] = Save(m, "E_" + Sanitize(name));
        }

        /// <summary>Opaque, reflective window glass (reads well from the iso camera, no sorting issues).</summary>
        public static Material Glass(string name, Color c, float smooth = 0.95f, float metal = 0.15f) =>
            Plain("Glass_" + name, c, smooth, metal);

        /// <summary>See-through glass for shop fronts (transparent surface, premultiplied).</summary>
        public static Material ClearGlass(string name, Color c)
        {
            var key = "clear_" + name;
            if (Cache.TryGetValue(key, out var cached)) return cached;
            var m = new Material(Lit) { name = name };
            m.SetColor("_BaseColor", c);
            m.SetFloat("_Smoothness", 0.97f);
            m.SetFloat("_Metallic", 0f);
            m.SetFloat("_Surface", 1);
            m.SetFloat("_Blend", 1); // premultiply keeps reflections
            m.SetFloat("_SrcBlend", (float)BlendMode.One);
            m.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
            m.SetFloat("_SrcBlendAlpha", (float)BlendMode.One);
            m.SetFloat("_DstBlendAlpha", (float)BlendMode.OneMinusSrcAlpha);
            m.SetFloat("_ZWrite", 0);
            m.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            m.EnableKeyword("_ALPHAPREMULTIPLY_ON");
            m.renderQueue = (int)RenderQueue.Transparent;
            m.SetOverrideTag("RenderType", "Transparent");
            return Cache[key] = Save(m, "G_" + Sanitize(name));
        }

        /// <summary>Alpha-clipped two-sided card (leaves, fences, signs with cut-outs).</summary>
        public static Material Cutout(string name, Texture2D albedo, Texture2D alphaTex, Texture2D normal, Color tint,
            float cutoff = 0.4f)
        {
            var key = "cut_" + name;
            if (Cache.TryGetValue(key, out var cached)) return cached;
            var m = new Material(Lit) { name = name };
            m.SetTexture("_BaseMap", albedo);
            m.SetColor("_BaseColor", tint);
            m.SetFloat("_AlphaClip", 1);
            m.SetFloat("_Cutoff", cutoff);
            m.EnableKeyword("_ALPHATEST_ON");
            m.SetFloat("_Cull", 0);
            m.SetFloat("_Smoothness", 0.25f);
            if (normal)
            {
                m.SetTexture("_BumpMap", normal);
                m.EnableKeyword("_NORMALMAP");
            }
            m.renderQueue = (int)RenderQueue.AlphaTest;
            m.SetOverrideTag("RenderType", "TransparentCutout");
            m.enableInstancing = true;
            return Cache[key] = Save(m, "C_" + Sanitize(name));
        }

        static string Sanitize(string s)
        {
            foreach (var c in Path.GetInvalidFileNameChars()) s = s.Replace(c, '_');
            return s.Replace('.', '_');
        }

        // ---- Shared palette (named so every builder uses the same look) ----
        // cracked, sun-bleached grey asphalt (Poly Haven asphalt_02), the look of Tacoma residential streets
        public static Material Asphalt => PBR("asphalt_02", 6f, new Color(0.9f, 0.9f, 0.9f), 0.45f);
        public static Material AsphaltWorn => PBR("worn_asphalt", 5f, new Color(0.85f, 0.85f, 0.85f), 0.5f);
        // 1.5 m poured concrete panels
        public static Material Sidewalk => PBR("acg_pavingstones002", 6f, new Color(0.95f, 0.95f, 0.94f), 0.3f);
        public static Material Curb => PBR("concrete_floor_02", 2f, new Color(0.85f, 0.85f, 0.83f), 0.5f);
        public static Material Concrete => PBR("concrete_pavement", 4f, Color.white, 0.5f);
        public static Material Grass => PBR("leafy_grass", 4f, new Color(0.82f, 0.9f, 0.78f), 0.5f);
        public static Material Dirt => PBR("forest_floor", 4f, Color.white, 0.5f);
        public static Material Gravel => PBR("gravel_road", 4f, Color.white, 0.5f);
        public static Material RoofGravel => PBR("acg_concrete034", 6f, new Color(0.92f, 0.92f, 0.9f), 0.15f);
        public static Material Shingles => PBR("grey_roof_01", 3f, new Color(0.7f, 0.7f, 0.72f), 0.5f);
        public static Material Corrugated => PBR("corrugated_iron_02", 3f, Color.white, 0.8f);
        public static Material RustyMetal => PBR("rusty_metal_02", 2f, Color.white, 0.7f);
        public static Material MetalPlate => PBR("metal_plate", 2f, Color.white, 0.8f);
        public static Material Paint(string name, Color c) => Plain("Paint_" + name, c, 0.35f);
        public static Material Trim => Plain("Trim_Stone", new Color(0.78f, 0.76f, 0.72f), 0.25f);
        public static Material TrimDark => Plain("Trim_Dark", new Color(0.16f, 0.16f, 0.17f), 0.35f, 0.2f);
        public static Material Frame => Plain("Window_Frame", new Color(0.12f, 0.12f, 0.13f), 0.45f, 0.4f);
        public static Material FrameWhite => Plain("Window_Frame_White", new Color(0.86f, 0.86f, 0.83f), 0.4f);
        public static Material RoadPaintWhite => Plain("RoadPaint_White", new Color(0.88f, 0.88f, 0.86f), 0.3f);
        public static Material RoadPaintYellow => Plain("RoadPaint_Yellow", new Color(0.92f, 0.72f, 0.12f), 0.3f);
        public static Material WindowDark => Glass("Dark", new Color(0.06f, 0.08f, 0.1f));
        public static Material WindowBlue => Glass("Blue", new Color(0.09f, 0.13f, 0.17f));
        public static Material WindowWarm => Emissive("Window_Lit", new Color(0.3f, 0.25f, 0.18f),
            new Color(1f, 0.78f, 0.5f), 1.6f);
        public static Material Blinds => Plain("Window_Blinds", new Color(0.72f, 0.7f, 0.64f), 0.2f);
        public static Material ShopGlass => ClearGlass("Shop", new Color(0.12f, 0.16f, 0.18f, 0.28f));
        public static Material ShopInterior => Emissive("Shop_Interior", new Color(0.55f, 0.52f, 0.47f),
            new Color(1f, 0.92f, 0.8f), 0.55f);
    }
}
