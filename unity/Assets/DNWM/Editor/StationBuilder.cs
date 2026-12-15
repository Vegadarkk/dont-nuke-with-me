// Map 1 - NW Gas Compression Station No. 4, "Last Day On Earth" look (branch claude/cartoon-map).
// Placement-only builder approved by Adark (2026-12-15): it sculpts a Unity Terrain, then places prefabs
// from the imported Asset Store packs. It creates no models and no gameplay.
// Batch: Unity.exe -batchmode -projectPath unity -executeMethod DNWM.EditorTools.StationBuilder.BatchBuild
using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace DNWM.EditorTools
{
    public static class StationBuilder
    {
        public const string ScenePath = "Assets/DNWM/Scenes/Map1_Station.unity";
        const string TerrainDataPath = "Assets/DNWM/Scenes/Map1_Station_Terrain.asset";
        const string VolumePath = "Assets/DNWM/Settings/StationVolume.asset";

        // world layout (metres): station pad centred on the origin, access road towards -Z (south)
        const float TerrainSize = 400f, TerrainHeight = 70f, PadY = 8f;
        const float PadHalfX = 58f, PadHalfZ = 48f;
        const float FenceHalfX = 34f, FenceHalfZ = 29f;
        const float RoadSlope = 0.035f;

        // ---------------------------------------------------------------- prefab paths
        const string TY = "Assets/Tyuris/Low_Poly_Industrial_Pack_Lite/Prefabs/";
        const string DK = "Assets/Donthrukat/Lowpolyindustrialpack/";
        const string MIL = "Assets/ithappy/Military_Free/Prefabs/";
        const string APO = "Assets/ithappy/Apocalypse_Free/Prefabs/";
        const string UNS = "Assets/InnerverseInteractive/Ultimate Nature – Starter/Environment/";
        const string SPR = "Assets/StylizedSpruceTree/";

        static readonly Dictionary<string, GameObject> cache = new Dictionary<string, GameObject>();
        static readonly List<string> missing = new List<string>();
        static Terrain terrain;
        static System.Random rng;

        public static void BatchBuild()
        {
            Build();
            Capture();
            EditorApplication.Exit(0);
        }

        public static void BatchCapture()
        {
            EditorSceneManager.OpenScene(ScenePath);
            Capture();
            EditorApplication.Exit(0);
        }

        [MenuItem("DNWM/Station/Build Map 1 Station")]
        public static void Build()
        {
            rng = new System.Random(4);
            cache.Clear();
            missing.Clear();
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            Lighting();
            BuildTerrain();
            var site = new GameObject("Station Site").transform;
            Yard(Group(site, "Station Yard"));
            Buildings(Group(site, "Station Buildings"));
            PipelineYard(Group(site, "Pipeline Yard"));
            Fence(Group(site, "Perimeter Fence"));
            AccessRoad(Group(site, "Access Road"));
            Parking(Group(site, "Parking"));
            Props(Group(site, "Deco_Props"));
            Nature(Group(null, "Nature"));
            Env.GameCamera(new Vector3(0, PadY, -6), 70f);
            foreach (var m in missing) Debug.LogWarning("[DNWM] station: missing prefab " + m);
            EditorSceneManager.SaveScene(scene, ScenePath);
            Debug.Log("[DNWM] station built, missing prefabs: " + missing.Count);
        }

        public static void Capture()
        {
            var c = new Vector3(0, PadY, 0);
            Shots.Capture("cartoon/station", new[]
            {
                ("01_game_view", new Vector3(0, PadY, -4), 45f, 48f, 70f, 30f),
                ("02_yard_close", new Vector3(-6, PadY, 4), 45f, 45f, 42f, 30f),
                ("03_overview", c + new Vector3(0, 0, -10), 20f, 42f, 300f, 35f),
                ("04_gate_road", new Vector3(0, PadY - 1, -45), 20f, 38f, 75f, 40f),
                ("05_pipeline_yard", new Vector3(18, PadY, -6), 315f, 45f, 45f, 35f),
                ("06_top", c, 0f, 89f, 200f, 40f),
                ("07_pond", new Vector3(-82f, PadY, 26f), 60f, 45f, 90f, 35f),
                ("08_valley_south", new Vector3(0, PadY + 6, 10f), 0f, 22f, 230f, 40f),
            });
        }

        static Transform Group(Transform parent, string name)
        {
            var t = new GameObject(name).transform;
            t.SetParent(parent, false);
            return t;
        }

        // ---------------------------------------------------------------- placement helpers
        static GameObject Load(string path)
        {
            if (cache.TryGetValue(path, out var go)) return go;
            go = AssetDatabase.LoadAssetAtPath<GameObject>(path);
            if (go == null)
            {
                // pack folder layouts vary: fall back to the prefab's file name inside the same pack
                var pack = path.Split('/').Length > 2 ? "Assets/" + path.Split('/')[1] : "Assets";
                var name = System.IO.Path.GetFileNameWithoutExtension(path);
                foreach (var guid in AssetDatabase.FindAssets(name + " t:Prefab", new[] { pack }))
                {
                    var p = AssetDatabase.GUIDToAssetPath(guid);
                    if (System.IO.Path.GetFileNameWithoutExtension(p) == name) { go = AssetDatabase.LoadAssetAtPath<GameObject>(p); break; }
                }
            }
            if (go == null && !missing.Contains(path)) missing.Add(path);
            cache[path] = go;
            return go;
        }

        static Bounds RendererBounds(GameObject go)
        {
            var rs = go.GetComponentsInChildren<Renderer>();
            if (rs.Length == 0) return new Bounds(go.transform.position, Vector3.zero);
            var b = rs[0].bounds;
            foreach (var r in rs) b.Encapsulate(r.bounds);
            return b;
        }

        /// <summary>Instantiates a prefab; with ground = true its lowest vertex sits on pos.y.</summary>
        static GameObject Place(string path, Vector3 pos, float yaw, Transform parent, float scale = 1f, bool ground = true, Vector3? scale3 = null)
        {
            var src = Load(path);
            if (src == null) return null;
            var go = (GameObject)PrefabUtility.InstantiatePrefab(src, parent);
            go.transform.SetPositionAndRotation(pos, Quaternion.Euler(0, yaw, 0) * src.transform.rotation);
            go.transform.localScale = scale3 ?? src.transform.localScale * scale;
            if (ground)
            {
                var b = RendererBounds(go);
                if (b.size != Vector3.zero) go.transform.position += Vector3.up * (pos.y - b.min.y);
            }
            return go;
        }

        /// <summary>Place with a full rotation (pipes laid on their side).</summary>
        static GameObject PlaceRot(string path, Vector3 centre, Quaternion rot, Transform parent, float scale = 1f)
        {
            var src = Load(path);
            if (src == null) return null;
            var go = (GameObject)PrefabUtility.InstantiatePrefab(src, parent);
            go.transform.SetPositionAndRotation(centre, rot * src.transform.rotation);
            go.transform.localScale = src.transform.localScale * scale;
            var b = RendererBounds(go);
            if (b.size != Vector3.zero) go.transform.position += centre - b.center;
            return go;
        }

        /// <summary>Place scaled so the model is targetHeight metres tall (packs ship in mixed units).</summary>
        static GameObject PlaceH(string path, Vector3 pos, float yaw, Transform parent, float targetHeight)
        {
            var go = Place(path, pos, yaw, parent);
            if (go == null) return null;
            var h = RendererBounds(go).size.y;
            if (h > 0.01f) go.transform.localScale *= targetHeight / h;
            var b = RendererBounds(go);
            go.transform.position += Vector3.up * (pos.y - b.min.y);
            return go;
        }

        /// <summary>Like Place, but on the terrain surface.</summary>
        static GameObject PlaceOnGround(string path, float x, float z, float yaw, Transform parent, float scale = 1f, float sink = 0f)
        {
            var y = terrain.SampleHeight(new Vector3(x, 0, z)) + terrain.transform.position.y - sink;
            return Place(path, new Vector3(x, y, z), yaw, parent, scale);
        }

        static float R(float a, float b) => a + (float)rng.NextDouble() * (b - a);
        static T Pick<T>(IList<T> list) => list[rng.Next(list.Count)];

        // ---------------------------------------------------------------- terrain
        static float RoadY(float z) => z > -36f ? PadY : PadY - (-36f - z) * RoadSlope;

        static float Fbm(float x, float z)
        {
            float h = 0, amp = 1, f = 1f / 90f, norm = 0;
            for (int o = 0; o < 5; o++)
            {
                h += amp * Mathf.PerlinNoise(x * f + 31.7f + o * 17.3f, z * f + 11.1f + o * 7.9f);
                norm += amp;
                amp *= 0.5f;
                f *= 2.1f;
            }
            return h / norm;
        }

        static float Smooth(float a, float b, float v) => Mathf.SmoothStep(0, 1, Mathf.InverseLerp(a, b, v));

        // pond in a hollow west of the station
        static readonly Vector2 PondC = new Vector2(-82f, 26f);
        const float PondR = 17f, PondLevel = PadY + 1.2f;

        static float HeightAt(float x, float z)
        {
            // distance outside the flat station pad
            float dx = Mathf.Max(0, Mathf.Abs(x) - PadHalfX), dz = Mathf.Max(0, Mathf.Abs(z) - PadHalfZ);
            float d = Mathf.Sqrt(dx * dx + dz * dz);
            float n = Fbm(x, z);
            float hills = PadY + Smooth(0, 55, d) * (n * 62f - 10f) + Smooth(30, 150, d) * 16f;
            // the pad is cut into a hillside: a steep ridge rises right behind the north fence
            hills += Smooth(PadHalfZ - 6, PadHalfZ + 22, z) * Smooth(110, 40, Mathf.Abs(x)) * (14f + n * 10f);
            // lower ground to the south (towards the port), so the road descends through a valley
            hills -= Smooth(-60, -200, z) * 12f * (1f - Smooth(30, 120, Mathf.Abs(x)) * 0.5f);
            // pond hollow: flat shore, then a basin under the water line
            float pr = Vector2.Distance(new Vector2(x, z), PondC);
            hills = Mathf.Lerp(hills, PondLevel + 0.6f, Smooth(PondR + 26, PondR + 4, pr));
            if (pr < PondR + 4) hills = Mathf.Min(hills, PondLevel + 0.4f - Smooth(PondR + 4, PondR * 0.2f, pr) * 3.2f);
            // access road corridor: graded, with soft shoulders
            if (z < -PadHalfZ + 10)
            {
                float w = Smooth(26, 7, Mathf.Abs(x));
                hills = Mathf.Lerp(hills, RoadY(z) - 0.08f, w);
            }
            return Mathf.Max(0.5f, hills);
        }

        static void BuildTerrain()
        {
            const int res = 513;
            var td = new TerrainData { heightmapResolution = res };
            td.size = new Vector3(TerrainSize, TerrainHeight, TerrainSize);
            var origin = new Vector3(-TerrainSize / 2, 0, -TerrainSize / 2);
            var h = new float[res, res];
            for (int j = 0; j < res; j++)
            for (int i = 0; i < res; i++)
            {
                float x = origin.x + i / (float)(res - 1) * TerrainSize;
                float z = origin.z + j / (float)(res - 1) * TerrainSize;
                h[j, i] = HeightAt(x, z) / TerrainHeight;
            }
            td.SetHeights(0, 0, h);
            AssetDatabase.DeleteAsset(TerrainDataPath);
            AssetDatabase.CreateAsset(td, TerrainDataPath);

            var layers = new[]
            {
                Tinted("Grass", "Assets/SurrounDead - Free Sample/Terrain/layer_Grass.terrainlayer", new Color(0.78f, 0.82f, 0.62f), 4f),
                Tinted("Dirt", "Assets/SurrounDead - Free Sample/Terrain/layer_Soil.terrainlayer", new Color(0.85f, 0.78f, 0.66f), 5f),
                Tinted("Rock", "Assets/Pure Poly/Free Low Poly Nature Pack/Terrain/Terrain Layers/Flatstones_Grey.terrainlayer", new Color(0.7f, 0.7f, 0.66f), 9f),
                Tinted("Grass2", UNS + "Terrain/Layers/UNS_Grass.terrainlayer", new Color(0.52f, 0.56f, 0.36f), 6f),
                Tinted("Gravel", UNS + "Terrain/Layers/UNS_Dirt.terrainlayer", new Color(0.62f, 0.6f, 0.56f), 4f),
            };
            for (int i = 0; i < layers.Length; i++) if (layers[i] == null) { missing.Add("terrain layer " + i); layers[i] = layers[0]; }
            td.terrainLayers = layers;
            int ar = 512;
            td.alphamapResolution = ar;
            var a = new float[ar, ar, layers.Length];
            for (int j = 0; j < ar; j++)
            for (int i = 0; i < ar; i++)
            {
                float u = i / (float)(ar - 1), v = j / (float)(ar - 1);
                float x = origin.x + u * TerrainSize, z = origin.z + v * TerrainSize;
                float steep = td.GetSteepness(u, v);
                float dx = Mathf.Max(0, Mathf.Abs(x) - FenceHalfX), dz = Mathf.Max(0, Mathf.Abs(z) - FenceHalfZ);
                float d = Mathf.Sqrt(dx * dx + dz * dz);
                float dirt = Smooth(14, 2, d) * 0.85f;                                    // worn ground around the fence
                if (z < -PadHalfZ + 12) dirt = Mathf.Max(dirt, Smooth(12, 5, Mathf.Abs(x)) * 0.8f); // road shoulders
                dirt = Mathf.Max(dirt, Mathf.Clamp01((Mathf.PerlinNoise(x * 0.04f, z * 0.04f) - 0.62f) * 3f)); // patches
                float rock = Smooth(30, 46, steep) * 0.85f;
                float grass2 = Mathf.PerlinNoise(x * 0.025f + 5, z * 0.025f + 9);
                float g = Mathf.Max(0, 1 - dirt - rock);
                a[j, i, 0] = g * (1 - grass2 * 0.7f);
                a[j, i, 3] = g * grass2 * 0.7f;
                a[j, i, 1] = dirt * (1 - rock);
                a[j, i, 2] = rock;
                // gravel yard inside the fence, at the gate and under the parking
                bool yard = (Mathf.Abs(x) < FenceHalfX + 1.5f && Mathf.Abs(z) < FenceHalfZ + 1.5f)
                    || (Mathf.Abs(x) < 9f && z < -FenceHalfZ && z > -FenceHalfZ - 10f)
                    || (x < -4f && x > -36f && z < -FenceHalfZ - 2f && z > -48f);
                if (yard) { for (int k = 0; k < 4; k++) a[j, i, k] = 0; a[j, i, 4] = 1; }
            }
            td.SetAlphamaps(0, 0, a);
            EditorUtility.SetDirty(td);
            AssetDatabase.SaveAssets();
            var go = Terrain.CreateTerrainGameObject(td);
            go.name = "Terrain";
            go.transform.position = origin;
            terrain = go.GetComponent<Terrain>();
            terrain.heightmapPixelError = 2;
            terrain.basemapDistance = 600;
            terrain.drawInstanced = true;
        }

        /// <summary>Copy of a pack terrain layer with a colour remap, saved under Assets/DNWM/Scenes (pack files stay untouched).</summary>
        static TerrainLayer Tinted(string name, string srcPath, Color tint, float tile)
        {
            var src = AssetDatabase.LoadAssetAtPath<TerrainLayer>(srcPath);
            if (src == null) return null;
            var path = "Assets/DNWM/Scenes/Map1_Station_" + name + ".terrainlayer";
            AssetDatabase.DeleteAsset(path);
            var l = Object.Instantiate(src);
            l.diffuseRemapMax = new Vector4(tint.r, tint.g, tint.b, 1);
            l.tileSize = new Vector2(tile, tile);
            AssetDatabase.CreateAsset(l, path);
            return l;
        }

        // ---------------------------------------------------------------- station
        static void Yard(Transform p)
        {
            // asphalt driveway from the gate to the compressor hall and along it
            for (float z = -FenceHalfZ + 3f; z < 3.5f; z += 6f)
                Place(TY + "Road_Straight_Clear.prefab", new Vector3(0, PadY + 0.03f, z), 0, p, 1, false);
            for (float x = -27f; x < 30f; x += 6f)
                if (Mathf.Abs(x - 0) > 2.9f || true)
                    Place(TY + "Road_Straight_Clear.prefab", new Vector3(x, PadY + 0.02f, -0.5f), 90, p, 1, false);
            // gravel apron in front of the gate

        }

        static void Buildings(Transform p)
        {
            // compressor building C-1..C-3: three bays side by side (Warehouse1 is 10 x 6.25 x 15 m)
            var hall = Group(p, "Compressor Building");
            for (int i = 0; i < 3; i++)
                Place(TY + "Warehouse1.prefab", new Vector3(-21f + i * 10.6f, PadY, 13f), 0, hall).name = "Compressor_C" + (i + 1);
            // cooling fan bank along the south wall
            var fans = Group(p, "Cooling Fan Bank");
            for (int i = 0; i < 6; i++)
                Place(DK + "other/conditioner.prefab", new Vector3(-25f + i * 3.6f, PadY, 4.2f), 180, fans, 2.6f);
            // emergency generator
            Place(MIL + "Vehicles/Generator_004.prefab", new Vector3(-30f, PadY, 3f), 90, p).name = "Emergency Generator";
            // warehouse / workshop
            var wh = Place(TY + "Warehouse1.prefab", new Vector3(-23f, PadY, -16f), 90, p);
            if (wh) wh.name = "Warehouse_Workshop";
            PlaceH("Assets/Low Poly Forklift/Prefabs/Forklift.prefab", new Vector3(-13.5f, PadY, -12f), 200, p, 2.3f);
            Place(TY + "Forklift.prefab", new Vector3(-12f, PadY, -21f), 90, p);
            // admin building (two-storey brick) near the gate
            var admin = Place("Assets/BrokenVector/LowPolyBrickHouses/Prefabs/House_3.prefab", new Vector3(24f, PadY, -19f), 270, p);
            if (admin) admin.name = "Admin Building";
            // guard house just inside the gate
            var guard = Place(MIL + "Buildings/Radiostation_001.prefab", new Vector3(9f, PadY, -24.5f), 90, p);
            if (guard) guard.name = "Guard House";
        }

        static void PipelineYard(Transform p)
        {
            // pipe rack from the compressor hall to the yard
            Place(DK + "pipes/bighightpipe.prefab", new Vector3(13f, PadY, 13f), 0, p);
            Place(DK + "pipes/bighightpipe_small.prefab", new Vector3(13f, PadY, 9.5f), 0, p);
            // filter separators / scrubbers
            Place(TY + "Silo1.prefab", new Vector3(23f, PadY, 18f), 270, p, 0.8f);
            Place(TY + "Silo1.prefab", new Vector3(28.5f, PadY, 18f), 270, p, 0.8f);
            Place(TY + "Tank_Horizontal1.prefab", new Vector3(22f, PadY, 6f), 0, p);
            Place(TY + "Tank_Horizontal1.prefab", new Vector3(26.5f, PadY, 6f), 0, p);
            // inlet / outlet headers: yellow gas pipes (Tyuris 0.5 m pipes are modelled vertical, laid along X)
            var lay = Quaternion.Euler(0, 0, 90);
            const string pipe = TY + "Pipe_0.5x4.prefab", valve = TY + "Pipe_0.5x1_Valve.prefab";
            foreach (var z in new[] { -5f, -9f })
            {
                float x = 5f;
                for (int i = 0; i < 6; i++)
                {
                    bool v = i == 2 || i == 4;
                    PlaceRot(v ? valve : pipe, new Vector3(x + (v ? 0.5f : 2f), PadY + 1.1f, z), lay, p);
                    x += v ? 1f : 4f;
                }
                // concrete sleepers under the headers
                for (float sx = 6f; sx < x; sx += 3.5f)
                    Place(TY + "Catwalk_Support_1m.prefab", new Vector3(sx, PadY, z), 90, p);
            }
            // risers and big valves between the headers
            foreach (var x in new[] { 9f, 16f, 23f })
            {
                PlaceRot(TY + "Pipe_0.5x2.prefab", new Vector3(x, PadY + 1.1f, -7f), Quaternion.Euler(90, 0, 0), p);
                Place("Assets/OnePotatoKingdom_PipeDreamPack/Prefabs/PipeCapWheel.prefab", new Vector3(x, PadY + 1.4f, -7f), 0, p, 1.6f);
            }
            // pig launcher / receiver at the end of the headers
            Place(DK + "tanks/longtank_yellow.prefab", new Vector3(31f, PadY, -7f), 90, p);
            // horizontal process tanks
            Place(DK + "tanks/cylindertank_green.prefab", new Vector3(6f, PadY, -15f), 0, p);
            // catwalk along the tanks
            for (int i = 0; i < 4; i++)
                Place(TY + "Catwalk_2x2.prefab", new Vector3(20f + i * 2f, PadY + 3f, 10.2f), 0, p, 1, false);
            Place(TY + "Catwalk_2x2_Stairs_2m.prefab", new Vector3(18f, PadY + 1f, 10.2f), 90, p, 1, false);
        }

        static void Fence(Transform p)
        {
            const string seg = "Assets/Low Poly Map Series 1_Shooting House/Prefabs/Shooting House/Furnitures/Fence_B.prefab";
            var src = Load(seg);
            if (src == null) return;
            float len = RendererBounds(src).size.x;
            if (len < 0.5f) len = 3f;
            void Run(Vector3 a, Vector3 b, float gapCentre = float.NaN, float gapHalf = 0)
            {
                var dir = (b - a);
                float L = dir.magnitude;
                dir /= L;
                float yaw = Mathf.Atan2(dir.x, dir.z) * Mathf.Rad2Deg - 90f;
                for (float s = len / 2; s < L; s += len)
                {
                    var pt = a + dir * s;
                    if (!float.IsNaN(gapCentre) && Mathf.Abs(pt.x - gapCentre) < gapHalf) continue;
                    Place(seg, pt, yaw, p, 1f, true, new Vector3(1f, 1.6f, 1f));
                }
            }
            float X = FenceHalfX, Z = FenceHalfZ, Y = PadY;
            Run(new Vector3(-X, Y, -Z), new Vector3(X, Y, -Z), 0f, 5.5f);
            Run(new Vector3(X, Y, -Z), new Vector3(X, Y, Z));
            Run(new Vector3(X, Y, Z), new Vector3(-X, Y, Z));
            Run(new Vector3(-X, Y, Z), new Vector3(-X, Y, -Z));
            // vehicle gate barrier
            Place(APO + "Environment/Road_Barrier_01.prefab", new Vector3(-2.5f, Y, -Z), 0, p);
            Place(APO + "Environment/Road_Barrier_01.prefab", new Vector3(2.5f, Y, -Z), 0, p);
            // floodlights on the corners and along the yard
            foreach (var c in new[] { new Vector3(-X + 1, Y, -Z + 1), new Vector3(X - 1, Y, -Z + 1), new Vector3(X - 1, Y, Z - 1), new Vector3(-X + 1, Y, Z - 1), new Vector3(-6, Y, -Z + 1), new Vector3(6, Y, -Z + 1) })
                Place("Assets/BrokenVector/LowPolyBrickHouses/Prefabs/Lamppost.prefab", c, 0, p);
        }

        static void AccessRoad(Transform p)
        {
            // Tyuris road tiles are 6 x 6 m, laid along Z at yaw 0, tilted to the graded slope
            for (float z = -FenceHalfZ - 3f; z > -TerrainSize / 2 + 3; z -= 6f)
            {
                float y = RoadY(z);
                var tile = Place(TY + (Mathf.Abs(z + FenceHalfZ + 3f) < 0.1f ? "Road_Straight_Stop.prefab" : "Road_Straight_Dotted.prefab"), new Vector3(0, y, z), 0, p, 1, false);
                if (tile != null && z < -36f)
                    tile.transform.rotation = Quaternion.Euler(-Mathf.Atan(RoadSlope) * Mathf.Rad2Deg, 0, 0) * tile.transform.rotation;
                if (tile != null) tile.transform.position += Vector3.up * 0.04f;
            }
            // power line along the road
            for (float z = -40f; z > -TerrainSize / 2 + 10; z -= 26f)
                PlaceOnGround("Assets/SurrounDead - Free Sample/Prefabs/power_pole02_B.prefab", 8.5f, z, 90, p);
        }

        static void Parking(Transform p)
        {
            // staff parking west of the gate, on asphalt tiles
            for (int i = 0; i < 4; i++)
            for (int j = 0; j < 2; j++)
                Place(TY + "Road_Straight_Clear.prefab", new Vector3(-9f - i * 6f, PadY + 0.03f, -36f - j * 6f), 90, p, 1, false);
            var cars = new[]
            {
                "Assets/PolyRonin/Downtown Cars Pack/Prefabs/car-2.prefab",
                "Assets/Awbmecreations/Mobile Optimize-Free Low Poly Cars/Prefabs/Pick Up_11.prefab",
                "Assets/Awbmecreations/Mobile Optimize-Free Low Poly Cars/Prefabs/N Van_10.prefab",
                "Assets/Awbmecreations/Mobile Optimize-Free Low Poly Cars/Prefabs/Hatchback Car_15.prefab",
                APO + "Vehicles/Apocalypse_Car_01.prefab",
            };
            for (int i = 0; i < cars.Length; i++)
                Place(cars[i], new Vector3(-8f - i * 4.2f, PadY + 0.05f, -38.5f), 0, p);
        }

        static void Props(Transform p)
        {
            // shipping containers along the east fence
            var cont = "Assets/FREE Low Poly Shipping Container/Prefabs/Low Poly Shipping Container.prefab";
            var src = Load(cont);
            if (src != null)
            {
                float s = 6.06f / Mathf.Max(0.1f, RendererBounds(src).size.z);
                Place(cont, new Vector3(30f, PadY, -6f), 0, p, s);
                Place(cont, new Vector3(30f, PadY, -15f), 0, p, s);
                var top = Place(cont, new Vector3(30f, PadY, -10.5f), 0, p, s);
                if (top) top.transform.position += Vector3.up * RendererBounds(top).size.y * 0.98f;
            }
            // pallets, crates and barrels by the warehouse; fuel / lube cage
            for (int i = 0; i < 5; i++)
                Place(DK + "crates/smallcrate_" + Pick(new[] { "blue", "green", "red", "yellow" }) + ".prefab", new Vector3(-15f + R(-2, 2), PadY, -22f - i * 1.5f), R(0, 360), p);
            for (int i = 0; i < 9; i++)
                Place(DK + "barrels/barrel_" + Pick(new[] { "blue", "red", "yellow" }) + ".prefab", new Vector3(-30f + (i % 3) * 0.9f, PadY, -25f + (i / 3) * 0.9f), R(0, 360), p);
            for (int i = 0; i < 4; i++)
                Place(DK + "boxes/woodenbox.prefab", new Vector3(-12f + R(-1, 1), PadY, -27f + i * 1.2f), R(0, 360), p);
            Place(MIL + "Decorations/Tires_001.prefab", new Vector3(-31f, PadY, -16f), 0, p);
            Place(MIL + "Decorations/Barrier_006.prefab", new Vector3(-6f, PadY, -24f), 0, p);
            Place(DK + "trashcans/trashcan_green.prefab", new Vector3(16f, PadY, -25f), 0, p);
            Place(DK + "coils/coil_dark.prefab", new Vector3(-4f, PadY, -16f), 0, p);
            Place(DK + "coils/coil_light.prefab", new Vector3(-1.5f, PadY, -16.5f), 30, p);
            Place("Assets/WarehousePack/Prefabs/PalletRack_StartBay.prefab", new Vector3(-32f, PadY, -5f), 90, p);
            Place("Assets/WarehousePack/Prefabs/PalletRack_AddOnBay.prefab", new Vector3(-32f, PadY, -8f), 90, p);
        }

        // ---------------------------------------------------------------- nature
        static void Nature(Transform p)
        {
            var trees = new List<string>();
            foreach (var v in new[] { "V0", "V1", "V2", "V3", "V4", "V5" })
                trees.Add(SPR + "Prefabs/Spruce_Tree_" + v + ".prefab");
            trees.Add(UNS + "Props/UNS_Spruce_01.prefab");
            trees.Add(UNS + "Props/UNS_Spruce_02.prefab");
            trees.RemoveAll(t => Load(t) == null && FindByName(t) == null);
            var resolved = new List<string>();
            foreach (var t in trees) resolved.Add(Load(t) != null ? t : FindByName(t));
            var rocks = new List<string> { "mossy_rock", "medium_rock", "flat_rock", "rock_group" }
                .ConvertAll(n => FindByName(n));
            rocks.RemoveAll(r => r == null);
            var small = new List<string> { "UNS_Bush", "UNS_Grass", "UNS_Grass", "UNS_Stump", "UNS_Log", "fern" }.ConvertAll(n => FindByName(n));
            small.RemoveAll(r => r == null);

            // pond
            var water = FindByName("UNS_Water_Flat");
            if (water != null)
            {
                var w = Place(water, new Vector3(PondC.x, PondLevel, PondC.y), 0, Group(p, "Pond"), 1, false);
                if (w)
                {
                    w.transform.localScale = Vector3.one * ((PondR + 6) * 2 / 50f);
                    var wb = RendererBounds(w);
                    w.transform.position += new Vector3(PondC.x - wb.center.x, PondLevel - wb.center.y, PondC.y - wb.center.z);
                }
            }
            // cliffs on the steep slopes, big rock masses on the far hills
            var cliffs = new List<string> { "large_boulder", "rock_group", "mossy_rock" }.ConvertAll(FindByName);
            cliffs.RemoveAll(c => c == null);
            var cg = Group(p, "Cliffs");
            for (int n = 0; n < 6000 && cg.childCount < 90 && cliffs.Count > 0; n++)
            {
                float x = R(-TerrainSize / 2 + 6, TerrainSize / 2 - 6), z = R(-TerrainSize / 2 + 6, TerrainSize / 2 - 6);
                if (!FreeForNature(x, z, 28f)) continue;
                var nrm = terrain.terrainData.GetInterpolatedNormal((x + TerrainSize / 2) / TerrainSize, (z + TerrainSize / 2) / TerrainSize);
                if (Vector3.Angle(nrm, Vector3.up) < 27f) continue;
                var c = PlaceOnGround(Pick(cliffs), x, z, Mathf.Atan2(nrm.x, nrm.z) * Mathf.Rad2Deg + 180f + R(-25, 25), cg, R(2.0f, 3.6f), 1.6f);
            }
            var mountain = (string)null;
            if (mountain != null)
                foreach (var m in new[] { new Vector2(-150, 150), new Vector2(140, 160), new Vector2(165, 40), new Vector2(-170, -10) })
                    PlaceOnGround(mountain, m.x, m.y, R(0, 360), cg, R(1.2f, 1.6f), 6f);

            var tg = Group(p, "Pine Trees");
            var rg = Group(p, "Rocks");
            var sg = Group(p, "Undergrowth");
            float half = TerrainSize / 2 - 4;
            int placed = 0;
            for (int n = 0; n < 9000 && placed < 1400; n++)
            {
                float x = R(-half, half), z = R(-half, half);
                if (!FreeForNature(x, z, 8f)) continue;
                float dx = Mathf.Max(0, Mathf.Abs(x) - PadHalfX), dz = Mathf.Max(0, Mathf.Abs(z) - PadHalfZ);
                float d = Mathf.Sqrt(dx * dx + dz * dz);
                float dens = Smooth(2, 30, d) * (0.35f + 0.65f * Mathf.PerlinNoise(x * 0.02f + 3, z * 0.02f + 7));
                if (R(0, 1) > dens) continue;
                PlaceOnGround(Pick(resolved), x, z, R(0, 360), tg, R(0.75f, 1.35f), 0.2f);
                placed++;
            }
            for (int n = 0; n < 70; n++)
            {
                float x = R(-half, half), z = R(-half, half);
                if (!FreeForNature(x, z, 14f)) continue;
                PlaceOnGround(Pick(rocks), x, z, R(0, 360), rg, R(0.7f, 1.5f), 0.4f);
            }
            for (int n = 0; n < 120; n++)
            {
                float a = R(0, Mathf.PI * 2), r = PondR + R(1, 6);
                PlaceOnGround(Pick(small), PondC.x + Mathf.Cos(a) * r, PondC.y + Mathf.Sin(a) * r, R(0, 360), sg, R(0.9f, 1.5f), 0.05f);
            }
            for (int n = 0; n < 1500; n++)
            {
                float x = R(-half, half), z = R(-half, half);
                if (!FreeForNature(x, z, 3f)) continue;
                PlaceOnGround(Pick(small), x, z, R(0, 360), sg, R(0.8f, 1.3f), 0.05f);
            }
            // darker, desaturated foliage (tinted copies, pack materials stay untouched)
            var tints = new Dictionary<Material, Material>();
            foreach (var g in new[] { tg, sg })
            foreach (var r in g.GetComponentsInChildren<Renderer>())
            {
                var mats = r.sharedMaterials;
                for (int k = 0; k < mats.Length; k++)
                {
                    var m = mats[k];
                    if (m == null || !(m.name.Contains("Branch") || m.name.Contains("Leaves") || m.name.Contains("Grass") || m.name.Contains("Palette"))) continue;
                    if (!tints.TryGetValue(m, out var t))
                    {
                        var path = "Assets/DNWM/Scenes/Map1_Station_Tint_" + m.name.Replace(" ", "_") + ".mat";
                        AssetDatabase.DeleteAsset(path);
                        t = new Material(m);
                        foreach (var prop in new[] { "_BaseColor", "_Color" })
                            if (t.HasProperty(prop)) t.SetColor(prop, t.GetColor(prop) * (m.name.Contains("Spruce_Branch") ? new Color(0.36f, 0.43f, 0.33f, 1f) : new Color(0.7f, 0.76f, 0.66f, 1f)));
                        AssetDatabase.CreateAsset(t, path);
                        tints[m] = t;
                    }
                    mats[k] = t;
                }
                r.sharedMaterials = mats;
            }
            Debug.Log($"[DNWM] station nature: trees {placed}, rocks {rg.childCount}, undergrowth {sg.childCount}");
        }

        static bool FreeForNature(float x, float z, float margin)
        {
            // keep the fenced yard, the parking and the road clear
            if (Mathf.Abs(x) < FenceHalfX + margin && Mathf.Abs(z) < FenceHalfZ + margin) return false;
            if (Vector2.Distance(new Vector2(x, z), PondC) < PondR + margin * 0.5f) return false;
            if (x < 0 && x > -36 - margin && z < -FenceHalfZ && z > -48 - margin) return false;
            if (z < -FenceHalfZ && Mathf.Abs(x) < 7 + margin) return false;
            if (z < -FenceHalfZ && Mathf.Abs(x - 8.5f) < 2f) return false;
            return true;
        }

        static string FindByName(string pathOrName)
        {
            var name = System.IO.Path.GetFileNameWithoutExtension(pathOrName);
            foreach (var guid in AssetDatabase.FindAssets(name + " t:Prefab"))
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                if (System.IO.Path.GetFileNameWithoutExtension(path) == name) return path;
            }
            return null;
        }

        // ---------------------------------------------------------------- lighting
        static void Lighting()
        {
            // overcast late-afternoon look: soft sun, muted greens and browns, light haze
            var sky = AssetDatabase.LoadAssetAtPath<Material>(UNS + "Sky/Materials/UNS_Skybox_Panoramic.mat");
            if (sky != null) RenderSettings.skybox = sky;
            RenderSettings.ambientMode = AmbientMode.Skybox;
            RenderSettings.ambientIntensity = 1.0f;
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogColor = new Color(0.62f, 0.66f, 0.62f);
            RenderSettings.fogStartDistance = 140f;
            RenderSettings.fogEndDistance = 620f;

            var sunGo = new GameObject("Sun");
            var sun = sunGo.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = new Color(1f, 0.92f, 0.8f);
            sun.intensity = 1.35f;
            sun.shadows = LightShadows.Soft;
            sun.shadowStrength = 0.8f;
            sunGo.transform.rotation = Quaternion.Euler(42f, 215f, 0);
            sunGo.AddComponent<UniversalAdditionalLightData>().usePipelineSettings = true;
            RenderSettings.sun = sun;

            var profile = ScriptableObject.CreateInstance<VolumeProfile>();
            profile.Add<Tonemapping>(true).mode.value = TonemappingMode.ACES;
            var bloom = profile.Add<Bloom>(true);
            bloom.threshold.value = 1.1f;
            bloom.intensity.value = 0.25f;
            var ca = profile.Add<ColorAdjustments>(true);
            ca.postExposure.value = 0.05f;
            ca.contrast.value = 14f;
            ca.saturation.value = -18f;
            ca.colorFilter.value = new Color(1f, 0.98f, 0.9f);
            var wb = profile.Add<WhiteBalance>(true);
            wb.temperature.value = 6f;
            wb.tint.value = -4f;
            var vig = profile.Add<Vignette>(true);
            vig.intensity.value = 0.28f;
            vig.smoothness.value = 0.45f;
            AssetDatabase.DeleteAsset(VolumePath);
            System.IO.Directory.CreateDirectory("Assets/DNWM/Settings");
            AssetDatabase.CreateAsset(profile, VolumePath);
            foreach (var c in profile.components) AssetDatabase.AddObjectToAsset(c, profile);
            var vol = new GameObject("Global Volume").AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;
            DynamicGI.UpdateEnvironment();
        }
    }
}
