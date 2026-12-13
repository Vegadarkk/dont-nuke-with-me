// Builds the city scene (South Tacoma, "Scene" in the Spark draft) at the Spark coordinates:
// streets and sidewalks, city blocks, the South Tacoma hill, the harbor, every building, street
// furniture, parked vehicles, lighting and the Spark interaction points as markers.
// Menu: DNWM > Build City. Batch: -executeMethod DNWM.EditorTools.CityBuilder.BatchBuild
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using Random = System.Random;

namespace DNWM.EditorTools
{
    public static partial class CityBuilder
    {
        public const string ScenePath = "Assets/DNWM/Scenes/City.unity";
        static LScene L;
        static Transform tRoads, tBlocks, tTown, tProps, tVehicles, tPoints, tHarbor, tLights;

        // ---------------------------------------------------------------- entry points
        [MenuItem("DNWM/Build City")]
        public static void BuildCity()
        {
            Setup();
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            L = Layout.Scene("Scene");
            MeshStore.Begin("Assets/DNWM/Generated/Meshes/City");
            Mats.Reset();
            Kit.ClearSignCache();
            Vehicles.Reset();
            Props.Reset();

            var env = new GameObject("Environment").transform;
            var sun = Env.Setup();
            sun.transform.SetParent(env, true);
            GameObject.Find("Global Volume").transform.SetParent(env, true);

            tRoads = Root("Roads");
            tBlocks = Root("Blocks");
            tTown = Root("Town");
            tHarbor = Root("Harbor");
            tProps = Root("Props");
            tVehicles = Root("Parked Vehicles");
            tLights = Root("Street Lamp Lights");
            tPoints = Root("Spark Points");

            BuildGround();
            BuildRoads();
            BuildBlocks();
            BuildHill();
            BuildBuildings();
            BuildHarbor();
            BuildStreetFurniture();
            BuildParkedVehicles();
            BuildSparkPoints();

            var player = L.spawns.First(s => s.name == "Player");
            Env.GameCamera(player.P, 46f).transform.SetParent(env, true);

            Directory.CreateDirectory(Path.GetDirectoryName(ScenePath));
            EditorSceneManager.SaveScene(scene, ScenePath);
            AssetDatabase.SaveAssets();
            Debug.Log("[DNWM] City built: " + ScenePath);
        }

        public static void BatchBuild()
        {
            try
            {
                BuildCity();
                Shots.CaptureCity();
            }
            catch (System.Exception e)
            {
                Debug.LogException(e);
                EditorApplication.Exit(1);
                return;
            }
            EditorApplication.Exit(0);
        }

        static void Setup()
        {
            if (!File.Exists("Assets/TextMesh Pro/Resources/TMP Settings.asset"))
            {
                var pkg = Directory.GetDirectories("Library/PackageCache", "com.unity.ugui*").FirstOrDefault();
                if (pkg != null)
                {
                    AssetDatabase.ImportPackage(pkg + "/Package Resources/TMP Essential Resources.unitypackage", false);
                    AssetDatabase.Refresh();
                }
            }
            Mats.PrepareTextures();
            Props.PrepareModels();
            Env.ConfigurePipeline();
        }

        static Transform Root(string name) => new GameObject(name).transform;

        // ---------------------------------------------------------------- ground and roads
        // Road network (x0, z0, x1, z1) at y = 0, consistent with the Spark ROADS table.
        static readonly (string name, float x0, float z0, float x1, float z1, bool ns, int lanes)[] Streets =
        {
            ("Main St", -114f, -11.25f, 58.6f, 11.25f, false, 4),
            ("Dock St", -114f, -45.25f, 52f, -33.25f, false, 2),
            ("West St", -56f, -33.25f, -44f, -11.25f, true, 2),
            ("Cross St North", -6f, 11.25f, 6f, 55f, true, 2),
            ("Cross St Middle", -6f, -33.25f, 6f, -11.25f, true, 2),
            ("S Yakima Ave", -114f, -69.25f, -102f, 55f, true, 2),
            ("S 38th St", -173f, -91.75f, 58.6f, -69.25f, false, 4),
            ("Mall Drive", 29f, -151.25f, 41f, -91.75f, true, 2),
        };

        static void BuildGround()
        {
            var mb = new MB();
            // wide surroundings (beyond the town limits) in grass, the town floor in asphalt
            mb.BoxMinMax(Mats.Grass, new Vector3(-420, -0.3f, -480), new Vector3(58.6f, -0.02f, 360), MB.F.Top);
            mb.BoxMinMax(Mats.Asphalt, new Vector3(-173, -0.05f, -194), new Vector3(58.6f, 0f, 55), MB.F.Top);
            mb.Build("Ground", null, true);
        }

        static void BuildRoads()
        {
            var lines = new MB();
            foreach (var s in Streets)
            {
                float len = s.ns ? s.z1 - s.z0 : s.x1 - s.x0;
                float wid = s.ns ? s.x1 - s.x0 : s.z1 - s.z0;
                Vector3 C(float along, float across) => s.ns
                    ? new Vector3((s.x0 + s.x1) / 2 + across, 0.012f, s.z0 + along)
                    : new Vector3(s.x0 + along, 0.012f, (s.z0 + s.z1) / 2 + across);
                void Line(float across, float a0, float a1, float w, Material m, bool dashed)
                {
                    if (!dashed)
                    {
                        var c = C((a0 + a1) / 2, across);
                        lines.Box(m, c, s.ns ? new Vector3(w, 0.004f, a1 - a0) : new Vector3(a1 - a0, 0.004f, w), 0, MB.F.Top);
                        return;
                    }
                    for (float a = a0 + 1; a < a1 - 3; a += 9)
                    {
                        var c = C(a + 1.5f, across);
                        lines.Box(m, c, s.ns ? new Vector3(w, 0.004f, 3) : new Vector3(3, 0.004f, w), 0, MB.F.Top);
                    }
                }
                float m0 = 6f, m1 = len - 6f; // keep markings out of intersections a little
                if (s.lanes == 4)
                {
                    Line(-1.75f, m0, m1, 0.12f, Mats.RoadPaintYellow, false);
                    Line(1.75f, m0, m1, 0.12f, Mats.RoadPaintYellow, false);
                    Line(-1.45f, m0, m1, 0.12f, Mats.RoadPaintYellow, true);
                    Line(1.45f, m0, m1, 0.12f, Mats.RoadPaintYellow, true);
                    Line(-5.25f, m0, m1, 0.12f, Mats.RoadPaintWhite, true);
                    Line(5.25f, m0, m1, 0.12f, Mats.RoadPaintWhite, true);
                    Line(-8.75f, m0, m1, 0.1f, Mats.RoadPaintWhite, false);
                    Line(8.75f, m0, m1, 0.1f, Mats.RoadPaintWhite, false);
                    for (float a = m0 + 3; a < m1; a += 6.5f) // parking stall ticks
                    {
                        lines.Box(Mats.RoadPaintWhite, C(a, -wid / 2 + 1.25f), s.ns ? new Vector3(2.5f, 0.004f, 0.1f) : new Vector3(0.1f, 0.004f, 2.5f), 0, MB.F.Top);
                        lines.Box(Mats.RoadPaintWhite, C(a, wid / 2 - 1.25f), s.ns ? new Vector3(2.5f, 0.004f, 0.1f) : new Vector3(0.1f, 0.004f, 2.5f), 0, MB.F.Top);
                    }
                }
                else
                {
                    Line(-0.1f, m0, m1, 0.1f, Mats.RoadPaintYellow, false);
                    Line(0.1f, m0, m1, 0.1f, Mats.RoadPaintYellow, false);
                }
            }
            // crosswalks from the Spark ROADS table (zebra bars aligned with traffic)
            foreach (var cw in L.roads.Where(r => r.name.StartsWith("Crosswalk") && !r.name.Contains("link")))
            {
                bool wide = cw.name.Contains("Main St") || cw.name.Contains("38th");
                float span = wide ? 20f : 10.5f;
                var q = Quaternion.Euler(0, cw.rot[1], 0);
                for (float t = -span / 2; t <= span / 2; t += 1.0f)
                {
                    var c = cw.P + q * new Vector3(0, 0, t);
                    c.y = cw.pos[1] - 0.07f + 0.014f;
                    lines.Box(Mats.RoadPaintWhite, c, new Vector3(3.0f, 0.004f, 0.5f), cw.rot[1], MB.F.Top);
                }
            }
            lines.Build("Road Markings", tRoads);

            // Exit road towards the Olympic Peninsula (diagonal, crosses the north-west block at sidewalk level)
            var exit = L.Road("Exit Road (Olympic Peninsula)");
            var ex = new MB();
            float yaw = exit.rot[1];
            ex.Box(Mats.Asphalt, exit.P + Vector3.up * 0.14f, new Vector3(12f, 0.04f, 64f), yaw, MB.F.Top);
            var q2 = Quaternion.Euler(0, yaw, 0);
            foreach (var side in new[] { -6.1f, 6.1f })
                ex.Box(Mats.Curb, exit.P + q2 * new Vector3(side, 0.18f, 0), new Vector3(0.25f, 0.06f, 64f), yaw, MB.F.All);
            for (float t = -28; t < 28; t += 9)
                ex.Box(Mats.RoadPaintYellow, exit.P + q2 * new Vector3(0, 0.162f, t), new Vector3(0.12f, 0.004f, 3f), yaw, MB.F.Top);
            ex.Build("Exit Road (Olympic Peninsula)", tRoads, true);
        }

        // ---------------------------------------------------------------- blocks (raised sidewalks)
        static readonly (string name, float x0, float z0, float x1, float z1, string inner)[] BlockList =
        {
            ("North Main West", -102f, 11.25f, -56f, 55f, "concrete"),
            ("North Main Centre", -56f, 11.25f, -6f, 55f, "concrete"),
            ("North Main East", 6f, 11.25f, 58.6f, 55f, "concrete"),
            ("Dock Block West", -102f, -33.25f, -56f, -11.25f, "concrete"),
            ("Dock Block Centre", -44f, -33.25f, -6f, -11.25f, "concrete"),
            ("Dock Block East", 6f, -33.25f, 58.6f, -11.25f, "concrete"),
            ("Lincoln Block", -102f, -69.25f, 58.6f, -45.25f, "concrete"),
            ("West Side", -173f, -69.25f, -114f, 55f, "grass"),
            ("Dock St End", 52f, -45.25f, 58.6f, -33.25f, "concrete"),
            ("South Fuel Block", -117f, -194f, -66f, -91.75f, "concrete"),
            ("Mall Block", -66f, -194f, 29f, -151.25f, "concrete"),
            ("Mall Lawn", -40f, -100f, 29f, -91.75f, "grass"),
            ("East Mall Block", 41f, -194f, 58.6f, -91.75f, "concrete"),
            ("Garage Block", -66f, -151.25f, -40f, -91.75f, "concrete"),
            ("Park", -173f, -108f, -147f, -91.75f, "grass"),
        };

        const float CurbH = 0.15f, Walk = 2.5f;

        static void BuildBlocks()
        {
            var mb = new MB();
            foreach (var b in BlockList)
            {
                Material inner = b.inner == "grass" ? Mats.Grass : Mats.Concrete;
                // slab top: sidewalk ring + inner fill
                float x0 = b.x0, z0 = b.z0, x1 = b.x1, z1 = b.z1;
                mb.BoxMinMax(Mats.Sidewalk, new Vector3(x0, 0, z0), new Vector3(x1, CurbH, z0 + Walk), MB.F.Top);
                mb.BoxMinMax(Mats.Sidewalk, new Vector3(x0, 0, z1 - Walk), new Vector3(x1, CurbH, z1), MB.F.Top);
                mb.BoxMinMax(Mats.Sidewalk, new Vector3(x0, 0, z0 + Walk), new Vector3(x0 + Walk, CurbH, z1 - Walk), MB.F.Top);
                mb.BoxMinMax(Mats.Sidewalk, new Vector3(x1 - Walk, 0, z0 + Walk), new Vector3(x1, CurbH, z1 - Walk), MB.F.Top);
                mb.BoxMinMax(inner, new Vector3(x0 + Walk, 0, z0 + Walk), new Vector3(x1 - Walk, CurbH - 0.001f, z1 - Walk), MB.F.Top);
                // curb stones and vertical faces
                var curb = Mats.Curb;
                mb.BoxMinMax(curb, new Vector3(x0, 0, z0), new Vector3(x1, CurbH + 0.005f, z0 + 0.22f), MB.F.Top | MB.F.Front | MB.F.Left | MB.F.Right);
                mb.BoxMinMax(curb, new Vector3(x0, 0, z1 - 0.22f), new Vector3(x1, CurbH + 0.005f, z1), MB.F.Top | MB.F.Back | MB.F.Left | MB.F.Right);
                mb.BoxMinMax(curb, new Vector3(x0, 0, z0), new Vector3(x0 + 0.22f, CurbH + 0.005f, z1), MB.F.Top | MB.F.Left);
                mb.BoxMinMax(curb, new Vector3(x1 - 0.22f, 0, z0), new Vector3(x1, CurbH + 0.005f, z1), MB.F.Top | MB.F.Right);
            }
            // mall parking lot at road level with stall markings
            var lot = new MB();
            lot.BoxMinMax(Mats.AsphaltWorn, new Vector3(-40, 0, -151.25f), new Vector3(29, 0.01f, -100), MB.F.Top);
            for (int row = 0; row < 4; row++)
            {
                float zr = -104f - row * 12f;
                for (float x = -36; x < 26; x += 2.7f)
                    lot.Box(Mats.RoadPaintWhite, new Vector3(x, 0.014f, zr - (row % 2 == 0 ? 0 : 5.4f) - 2.6f), new Vector3(0.1f, 0.004f, 5.2f), 0, MB.F.Top);
                // planted islands between double rows
                if (row % 2 == 1)
                {
                    lot.BoxMinMax(Mats.Curb, new Vector3(-36, 0, zr - 6.3f), new Vector3(26, CurbH, zr - 5.1f), MB.F.NoBottom);
                    lot.BoxMinMax(Mats.Grass, new Vector3(-35.8f, 0, zr - 6.1f), new Vector3(25.8f, CurbH + 0.01f, zr - 5.3f), MB.F.Top);
                }
            }
            lot.Build("Mall Parking Lot", tRoads, true);
            mb.Build("Sidewalks and Blocks", tBlocks, true);
        }

        // ---------------------------------------------------------------- South Tacoma hill
        public const float HillTop = 3.42f;

        public static float HillH(float x, float z)
        {
            if (x > -117f || z > -94f) return 0;
            if (x > -147f) return HillTop * Mathf.Clamp01((-94f - z) / 26f);
            float t = Mathf.Clamp01((-108f - z) / 12f);
            return HillTop * Mathf.SmoothStep(0, 1, t);
        }

        static void BuildHill()
        {
            var mb = new MB();
            var grass = Mats.Grass;
            float step = 2f;
            for (float x = -173; x < -117 - 0.01f; x += step)
            for (float z = -194; z < -94 - 0.01f; z += step)
            {
                float xa = x, xb = Mathf.Min(x + step, -117), za = z, zb = Mathf.Min(z + step, -94);
                var a = new Vector3(xa, HillH(xa + 0.001f, za + 0.001f) + 0.01f, za);
                var b = new Vector3(xa, HillH(xa + 0.001f, zb - 0.001f) + 0.01f, zb);
                var c = new Vector3(xb, HillH(xb - 0.001f, zb - 0.001f) + 0.01f, zb);
                var d = new Vector3(xb, HillH(xb - 0.001f, za + 0.001f) + 0.01f, za);
                if (a.y < 0.02f && b.y < 0.02f && c.y < 0.02f && d.y < 0.02f) continue;
                mb.QuadFacing(grass, a, b, c, d, Vector3.up);
            }
            // retaining walls: east face of the hill (x = -117) and the town-limit faces
            var wallMat = Mats.PBR("concrete_wall_008", 3f, new Color(0.7f, 0.7f, 0.68f), 0.35f);
            for (float z = -194; z < -94; z += step)
            {
                float h0 = HillH(-117.01f, z + 0.001f), h1 = HillH(-117.01f, Mathf.Min(z + step, -94) - 0.001f);
                if (h0 < 0.01f && h1 < 0.01f) continue;
                mb.QuadFacing(wallMat, new Vector3(-117, 0, z), new Vector3(-117, h0 + 0.01f, z),
                    new Vector3(-117, h1 + 0.01f, z + step), new Vector3(-117, 0, z + step), Vector3.right);
            }
            mb.QuadFacing(wallMat, new Vector3(-173, 0, -194), new Vector3(-117, 0, -194), new Vector3(-117, HillTop, -194), new Vector3(-173, HillTop, -194), Vector3.back);
            // concrete coping along the top of the east wall
            mb.BoxMinMax(Mats.Curb, new Vector3(-117.3f, HillTop, -194), new Vector3(-116.9f, HillTop + 0.25f, -120), MB.F.NoBottom);
            mb.Build("South Tacoma Hill", tBlocks, true);

            // hill streets (draped asphalt strips + sidewalks) : S Alder St (N-S), S 41st and S 43rd (E-W)
            var rd = new MB();
            void Strip(float x0, float z0, float x1, float z1, Material m, float lift)
            {
                for (float z = z0; z < z1 - 0.01f; z += 2f)
                {
                    float za = z, zb = Mathf.Min(z + 2f, z1);
                    float ya = HillH((x0 + x1) / 2, za) + lift, yb = HillH((x0 + x1) / 2, zb) + lift;
                    rd.QuadFacing(m, new Vector3(x0, ya, za), new Vector3(x0, yb, zb), new Vector3(x1, yb, zb), new Vector3(x1, ya, za), Vector3.up);
                }
            }
            Strip(-146.6f, -194f, -134.4f, -94f, Mats.Asphalt, 0.03f);
            Strip(-149.1f, -194f, -146.6f, -108f, Mats.Sidewalk, 0.18f);
            Strip(-134.4f, -194f, -131.9f, -94f, Mats.Sidewalk, 0.18f);
            foreach (var zc in new[] { -142f, -173f })
            {
                rd.BoxMinMax(Mats.Asphalt, new Vector3(-173, HillTop, zc - 4f), new Vector3(-117.5f, HillTop + 0.03f, zc + 4f), MB.F.Top);
                rd.BoxMinMax(Mats.Sidewalk, new Vector3(-173, HillTop, zc + 4f), new Vector3(-117.5f, HillTop + 0.18f, zc + 6f), MB.F.Top | MB.F.Front);
                rd.BoxMinMax(Mats.Sidewalk, new Vector3(-173, HillTop, zc - 6f), new Vector3(-117.5f, HillTop + 0.18f, zc - 4f), MB.F.Top | MB.F.Back);
                for (float x = -170; x < -120; x += 9)
                    rd.Box(Mats.RoadPaintYellow, new Vector3(x, HillTop + 0.035f, zc), new Vector3(3f, 0.004f, 0.1f), 0, MB.F.Top);
            }
            for (float z = -190; z > -120; z -= 9)
                rd.Box(Mats.RoadPaintYellow, new Vector3(-140.5f, HillH(-140.5f, z) + 0.035f, z), new Vector3(0.1f, 0.004f, 3f), 0, MB.F.Top);
            rd.Build("Hill Streets", tRoads, true);
        }
    }
}
