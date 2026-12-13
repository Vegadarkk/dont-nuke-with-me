// Real-scale Tacoma terrain (1 unit = 1 m) from the USGS 3DEP 2 m DEM, 10.24 x 10.24 km around the Lincoln District.
// World origin = S 38th St & S Yakima Ave; x east, z north, y = elevation above sea level.
// Batch: -executeMethod DNWM.EditorTools.TerrainBuilder.BatchBuild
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
        const int DemN = 5120;
        const float DemCell = 2f;
        // world position of DEM pixel (0,0) (south-west corner)
        public static readonly Vector2 DemOrigin = new Vector2(-4079f, -4559f);
        const int Tiles = 4;
        const float TileSize = 2560f;
        const int HeightRes = 1025, AlphaRes = 1024;
        public const float BaseY = -20f, HeightRange = 200f;
        const string DataDir = "Assets/DNWM/Generated/Terrain";

        static float[] dem;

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

        static void LoadDem()
        {
            var bytes = File.ReadAllBytes(DemPath);
            dem = new float[DemN * DemN];
            System.Buffer.BlockCopy(bytes, 0, dem, 0, bytes.Length);
        }

        [MenuItem("DNWM/Build Tacoma Terrain")]
        public static void Build()
        {
            Mats.PrepareTextures();
            Env.ConfigurePipeline();
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            Mats.Reset();
            terrainMat = null;
            if (AssetDatabase.IsValidFolder(DataDir)) AssetDatabase.DeleteAsset(DataDir);
            Directory.CreateDirectory(DataDir);
            AssetDatabase.Refresh();

            var env = new GameObject("Environment").transform;
            Env.Setup().transform.SetParent(env, true);
            GameObject.Find("Global Volume").transform.SetParent(env, true);
            RenderSettings.fogStartDistance = 400f;
            RenderSettings.fogEndDistance = 6000f;

            var layers = new[]
            {
                Layer("leafy_grass", 6f), Layer("forest_ground_04", 5f), Layer("rocky_terrain_02", 8f),
                Layer("damp_beach_sand", 6f), Layer("brown_mud_02", 5f)
            };
            var root = new GameObject("Terrain").transform;
            var grid = new Terrain[Tiles, Tiles];
            for (int tz = 0; tz < Tiles; tz++)
            for (int tx = 0; tx < Tiles; tx++)
                grid[tx, tz] = Tile(tx, tz, layers, root);
            for (int tz = 0; tz < Tiles; tz++)
            for (int tx = 0; tx < Tiles; tx++)
                grid[tx, tz].SetNeighbors(tx > 0 ? grid[tx - 1, tz] : null, tz < Tiles - 1 ? grid[tx, tz + 1] : null,
                    tx < Tiles - 1 ? grid[tx + 1, tz] : null, tz > 0 ? grid[tx, tz - 1] : null);

            // Puget Sound / Commencement Bay at sea level
            var water = GameObject.CreatePrimitive(PrimitiveType.Plane);
            water.name = "Sea Level Water";
            Object.DestroyImmediate(water.GetComponent<Collider>());
            water.transform.position = new Vector3(DemOrigin.x + 5120f, 0.3f, DemOrigin.y + 5120f);
            water.transform.localScale = new Vector3(1400f, 1f, 1400f);
            water.GetComponent<Renderer>().sharedMaterial = Mats.Plain("Water_Sound", new Color(0.05f, 0.11f, 0.12f), 0.95f);

            var cam = Env.GameCamera(new Vector3(0, Elevation(0, 0), 0), 60f);
            cam.transform.SetParent(env, true);
            cam.farClipPlane = 12000f;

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

        static TerrainLayer Layer(string set, float tile)
        {
            var dir = "Assets/DNWM/PolyHaven/Textures/" + set + "/" + set;
            var l = new TerrainLayer
            {
                diffuseTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(dir + "_diff.jpg"),
                normalMapTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(dir + "_nor_gl.jpg"),
                maskMapTexture = null,
                tileSize = new Vector2(tile, tile),
                smoothness = 0.1f,
                metallic = 0f
            };
            AssetDatabase.CreateAsset(l, DataDir + "/Layer_" + set + ".terrainlayer");
            return l;
        }

        static Terrain Tile(int tx, int tz, TerrainLayer[] layers, Transform parent)
        {
            var td = new TerrainData { heightmapResolution = HeightRes, alphamapResolution = AlphaRes, baseMapResolution = 1024 };
            td.size = new Vector3(TileSize, HeightRange, TileSize);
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

            // splat: slope -> rock, shoreline -> sand/mud, otherwise grass with forest-floor patches
            var a = new float[AlphaRes, AlphaRes, layers.Length];
            for (int j = 0; j < AlphaRes; j++)
            for (int i = 0; i < AlphaRes; i++)
            {
                float u = (i + 0.5f) / AlphaRes, v = (j + 0.5f) / AlphaRes;
                float wx = x0 + u * TileSize, wz = z0 + v * TileSize;
                float e = Elevation(wx, wz);
                float slope = td.GetSteepness(u, v);
                float rock = Mathf.InverseLerp(28f, 42f, slope);
                float mud = Mathf.InverseLerp(14f, 28f, slope) * (1 - rock);
                float sand = e < 3f ? Mathf.InverseLerp(3f, 0.5f, e) : 0f;
                float n = Mathf.PerlinNoise(wx * 0.004f + 13.1f, wz * 0.004f + 7.7f);
                float forest = Mathf.Clamp01((n - 0.5f) * 3f) + mud * 0.5f;
                float rest = Mathf.Max(0, 1 - rock - mud - sand);
                float grass = rest * (1 - Mathf.Clamp01(forest));
                float forestW = rest * Mathf.Clamp01(forest);
                float sum = grass + forestW + rock + sand + mud + 1e-5f;
                a[j, i, 0] = grass / sum;
                a[j, i, 1] = forestW / sum;
                a[j, i, 2] = rock / sum;
                a[j, i, 3] = sand / sum;
                a[j, i, 4] = mud / sum;
            }
            td.SetAlphamaps(0, 0, a);
            AssetDatabase.CreateAsset(td, $"{DataDir}/Tile_{tx}_{tz}.asset");

            var go = Terrain.CreateTerrainGameObject(td);
            go.name = $"Terrain {tx},{tz}";
            go.transform.SetParent(parent, false);
            go.transform.position = new Vector3(x0, BaseY, z0);
            var t = go.GetComponent<Terrain>();
            t.heightmapPixelError = 3f;
            t.basemapDistance = 600f;
            t.drawInstanced = true;
            t.materialTemplate = TerrainMat();
            return t;
        }

        public static void BatchBuild()
        {
            try
            {
                Build();
                Shots.Capture("terrain", new[]
                {
                    ("t01_lincoln_iso", new Vector3(0, Elevation(0, 0), 0), 45f, 48f, 120f, 30f),
                    ("t02_tacoma_overview", new Vector3(800, 60, 1200), 20f, 40f, 6500f, 40f),
                    ("t03_foss_waterway", new Vector3(1400, 20, 3600), 200f, 25f, 1400f, 40f),
                    ("t04_swan_creek", new Vector3(5050, 40, 400), 250f, 30f, 900f, 40f),
                    ("t05_bluff_to_port", new Vector3(1200, 40, 2600), 30f, 20f, 1200f, 45f),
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
