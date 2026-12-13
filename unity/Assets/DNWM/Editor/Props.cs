// Poly Haven CC0 models (Assets/DNWM/PolyHaven/Models/<id>/<id>.fbx + textures/) turned into URP prefabs.
// Materials are rebuilt from the texture naming convention (<name>_diff_1k, _nor_gl_1k) so every prop
// renders with albedo + normal map in URP; roughness/metal come from simple per-model defaults.
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;

namespace DNWM.EditorTools
{
    public static class Props
    {
        const string ModelRoot = "Assets/DNWM/PolyHaven/Models/";
        const string Out = "Assets/DNWM/Generated/Props";
        static readonly Dictionary<string, GameObject> cache = new Dictionary<string, GameObject>();

        public static void Reset()
        {
            cache.Clear();
            Directory.CreateDirectory(Out);
        }

        public static void PrepareModels()
        {
            AssetDatabase.StartAssetEditing();
            try
            {
                foreach (var dir in Directory.GetDirectories(ModelRoot))
                {
                    var id = Path.GetFileName(dir);
                    var path = ModelRoot + id + "/" + id + ".fbx";
                    if (AssetImporter.GetAtPath(path) is ModelImporter mi)
                    {
                        bool ch = false;
                        if (mi.importAnimation) { mi.importAnimation = false; ch = true; }
                        if (mi.importCameras || mi.importLights) { mi.importCameras = false; mi.importLights = false; ch = true; }
                        if (ch) mi.SaveAndReimport();
                    }
                    foreach (var t in Directory.GetFiles(dir + "/textures"))
                    {
                        if (t.EndsWith(".meta")) continue;
                        var tp = t.Replace('\\', '/');
                        if (!(AssetImporter.GetAtPath(tp) is TextureImporter ti)) continue;
                        var f = Path.GetFileNameWithoutExtension(tp);
                        bool c2 = false;
                        if (f.Contains("_nor_gl") && ti.textureType != TextureImporterType.NormalMap) { ti.textureType = TextureImporterType.NormalMap; c2 = true; }
                        if ((f.Contains("_rough") || f.Contains("_metal") || f.Contains("_opacity") || f.Contains("_alpha")) && ti.sRGBTexture) { ti.sRGBTexture = false; c2 = true; }
                        if (c2) ti.SaveAndReimport();
                    }
                }
            }
            finally
            {
                AssetDatabase.StopAssetEditing();
            }
        }

        static Texture2D FindTex(string id, string matName, string kind)
        {
            var dir = ModelRoot + id + "/textures/";
            if (!Directory.Exists(dir)) return null;
            var files = Directory.GetFiles(dir).Where(f => !f.EndsWith(".meta")).Select(f => f.Replace('\\', '/')).ToList();
            string norm = matName.ToLowerInvariant().Replace(" ", "_");
            // most specific first: <id>_<part>_kind, then <matname>_kind, then <id>_kind
            var cands = files.Where(f => Path.GetFileNameWithoutExtension(f).ToLowerInvariant().Contains("_" + kind + "_")).ToList();
            var best = cands.FirstOrDefault(f => Path.GetFileNameWithoutExtension(f).ToLowerInvariant().StartsWith(norm + "_" + kind))
                       ?? cands.FirstOrDefault(f => norm.Length > 2 && Path.GetFileNameWithoutExtension(f).ToLowerInvariant().Contains(norm.Replace(id.ToLowerInvariant() + "_", "")))
                       ?? cands.FirstOrDefault(f => Path.GetFileNameWithoutExtension(f).ToLowerInvariant() == (id + "_" + kind + "_1k").ToLowerInvariant())
                       ?? cands.FirstOrDefault();
            return best == null ? null : AssetDatabase.LoadAssetAtPath<Texture2D>(best);
        }

        static Material MaterialFor(string id, string slot, float smooth, float metal)
        {
            var key = id + "__" + slot;
            var path = "Assets/DNWM/Materials/Props/" + key.Replace(' ', '_').Replace('.', '_') + ".mat";
            var existing = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (existing) return existing;
            Directory.CreateDirectory("Assets/DNWM/Materials/Props");
            var m = new Material(Shader.Find("Universal Render Pipeline/Lit")) { name = key };
            // cut-out plants: diffuse with the alpha mask merged in (tools: <id>_diffa_2k.png)
            var diff = FindTex(id, slot, "diffa") ?? FindTex(id, slot, "diff");
            if (diff) m.SetTexture("_BaseMap", diff);
            var nor = FindTex(id, slot, "nor_gl");
            if (nor)
            {
                m.SetTexture("_BumpMap", nor);
                m.EnableKeyword("_NORMALMAP");
            }
            var alpha = FindTex(id, slot, "alpha");
            if (alpha != null || slot.ToLowerInvariant().Contains("leaf") || slot.ToLowerInvariant().Contains("leaves"))
            {
                m.SetFloat("_AlphaClip", 1);
                m.SetFloat("_Cutoff", 0.4f);
                m.EnableKeyword("_ALPHATEST_ON");
                m.SetFloat("_Cull", 0);
                m.renderQueue = 2450;
            }
            m.SetFloat("_Smoothness", smooth);
            m.SetFloat("_Metallic", metal);
            m.enableInstancing = true;
            AssetDatabase.CreateAsset(m, path);
            return m;
        }

        /// <summary>URP prefab of a Poly Haven model. smooth/metal are defaults for slots without maps.</summary>
        public static GameObject Prefab(string id, float smooth = 0.35f, float metal = 0f)
        {
            if (cache.TryGetValue(id, out var p) && p) return p;
            var prefabPath = Out + "/" + id + ".prefab";
            var model = AssetDatabase.LoadAssetAtPath<GameObject>(ModelRoot + id + "/" + id + ".fbx");
            if (model == null)
            {
                Debug.LogWarning("Missing model " + id);
                return null;
            }
            var inst = (GameObject)Object.Instantiate(model);
            inst.name = id;
            foreach (var r in inst.GetComponentsInChildren<Renderer>())
            {
                var mats = r.sharedMaterials;
                var mf = r.GetComponent<MeshFilter>();
                for (int i = 0; i < mats.Length; i++)
                {
                    string slot = mats[i] ? mats[i].name : (mf && mf.sharedMesh ? mf.sharedMesh.name : id);
                    mats[i] = MaterialFor(id, slot, smooth, metal);
                }
                if (mats.Length == 0) mats = new[] { MaterialFor(id, r.name, smooth, metal) };
                r.sharedMaterials = mats;
            }
            var prefab = PrefabUtility.SaveAsPrefabAsset(inst, prefabPath);
            Object.DestroyImmediate(inst);
            return cache[id] = prefab;
        }

        public static GameObject Place(string id, Vector3 pos, float yaw, Transform parent, float scale = 1f,
            float smooth = 0.35f, float metal = 0f)
        {
            var pf = Prefab(id, smooth, metal);
            if (pf == null) return null;
            var go = (GameObject)PrefabUtility.InstantiatePrefab(pf, parent);
            go.transform.SetPositionAndRotation(pos, Quaternion.Euler(0, yaw, 0));
            go.transform.localScale = Vector3.one * scale;
            GameObjectUtility.SetStaticEditorFlags(go, StaticEditorFlags.BatchingStatic | StaticEditorFlags.OccludeeStatic);
            return go;
        }

        /// <summary>World-space bounds of a prefab (for checking import scale).</summary>
        public static Bounds BoundsOf(GameObject prefab)
        {
            var rs = prefab.GetComponentsInChildren<Renderer>();
            if (rs.Length == 0) return new Bounds();
            var b = rs[0].bounds;
            foreach (var r in rs) b.Encapsulate(r.bounds);
            return b;
        }
    }
}
