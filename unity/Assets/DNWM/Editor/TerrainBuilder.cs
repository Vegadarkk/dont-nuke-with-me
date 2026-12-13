// Real-scale Tacoma terrain (1 unit = 1 m) from the USGS 3DEP 2 m DEM, 10.24 x 10.24 km around the Lincoln District.
// World origin = S 38th St & S Yakima Ave; x east, z north, y = elevation above sea level.
// Ground textures follow the real land cover rasterized from OpenStreetMap (tools/landcover.py), with downloaded
// PBR terrain layers (Terrain Textures FREE). Trees: downloaded models placed on mapped woods, steep gulches,
// OSM street trees and residential yards.
// Batch: -executeMethod DNWM.EditorTools.TerrainBuilder.BatchBuild
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace DNWM.EditorTools
{
    public static class TerrainBuilder
    {
        public const string ScenePath = "Assets/DNWM/Scenes/Tacoma.unity";
        const string DemPath = "C:/AI/datasets/usgs-3dep/tacoma_10km_2m_s2n.f32";
        const string CoverPath = "C:/AI/datasets/osm/tacoma_landcover_2p5m.u8";
        const string OsmPath = "C:/AI/datasets/osm/tacoma_local.json";
        const int DemN = 5120;
        const float DemCell = 2f;
        const int CoverN = 4096;
        const float CoverCell = 2.5f;
        // world position of DEM pixel (0,0) (south-west corner)
        public static readonly Vector2 DemOrigin = new Vector2(-4079f, -4559f);
        const int Tiles = 4;
        const float TileSize = 2560f;
        const int HeightRes = 1025, AlphaRes = 1024;
        public const float BaseY = -20f, HeightRange = 200f;
        const string DataDir = "Assets/DNWM/Generated/Terrain";
        const string VegDir = "Assets/DNWM/Generated/Vegetation";

        // land cover classes (tools/landcover.py)
        const byte Lawn = 0, Meadow = 1, Forest = 2, Soil = 3, Sand = 4, Asphalt = 5, Gravel = 6, Building = 8, Water = 255;
        // terrain layer slots
        const int LLawn = 0, LMeadow = 1, LForest = 2, LSoil = 3, LSand = 4, LAsphalt = 5, LGravel = 6, LRock = 7;

        static float[] dem;
        static byte[] cover;

        public static float Elevation(float x, float z)
        {
            if (dem == null) LoadDem();
            float px = Mathf.Clamp((x - DemOrigin.x) / DemCell, 0, DemN - 1.001f);
            float pz = Mathf.Clamp((z - DemOrigin.y) / DemCell, 0, DemN - 1.001f);
            int ix = (int)px, iz = (int)pz;
            float fx = px - ix, fz = pz - iz;
            float a = dem[iz * DemN + ix], b = dem[iz * DemN + ix + 1];
            float c = dem[(iz + 1) * DemN + ix], d = dem[(iz + 1) * DemN + ix + 1];
            return Mathf.Lerp(Mathf.Lerp(a, b, fx), Mathf.Lerp(c, d, fx), fz);
        }

        public static byte Cover(float x, float z)
        {
            if (cover == null) cover = File.ReadAllBytes(CoverPath);
            int i = Mathf.Clamp((int)((x - DemOrigin.x) / CoverCell), 0, CoverN - 1);
            int j = Mathf.Clamp((int)((z - DemOrigin.y) / CoverCell), 0, CoverN - 1);
            return cover[j * CoverN + i];
        }

        static void LoadDem()
        {
            var bytes = File.ReadAllBytes(DemPath);
            dem = new float[DemN * DemN];
            System.Buffer.BlockCopy(bytes, 0, dem, 0, bytes.Length);
        }

        // slope in degrees from the DEM (central differences over 4 m)
        static float Slope(float x, float z)
        {
            float dx = (Elevation(x + 2, z) - Elevation(x - 2, z)) / 4f;
            float dz = (Elevation(x, z + 2) - Elevation(x, z - 2)) / 4f;
            return Mathf.Atan(Mathf.Sqrt(dx * dx + dz * dz)) * Mathf.Rad2Deg;
        }

        [MenuItem("DNWM/Build Tacoma Terrain")]
        public static void Build()
        {
            Mats.PrepareTextures();
            Env.ConfigurePipeline();
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            Mats.Reset();
            terrainMat = null;
            foreach (var dir in new[] { DataDir, VegDir })
            {
                if (AssetDatabase.IsValidFolder(dir)) AssetDatabase.DeleteAsset(dir);
                Directory.CreateDirectory(dir);
            }
            AssetDatabase.Refresh();

            var env = new GameObject("Environment").transform;
            // afternoon sun from the south-south-west (rays heading north-north-east), side-lighting the iso view
            Env.Setup(false, 20f, 40f).transform.SetParent(env, true);
            GameObject.Find("Global Volume").transform.SetParent(env, true);
            // Puget Sound haze: light at gameplay distances, thick over kilometres
            RenderSettings.fogColor = new Color(0.62f, 0.69f, 0.76f);
            RenderSettings.fogStartDistance = 350f;
            RenderSettings.fogEndDistance = 4500f;

            const string mv = "Assets/MicroVerse-Extras/Terrain Textures/Layers/";
            var layers = new[]
            {
                Layer(mv + "Grass 04.terrainlayer", 4f, Color.white),
                Layer(mv + "Grass 09.terrainlayer", 5f, Color.white),
                Layer(mv + "Leaves 01.terrainlayer", 4f, new Color(0.8f, 0.8f, 0.75f)),
                Layer(mv + "Soil 01.terrainlayer", 4f, Color.white),
                Layer(mv + "Sand 02.terrainlayer", 5f, Color.white),
                PhLayer("asphalt_02", 6f),
                Layer(mv + "Gravel 05.terrainlayer", 4f, Color.white),
                Layer(mv + "Gravel 06.terrainlayer", 6f, Color.white),
            };
            var protos = TreePrototypes();
            var root = new GameObject("Terrain").transform;
            var grid = new Terrain[Tiles, Tiles];
            for (int tz = 0; tz < Tiles; tz++)
            for (int tx = 0; tx < Tiles; tx++)
            {
                EditorUtility.DisplayProgressBar("Tacoma terrain", $"tile {tx},{tz}", (tz * Tiles + tx) / (float)(Tiles * Tiles));
                grid[tx, tz] = Tile(tx, tz, layers, protos, root);
            }
            EditorUtility.ClearProgressBar();
            for (int tz = 0; tz < Tiles; tz++)
            for (int tx = 0; tx < Tiles; tx++)
                grid[tx, tz].SetNeighbors(tx > 0 ? grid[tx - 1, tz] : null, tz < Tiles - 1 ? grid[tx, tz + 1] : null,
                    tx < Tiles - 1 ? grid[tx + 1, tz] : null, tz > 0 ? grid[tx, tz - 1] : null);

            // Puget Sound / Commencement Bay at sea level
            var water = GameObject.CreatePrimitive(PrimitiveType.Plane);
            water.name = "Sea Level Water";
            Object.DestroyImmediate(water.GetComponent<Collider>());
            water.transform.position = new Vector3(DemOrigin.x + 5120f, 0.4f, DemOrigin.y + 5120f);
            water.transform.localScale = new Vector3(1400f, 1f, 1400f);
            water.GetComponent<Renderer>().sharedMaterial = WaterMat();

            var cam = Env.GameCamera(new Vector3(0, Elevation(0, 0), 0), 60f);
            cam.transform.SetParent(env, true);

            EditorSceneManager.SaveScene(scene, ScenePath);
            AssetDatabase.SaveAssets();
            Debug.Log("[DNWM] Tacoma terrain built");
        }

        static Material terrainMat;

        static Material TerrainMat()
        {
            if (terrainMat != null) return terrainMat;
            terrainMat = new Material(Shader.Find("Universal Render Pipeline/Terrain/Lit"));
            AssetDatabase.CreateAsset(terrainMat, DataDir + "/TerrainLit.mat");
            return terrainMat;
        }

        static Material WaterMat()
        {
            var m = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            m.SetColor("_BaseColor", new Color(0.06f, 0.13f, 0.15f));
            m.SetFloat("_Smoothness", 0.93f);
            m.SetFloat("_Metallic", 0f);
            var nrm = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/DNWM/PolyHaven/Textures/water/water_nor_gl.jpg");
            if (nrm != null)
            {
                m.SetTexture("_BumpMap", nrm);
                m.SetTextureScale("_BumpMap", new Vector2(900, 900));
                m.SetFloat("_BumpScale", 0.35f);
                m.EnableKeyword("_NORMALMAP");
            }
            AssetDatabase.CreateAsset(m, DataDir + "/Water_Sound.mat");
            return m;
        }

        // copies a downloaded terrain layer so its tiling and tint can change without touching the pack
        static TerrainLayer Layer(string path, float tile, Color tint)
        {
            var src = AssetDatabase.LoadAssetAtPath<TerrainLayer>(path);
            if (src == null) throw new System.Exception("missing terrain layer " + path);
            var l = Object.Instantiate(src);
            l.tileSize = new Vector2(tile, tile);
            l.diffuseRemapMax = new Vector4(tint.r, tint.g, tint.b, 1f);
            // ground is matte from the iso camera: the packs' mask maps make mirror-like patches in URP, drop them
            l.maskMapTexture = null;
            l.smoothness = 0.04f;
            l.smoothnessSource = TerrainLayerSmoothnessSource.ConstantOnly; // base maps carry alpha = 1, read as full gloss
            l.metallic = 0f;
            AssetDatabase.CreateAsset(l, DataDir + "/Layer_" + Path.GetFileNameWithoutExtension(path).Replace(' ', '_') + ".terrainlayer");
            return l;
        }

        // terrain layer from a downloaded Poly Haven texture set (URP terrain ignores the diffuse remap tint)
        static TerrainLayer PhLayer(string set, float tile)
        {
            var dir = "Assets/DNWM/PolyHaven/Textures/" + set + "/" + set;
            var l = new TerrainLayer
            {
                diffuseTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(dir + "_diff.jpg"),
                normalMapTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(dir + "_nor_gl.jpg"),
                tileSize = new Vector2(tile, tile), smoothness = 0.04f, metallic = 0f,
                smoothnessSource = TerrainLayerSmoothnessSource.ConstantOnly
            };
            if (l.diffuseTexture == null) throw new System.Exception("missing texture " + dir);
            AssetDatabase.CreateAsset(l, DataDir + "/Layer_PH_" + set + ".terrainlayer");
            return l;
        }

        // ---- trees ----

        // groups of tree prototype indices
        static int[] conifers, broadleaf, street;

        static TreePrototype[] TreePrototypes()
        {
            var list = new List<TreePrototype>();
            int[] Add(params string[] paths)
            {
                var idx = new List<int>();
                foreach (var p in paths)
                {
                    var go = Wrap(p);
                    if (go == null) continue;
                    idx.Add(list.Count);
                    list.Add(new TreePrototype { prefab = go, bendFactor = 0.2f });
                }
                return idx.ToArray();
            }
            const string rt = "Assets/Realistic Tree/Prefabs/URP/";
            const string wt = "Assets/World Trees/Northern Woodland/Prefabs/";
            const string pe = "Assets/Polyeler/EssentialNaturePack/Prefabs/";
            // Douglas fir / western red cedar stand-ins (scaled to 25-45 m at placement)
            conifers = Add(rt + "Spruce/Spruce 1.prefab", rt + "Spruce/Spruce 4.prefab", rt + "Spruce/Spruce 8.prefab",
                rt + "Spruce/Spruce 9.prefab", rt + "Spruce/Spruce 10.prefab", pe + "JapaneseCedar.prefab");
            // big-leaf maple / alder / cottonwood stand-ins
            broadleaf = Add(wt + "Aspen_HealthyLarge.prefab", wt + "Elm_HealthyLarge.prefab", wt + "Elm_LushSmall.prefab",
                wt + "Birch_HealthyLarge.prefab", wt + "Hazel_LushLarge.prefab", rt + "Ash/Ash 7.prefab", rt + "Chestnut/Chestnut 6.prefab");
            // street trees and yard trees
            street = Add(pe + "PlaneTree.prefab", wt + "Elm_HealthySmall.prefab", wt + "Hazel_HealthyLarge.prefab", rt + "Ash/Ash 1.prefab");
            return list.ToArray();
        }

        // Terrain trees need the renderers or an LODGroup on the prefab root: wrap each model in one.
        static GameObject Wrap(string path)
        {
            var src = AssetDatabase.LoadAssetAtPath<GameObject>(path);
            if (src == null) { Debug.LogWarning("[DNWM] missing tree " + path); return null; }
            var root = new GameObject(src.name.Replace(' ', '_'));
            var inst = (GameObject)PrefabUtility.InstantiatePrefab(src, root.transform);
            inst.transform.localPosition = Vector3.zero;
            var lod = root.AddComponent<LODGroup>();
            var rs = root.GetComponentsInChildren<Renderer>();
            lod.SetLODs(new[] { new LOD(0.012f, rs) });
            lod.RecalculateBounds();
            var saved = PrefabUtility.SaveAsPrefabAsset(root, $"{VegDir}/{root.name}.prefab");
            Object.DestroyImmediate(root);
            return saved;
        }

        static float NativeHeight(GameObject prefab)
        {
            var rs = prefab.GetComponentsInChildren<Renderer>();
            if (rs.Length == 0) return 10f;
            var b = rs[0].bounds;
            foreach (var r in rs) b.Encapsulate(r.bounds);
            return Mathf.Max(1f, b.size.y);
        }

        static List<Vector2> osmTrees;

        static List<Vector2> OsmTrees()
        {
            if (osmTrees != null) return osmTrees;
            osmTrees = new List<Vector2>();
            var json = File.ReadAllText(OsmPath);
            int k = json.IndexOf("\"trees\"");
            if (k < 0) return osmTrees;
            int start = json.IndexOf('[', k) + 1, depth = 1, i = start;
            var num = new System.Text.StringBuilder();
            var cur = new List<float>();
            for (; i < json.Length && depth > 0; i++)
            {
                char c = json[i];
                if (c == '[') { depth++; cur.Clear(); }
                else if (c == ']')
                {
                    if (num.Length > 0) { cur.Add(float.Parse(num.ToString(), System.Globalization.CultureInfo.InvariantCulture)); num.Clear(); }
                    if (depth == 2 && cur.Count == 2) osmTrees.Add(new Vector2(cur[0], cur[1]));
                    depth--;
                }
                else if (c == ',') { if (num.Length > 0) { cur.Add(float.Parse(num.ToString(), System.Globalization.CultureInfo.InvariantCulture)); num.Clear(); } }
                else if (!char.IsWhiteSpace(c)) num.Append(c);
            }
            return osmTrees;
        }

        static void PlaceTrees(TerrainData td, float x0, float z0, TreePrototype[] protos)
        {
            var heights = new float[protos.Length];
            for (int p = 0; p < protos.Length; p++) heights[p] = NativeHeight(protos[p].prefab);
            var trees = new List<TreeInstance>();
            var rng = new System.Random((int)(x0 * 31 + z0 * 17));
            float R() => (float)rng.NextDouble();

            void Add(float wx, float wz, int[] group, float minH, float maxH)
            {
                if (group.Length == 0) return;
                int p = group[rng.Next(group.Length)];
                float h = Mathf.Lerp(minH, maxH, R() * R());
                float s = h / heights[p];
                trees.Add(new TreeInstance
                {
                    prototypeIndex = p,
                    position = new Vector3((wx - x0) / TileSize, 0, (wz - z0) / TileSize),
                    heightScale = s, widthScale = s * Mathf.Lerp(0.85f, 1.15f, R()),
                    rotation = R() * Mathf.PI * 2f, color = Color.white, lightmapColor = Color.white
                });
            }

            // woods and wooded gulches: 7 m jittered grid, Douglas fir dominant with maples and alders
            const float step = 7f;
            for (float z = z0 + step * 0.5f; z < z0 + TileSize; z += step)
            for (float x = x0 + step * 0.5f; x < x0 + TileSize; x += step)
            {
                float wx = x + (R() - 0.5f) * step * 0.9f, wz = z + (R() - 0.5f) * step * 0.9f;
                var c = Cover(wx, wz);
                float e = Elevation(wx, wz);
                if (e < 1.5f || c == Water || c == Building || c == Asphalt || c == Gravel || c == Sand) continue;
                float slope = Slope(wx, wz);
                bool woods = c == Forest || ((c == Lawn || c == Meadow) && slope > 20f && slope < 50f);
                if (woods)
                {
                    if (R() < 0.12f) continue;
                    if (R() < 0.7f) Add(wx, wz, conifers, 22f, 48f); else Add(wx, wz, broadleaf, 12f, 24f);
                }
                else if (c == Meadow && R() < 0.05f) Add(wx, wz, broadleaf, 8f, 18f);
                else if (c == Lawn && R() < 0.022f && FarFrom(wx, wz, Building, 4f) && FarFrom(wx, wz, Asphalt, 3f))
                {
                    if (R() < 0.3f) Add(wx, wz, conifers, 15f, 35f); else Add(wx, wz, street, 7f, 16f);
                }
            }
            // mapped street trees
            foreach (var t in OsmTrees())
                if (t.x >= x0 && t.x < x0 + TileSize && t.y >= z0 && t.y < z0 + TileSize)
                    Add(t.x, t.y, street, 8f, 15f);
            td.SetTreeInstances(trees.ToArray(), true);
        }

        static bool FarFrom(float x, float z, byte cls, float dist)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = k * Mathf.PI / 4f;
                if (Cover(x + Mathf.Cos(a) * dist, z + Mathf.Sin(a) * dist) == cls) return false;
            }
            return Cover(x, z) != cls;
        }

        // ---- tiles ----

        static Terrain Tile(int tx, int tz, TerrainLayer[] layers, TreePrototype[] protos, Transform parent)
        {
            var td = new TerrainData { heightmapResolution = HeightRes, alphamapResolution = AlphaRes, baseMapResolution = 1024 };
            td.size = new Vector3(TileSize, HeightRange, TileSize);
            // save first: alphamap textures created before the asset exists are not serialized
            AssetDatabase.CreateAsset(td, $"{DataDir}/Tile_{tx}_{tz}.asset");
            var x0 = DemOrigin.x + tx * TileSize;
            var z0 = DemOrigin.y + tz * TileSize;
            var h = new float[HeightRes, HeightRes];
            for (int j = 0; j < HeightRes; j++)
            for (int i = 0; i < HeightRes; i++)
            {
                float wx = x0 + i * TileSize / (HeightRes - 1), wz = z0 + j * TileSize / (HeightRes - 1);
                h[j, i] = Mathf.Clamp01((Elevation(wx, wz) - BaseY) / HeightRange);
            }
            td.SetHeights(0, 0, h);
            td.terrainLayers = layers;

            // splat: land cover one-hot, softened with a 3x3 blur, then slope and shoreline rules
            int n = layers.Length;
            var hard = new float[AlphaRes + 2, AlphaRes + 2, n];
            for (int j = -1; j <= AlphaRes; j++)
            for (int i = -1; i <= AlphaRes; i++)
            {
                float wx = x0 + (i + 0.5f) * CoverCell, wz = z0 + (j + 0.5f) * CoverCell;
                float e = Elevation(wx, wz);
                float slope = Slope(wx, wz);
                int l = SplatLayer(Cover(wx, wz), e, slope, wx, wz);
                hard[j + 1, i + 1, l] = 1f;
            }
            var a = new float[AlphaRes, AlphaRes, n];
            for (int j = 0; j < AlphaRes; j++)
            for (int i = 0; i < AlphaRes; i++)
            {
                float sum = 0;
                for (int l = 0; l < n; l++)
                {
                    float v = hard[j + 1, i + 1, l] * 4f
                              + hard[j, i + 1, l] + hard[j + 2, i + 1, l] + hard[j + 1, i, l] + hard[j + 1, i + 2, l];
                    a[j, i, l] = v;
                    sum += v;
                }
                for (int l = 0; l < n; l++) a[j, i, l] /= sum;
            }
            td.SetAlphamaps(0, 0, a);

            td.treePrototypes = protos;
            td.RefreshPrototypes();
            PlaceTrees(td, x0, z0, protos);
            EditorUtility.SetDirty(td);
            AssetDatabase.SaveAssetIfDirty(td);

            var go = Terrain.CreateTerrainGameObject(td);
            go.name = $"Terrain {tx},{tz}";
            go.transform.SetParent(parent, false);
            go.transform.position = new Vector3(x0, BaseY, z0);
            var t = go.GetComponent<Terrain>();
            t.heightmapPixelError = 2f;
            t.basemapDistance = 1500f;
            t.drawInstanced = true;
            t.treeDistance = 1200f;
            t.treeBillboardDistance = 1200f;
            t.treeMaximumFullLODCount = 5000;
            t.materialTemplate = TerrainMat();
            return t;
        }

        static int SplatLayer(byte c, float e, float slope, float wx, float wz)
        {
            if (e < 0.8f) return e < -1f ? LSoil : LSand;           // tidal flats and beaches
            if (slope > 48f) return LRock;                            // bare bluff faces
            float n = Mathf.PerlinNoise(wx * 0.02f + 3.3f, wz * 0.02f + 9.1f);
            switch (c)
            {
                case Asphalt: return LAsphalt;
                case Gravel: return n > 0.72f ? LSoil : LGravel;
                case Building: return LLawn;   // hidden under the building, keeps yards clean
                case Soil: return LSoil;
                case Sand: return LSand;
                case Water: return LSoil;
                case Forest: return slope > 38f ? LSoil : LForest;
                case Meadow: return n > 0.65f ? LLawn : LMeadow;
                default:
                    if (slope > 30f) return LForest;                 // wooded gulch sides
                    if (slope > 20f) return n > 0.5f ? LForest : LMeadow;
                    return n > 0.78f ? LMeadow : LLawn;
            }
        }

        public static void BatchBuild()
        {
            try
            {
                Build();
                if (System.Environment.GetCommandLineArgs().Length > 0 && System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-noshots") >= 0) { EditorApplication.Exit(0); return; }
                Shots.Capture("terrain", new[]
                {
                    ("t01_lincoln_iso", new Vector3(0, Elevation(0, 0), 0), 45f, 48f, 140f, 30f),
                    ("t02_downtown_and_port", new Vector3(1500, 40, 3000), 20f, 38f, 1800f, 40f),
                    ("t03_foss_waterway", new Vector3(1400, 20, 3600), 200f, 25f, 1400f, 40f),
                    ("t04_swan_creek", new Vector3(5050, 40, 400), 250f, 35f, 600f, 40f),
                    ("t05_bluff_to_port", new Vector3(1200, 40, 2600), 30f, 20f, 1200f, 45f),
                    ("t06_gulch_close", new Vector3(5050, Elevation(5050, 400), 400), 45f, 45f, 140f, 30f),
                    ("t07_wright_park_close", new Vector3(-300, Elevation(-300, 3000), 3000), 45f, 48f, 140f, 30f),
                });
            }
            catch (System.Exception e)
            {
                Debug.LogException(e);
                EditorApplication.Exit(1);
                return;
            }
            EditorApplication.Exit(0);
        }
    }
}
