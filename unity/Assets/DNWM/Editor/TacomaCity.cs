// Real Tacoma streets, bridges, railways and buildings from OpenStreetMap, at 1:1 on the USGS terrain.
// Data: C:/AI/datasets/osm/tacoma_city.txt (tools/osm_to_unity.py). Buildings use the building kit (real
// openings, porches, gable roofs, shop fronts) fitted to each footprint's oriented rectangle, facing the
// nearest street. Everything is merged per 200 m chunk (one mesh per chunk and layer) to keep draw calls low.
// Batch: -executeMethod DNWM.EditorTools.TacomaCity.BatchBuild   (opens the Tacoma terrain scene and adds the city)
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using Random = System.Random;

namespace DNWM.EditorTools
{
    public static class TacomaCity
    {
        const string DataPath = "C:/AI/datasets/osm/tacoma_city.txt";
        const string MeshDir = "Assets/DNWM/Generated/Meshes/Tacoma";
        const float Chunk = 200f;
        // area built in this pass (metres around the Lincoln District origin)
        public static Rect Region = new Rect(-1200, -1200, 2400, 2400);

        class Way
        {
            public string Kind, Name, Layer;
            public bool Bridge, Tunnel, Rail;
            public float Width;
            public int Rank;
            public List<Vector2> Pts;
        }

        class Bld
        {
            public string Kind, Landuse, Name, Shop, Amenity;
            public int Levels;
            public List<Vector2> Ring;
        }

        static List<Way> ways;
        static List<Bld> blds;
        static Dictionary<(int, int), List<(Vector2 p, Vector2 dir, float halfW)>> roadGrid;

        static readonly Dictionary<string, (float w, int rank, bool sidewalk)> RoadSpec = new Dictionary<string, (float, int, bool)>
        {
            { "motorway", (15f, 9, false) }, { "trunk", (13f, 8, false) }, { "primary", (13f, 7, true) },
            { "secondary", (11f, 6, true) }, { "tertiary", (10f, 5, true) }, { "residential", (8.5f, 4, true) },
            { "unclassified", (7.5f, 4, true) }, { "living_street", (6f, 3, true) }, { "pedestrian", (6f, 2, false) },
            { "motorway_link", (7f, 8, false) }, { "trunk_link", (7f, 7, false) }, { "primary_link", (7f, 6, false) },
            { "secondary_link", (7f, 5, false) }, { "tertiary_link", (6.5f, 4, false) }, { "service", (4.5f, 1, false) },
        };

        // ------------------------------------------------------------------ data

        static List<Vector2> ParsePts(string s)
        {
            var list = new List<Vector2>();
            foreach (var p in s.Split(';'))
            {
                var xz = p.Split(',');
                if (xz.Length == 2)
                    list.Add(new Vector2(float.Parse(xz[0], CultureInfo.InvariantCulture), float.Parse(xz[1], CultureInfo.InvariantCulture)));
            }
            return list;
        }

        static void Load()
        {
            ways = new List<Way>();
            blds = new List<Bld>();
            foreach (var line in File.ReadLines(DataPath))
            {
                var f = line.Split('|');
                switch (f[0])
                {
                    case "B":
                        int.TryParse(f[2], NumberStyles.Any, CultureInfo.InvariantCulture, out var lv);
                        blds.Add(new Bld { Kind = f[1], Levels = lv, Landuse = f[3], Name = f[4], Shop = f[5], Amenity = f[6], Ring = ParsePts(f[7]) });
                        break;
                    case "R":
                        if (!RoadSpec.TryGetValue(f[1], out var spec)) continue;
                        float w = spec.w;
                        if (float.TryParse(f[6], NumberStyles.Any, CultureInfo.InvariantCulture, out var ow) && ow > 2) w = ow;
                        else if (int.TryParse(f[5], out var lanes) && lanes > 0) w = Mathf.Max(w * 0.6f, lanes * 3.4f + 1f);
                        ways.Add(new Way { Kind = f[1], Bridge = f[2] == "1", Tunnel = f[3] == "1", Layer = f[4], Width = w, Rank = spec.rank, Name = f[8], Pts = ParsePts(f[9]) });
                        break;
                    case "L":
                        if (f[1] != "rail" && f[1] != "light_rail" && f[1] != "tram") continue;
                        ways.Add(new Way { Kind = f[1], Rail = true, Bridge = f[2] == "1", Tunnel = f[3] == "1", Layer = f[4], Width = 3.4f, Rank = 0, Pts = ParsePts(f[5]) });
                        break;
                }
            }
            roadGrid = new Dictionary<(int, int), List<(Vector2, Vector2, float)>>();
            foreach (var w in ways)
            {
                if (w.Rail || w.Tunnel || w.Kind == "service") continue;
                for (int i = 0; i + 1 < w.Pts.Count; i++)
                {
                    var a = w.Pts[i];
                    var b = w.Pts[i + 1];
                    var d = b - a;
                    float len = d.magnitude;
                    if (len < 0.01f) continue;
                    for (float t = 0; t <= len; t += 4f)
                    {
                        var p = a + d * (t / len);
                        var key = ((int)Mathf.Floor(p.x / 25f), (int)Mathf.Floor(p.y / 25f));
                        if (!roadGrid.TryGetValue(key, out var l)) roadGrid[key] = l = new List<(Vector2, Vector2, float)>();
                        l.Add((p, d / len, w.Width / 2));
                    }
                }
            }
            Debug.Log($"[DNWM] OSM: {blds.Count} buildings, {ways.Count} ways");
        }

        static float NearestRoad(Vector2 p, out Vector2 at)
        {
            at = p;
            float best = float.MaxValue;
            int cx = (int)Mathf.Floor(p.x / 25f), cz = (int)Mathf.Floor(p.y / 25f);
            for (int dz = -2; dz <= 2; dz++)
            for (int dx = -2; dx <= 2; dx++)
            {
                if (!roadGrid.TryGetValue((cx + dx, cz + dz), out var l)) continue;
                foreach (var r in l)
                {
                    float d = (r.p - p).sqrMagnitude;
                    if (d < best) { best = d; at = r.p; }
                }
            }
            return Mathf.Sqrt(best);
        }

        static float H(Vector2 p) => TerrainBuilder.Elevation(p.x, p.y);

        // ------------------------------------------------------------------ build

        [MenuItem("DNWM/Build Tacoma City (OSM)")]
        public static void Build()
        {
            EditorSceneManager.OpenScene(TerrainBuilder.ScenePath, OpenSceneMode.Single);
            var old = GameObject.Find("Tacoma City");
            if (old) Object.DestroyImmediate(old);
            Mats.Reset();
            Load();
            if (AssetDatabase.IsValidFolder(MeshDir)) AssetDatabase.DeleteAsset(MeshDir);
            Directory.CreateDirectory(MeshDir);
            AssetDatabase.Refresh();

            var root = new GameObject("Tacoma City").transform;
            var chunks = new Dictionary<(int, int), Transform>();
            Transform ChunkOf(Vector2 p, string layer)
            {
                var key = ((int)Mathf.Floor(p.x / Chunk), (int)Mathf.Floor(p.y / Chunk));
                if (!chunks.TryGetValue(key, out var c))
                {
                    c = new GameObject($"Chunk {key.Item1},{key.Item2}").transform;
                    c.SetParent(root, false);
                    chunks[key] = c;
                }
                var t = c.Find(layer);
                if (t == null) { t = new GameObject(layer).transform; t.SetParent(c, false); }
                return t;
            }

            MeshStore.Disabled = true;
            try
            {
                BuildWays(ChunkOf);
                int n = 0;
                foreach (var b in blds)
                {
                    if (!Region.Contains(b.Ring[0])) continue;
                    if (BuildBuilding(b, ChunkOf)) n++;
                    if (n % 500 == 0) Debug.Log($"[DNWM] buildings {n}");
                }
                Debug.Log($"[DNWM] buildings built: {n}");
            }
            finally
            {
                MeshStore.Disabled = false;
            }

            foreach (var kv in chunks)
                foreach (Transform layer in kv.Value.Cast<Transform>().ToList())
                    Combine(layer, $"{kv.Key.Item1}_{kv.Key.Item2}_{layer.name}");
            EditorSceneManager.MarkSceneDirty(root.gameObject.scene);
            EditorSceneManager.SaveScene(root.gameObject.scene);
            AssetDatabase.SaveAssets();
            Debug.Log("[DNWM] Tacoma city built");
        }

        // ------------------------------------------------------------------ roads, bridges, railways

        static void BuildWays(System.Func<Vector2, string, Transform> chunkOf)
        {
            var builders = new Dictionary<Transform, MB>();
            MB Get(Vector2 p, string layer)
            {
                var t = chunkOf(p, layer);
                if (!builders.TryGetValue(t, out var mb)) builders[t] = mb = new MB();
                return mb;
            }
            var asphalt = Mats.Asphalt;
            var walk = Mats.PBR("concrete_pavement", 3f, new Color(0.98f, 1f, 1f), 0.3f);
            var curb = Mats.Curb;
            var yellow = Mats.RoadPaintYellow;
            var white = Mats.RoadPaintWhite;
            var concrete = Mats.PBR("concrete_wall_008", 3f, new Color(0.75f, 0.75f, 0.72f), 0.3f);
            var ballast = Mats.Gravel;
            var steel = Mats.Plain("Rail_Steel", new Color(0.35f, 0.33f, 0.3f), 0.6f, 0.8f);
            var ties = Mats.PBR("dark_wooden_planks", 2f, new Color(0.45f, 0.4f, 0.36f), 0.2f);

            foreach (var w in ways)
            {
                if (w.Tunnel) continue;
                var pts = Resample(w.Pts, w.Bridge ? 6f : 4f);
                if (pts.Count < 2 || !pts.Any(p => Region.Contains(p))) continue;
                var ys = new float[pts.Count];
                if (w.Bridge)
                {
                    // straight deck between the two abutments, never below the ground
                    float y0 = H(pts[0]), y1 = H(pts[pts.Count - 1]);
                    float total = 0;
                    var cum = new float[pts.Count];
                    for (int i = 1; i < pts.Count; i++) cum[i] = total += (pts[i] - pts[i - 1]).magnitude;
                    for (int i = 0; i < pts.Count; i++)
                        ys[i] = Mathf.Max(Mathf.Lerp(y0, y1, total > 0 ? cum[i] / total : 0) + 0.2f, H(pts[i]) + 0.4f);
                }
                else
                    for (int i = 0; i < pts.Count; i++) ys[i] = H(pts[i]) + 0.18f + w.Rank * 0.006f;

                float hw = w.Width / 2;
                bool walks = !w.Rail && !w.Bridge && RoadSpec[w.Kind].sidewalk;
                for (int i = 0; i + 1 < pts.Count; i++)
                {
                    var a = pts[i];
                    var b = pts[i + 1];
                    var mid = (a + b) / 2;
                    if (!Region.Contains(mid)) continue;
                    var na = Normal(pts, i);
                    var nb = Normal(pts, i + 1);
                    var mb = Get(mid, w.Rail ? "Rail" : w.Bridge ? "Bridges" : "Roads");
                    Vector3 P(Vector2 p, Vector2 nrm, float off, float y) => new Vector3(p.x + nrm.x * off, y, p.y + nrm.y * off);
                    float ya = ys[i], yb = ys[i + 1];
                    if (w.Rail)
                    {
                        float ra = ya + (w.Bridge ? 0f : 0.1f), rb = yb + (w.Bridge ? 0f : 0.1f);
                        Ribbon(mb, ballast, a, b, na, nb, -1.7f, 1.7f, ra + 0.15f, rb + 0.15f);
                        foreach (var g in new[] { -0.72f, 0.72f })
                            mb.Box(steel, Vector3.Lerp(P(a, na, g, ra + 0.33f), P(b, nb, g, rb + 0.33f), 0.5f),
                                new Vector3(0.08f, 0.16f, (b - a).magnitude + 0.02f), Yaw(b - a), MB.F.NoBottom);
                        float len = (b - a).magnitude;
                        for (float t = 0.3f; t < len; t += 0.65f)
                        {
                            var p = Vector2.Lerp(a, b, t / len);
                            mb.Box(ties, new Vector3(p.x, Mathf.Lerp(ra, rb, t / len) + 0.2f, p.y), new Vector3(2.5f, 0.1f, 0.24f), Yaw(b - a), MB.F.NoBottom);
                        }
                    }
                    else
                    {
                        Ribbon(mb, asphalt, a, b, na, nb, -hw, hw, ya, yb);
                        if (w.Rank >= 5 && !w.Kind.EndsWith("_link"))
                        {
                            Ribbon(mb, yellow, a, b, na, nb, -0.2f, -0.08f, ya + 0.012f, yb + 0.012f);
                            Ribbon(mb, yellow, a, b, na, nb, 0.08f, 0.2f, ya + 0.012f, yb + 0.012f);
                            Ribbon(mb, white, a, b, na, nb, -hw + 0.3f, -hw + 0.42f, ya + 0.012f, yb + 0.012f);
                            Ribbon(mb, white, a, b, na, nb, hw - 0.42f, hw - 0.3f, ya + 0.012f, yb + 0.012f);
                        }
                    }
                    if (walks)
                        foreach (var side in new[] { -1f, 1f })
                        {
                            var sm = mid + Vector2.Lerp(na, nb, 0.5f) * side * (hw + 1.2f);
                            var c = TerrainBuilder.Cover(sm.x, sm.y);
                            if (c == 5) continue; // another road or a parking lot: no sidewalk there
                            float o0 = side * hw, o1 = side * (hw + 2.2f);
                            Ribbon(mb, walk, a, b, na, nb, Mathf.Min(o0, o1), Mathf.Max(o0, o1), ya + 0.15f, yb + 0.15f);
                            // curb face
                            mb.Quad(curb, P(a, na, o0, ya - 0.05f), P(a, na, o0, ya + 0.15f), P(b, nb, o0, yb + 0.15f), P(b, nb, o0, yb - 0.05f));
                            mb.Quad(curb, P(b, nb, o0, yb - 0.05f), P(b, nb, o0, yb + 0.15f), P(a, na, o0, ya + 0.15f), P(a, na, o0, ya - 0.05f));
                        }
                    if (w.Bridge)
                    {
                        float half = w.Rail ? 2.4f : hw + 0.5f;
                        // slab underside and edges
                        Ribbon(mb, concrete, b, a, nb, na, -half, half, yb - 1.1f, ya - 1.1f);
                        foreach (var side in new[] { -1f, 1f })
                        {
                            float o = side * half;
                            var q0 = P(a, na, o, ya - 1.1f);
                            var q1 = P(b, nb, o, yb - 1.1f);
                            var q2 = P(b, nb, o, yb + 1.0f);
                            var q3 = P(a, na, o, ya + 1.0f);
                            mb.Quad(concrete, q0, q3, q2, q1);
                            mb.Quad(concrete, q1, q2, q3, q0);
                            var r0 = P(a, na, o - side * 0.3f, ya + 1.0f);
                            var r1 = P(b, nb, o - side * 0.3f, yb + 1.0f);
                            mb.Quad(concrete, q3, r0, r1, q2);
                            mb.Quad(concrete, q2, r1, r0, q3);
                            var i0 = P(a, na, o - side * 0.3f, ya);
                            var i1 = P(b, nb, o - side * 0.3f, yb);
                            mb.Quad(concrete, i0, r0, r1, i1);
                            mb.Quad(concrete, i1, r1, r0, i0);
                        }
                        // piers every ~36 m where the deck is high above the ground
                        if (i % 6 == 3)
                        {
                            float g = H(mid) - 0.5f, top = (ya + yb) / 2 - 1.1f;
                            if (top - g > 3f)
                            {
                                var pc = new Vector3(mid.x, (g + top) / 2, mid.y);
                                mb.Box(concrete, pc, new Vector3(half * 1.6f, top - g, 1.6f), Yaw(b - a) + 90f, MB.F.NoBottom);
                            }
                        }
                    }
                }
            }
            foreach (var kv in builders) kv.Value.Build(kv.Key.name, kv.Key, true);
        }

        static float Yaw(Vector2 d) => Mathf.Atan2(d.x, d.y) * Mathf.Rad2Deg;

        static List<Vector2> Resample(List<Vector2> src, float step)
        {
            var o = new List<Vector2> { src[0] };
            for (int i = 0; i + 1 < src.Count; i++)
            {
                var a = src[i];
                var b = src[i + 1];
                float len = (b - a).magnitude;
                int n = Mathf.Max(1, Mathf.CeilToInt(len / step));
                for (int k = 1; k <= n; k++) o.Add(Vector2.Lerp(a, b, k / (float)n));
            }
            return o;
        }

        // left-hand normal at vertex i (mitred average of the adjacent segments)
        static Vector2 Normal(List<Vector2> p, int i)
        {
            var d0 = i > 0 ? (p[i] - p[i - 1]).normalized : Vector2.zero;
            var d1 = i + 1 < p.Count ? (p[i + 1] - p[i]).normalized : Vector2.zero;
            var d = (d0 + d1).normalized;
            if (d == Vector2.zero) d = d0 != Vector2.zero ? d0 : d1;
            var n = new Vector2(-d.y, d.x);
            float miter = Mathf.Max(0.5f, Vector2.Dot(n, new Vector2(-(d1 != Vector2.zero ? d1 : d0).y, (d1 != Vector2.zero ? d1 : d0).x)));
            return n / miter;
        }

        static void Ribbon(MB mb, Material m, Vector2 a, Vector2 b, Vector2 na, Vector2 nb, float o0, float o1, float ya, float yb)
        {
            var p0 = new Vector3(a.x + na.x * o0, ya, a.y + na.y * o0);
            var p1 = new Vector3(a.x + na.x * o1, ya, a.y + na.y * o1);
            var p2 = new Vector3(b.x + nb.x * o1, yb, b.y + nb.y * o1);
            var p3 = new Vector3(b.x + nb.x * o0, yb, b.y + nb.y * o0);
            mb.QuadFacing(m, p0, p1, p2, p3, Vector3.up);
        }

        // ------------------------------------------------------------------ buildings

        static float Area(List<Vector2> r)
        {
            float s = 0;
            for (int i = 0, j = r.Count - 1; i < r.Count; j = i++) s += r[j].x * r[i].y - r[i].x * r[j].y;
            return Mathf.Abs(s) / 2;
        }

        // minimum-area oriented rectangle: centre, axis u (unit), half sizes along u and v
        static (Vector2 c, Vector2 u, float hu, float hv) MinRect(List<Vector2> r)
        {
            float best = float.MaxValue;
            (Vector2, Vector2, float, float) res = (r[0], Vector2.right, 1, 1);
            for (int i = 0; i < r.Count; i++)
            {
                var e = r[(i + 1) % r.Count] - r[i];
                if (e.sqrMagnitude < 0.25f) continue;
                var u = e.normalized;
                var v = new Vector2(-u.y, u.x);
                float u0 = float.MaxValue, u1 = float.MinValue, v0 = float.MaxValue, v1 = float.MinValue;
                foreach (var p in r)
                {
                    float pu = Vector2.Dot(p, u), pv = Vector2.Dot(p, v);
                    u0 = Mathf.Min(u0, pu); u1 = Mathf.Max(u1, pu); v0 = Mathf.Min(v0, pv); v1 = Mathf.Max(v1, pv);
                }
                float area = (u1 - u0) * (v1 - v0);
                if (area < best)
                {
                    best = area;
                    res = (u * ((u0 + u1) / 2) + v * ((v0 + v1) / 2), u, (u1 - u0) / 2, (v1 - v0) / 2);
                }
            }
            return res;
        }

        static readonly Color[] HouseColors =
        {
            new Color(0.93f, 0.92f, 0.88f), new Color(0.62f, 0.7f, 0.72f), new Color(0.78f, 0.74f, 0.6f), new Color(0.55f, 0.6f, 0.5f),
            new Color(0.85f, 0.8f, 0.7f), new Color(0.5f, 0.55f, 0.62f), new Color(0.72f, 0.55f, 0.45f), new Color(0.9f, 0.86f, 0.72f),
            new Color(0.42f, 0.45f, 0.4f), new Color(0.8f, 0.8f, 0.82f), new Color(0.65f, 0.45f, 0.38f), new Color(0.95f, 0.95f, 0.93f),
        };

        // painted lap siding: clean white planks tinted with the house colour
        static Material Siding(Color c) => Mats.PBR("white_planks_clean", 2.2f, c, 0.3f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c));

        static readonly string[] CivicKinds = { "school", "religious", "church", "chapel", "government", "hospital", "college", "university", "fire_station", "civic", "public", "train_station" };

        static bool BuildBuilding(Bld b, System.Func<Vector2, string, Transform> chunkOf)
        {
            float area = Area(b.Ring);
            if (area < 14f) return false;
            var (c, u, hu, hv) = MinRect(b.Ring);
            // shrink rectangles that badly overfill an irregular footprint
            float fill = area / (4 * hu * hv);
            if (fill < 0.8f) { float k = Mathf.Sqrt(Mathf.Max(fill, 0.5f) / 0.8f); hu *= k; hv *= k; }
            var v = new Vector2(-u.y, u.x);

            // front = side whose outward normal points at the nearest street
            var sides = new[] { (n: u, half: hu, other: hv), (n: -u, half: hu, other: hv), (n: v, half: hv, other: hu), (n: -v, half: hv, other: hu) };
            var front = sides[2];
            float bestD = float.MaxValue;
            foreach (var s in sides)
            {
                var probe = c + s.n * (s.half + 6f);
                float d = NearestRoad(probe, out _);
                if (d < bestD) { bestD = d; front = s; }
            }
            var nrm = front.n;
            float W = front.other * 2, D = front.half * 2;
            float yaw = Mathf.Atan2(-nrm.x, -nrm.y) * Mathf.Rad2Deg;
            var frontC = c + nrm * front.half;
            float ground = float.MaxValue;
            foreach (var p in b.Ring) ground = Mathf.Min(ground, H(p));
            ground = Mathf.Min(ground, H(c));

            var rnd = new Random((int)(c.x * 73856093) ^ (int)(c.y * 19349663));
            var spec = new BuildingSpec
            {
                Name = string.IsNullOrEmpty(b.Name) ? "Building" : b.Name, Pos = new Vector3(frontC.x, ground, frontC.y), Yaw = yaw,
                W = W, D = D, Seed = rnd.Next(), Sign = null, Interior = false, RoofProps = false, DoorX = 0
            };
            string kind = b.Kind;
            bool residentialArea = b.Landuse == "residential" || b.Landuse == "";
            string layer;
            if (kind == "garage" || kind == "garages" || kind == "carport" || kind == "shed" || (area < 45f && residentialArea))
            {
                spec.Style = Style.Industrial; spec.Floors = 1; spec.GroundH = 2.9f; spec.ShopFront = false; spec.Cornice = false;
                spec.Parapet = 0.25f; spec.WindowsOnSides = false; spec.GarageW = Mathf.Min(W - 0.8f, 2.8f); spec.GarageH = 2.3f;
                spec.GarageDoors = W > 3.4f ? new[] { 0f } : null;
                spec.WallMat = Siding(HouseColors[rnd.Next(HouseColors.Length)]);
                spec.DoorX = W > 3.4f ? 0 : 0; spec.DoorW = 0.9f;
                layer = "Houses";
            }
            else if ((kind == "house" || kind == "detached" || kind == "residential" || kind == "yes" || kind == "terrace") && residentialArea && area < 320f)
            {
                spec.Style = Style.House;
                spec.Floors = b.Levels > 0 ? Mathf.Clamp(b.Levels, 1, 3) : (area > 150f ? 2 : (rnd.NextDouble() < 0.45 ? 2 : 1));
                spec.GroundH = 2.9f; spec.FloorH = 2.8f;
                var col = HouseColors[rnd.Next(HouseColors.Length)];
                spec.WallMat = rnd.NextDouble() < 0.82
                    ? Siding(col)
                    : Mats.PBR("painted_plaster_wall", 3f, col, 0.3f, 1f, "_" + ColorUtility.ToHtmlStringRGB(col));
                spec.DoorX = Mathf.Clamp((float)(rnd.NextDouble() - 0.5) * W * 0.5f, -W / 2 + 1.6f, W / 2 - 1.6f);
                if (W < 4.5f) spec.DoorX = 0;
                layer = "Houses";
            }
            else if (CivicKinds.Contains(kind) || !string.IsNullOrEmpty(b.Amenity) && (b.Amenity == "school" || b.Amenity == "place_of_worship"))
            {
                spec.Style = Style.Civic; spec.Floors = b.Levels > 0 ? b.Levels : 2; spec.ShopFront = false;
                spec.WallMat = rnd.NextDouble() < 0.6 ? Mats.PBR("red_brick", 3f, Color.white, 0.6f) : Mats.PBR("concrete_wall_008", 4f, new Color(0.93f, 0.89f, 0.8f), 0.4f);
                layer = "Buildings";
            }
            else if (kind == "industrial" || kind == "warehouse" || b.Landuse == "industrial" || b.Landuse == "harbour")
            {
                spec.Style = Style.Industrial; spec.Floors = 1; spec.GroundH = area > 600 ? 8f : 5.5f; spec.ShopFront = false;
                spec.GarageDoors = W > 12 ? new[] { -W / 4, W / 4 } : W > 6 ? new[] { W / 4 } : null;
                spec.DoorX = W > 6 ? -W / 4 : 0;
                spec.WallMat = rnd.NextDouble() < 0.5 ? Mats.Corrugated : Mats.PBR("beige_wall_001", 3f, new Color(0.92f, 0.9f, 0.86f), 0.4f);
                layer = "Buildings";
            }
            else if (kind == "apartments" || kind == "dormitory" || (residentialArea && area >= 320f))
            {
                spec.Style = Style.Commercial; spec.ShopFront = false; spec.Floors = b.Levels > 0 ? b.Levels : (area > 900 ? 4 : 3);
                spec.GroundH = 3.4f; spec.FloorH = 3.0f;
                spec.WallMat = rnd.NextDouble() < 0.5 ? Mats.PBR("brick_wall_02", 3f, Color.white, 0.6f)
                    : Siding(HouseColors[rnd.Next(HouseColors.Length)]);
                layer = "Buildings";
            }
            else
            {
                // shops, offices, retail strips
                bool big = area > 2500f;
                spec.Style = big ? Style.BigBox : Style.Commercial;
                spec.ShopFront = true;
                spec.Floors = b.Levels > 0 ? b.Levels : big ? 1 : (rnd.NextDouble() < 0.6 ? 1 : 2);
                spec.Awning = !big && rnd.NextDouble() < 0.3;
                spec.Interior = !big;
                var pick = rnd.Next(5);
                spec.WallMat = pick == 0 ? Mats.PBR("red_brick", 3f, Color.white, 0.6f)
                    : pick == 1 ? Mats.PBR("painted_brick", 3f, HouseColors[rnd.Next(HouseColors.Length)], 0.6f, 1f, "_shop")
                    : pick == 2 ? Mats.PBR("concrete_panels", 6f, new Color(0.85f, 0.83f, 0.78f), 0.45f)
                    : pick == 3 ? Mats.PBR("beige_wall_001", 3f, new Color(0.95f, 0.92f, 0.86f), 0.4f)
                    : Mats.PBR("brick_wall_02", 3f, Color.white, 0.6f);
                spec.DoorX = Mathf.Clamp((float)(rnd.NextDouble() - 0.5) * W * 0.4f, -W / 2 + 2f, W / 2 - 2f);
                if (W < 6f) spec.DoorX = 0;
                layer = "Buildings";
            }
            if (W < 2.5f || D < 2.5f) return false;
            Kit.Build(spec, chunkOf(c, layer));
            return true;
        }

        // ------------------------------------------------------------------ merge

        static void Combine(Transform layer, string name)
        {
            var byMat = new Dictionary<Material, List<CombineInstance>>();
            foreach (var mf in layer.GetComponentsInChildren<MeshFilter>(true))
            {
                var mr = mf.GetComponent<MeshRenderer>();
                if (mr == null || mf.sharedMesh == null) continue;
                var mats = mr.sharedMaterials;
                for (int s = 0; s < mf.sharedMesh.subMeshCount && s < mats.Length; s++)
                {
                    if (mats[s] == null) continue;
                    if (!byMat.TryGetValue(mats[s], out var l)) byMat[mats[s]] = l = new List<CombineInstance>();
                    l.Add(new CombineInstance { mesh = mf.sharedMesh, subMeshIndex = s, transform = layer.worldToLocalMatrix * mf.transform.localToWorldMatrix });
                }
            }
            var parts = new List<CombineInstance>();
            var order = new List<Material>();
            foreach (var kv in byMat)
            {
                var m = new Mesh { indexFormat = IndexFormat.UInt32 };
                m.CombineMeshes(kv.Value.ToArray(), true, true);
                parts.Add(new CombineInstance { mesh = m, transform = Matrix4x4.identity });
                order.Add(kv.Key);
            }
            var kids = layer.Cast<Transform>().ToList();
            foreach (var k in kids) Object.DestroyImmediate(k.gameObject);
            if (parts.Count == 0) return;
            var mesh = new Mesh { name = name, indexFormat = IndexFormat.UInt32 };
            mesh.CombineMeshes(parts.ToArray(), false, false);
            mesh.RecalculateBounds();
            mesh.Optimize();
            AssetDatabase.CreateAsset(mesh, $"{MeshDir}/{name}.asset");
            foreach (var p in parts) Object.DestroyImmediate(p.mesh);
            layer.gameObject.AddComponent<MeshFilter>().sharedMesh = mesh;
            var r = layer.gameObject.AddComponent<MeshRenderer>();
            r.sharedMaterials = order.ToArray();
            if (layer.name != "Houses") layer.gameObject.AddComponent<MeshCollider>().sharedMesh = mesh;
            GameObjectUtility.SetStaticEditorFlags(layer.gameObject, StaticEditorFlags.BatchingStatic | StaticEditorFlags.OccludeeStatic | StaticEditorFlags.OccluderStatic);
        }

        public static void BatchBuild()
        {
            try
            {
                Build();
                var o = new Vector3(0, TerrainBuilder.Elevation(0, 0), 0);
                Shots.Capture("city", new[]
                {
                    ("c01_lincoln_iso", o, 45f, 45f, 90f, 30f),
                    ("c02_lincoln_close", o + new Vector3(30, 0, 40), 135f, 38f, 35f, 35f),
                    ("c03_houses", new Vector3(-400, TerrainBuilder.Elevation(-400, -300), -300), 45f, 45f, 90f, 30f),
                    ("c04_wide", o, 30f, 50f, 600f, 35f),
                    ("c05_i5_bridges", new Vector3(900, TerrainBuilder.Elevation(900, 600), 600), 300f, 35f, 300f, 35f),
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
