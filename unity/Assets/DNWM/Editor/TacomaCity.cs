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
        // area built (metres around the Lincoln District origin): the whole 10 km elevation tile;
        // the story district (2 km around the S 38th St business strip, out to I-5) gets the most finish
        public static Rect Region = new Rect(-4079, -4559, 10240, 10240);
        public static readonly Rect StoryDistrict = new Rect(-350, -900, 2000, 2000);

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
            public float Height; // metres, from OSM or Overture Maps when known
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
                        float bh = 0f;
                        if (f.Length > 8) float.TryParse(f[8], NumberStyles.Any, CultureInfo.InvariantCulture, out bh);
                        blds.Add(new Bld { Kind = f[1], Levels = lv, Landuse = f[3], Name = f[4], Shop = f[5], Amenity = f[6], Ring = ParsePts(f[7]), Height = bh });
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

        // nearest street sample (footways excluded) with its direction and half width
        static float NearestStreet(Vector2 p, out Vector2 at, out Vector2 dir, out float halfW)
        {
            at = p; dir = Vector2.up; halfW = 0f;
            float best = float.MaxValue;
            var (cx, cz) = ((int)Mathf.Floor(p.x / 25f), (int)Mathf.Floor(p.y / 25f));
            for (int dz = -2; dz <= 2; dz++)
            for (int dx = -2; dx <= 2; dx++)
            {
                if (!roadGrid.TryGetValue((cx + dx, cz + dz), out var l)) continue;
                foreach (var r in l)
                {
                    if (r.halfW < 2.4f) continue;
                    float d = (r.p - p).sqrMagnitude;
                    if (d < best) { best = d; at = r.p; dir = r.dir; halfW = r.halfW; }
                }
            }
            return Mathf.Sqrt(best);
        }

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
            ResetInstanced();
            streetTrees.Clear();
            propIndex.Clear();
            propMeshes.Clear();
            noGrass.Clear();
            houses.Clear();
            walkEdge.Clear(); signalNodes.Clear(); LoadLots();
            try
            {
                BuildWays(ChunkOf);
                TerrainBuilder.ClearGround(noGrass);
                Debug.Log($"[DNWM] ground cover cleared under {noGrass.Count} road segments");
                int n = 0;
                foreach (var b in blds)
                {
                    if (!Region.Contains(b.Ring[0])) continue;
                    if (BuildBuilding(b, ChunkOf)) n++;
                    if (n % 500 == 0) Debug.Log($"[DNWM] buildings {n}");
                }
                Debug.Log($"[DNWM] buildings built: {n}");
                StreetFurniture(ChunkOf);
                DressYards(ChunkOf);
                FinishInstanced(root);
                PlantStreetTrees();
            }
            finally
            {
                MeshStore.Disabled = false;
            }

            AssetDatabase.SaveAssets();
            foreach (var kv in chunks)
                foreach (Transform layer in kv.Value.Cast<Transform>().ToList())
                    Combine(layer, $"{kv.Key.Item1}_{kv.Key.Item2}_{layer.name}");
            EditorSceneManager.MarkSceneDirty(root.gameObject.scene);
            EditorSceneManager.SaveScene(root.gameObject.scene);
            AssetDatabase.SaveAssets();
            Debug.Log("[DNWM] Tacoma city built");
        }

        // ------------------------------------------------------------------ roads, bridges, railways

        // carriageways, kerbs, rails and sidewalks: no grass may grow through them
        static readonly List<(Vector2 a, Vector2 b, float r)> noGrass = new List<(Vector2, Vector2, float)>();
        // points along the yard-side edge of residential sidewalks, on a 25 m grid: front walks run to them
        static readonly Dictionary<(int, int), List<Vector2>> walkEdge = new Dictionary<(int, int), List<Vector2>>();
        static (int, int) Cell25(Vector2 p) => ((int)Mathf.Floor(p.x / 25f), (int)Mathf.Floor(p.y / 25f));
        static bool NearWalkEdge(Vector2 p, float r)
        {
            var (cx, cz) = Cell25(p);
            for (int dz = -1; dz <= 1; dz++)
            for (int dx = -1; dx <= 1; dx++)
                if (walkEdge.TryGetValue((cx + dx, cz + dz), out var l))
                    foreach (var q in l) if ((q - p).sqrMagnitude < r * r) return true;
            return false;
        }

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
            var walk = Mats.Sidewalk;
            var alley = Mats.PBR("acg_road013a", 6f, new Color(0.86f, 0.86f, 0.84f), 0.3f);
            var curb = Mats.Curb;
            var yellow = Mats.RoadPaintYellow;
            var white = Mats.RoadPaintWhite;
            var concrete = Mats.PBR("concrete_wall_008", 3f, new Color(0.75f, 0.75f, 0.72f), 0.3f);
            var ballast = Mats.Gravel;
            var steel = Mats.Plain("Rail_Steel", new Color(0.35f, 0.33f, 0.3f), 0.6f, 0.8f);
            var ties = Mats.PBR("dark_wooden_planks", 2f, new Color(0.45f, 0.4f, 0.36f), 0.2f);

            BuildJunctions(p => Get(p, "Roads"), asphalt, curb, walk);

            // where exactly two ways meet end to end (a street split into several OSM ways), both ends take the
            // shared bisector normal so curbs and sidewalks run on without a step
            var ends = new Dictionary<Vector2Int, List<(Way w, bool start)>>();
            Vector2Int Key(Vector2 p) => new Vector2Int(Mathf.RoundToInt(p.x * 10f), Mathf.RoundToInt(p.y * 10f));
            foreach (var w in ways)
            {
                if (w.Tunnel || w.Pts.Count < 2) continue;
                foreach (var st in new[] { true, false })
                {
                    var k = Key(st ? w.Pts[0] : w.Pts[w.Pts.Count - 1]);
                    if (!ends.TryGetValue(k, out var l)) ends[k] = l = new List<(Way, bool)>();
                    l.Add((w, st));
                }
            }
            // the other way's point next to the shared end, or null
            Vector2? Beyond(Way w, bool start)
            {
                var p = start ? w.Pts[0] : w.Pts[w.Pts.Count - 1];
                if (!ends.TryGetValue(Key(p), out var l) || l.Count != 2) return null;
                var (o, os) = l[0].w == w && l[0].start == start ? l[1] : l[0];
                if (o == w || o.Rail != w.Rail || o.Bridge != w.Bridge) return null;
                var q = os ? o.Pts[1] : o.Pts[o.Pts.Count - 2];
                return (q - p).sqrMagnitude > 1e-4f ? q : (Vector2?)null;
            }

            foreach (var w in ways)
            {
                if (w.Tunnel) continue;
                var pts = Resample(w.Pts, w.Bridge ? 6f : 4f);
                var ext = new List<Vector2>(pts);
                int shift = 0;
                if (pts.Count >= 2)
                {
                    var before = Beyond(w, true);
                    var after = Beyond(w, false);
                    if (before.HasValue) { ext.Insert(0, before.Value); shift = 1; }
                    if (after.HasValue) ext.Add(after.Value);
                }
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
                    for (int i = 0; i < pts.Count; i++) ys[i] = H(pts[i]) + (w.Rank <= 1 ? 0.1f : 0.18f + w.Rank * 0.006f);

                float hw = w.Width / 2;
                bool walks = !w.Rail && !w.Bridge && RoadSpec[w.Kind].sidewalk;
                var cumD = new float[pts.Count];
                for (int i = 1; i < pts.Count; i++) cumD[i] = cumD[i - 1] + (pts[i] - pts[i - 1]).magnitude;
                float wayLen = cumD[pts.Count - 1];
                for (int i = 0; i + 1 < pts.Count; i++)
                {
                    var a = pts[i];
                    var b = pts[i + 1];
                    var mid = (a + b) / 2;
                    if (!Region.Contains(mid)) continue;
                    var na = Normal(ext, i + shift);
                    var nb = Normal(ext, i + 1 + shift);
                    var mb = Get(mid, w.Rail ? "Rail" : w.Bridge ? "Bridges" : "Roads");
                    Vector3 P(Vector2 p, Vector2 nrm, float off, float y) => new Vector3(p.x + nrm.x * off, y, p.y + nrm.y * off);
                    float ya = ys[i], yb = ys[i + 1];
                    if (w.Rail)
                    {
                        float ra = ya + (w.Bridge ? 0f : 0.1f), rb = yb + (w.Bridge ? 0f : 0.1f);
                        Ribbon(mb, ballast, a, b, na, nb, -1.7f, 1.7f, ra + 0.15f, rb + 0.15f);
                        if (!w.Bridge) noGrass.Add((a, b, 1.9f));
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
                        // a parking aisle inside a paved lot is part of the lot's own surface: a second, darker ribbon
                        // on top of it only shows up as a ragged black band where the terrain pokes through
                        bool inLot = w.Kind == "service" && new[] { a, mid, b }.All(InLot);
                        if (inLot) continue;
                        Ribbon(mb, w.Rank <= 1 ? alley : asphalt, a, b, na, nb, -hw, hw, ya, yb);
                        if (!w.Bridge) noGrass.Add((a, b, hw + (walks ? 0.45f : 0.3f)));
                        if (w.Rank >= 5 && !w.Kind.EndsWith("_link"))
                        {
                            foreach (var (u0, u1) in Pieces(w, 0, cumD[i], cumD[i + 1]))
                            {
                                Piece(a, b, na, nb, ya, yb, u0, u1, out var qa, out var qb, out var qna, out var qnb, out var qya, out var qyb);
                                Ribbon(mb, yellow, qa, qb, qna, qnb, -0.2f, -0.08f, qya + 0.012f, qyb + 0.012f);
                                Ribbon(mb, yellow, qa, qb, qna, qnb, 0.08f, 0.2f, qya + 0.012f, qyb + 0.012f);
                            }
                            foreach (var sd in new[] { -1, 1 })
                                foreach (var (u0, u1) in Pieces(w, sd * 2, cumD[i], cumD[i + 1]))
                                {
                                    Piece(a, b, na, nb, ya, yb, u0, u1, out var qa, out var qb, out var qna, out var qnb, out var qya, out var qyb);
                                    Ribbon(mb, white, qa, qb, qna, qnb, sd * hw - sd * 0.36f - 0.06f, sd * hw - sd * 0.36f + 0.06f, qya + 0.012f, qyb + 0.012f);
                                }
                        }
                    }
                    if (walks)
                        foreach (var side in new[] { -1f, 1f })
                        foreach (var (u0, u1) in Pieces(w, (int)side, cumD[i], cumD[i + 1]))
                        {
                            Piece(a, b, na, nb, ya, yb, u0, u1, out var sa, out var sb, out var sna, out var snb, out var sya, out var syb);
                            float pd0 = Mathf.Lerp(cumD[i], cumD[i + 1], u0), pd1 = Mathf.Lerp(cumD[i], cumD[i + 1], u1);
                            // residential streets: curb, sa grass planting strip with street trees, then the sidewalk;
                            // arterials and shopping streets: one wide sidewalk from the curb to the buildings
                            bool strip = w.Rank <= 4;
                            float stripW = strip ? 1.8f : 0f, walkW = strip ? 1.5f : 2.8f, curbW = 0.22f;
                            float o0 = side * hw, oc = side * (hw + curbW);
                            // curb: top and street face
                            Ribbon(mb, curb, sa, sb, sna, snb, Mathf.Min(o0, oc), Mathf.Max(o0, oc), sya + 0.15f, syb + 0.15f);
                            mb.Quad(curb, P(sa, sna, o0, sya - 0.05f), P(sa, sna, o0, sya + 0.15f), P(sb, snb, o0, syb + 0.15f), P(sb, snb, o0, syb - 0.05f));
                            mb.Quad(curb, P(sb, snb, o0, syb - 0.05f), P(sb, snb, o0, syb + 0.15f), P(sa, sna, o0, sya + 0.15f), P(sa, sna, o0, sya - 0.05f));
                            float w0 = side * (hw + curbW + stripW), w1 = side * (hw + curbW + stripW + walkW);
                            float wa = sya + 0.15f, wb = syb + 0.15f;
                            if (strip)
                            {
                                // the walk follows the yards, sa few centimetres above the lawn
                                // highest of the inner edge, middle and outer edge: on a cross slope the lawn
                                // must not cover the uphill half of the walk
                                float HW(Vector2 q, Vector2 qn) => Mathf.Max(H(q + qn * w0), Mathf.Max(H(q + qn * (w0 + w1) / 2), H(q + qn * w1)));
                                wa = Mathf.Max(HW(sa, sna) + 0.07f, sya - 0.3f);
                                wb = Mathf.Max(HW(sb, snb) + 0.07f, syb - 0.3f);
                                float segL = (sb - sa).magnitude;
                                for (float t = 0; t <= segL; t += 0.8f)
                                {
                                    float u = segL > 0 ? t / segL : 0;
                                    var q = Vector2.Lerp(sa, sb, u) + Vector2.Lerp(sna, snb, u).normalized * (w1 - side * 0.1f);
                                    var ck = Cell25(q);
                                    if (!walkEdge.TryGetValue(ck, out var wl)) walkEdge[ck] = wl = new List<Vector2>();
                                    wl.Add(q);
                                }
                                // one tree slot every 9 m along the street, away from the corners
                                for (float t = Mathf.Ceil((pd0 - 6f) / 9f) * 9f + 6f; t < pd1; t += 9f)
                                {
                                    float u = (t - pd0) / Mathf.Max(1e-3f, pd1 - pd0);
                                    var tp = Vector2.Lerp(sa, sb, u) + Vector2.Lerp(sna, snb, u) * side * (hw + curbW + stripW / 2);
                                    var tc = TerrainBuilder.Cover(tp.x, tp.y);
                                    if (tc != 8 && tc != 255 && Hash01(tp) < 0.6f) streetTrees.Add(tp);
                                }
                            }
                            Ribbon(mb, walk, sa, sb, sna, snb, Mathf.Min(w0, w1), Mathf.Max(w0, w1), wa, wb);
                            noGrass.Add((sa + sna * ((w0 + w1) / 2), sb + snb * ((w0 + w1) / 2), Mathf.Abs(w1 - w0) / 2 + 0.1f));
                            StreetProps(w, side, sa, sb, sna, pd0, pd1, wayLen, hw, curbW + stripW, sya, syb);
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

        static float Hash01(Vector2 p)
        {
            uint h = (uint)(Mathf.RoundToInt(p.x * 10f) * 73856093) ^ (uint)(Mathf.RoundToInt(p.y * 10f) * 19349663);
            h ^= h >> 13; h *= 0x5bd1e995; h ^= h >> 15;
            return (h & 0xffffff) / (float)0x1000000;
        }

        // ------------------------------------------------------------------ parked cars and street lights
        // Downloaded models (RealisticMobileCars RMCar26, Pickup, SpaceZeta street lamps), drawn as GPU instances like
        // the houses. RMCar26 ships built-in pipeline shaders (a vertex-colour car paint and Standard): URP copies replace
        // them, a clear-coated paint (Complex Lit) in the common colours of US cars, PBR trim and tinted glass.

        const string RMDir = "Assets/RealisticMobileCars - Pro3DModels/RMCar26/";
        // only the stock body: variants B-D carry racing bumpers and spoilers
        static readonly string[] SedanModels = { RMDir + "Prefabs/RMCar26.prefab" };
        static readonly string[] PickupModels =
        {
            "Assets/Pickup/Prefabs/PickUp_Mate.prefab", "Assets/Pickup/Prefabs/PickUp_Metallic.prefab",
            "Assets/Pickup/Prefabs/PickUp_Mate_Dirt.prefab", "Assets/Pickup/Prefabs/PickUp_Mate_Dirt_Red.prefab",
        };
        // (name, colour, metallic, weight out of 100)
        static readonly (string name, Color c, float metal, int weight)[] CarPaints =
        {
            ("White", new Color(0.82f, 0.82f, 0.8f), 0.05f, 24), ("Black", new Color(0.02f, 0.02f, 0.025f), 0.4f, 19),
            ("Silver", new Color(0.55f, 0.56f, 0.58f), 0.85f, 17), ("Grey", new Color(0.22f, 0.23f, 0.24f), 0.7f, 14),
            ("Blue", new Color(0.04f, 0.09f, 0.22f), 0.6f, 9), ("Red", new Color(0.4f, 0.02f, 0.02f), 0.45f, 9),
            ("Beige", new Color(0.55f, 0.48f, 0.38f), 0.5f, 5), ("Green", new Color(0.07f, 0.15f, 0.11f), 0.6f, 3),
        };
        const string CarMatDir = "Assets/DNWM/Materials/Cars";

        static Material CarMaterial(string name, Shader shader, System.Action<Material> setup)
        {
            if (!AssetDatabase.IsValidFolder(CarMatDir)) AssetDatabase.CreateFolder("Assets/DNWM/Materials", "Cars");
            string path = $"{CarMatDir}/{name}.mat";
            var m = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (m == null) { m = new Material(shader) { name = name }; AssetDatabase.CreateAsset(m, path); }
            m.shader = shader;
            setup(m);
            m.enableInstancing = true;
            EditorUtility.SetDirty(m);
            return m;
        }

        static Texture2D RMTex(string file) => AssetDatabase.LoadAssetAtPath<Texture2D>(RMDir + "Materials/" + file);

        // replaces the RMCar26 materials; other models keep theirs (converted to URP Lit by MaterialFix)
        static Material RemapCar(Material src, string paint)
        {
            if (src == null || !src.name.StartsWith("RMCar26")) return src;
            var lit = Shader.Find("Universal Render Pipeline/Lit");
            if (src.name.StartsWith("RMCar26_Paint"))
            {
                var p = CarPaints.First(x => x.name == paint);
                return CarMaterial("CarPaint_" + paint, Shader.Find("Universal Render Pipeline/Complex Lit"), m =>
                {
                    m.SetTexture("_BaseMap", RMTex("RMCar26PaintAo.tga"));
                    m.SetColor("_BaseColor", p.c);
                    m.SetFloat("_Metallic", p.metal);
                    m.SetFloat("_Smoothness", 0.7f);
                    m.SetFloat("_ClearCoat", 1f);
                    m.SetFloat("_ClearCoatMask", 1f);
                    m.SetFloat("_ClearCoatSmoothness", 0.95f);
                    m.EnableKeyword("_CLEARCOAT");
                });
            }
            if (src.name.StartsWith("RMCar26_Glass") || src.name.StartsWith("RMCar26_Windows"))
                return CarMaterial(src.name.StartsWith("RMCar26_Glass") ? "CarGlass_Light" : "CarGlass", lit, m =>
                {
                    bool lamp = src.name.StartsWith("RMCar26_Glass");
                    m.SetTexture("_BaseMap", RMTex("RMCar26BodyAlbedo.tga"));
                    m.SetColor("_BaseColor", lamp ? new Color(0.8f, 0.8f, 0.8f, 0.25f) : new Color(0.04f, 0.05f, 0.06f, 0.7f));
                    m.SetFloat("_Smoothness", 0.96f);
                    m.SetFloat("_Metallic", 0f);
                    m.SetFloat("_Surface", 1f);
                    m.SetFloat("_Blend", 0f);
                    m.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
                    m.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
                    m.SetFloat("_SrcBlendAlpha", (float)BlendMode.One);
                    m.SetFloat("_DstBlendAlpha", (float)BlendMode.OneMinusSrcAlpha);
                    m.SetFloat("_ZWrite", 0f);
                    m.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                    m.SetOverrideTag("RenderType", "Transparent");
                    m.renderQueue = (int)RenderQueue.Transparent;
                });
            return CarMaterial("CarBody", lit, m =>
            {
                m.SetTexture("_BaseMap", RMTex("RMCar26BodyAlbedo.tga"));
                m.SetColor("_BaseColor", Color.white);
                m.SetTexture("_MetallicGlossMap", RMTex("RMCar26BodyMetallicSmoothness.tga"));
                m.EnableKeyword("_METALLICSPECGLOSSMAP");
                m.SetFloat("_Smoothness", 1f);
                m.SetTexture("_BumpMap", RMTex("RMCar26BodyNormal.tga"));
                m.EnableKeyword("_NORMALMAP");
            });
        }

        static string PickPaint(float h)
        {
            int roll = (int)(h * 100);
            foreach (var p in CarPaints) { if (roll < p.weight) return p.name; roll -= p.weight; }
            return "White";
        }
        const string LampArterial = "Assets/SpaceZeta_StreetLamps/Prefabs/StreetLamp2_Tall (Concrete).prefab";
        const string LampResidential = "Assets/SpaceZeta_StreetLamps/Prefabs/StreetLamp1_Short (Wood).prefab";

        static void StreetProps(Way w, float side, Vector2 a, Vector2 b, Vector2 n, float d0, float d1, float wayLen, float hw, float verge, float ya, float yb)
        {
            var dir = (b - a).normalized;
            float len = d1 - d0;
            if (len < 0.5f) return;
            // parked cars along residential and tertiary streets, away from the corners
            if (w.Rank >= 4 && w.Rank <= 5 && w.Width >= 7.5f)
            {
                const float slot = 7f;
                for (float s = Mathf.Ceil(d0 / slot) * slot; s < d1; s += slot)
                {
                    if (s < 12f || s > wayLen - 12f) continue;
                    var p = Vector2.Lerp(a, b, (s - d0) / len) + n * side * (hw - 1.15f);
                    if (Hash01(p) > 0.33f) continue;
                    if (TerrainBuilder.Cover(p.x, p.y) == 255) continue;
                    // cars park facing the traffic of their side (drive on the right)
                    var right = new Vector2(dir.y, -dir.x);
                    var face = Vector2.Dot(right, n * side) > 0 ? dir : -dir;
                    float hm = Hash01(p * 3.1f), hp = Hash01(p * 7.7f);
                    var pos = new Vector3(p.x, Mathf.Lerp(ya, yb, (s - d0) / len), p.y);
                    if (hm < 0.74f) AddProp(SedanModels[(int)(hm / 0.74f * SedanModels.Length) % SedanModels.Length], pos, Yaw(face), PickPaint(hp));
                    else AddProp(PickupModels[(int)((hm - 0.74f) / 0.26f * PickupModels.Length) % PickupModels.Length], pos, Yaw(face));
                }
            }
            // street lights: tall concrete poles on arterials, wooden poles on residential streets (one side)
            bool arterial = w.Rank >= 5;
            if (!arterial && side < 0) return;
            float every = arterial ? 38f : 55f, offset = arterial && side < 0 ? every / 2 : 0f;
            for (float s = Mathf.Ceil((d0 - offset) / every) * every + offset; s < d1; s += every)
            {
                if (s < 8f || s > wayLen - 8f) continue;
                var p = Vector2.Lerp(a, b, (s - d0) / len) + n * side * (hw + Mathf.Max(0.35f, verge * 0.5f));
                if (TerrainBuilder.Cover(p.x, p.y) == 255) continue;
                // the lamp arm points at the road
                AddProp(arterial ? LampArterial : LampResidential, new Vector3(p.x, H(p) + 0.1f, p.y), Yaw(-n * side) + 90f);
            }
        }

        static readonly Dictionary<string, int> propIndex = new Dictionary<string, int>();

        static void AddProp(string prefabPath, Vector3 pos, float yaw, string paint = null, float scale = 1f)
        {
            string key = paint == null ? prefabPath : prefabPath + "#" + paint;
            if (!propIndex.TryGetValue(key, out int ti))
            {
                var t = BuildPropTemplate(prefabPath, paint);
                ti = t == null ? -1 : templates.Count;
                if (t != null) templates.Add(t);
                propIndex[key] = ti;
            }
            if (ti < 0) return;
            instances.Add((ti, 0, 0, pos, yaw, scale, scale));
        }

        // an instanced prop built from code (one template per key), stretched along its local x by sx
        static void AddMeshProp(string key, System.Action<MB> build, Vector3 pos, float yaw, float sx = 1f)
        {
            if (!propIndex.TryGetValue(key, out int ti))
            {
                var mb = new MB();
                build(mb);
                var tmp = new GameObject("prop").transform;
                mb.Build(key, tmp, false);
                templates.Add(TemplateFrom(tmp, key));
                ti = templates.Count - 1;
                propIndex[key] = ti;
            }
            instances.Add((ti, 0, 0, pos, yaw, sx, 1f));
        }

        // a 2.4 m section of 1 m picket fence along local x, post at its start
        static void PicketPanel(MB mb, Material paint)
        {
            for (float x = -1.12f; x <= 1.13f; x += 0.15f)
            {
                mb.Box(paint, new Vector3(x, 0.5f, 0), new Vector3(0.085f, 1.0f, 0.022f), 0, MB.F.NoBottom);
                // pointed top
                mb.Tri(paint, new Vector3(x - 0.0425f, 1.0f, -0.011f), new Vector3(x, 1.07f, -0.011f), new Vector3(x + 0.0425f, 1.0f, -0.011f));
                mb.Tri(paint, new Vector3(x + 0.0425f, 1.0f, 0.011f), new Vector3(x, 1.07f, 0.011f), new Vector3(x - 0.0425f, 1.0f, 0.011f));
            }
            foreach (float y in new[] { 0.25f, 0.78f })
                mb.Box(paint, new Vector3(0, y, 0.035f), new Vector3(2.4f, 0.07f, 0.045f), 0, MB.F.All);
            mb.Box(paint, new Vector3(-1.2f, 0.55f, 0.03f), new Vector3(0.09f, 1.15f, 0.09f), 0, MB.F.NoBottom);
        }

        // one combined mesh per prefab: paint variants only swap the paint material
        static readonly Dictionary<string, DNWM.InstancedBuildings.Template> propMeshes = new Dictionary<string, DNWM.InstancedBuildings.Template>();

        static DNWM.InstancedBuildings.Template BuildPropTemplate(string prefabPath, string paint = null)
        {
            if (propMeshes.TryGetValue(prefabPath, out var shared))
            {
                var paintMat = paint == null ? null : RemapCar(AssetDatabase.LoadAssetAtPath<Material>(RMDir + "Materials/RMCar26_Paint.mat"), paint);
                return new DNWM.InstancedBuildings.Template
                {
                    mesh = shared.mesh, wallSlot = -1, roofSlot = -1, uniformScale = true,
                    materials = shared.materials.Select(m => paintMat != null && m != null && m.name.StartsWith("CarPaint_") ? paintMat : m).ToArray()
                };
            }
            var src = AssetDatabase.LoadAssetAtPath<GameObject>(prefabPath);
            if (src == null) { Debug.LogWarning("[DNWM] missing prop " + prefabPath); return null; }
            var go = (GameObject)Object.Instantiate(src);
            go.transform.position = Vector3.zero;
            var byMat = new Dictionary<Material, List<CombineInstance>>();
            foreach (var mr in go.GetComponentsInChildren<MeshRenderer>(true))
            {
                // highest detail only
                var lodGroup = mr.GetComponentInParent<LODGroup>();
                if (lodGroup != null)
                {
                    var lods = lodGroup.GetLODs();
                    if (lods.Length > 0 && !lods[0].renderers.Contains(mr)) continue;
                }
                var mf = mr.GetComponent<MeshFilter>();
                if (mf == null || mf.sharedMesh == null || !mr.enabled) continue;
                var mats = mr.sharedMaterials.Select(m => RemapCar(m, paint ?? "White")).ToArray();
                for (int s = 0; s < mf.sharedMesh.subMeshCount && s < mats.Length; s++)
                {
                    if (mats[s] == null) continue;
                    if (!byMat.TryGetValue(mats[s], out var l)) byMat[mats[s]] = l = new List<CombineInstance>();
                    l.Add(new CombineInstance { mesh = mf.sharedMesh, subMeshIndex = s, transform = mr.transform.localToWorldMatrix });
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
            Object.DestroyImmediate(go);
            if (parts.Count == 0) return null;
            var name = "prop_" + Path.GetFileNameWithoutExtension(prefabPath).Replace(' ', '_').Replace("(", "").Replace(")", "") + (paint == null ? "" : "_" + paint);
            var mesh = new Mesh { name = name, indexFormat = IndexFormat.UInt32 };
            mesh.CombineMeshes(parts.ToArray(), false, false);
            mesh.RecalculateBounds();
            MeshLodUtility.GenerateMeshLods(mesh, 4); // meshoptimizer-simplified levels for distant instances
            AssetDatabase.CreateAsset(mesh, $"{KitDir}/{name}.asset");
            foreach (var p in parts) Object.DestroyImmediate(p.mesh);
            foreach (var m in order) if (m) m.enableInstancing = true;
            var tpl = new DNWM.InstancedBuildings.Template { mesh = mesh, materials = order.ToArray(), wallSlot = -1, roofSlot = -1, uniformScale = true };
            propMeshes[prefabPath] = tpl;
            return tpl;
        }

        // ------------------------------------------------------------------ street trees in the planting strips
        static readonly List<Vector2> streetTrees = new List<Vector2>();

        static void PlantStreetTrees()
        {
            int added = 0;
            foreach (var terrain in Object.FindObjectsByType<Terrain>(FindObjectsSortMode.None))
            {
                var td = terrain.terrainData;
                var protos = td.treePrototypes;
                var street = new List<int>();
                for (int i = 0; i < protos.Length; i++)
                {
                    var n = protos[i].prefab ? protos[i].prefab.name : "";
                    if (n.StartsWith("PlaneTree") || n.StartsWith("Elm_HealthySmall") || n.StartsWith("Hazel_HealthyLarge") || n == "Ash_1") street.Add(i);
                }
                if (street.Count == 0) continue;
                var heights = new float[protos.Length];
                for (int i = 0; i < protos.Length; i++)
                {
                    var rs = protos[i].prefab ? protos[i].prefab.GetComponentsInChildren<Renderer>() : new Renderer[0];
                    if (rs.Length == 0) { heights[i] = 10f; continue; }
                    var bb = rs[0].bounds;
                    foreach (var r in rs) bb.Encapsulate(r.bounds);
                    heights[i] = Mathf.Max(1f, bb.size.y);
                }
                var o = terrain.transform.position;
                var size = td.size;
                var list = new List<TreeInstance>(td.treeInstances);
                list.RemoveAll(t => t.color.a == 254); // street trees from an earlier city build (alpha 254 marks them)
                foreach (var p in streetTrees)
                {
                    if (p.x < o.x || p.y < o.z || p.x >= o.x + size.x || p.y >= o.z + size.z) continue;
                    float r = Hash01(p * 1.7f);
                    int proto = street[(int)(r * street.Count) % street.Count];
                    float s = Mathf.Lerp(8f, 13f, Hash01(p * 2.3f)) / heights[proto];
                    list.Add(new TreeInstance
                    {
                        prototypeIndex = proto, position = new Vector3((p.x - o.x) / size.x, 0, (p.y - o.z) / size.z),
                        heightScale = s, widthScale = s, rotation = r * Mathf.PI * 2f, color = new Color32(255, 255, 255, 254), lightmapColor = Color.white
                    });
                    added++;
                }
                td.SetTreeInstances(list.ToArray(), true);
                EditorUtility.SetDirty(td);
            }
            Debug.Log($"[DNWM] street trees planted: {added} of {streetTrees.Count}, terrains {Object.FindObjectsByType<Terrain>(FindObjectsSortMode.None).Length}");
        }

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

        // ------------------------------------------------------------------ junctions
        // Where streets meet, curbs and sidewalks turn the corner on an arc (curb return) instead of running across
        // the other street, the asphalt fills the rounded corner, and the painted lines stop at the crossing.
        // Cuts are distance ranges along each way: side 0 = centre paint, +1 = left, -1 = right.

        static Dictionary<Way, List<(float from, float to, int side)>> cuts = new Dictionary<Way, List<(float, float, int)>>();
        static readonly List<Vector2> crosswalks = new List<Vector2>();

        static (float strip, float walk) WalkSpec(Way w) => w.Rank <= 4 ? (1.8f, 1.5f) : (0f, 2.8f);
        const float CurbW = 0.22f;

        static void AddCut(Way w, float from, float to, int side)
        {
            if (!cuts.TryGetValue(w, out var l)) cuts[w] = l = new List<(float, float, int)>();
            l.Add((from, to, side));
        }

        // sub-ranges (as 0..1 fractions of the segment d0..d1) that survive the cuts of one side
        static List<(float, float)> Pieces(Way w, int side, float d0, float d1)
        {
            var res = new List<(float, float)> { (d0, d1) };
            if (cuts.TryGetValue(w, out var l))
                foreach (var c in l)
                {
                    // paint edge lines (side +-2) also stop where the curb (+-1) or the centre line (0) stops
                    bool hit = c.side == side || (Mathf.Abs(side) == 2 && (c.side == side / 2 || c.side == 0));
                    if (!hit) continue;
                    var next = new List<(float, float)>();
                    foreach (var (x0, x1) in res)
                    {
                        if (c.to <= x0 || c.from >= x1) { next.Add((x0, x1)); continue; }
                        if (c.from > x0) next.Add((x0, c.from));
                        if (c.to < x1) next.Add((c.to, x1));
                    }
                    res = next;
                }
            float len = Mathf.Max(1e-4f, d1 - d0);
            return res.Where(r => r.Item2 - r.Item1 > 0.05f).Select(r => ((r.Item1 - d0) / len, (r.Item2 - d0) / len)).ToList();
        }

        static void Piece(Vector2 a, Vector2 b, Vector2 na, Vector2 nb, float ya, float yb, float u0, float u1,
            out Vector2 qa, out Vector2 qb, out Vector2 qna, out Vector2 qnb, out float qya, out float qyb)
        {
            qa = Vector2.Lerp(a, b, u0); qb = Vector2.Lerp(a, b, u1);
            qna = Vector2.Lerp(na, nb, u0); qnb = Vector2.Lerp(na, nb, u1);
            qya = Mathf.Lerp(ya, yb, u0); qyb = Mathf.Lerp(ya, yb, u1);
        }

        class Arm { public Way W; public float D; public int Sign; public Vector2 Dir; public float Ang; }

        static void BuildJunctions(System.Func<Vector2, MB> get, Material asphalt, Material curb, Material walk)
        {
            cuts.Clear();
            crosswalks.Clear();
            var nodes = new Dictionary<(long, long), List<Arm>>();
            foreach (var w in ways)
            {
                if (w.Rail || w.Tunnel || w.Bridge || !RoadSpec.ContainsKey(w.Kind)) continue;
                var p = w.Pts;
                if (p.Count < 2) continue;
                var cum = new float[p.Count];
                for (int i = 1; i < p.Count; i++) cum[i] = cum[i - 1] + (p[i] - p[i - 1]).magnitude;
                for (int i = 0; i < p.Count; i++)
                {
                    if (!Region.Contains(p[i])) continue;
                    var key = ((long)Mathf.Round(p[i].x * 10), (long)Mathf.Round(p[i].y * 10));
                    if (!nodes.TryGetValue(key, out var arms)) nodes[key] = arms = new List<Arm>();
                    foreach (int sign in new[] { -1, 1 })
                    {
                        if ((sign < 0 && i == 0) || (sign > 0 && i == p.Count - 1)) continue;
                        // direction from the node to the point ~8 m along the way
                        float target = cum[i] + sign * 8f;
                        int j = i;
                        while (j + sign >= 0 && j + sign < p.Count && (sign > 0 ? cum[j] < target : cum[j] > target)) j += sign;
                        var d = (p[j] - p[i]).normalized;
                        if (d == Vector2.zero) continue;
                        arms.Add(new Arm { W = w, D = cum[i], Sign = sign, Dir = d, Ang = Mathf.Atan2(d.y, d.x) });
                    }
                }
            }
            int corners = 0;
            foreach (var kv in nodes)
            {
                var arms = kv.Value;
                if (arms.Count < 2 || arms.Select(a => a.W).Distinct().Count() < 2 && arms.Count < 3) continue;
                var node = new Vector2(kv.Key.Item1 / 10f, kv.Key.Item2 / 10f);
                arms.Sort((x, y) => x.Ang.CompareTo(y.Ang));
                // centre lines stop at the edge of the widest other street
                foreach (var a in arms)
                {
                    float e = arms.Where(o => o.W != a.W).Select(o => o.W.Width / 2).DefaultIfEmpty(0f).Max();
                    if (e > 0) AddCut(a.W, a.Sign > 0 ? a.D : a.D - e, a.Sign > 0 ? a.D + e : a.D, 0);
                }
                float y = H(node) + 0.18f + arms.Max(a => a.W.Rank) * 0.006f;
                {
                    float ylow = H(node) + arms.Min(a => a.W.Rank <= 1 ? 0.1f : 0.18f + a.W.Rank * 0.006f);
                    // round asphalt joint: closes the notches where ways of different widths or angles meet
                    float jr = arms.Max(a => a.W.Width / 2);
                    var jm = get(node);
                    const int seg = 14;
                    for (int k = 0; k < seg; k++)
                    {
                        float g0 = k * Mathf.PI * 2 / seg, g1 = (k + 1) * Mathf.PI * 2 / seg;
                        // the disc follows the slope like the street ribbons around it
                        float lowOff = ylow - H(node) - 0.002f;
                        Vector3 D(float ang, float rad)
                        {
                            var q = node + new Vector2(Mathf.Cos(ang), Mathf.Sin(ang)) * rad;
                            return new Vector3(q.x, H(q) + lowOff, q.y);
                        }
                        var c0 = new Vector3(node.x, ylow - 0.002f, node.y);
                        var p0 = D(g0, jr);
                        var p1 = D(g1, jr);
                        jm.Tri(asphalt, c0, p1, p0);
                    }
                }
                // crosswalks (continental stripes) and stop bars on every street arm of a real crossing
                if (arms.Count >= 3)
                {
                    var paint = Mats.RoadPaintWhite;
                    var pm = get(node);
                    foreach (var a in arms)
                    {
                        if (a.W.Rank < 3 || a.W.Kind.EndsWith("_link")) continue;
                        // one crosswalk per street mouth (close nodes of divided roads would double them)
                        var cwKey = node + a.Dir * (arms.Where(o => o.W != a.W).Select(o => o.W.Width / 2).DefaultIfEmpty(0f).Max() + 2.7f);
                        if (crosswalks.Any(c => (c - cwKey).sqrMagnitude < 64f)) continue;
                        crosswalks.Add(cwKey);
                        float other = arms.Where(o => o.W != a.W).Select(o => o.W.Width / 2).DefaultIfEmpty(0f).Max();
                        float hwa = a.W.Width / 2;
                        float t0 = other + 1.2f, t1 = t0 + 3f;
                        var left = new Vector2(-a.Dir.y, a.Dir.x);
                        float yy = H(node + a.Dir * (t0 + 1.5f)) + 0.18f + a.W.Rank * 0.006f + 0.014f;
                        Vector3 Q(float along, float across) { var q = node + a.Dir * along + left * across; return new Vector3(q.x, yy, q.y); }
                        for (float x = -hwa + 0.5f; x + 0.5f <= hwa - 0.3f; x += 1.1f)
                            pm.QuadFacing(paint, Q(t0, x), Q(t1, x), Q(t1, x + 0.5f), Q(t0, x + 0.5f), Vector3.up);
                        // stop bar across the lane that drives toward the crossing (drive on the right)
                        pm.QuadFacing(paint, Q(t1 + 1.2f, 0.25f), Q(t1 + 1.6f, 0.25f), Q(t1 + 1.6f, hwa - 0.3f), Q(t1 + 1.2f, hwa - 0.3f), Vector3.up);
                        // edge lines stop before the crosswalk
                        AddCut(a.W, a.Sign > 0 ? a.D : a.D - t1, a.Sign > 0 ? a.D + t1 : a.D, 0);
                    }
                }
                for (int i = 0; i < arms.Count; i++)
                {
                    var A = arms[i];
                    var B = arms[(i + 1) % arms.Count];
                    float theta = B.Ang - A.Ang;
                    if (theta <= 0) theta += Mathf.PI * 2;
                    float deg = theta * Mathf.Rad2Deg;
                    if (deg < 25f || deg > 165f) continue;
                    if (arms.Count == 2 && deg > 110f) continue; // a bend of one street, not a corner
                    if (A.W.Rank <= 1 || B.W.Rank <= 1) continue;   // alleys and driveways just cross the sidewalk
                    float hwA = A.W.Width / 2, hwB = B.W.Width / 2;
                    var (sA, wA) = WalkSpec(A.W);
                    var (sB, wB) = WalkSpec(B.W);
                    bool walkA = RoadSpec[A.W.Kind].sidewalk, walkB = RoadSpec[B.W.Kind].sidewalk;
                    float r = Mathf.Max(CurbW + sA + wA, CurbW + sB + wB) + 1.5f;
                    var leftA = new Vector2(-A.Dir.y, A.Dir.x);
                    var rightB = new Vector2(B.Dir.y, -B.Dir.x);
                    if (!Solve(leftA, hwA + r, rightB, hwB + r, out var O)) continue;
                    if (!Solve(leftA, hwA, rightB, hwB, out var C)) continue;
                    float tA = Vector2.Dot(O, A.Dir), tB = Vector2.Dot(O, B.Dir);
                    if (tA < 0 || tB < 0 || tA > 35f || tB > 35f) continue;
                    {
                        // the corner's sidewalk must lie off the road network (divided roads, close nodes)
                        var walkMid = node + O + (C - O).normalized * (r - CurbW - (sA + sB) / 2 - (wA + wB) / 4);
                        if (NearestRoad(walkMid, out _) < 3f) continue;
                    }
                    // the left side of A and the right side of B stop at the tangent points
                    AddCut(A.W, A.Sign > 0 ? A.D : A.D - tA, A.Sign > 0 ? A.D + tA : A.D, A.Sign);
                    AddCut(B.W, B.Sign > 0 ? B.D : B.D - tB, B.Sign > 0 ? B.D + tB : B.D, -B.Sign);
                    var TA = A.Dir * tA + leftA * hwA;
                    var TB = B.Dir * tB + rightB * hwB;
                    float a0 = Mathf.Atan2(TA.y - O.y, TA.x - O.x), a1 = Mathf.Atan2(TB.y - O.y, TB.x - O.x);
                    float span = Mathf.DeltaAngle(a0 * Mathf.Rad2Deg, a1 * Mathf.Rad2Deg) * Mathf.Deg2Rad;
                    int n = Mathf.Max(3, Mathf.CeilToInt(Mathf.Abs(span) * r / 0.8f));
                    var mb = get(node);
                    Vector3 At3(float ang, float rad, float yy) => new Vector3(node.x + O.x + Mathf.Cos(ang) * rad, yy, node.y + O.y + Mathf.Sin(ang) * rad);
                    bool walks = walkA && walkB;
                    // the arc follows the slope: at its ends it meets the streets' own curb and sidewalk heights
                    float roadOff = y - H(node);
                    var c3 = new Vector3(node.x + C.x, H(node + C) + roadOff, node.y + C.y);
                    float Yc(float ang) => H(node + O + new Vector2(Mathf.Cos(ang), Mathf.Sin(ang)) * r) + roadOff;
                    // each end matches its own street: a walk behind a planting strip follows the yards,
                    // a wide arterial sidewalk sits on the curb top; the arc ramps from one to the other
                    float Yw(float ang, float rad, float yc, float f)
                    {
                        var dir = new Vector2(Mathf.Cos(ang), Mathf.Sin(ang));
                        float h = Mathf.Max(H(node + O + dir * (rad - 0.75f)), Mathf.Max(H(node + O + dir * rad), H(node + O + dir * (rad + 0.75f))));
                        float yard = Mathf.Max(h + 0.07f, yc - 0.3f), kerb = yc + 0.15f;
                        return Mathf.Lerp(sA > 0 ? yard : kerb, sB > 0 ? yard : kerb, Mathf.SmoothStep(0f, 1f, f));
                    }
                    for (int k = 0; k < n; k++)
                    {
                        float f0 = k / (float)n, f1 = (k + 1) / (float)n;
                        float g0 = a0 + span * f0, g1 = a0 + span * f1;
                        float y0 = Yc(g0), y1 = Yc(g1);
                        // asphalt between the sharp edge corner and the curb arc
                        var t0 = At3(g0, r, y0); var t1 = At3(g1, r, y1);
                        if (Vector3.Cross(t0 - c3, t1 - c3).y > 0) mb.Tri(asphalt, c3, t0, t1); else mb.Tri(asphalt, c3, t1, t0);
                        // curb top and face
                        mb.QuadFacing(curb, At3(g0, r, y0 + 0.15f), At3(g0, r - CurbW, y0 + 0.15f), At3(g1, r - CurbW, y1 + 0.15f), At3(g1, r, y1 + 0.15f), Vector3.up);
                        // same tongue for the curb top, closing the notch where it meets the straight curb
                        if (k == 0 || k == n - 1)
                            foreach (var (ge, ye, along) in new[] { (g0, y0, A.Dir), (g1, y1, B.Dir) })
                            {
                                if ((ge == g0 && k != 0) || (ge == g1 && k != n - 1)) continue;
                                var e = new Vector3(along.x, 0f, along.y) * 0.4f;
                                var q0 = At3(ge, r + 0.02f, ye + 0.145f); var q1 = At3(ge, r - CurbW, ye + 0.145f);
                                mb.QuadFacing(curb, q0, q1, q1 + e, q0 + e, Vector3.up);
                            }
                        var outward = (At3((g0 + g1) / 2, 1f, 0f) - At3((g0 + g1) / 2, 0f, 0f));
                        mb.QuadFacing(curb, At3(g0, r, y0 - 0.05f), At3(g0, r, y0 + 0.15f), At3(g1, r, y1 + 0.15f), At3(g1, r, y1 - 0.05f), outward);
                        if (!walks) continue;
                        // sidewalk band, blending the offsets of the two streets around the arc
                        float i0 = Mathf.Lerp(CurbW + sA, CurbW + sB, f0), o0 = Mathf.Lerp(CurbW + sA + wA, CurbW + sB + wB, f0);
                        float i1 = Mathf.Lerp(CurbW + sA, CurbW + sB, f1), o1 = Mathf.Lerp(CurbW + sA + wA, CurbW + sB + wB, f1);
                        float wy0 = Yw(g0, r - (i0 + o0) / 2, y0, f0), wy1 = Yw(g1, r - (i1 + o1) / 2, y1, f1);
                        mb.QuadFacing(walk, At3(g0, r - i0, wy0), At3(g0, r - o0, wy0), At3(g1, r - o1, wy1), At3(g1, r - i1, wy1), Vector3.up);
                        // a short tongue under each end of the arc closes the seam with the straight sidewalk
                        // (the straight walk lies 1 cm above it, so the two never flicker)
                        foreach (var (ge, f, along) in new[] { (g0, f0, A.Dir), (g1, f1, B.Dir) })
                        {
                            if ((ge == g0 && k != 0) || (ge == g1 && k != n - 1)) continue;
                            float ii = Mathf.Lerp(CurbW + sA, CurbW + sB, f), oo = Mathf.Lerp(CurbW + sA + wA, CurbW + sB + wB, f);
                            float wy = (ge == g0 ? wy0 : wy1) - 0.01f;
                            var p0 = At3(ge, r - ii, wy); var p1 = At3(ge, r - oo, wy);
                            var ext = new Vector3(along.x, 0f, along.y) * 0.6f;
                            mb.QuadFacing(walk, p0, p1, p1 + ext, p0 + ext, Vector3.up);
                        }
                    }
                    corners++;
                }
            }
            Debug.Log($"[DNWM] junction corners: {corners}");
        }

        // point p with dot(p, n1) = d1 and dot(p, n2) = d2
        static bool Solve(Vector2 n1, float d1, Vector2 n2, float d2, out Vector2 p)
        {
            float det = n1.x * n2.y - n1.y * n2.x;
            p = Vector2.zero;
            if (Mathf.Abs(det) < 1e-3f) return false;
            p = new Vector2((d1 * n2.y - d2 * n1.y) / det, (n1.x * d2 - n2.x * d1) / det);
            return true;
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
        static Material Siding(Color c) => Mats.PBR("acg_woodsiding009", 2.0f, c, 0.25f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c));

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
            // uphill side of the footprint (the kit foundation reaches 2.5 m down for the low side)
            float ground = float.MinValue, low = float.MaxValue;
            foreach (var p in b.Ring) { float hp = H(p); ground = Mathf.Max(ground, hp); low = Mathf.Min(low, hp); }
            ground = Mathf.Min(Mathf.Max(ground, H(c)), low + 2.3f);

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
                spec.DoorX = 0; spec.DoorW = 0.9f;
                return AddInstanced(spec, true);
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
                var (doorX, stepsOut) = InstancedDoor(spec);
                houses.Add((c, nrm, W, D, ground, doorX, stepsOut));
                return AddInstanced(spec, false);
            }
            else if (Extrude(b, area, fill, rnd, chunkOf))
            {
                return true;
            }
            else if (CivicKinds.Contains(kind) || !string.IsNullOrEmpty(b.Amenity) && (b.Amenity == "school" || b.Amenity == "place_of_worship"))
            {
                spec.Style = Style.Civic; spec.Floors = b.Levels > 0 ? b.Levels : 2; spec.ShopFront = false;
                spec.WallMat = rnd.NextDouble() < 0.6 ? Mats.PBR("acg_bricks059", 1.3f, Color.white, 0.6f) : Mats.PBR("concrete_wall_008", 4f, new Color(0.93f, 0.89f, 0.8f), 0.4f);
                layer = "Buildings";
            }
            else if (kind == "industrial" || kind == "warehouse" || b.Landuse == "industrial" || b.Landuse == "harbour")
            {
                spec.Style = Style.Industrial; spec.Floors = 1; spec.GroundH = area > 600 ? 8f : 5.5f; spec.ShopFront = false;
                spec.GarageDoors = W > 12 ? new[] { -W / 4, W / 4 } : W > 6 ? new[] { W / 4 } : null;
                spec.DoorX = W > 6 ? -W / 4 : 0;
                spec.WallMat = rnd.NextDouble() < 0.5 ? Mats.Corrugated : Mats.PBR("acg_paintedplaster017", 3f, new Color(0.92f, 0.9f, 0.86f), 0.3f);
                layer = "Buildings";
            }
            else if (kind == "apartments" || kind == "dormitory" || (residentialArea && area >= 320f))
            {
                spec.Style = Style.Commercial; spec.ShopFront = false; spec.Floors = b.Levels > 0 ? b.Levels : (area > 900 ? 4 : 3);
                spec.GroundH = 3.4f; spec.FloorH = 3.0f;
                spec.WallMat = rnd.NextDouble() < 0.5 ? Mats.PBR("acg_bricks090", 1.3f, Color.white, 0.6f)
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
                spec.WallMat = pick == 0 ? Mats.PBR("acg_bricks059", 1.3f, Color.white, 0.6f)
                    : pick == 1 ? Mats.PBR("painted_brick", 3f, HouseColors[rnd.Next(HouseColors.Length)], 0.6f, 1f, "_shop")
                    : pick == 2 ? Mats.PBR("acg_bricks066", 1.6f, new Color(0.92f, 0.9f, 0.86f), 0.3f)
                    : pick == 3 ? Mats.PBR("acg_paintedplaster017", 3f, new Color(0.96f, 0.9f, 0.8f), 0.3f)
                    : Mats.PBR("acg_bricks090", 1.3f, Color.white, 0.6f);
                spec.DoorX = Mathf.Clamp((float)(rnd.NextDouble() - 0.5) * W * 0.4f, -W / 2 + 2f, W / 2 - 2f);
                if (W < 6f) spec.DoorX = 0;
                layer = "Buildings";
            }
            if (W < 2.5f || D < 2.5f) return false;
            Kit.Build(spec, chunkOf(c, layer));
            return true;
        }

        // ------------------------------------------------------------------ extruded buildings
        // Large, tall or irregular buildings keep their real OpenStreetMap outline: walls are extruded from the
        // footprint and dressed with photographed facades (ambientCG, CC0) whose window rows match the floors,
        // with a storefront band at street level downtown, a parapet and a gravel roof with rooftop units.

        static readonly Vector2 DowntownCore = new Vector2(1100f, 3300f);

        // facade set, floors shown by one texture repeat (texture repeats are square)
        static readonly (string set, int floors)[] BrickFacades = { ("acg_facade018a", 6), ("acg_facade020a", 6) };
        static readonly (string set, int floors)[] ModernFacades = { ("acg_facade019a", 6), ("acg_facade024a", 12), ("acg_facade006", 8), ("acg_facade022a", 16) };

        static readonly Color[] AwningColors =
        {
            new Color(0.5f, 0.08f, 0.08f), new Color(0.08f, 0.2f, 0.12f), new Color(0.07f, 0.1f, 0.25f), new Color(0.12f, 0.12f, 0.12f),
            new Color(0.55f, 0.35f, 0.08f), new Color(0.3f, 0.06f, 0.2f)
        };

        // shop bays along a street-facing wall: a sign band over each bay, fabric awnings on some, bollard lights
        static void StreetFrontage(MB mb, Vector2 a, Vector2 c, Vector2 outN, float g, Random rnd)
        {
            float len = (c - a).magnitude;
            var dir = (c - a) / len;
            var mid = (a + c) / 2;
            if (NearestStreet(mid + outN * 4f, out var at, out _, out float shw) > shw + 12f || Vector2.Dot(at - mid, outN) < 2f) return;
            float yawE = Mathf.Atan2(dir.x, dir.y) * Mathf.Rad2Deg;
            var signBack = Mats.Plain("Sign_Band", new Color(0.08f, 0.08f, 0.09f), 0.5f, 0.3f);
            int bays = Mathf.Max(1, Mathf.RoundToInt(len / 7.5f));
            float bw = len / bays;
            for (int i = 0; i < bays; i++)
            {
                if (rnd.NextDouble() < 0.15) continue; // blank bay
                float u0 = i * bw + 0.5f, u1 = (i + 1) * bw - 0.5f;
                var bc = a + dir * ((u0 + u1) / 2);
                // sign band with a lit panel
                var sp = bc + outN * 0.12f;
                float sw = (u1 - u0) * (0.55f + (float)rnd.NextDouble() * 0.35f);
                mb.Box(signBack, new Vector3(sp.x, g + 3.75f, sp.y), new Vector3(0.18f, 0.7f, sw), yawE, MB.F.All);
                var glow = SignGlows[rnd.Next(SignGlows.Length)];
                var lit = Mats.Emissive("Sign_Lit_" + ColorUtility.ToHtmlStringRGB(glow), glow * 0.6f, glow, 1.6f);
                var lp = bc + outN * 0.22f;
                mb.Box(lit, new Vector3(lp.x, g + 3.75f, lp.y), new Vector3(0.03f, 0.34f, sw * (0.5f + (float)rnd.NextDouble() * 0.35f)), yawE, MB.F.All);
                if (rnd.NextDouble() < 0.5)
                {
                    var col = AwningColors[rnd.Next(AwningColors.Length)];
                    var cloth = Mats.Plain("Awning_" + ColorUtility.ToHtmlStringRGB(col), col, 0.15f);
                    float y0 = g + 3.25f, depth = 1.5f, drop = 0.6f;
                    Vector3 W(Vector2 q, float y) => new Vector3(q.x, y, q.y);
                    Vector2 A0 = a + dir * u0 + outN * 0.05f, A1 = a + dir * u1 + outN * 0.05f;
                    Vector2 B0 = A0 + outN * depth, B1 = A1 + outN * depth;
                    var up = new Vector3(outN.x * 0.4f, 1f, outN.y * 0.4f);
                    mb.QuadFacing(cloth, W(A0, y0), W(B0, y0 - drop), W(B1, y0 - drop), W(A1, y0), up);
                    mb.QuadFacing(cloth, W(A0, y0), W(B0, y0 - drop), W(B1, y0 - drop), W(A1, y0), -up);
                    var o3 = new Vector3(outN.x, 0, outN.y);
                    mb.QuadFacing(cloth, W(B0, y0 - drop), W(B0, y0 - drop - 0.28f), W(B1, y0 - drop - 0.28f), W(B1, y0 - drop), o3);
                    mb.QuadFacing(cloth, W(B0, y0 - drop), W(B0, y0 - drop - 0.28f), W(B1, y0 - drop - 0.28f), W(B1, y0 - drop), -o3);
                    // side cheeks
                    mb.QuadFacing(cloth, W(A0, y0), W(A0, y0 - drop), W(B0, y0 - drop), W(B0, y0 - drop), -new Vector3(dir.x, 0, dir.y));
                    mb.QuadFacing(cloth, W(A1, y0), W(A1, y0 - drop), W(B1, y0 - drop), W(B1, y0 - drop), new Vector3(dir.x, 0, dir.y));
                }
            }
        }

        static readonly Color[] SignGlows =
        {
            new Color(1f, 0.95f, 0.85f), new Color(1f, 0.3f, 0.2f), new Color(0.3f, 0.7f, 1f), new Color(1f, 0.75f, 0.2f), new Color(0.4f, 1f, 0.5f)
        };

        static readonly Color[] FacadeTints =
        {
            Color.white, new Color(0.96f, 0.92f, 0.86f), new Color(0.88f, 0.92f, 0.96f), new Color(0.84f, 0.82f, 0.8f), new Color(1f, 0.95f, 0.9f)
        };

        static bool Extrude(Bld b, float area, float fill, Random rnd, System.Func<Vector2, string, Transform> chunkOf)
        {
            string kind = b.Kind;
            bool downtown = (Centroid(b.Ring) - DowntownCore).magnitude < 900f;
            bool industrial = kind == "industrial" || kind == "warehouse" || b.Landuse == "industrial" || b.Landuse == "harbour";
            bool civic = CivicKinds.Contains(kind) || b.Amenity == "school" || b.Amenity == "place_of_worship";
            bool apartments = kind == "apartments" || kind == "dormitory";
            bool small = area < 700f && fill > 0.8f && b.Levels <= 2 && b.Height < 10f;
            // small rectangular shops and civic buildings keep the kit's detailed storefronts and doors
            if (small && !downtown) return false;
            if (kind == "roof" || kind == "carport") return BuildCanopy(b, chunkOf);

            float floorH = industrial ? 0f : 3.4f;
            int levels = b.Levels;
            float height = b.Height;
            if (height <= 0f)
            {
                if (levels <= 0)
                {
                    if (industrial) levels = 1;
                    else if (downtown) levels = 2 + rnd.Next(area > 1500 ? 7 : 4);
                    else if (apartments) levels = area > 900 ? 4 : 3;
                    else if (civic) levels = 2 + rnd.Next(2);
                    else levels = area > 2500 ? 1 : 1 + rnd.Next(2);
                }
                height = industrial ? Mathf.Lerp(6f, 11f, (float)rnd.NextDouble()) * (area > 5000 ? 1.3f : 1f)
                    : 4.4f + (levels - 1) * floorH;
            }
            else if (levels <= 0) levels = Mathf.Max(1, Mathf.RoundToInt((height - 1f) / 3.4f));
            else height = Mathf.Max(height, 4.4f + (levels - 1) * 3.4f); // footprint heights from imagery run low

            Material wall, ground = null;
            float tileH, groundH = 0f, vStart = 0f;
            bool bigBox = !downtown && !apartments && !civic && levels <= 1 && area > 2500f;
            if (industrial || bigBox)
            {
                var pick = rnd.Next(3);
                wall = pick == 0 ? Mats.Corrugated : pick == 1 ? Mats.PBR("acg_bricks066", 1.6f, new Color(0.92f, 0.9f, 0.86f), 0.3f)
                    : Mats.PBR("acg_paintedplaster017", 3f, new Color(0.92f, 0.9f, 0.86f), 0.3f);
                tileH = 0f; // planar world-metre mapping, no window rows
            }
            else
            {
                bool modern = height > 30f || (downtown && rnd.NextDouble() < 0.35) || (!downtown && !apartments && rnd.NextDouble() < 0.4);
                var set = modern ? ModernFacades[rnd.Next(ModernFacades.Length)] : BrickFacades[rnd.Next(BrickFacades.Length)];
                if (height < 25f && set.floors > 8) set = ModernFacades[0];
                // a few tints per facade set so neighbouring blocks of the same texture read as different buildings
                var tint = FacadeTints[rnd.Next(FacadeTints.Length)];
                wall = Mats.PBR(set.set, 1f, tint, 0.35f);
                tileH = set.floors * floorH;
                // the brick textures' repeat edge cuts through a window: start each wall just under a sill
                // (sill at 6-7 % from the top of the image) so the lowest row is a whole window like the others
                if (set.set == "acg_facade018a" || set.set == "acg_facade020a") vStart = 0.0885f;
                bool shops = downtown || !string.IsNullOrEmpty(b.Shop) || kind == "commercial" || kind == "retail";
                // storefronts: two rows of the curtain-wall glass (16 rows of 2.2 m per texture repeat)
                if (shops && levels >= 2) { ground = Mats.PBR("acg_facade022a", 1f, new Color(0.85f, 0.88f, 0.9f), 0.8f); groundH = 4.4f; }
            }

            var ring = CleanRing(b.Ring);
            if (ring.Count < 3) return false;
            // on a slope the ground floor sits on the uphill side; a concrete base fills down to the low side
            float gmin = float.MaxValue, gmax = float.MinValue;
            for (int i = 0; i < ring.Count; i++)
            {
                var m = (ring[i] + ring[(i + 1) % ring.Count]) / 2;
                foreach (var q in new[] { ring[i], m })
                {
                    float hq = H(q);
                    gmin = Mathf.Min(gmin, hq);
                    gmax = Mathf.Max(gmax, hq);
                }
            }
            float g = Mathf.Min(gmax + 0.15f, gmin + 4.5f);
            var plinth = Mats.PBR("concrete_block_wall", 2.4f, new Color(0.92f, 0.92f, 0.9f), 0.3f); // grey CMU basement wall
            float top = g + height, roofY = top - 0.9f;
            var mb = new MB();
            var crownMat = height > 30f ? Mats.Plain("Crown_Metal", new Color(0.32f, 0.33f, 0.35f), 0.55f, 0.6f) : Mats.Trim;
            float u = 0f;
            for (int i = 0; i < ring.Count; i++)
            {
                var a = ring[i];
                var c = ring[(i + 1) % ring.Count];
                float len = (c - a).magnitude;
                if (len < 0.05f) continue;
                // the facade textures start with a window row: a 0.9 m concrete base lifts the sills off the ground
                // (storefronts stay at street level)
                float fb = ground != null || tileH <= 0f ? g : g + 0.9f;
                mb.QuadUV(plinth, new Vector3(a.x, gmin - 1.5f, a.y), new Vector3(a.x, fb, a.y), new Vector3(c.x, fb, c.y), new Vector3(c.x, gmin - 1.5f, c.y),
                    Rect.MinMaxRect(u / 2f, (gmin - 1.5f) / 2f, (u + len) / 2f, fb / 2f));
                var a0 = new Vector3(a.x, fb, a.y);
                var c0 = new Vector3(c.x, fb, c.y);
                if (tileH <= 0f)
                {
                    mb.Quad(wall, a0, new Vector3(a.x, top, a.y), new Vector3(c.x, top, c.y), c0);
                }
                else
                {
                    float y0 = fb;
                    if (ground != null)
                    {
                        float gt = g + groundH;
                        // one storefront row of the glass facade (8 rows per repeat) is exactly the ground floor
                        const float glass = 35.2f;
                        mb.QuadUV(ground, a0, new Vector3(a.x, gt, a.y), new Vector3(c.x, gt, c.y), c0,
                            Rect.MinMaxRect(u / glass, 0f, (u + len) / glass, groundH / glass));
                        y0 = gt;
                    }
                    float v0 = (y0 - fb - (ground != null ? groundH : 0f)) / tileH + vStart, v1 = (top - y0) / tileH + v0;
                    mb.QuadUV(wall, new Vector3(a.x, y0, a.y), new Vector3(a.x, top, a.y), new Vector3(c.x, top, c.y), new Vector3(c.x, y0, c.y),
                        Rect.MinMaxRect(u / tileH, v0, (u + len) / tileH, v1));
                }
                // parapet inner face
                mb.Quad(Mats.Curb, new Vector3(c.x, roofY, c.y), new Vector3(c.x, top, c.y), new Vector3(a.x, top, a.y), new Vector3(a.x, roofY, a.y));
                // coping on the parapet, and a projecting crown band on taller buildings
                {
                    var dir2 = (c - a) / len; var outN = new Vector2(dir2.y, -dir2.x);
                    if (Vector2.Dot(outN, (a + c) / 2 - Centroid(ring)) < 0) outN = -outN;
                    float yawE = Mathf.Atan2(dir2.x, dir2.y) * Mathf.Rad2Deg;
                    var mid = (a + c) / 2;
                    var cope = mid + outN * 0.04f;
                    mb.Box(crownMat, new Vector3(cope.x, top + 0.05f, cope.y), new Vector3(0.42f, 0.1f, len + 0.08f), yawE, MB.F.All);
                    if (ground != null && len > 5f) StreetFrontage(mb, a, c, outN, g, rnd);
                    if (height > 14f && tileH > 0f)
                    {
                        var band = mid + outN * 0.18f;
                        mb.Box(crownMat, new Vector3(band.x, top - 0.75f, band.y), new Vector3(0.36f, 0.9f, len + 0.3f), yawE, MB.F.All);
                    }
                }
                u += len;
            }
            // flat gravel roof
            // flat roofs: light membrane or ballast gravel
            var roofMat = rnd.NextDouble() < 0.7 ? Mats.PBR("acg_concrete034", 6f, Color.white, 0.15f)
                : Mats.PBR("tarred_gravel", 4f, new Color(1.6f, 1.55f, 1.5f), 0.1f);
            foreach (var t in Triangulate(ring))
                mb.Tri(roofMat, new Vector3(ring[t.a].x, roofY, ring[t.a].y), new Vector3(ring[t.c].x, roofY, ring[t.c].y), new Vector3(ring[t.b].x, roofY, ring[t.b].y));
            // rooftop units
            // rooftop condensers (scaled-up Poly Haven units) and a roof hatch
            int units = area < 120f ? 0 : Mathf.Clamp((int)(area / 260f), 1, 10);
            var bounds = BoundsOf(ring);
            for (int k = 0, tries = 0; k < units && tries < 40; tries++)
            {
                var p = new Vector2(Mathf.Lerp(bounds.xMin, bounds.xMax, (float)rnd.NextDouble()), Mathf.Lerp(bounds.yMin, bounds.yMax, (float)rnd.NextDouble()));
                if (!Inside(ring, p) || DistToRing(ring, p) < 3f) continue;
                AddProp(PH + "exterior_aircon_unit.prefab", new Vector3(p.x, roofY, p.y), Mathf.Round((float)rnd.NextDouble() * 4f) * 90f, null,
                    1.6f + (float)rnd.NextDouble() * 0.9f);
                k++;
            }
            var c2 = Centroid(ring);
            // towers: a mechanical penthouse in the middle of the roof, with louvres and a mast
            if (height > 22f)
            {
                float side = Mathf.Clamp(Mathf.Min(bounds.width, bounds.height) * 0.32f, 4f, 16f);
                float pyaw = (float)rnd.NextDouble() < 0.5f ? 0f : 0f;
                bool fits = true;
                foreach (var o in new[] { new Vector2(-1, -1), new Vector2(1, -1), new Vector2(1, 1), new Vector2(-1, 1) })
                {
                    var q = c2 + o * (side / 2 + 1f);
                    if (!Inside(ring, q)) { fits = false; break; }
                }
                if (fits)
                {
                    float ph = 3.6f + (float)rnd.NextDouble() * 1.5f;
                    var pmat = Mats.PBR("concrete_wall_008", 3f, new Color(0.78f, 0.78f, 0.75f), 0.3f);
                    mb.Box(pmat, new Vector3(c2.x, roofY + ph / 2, c2.y), new Vector3(side, ph, side * 0.8f), pyaw, MB.F.NoBottom);
                    var louvre = Mats.Plain("Louvre", new Color(0.45f, 0.46f, 0.47f), 0.4f, 0.5f);
                    for (float ly = roofY + 0.6f; ly < roofY + ph - 0.6f; ly += 0.18f)
                        mb.Box(louvre, new Vector3(c2.x, ly, c2.y), new Vector3(side + 0.12f, 0.05f, side * 0.5f), pyaw, MB.F.All);
                    var steel = Mats.Plain("Steel_Brushed", new Color(0.7f, 0.7f, 0.72f), 0.7f, 0.9f);
                    mb.Cylinder(steel, new Vector3(c2.x + side * 0.3f, roofY + ph, c2.y), 0.08f, 6f + (float)rnd.NextDouble() * 6f, 6);
                }
            }
            mb.Build(string.IsNullOrEmpty(b.Name) ? "Building" : b.Name, chunkOf(c2, "Buildings"));
            return true;
        }

        // open roofs (fuel stations, carports): a thin slab on four posts
        static bool BuildCanopy(Bld b, System.Func<Vector2, string, Transform> chunkOf)
        {
            var ring = CleanRing(b.Ring);
            if (ring.Count < 3) return false;
            float g = float.MaxValue;
            foreach (var p in ring) g = Mathf.Min(g, H(p));
            float y = g + 4.8f;
            var mb = new MB();
            var mat = Mats.Plain("Canopy_White", new Color(0.9f, 0.9f, 0.88f), 0.4f);
            foreach (var t in Triangulate(ring))
            {
                mb.Tri(mat, new Vector3(ring[t.a].x, y + 0.6f, ring[t.a].y), new Vector3(ring[t.c].x, y + 0.6f, ring[t.c].y), new Vector3(ring[t.b].x, y + 0.6f, ring[t.b].y));
                mb.Tri(mat, new Vector3(ring[t.a].x, y, ring[t.a].y), new Vector3(ring[t.b].x, y, ring[t.b].y), new Vector3(ring[t.c].x, y, ring[t.c].y));
            }
            for (int i = 0; i < ring.Count; i++)
            {
                var a = ring[i]; var c = ring[(i + 1) % ring.Count];
                mb.Quad(mat, new Vector3(a.x, y, a.y), new Vector3(a.x, y + 0.6f, a.y), new Vector3(c.x, y + 0.6f, c.y), new Vector3(c.x, y, c.y));
            }
            var cen = Centroid(ring);
            foreach (var p in ring.Where((_, k) => k % Mathf.Max(1, ring.Count / 4) == 0).Take(6))
            {
                var q = Vector2.Lerp(p, cen, 0.15f);
                mb.Box(Mats.Curb, new Vector3(q.x, g + 2.4f, q.y), new Vector3(0.4f, 4.8f, 0.4f), 0f, MB.F.NoBottom);
            }
            mb.Build("Canopy", chunkOf(cen, "Buildings"));
            return true;
        }

        static List<Vector2> CleanRing(List<Vector2> src)
        {
            var r = new List<Vector2>();
            foreach (var p in src) if (r.Count == 0 || (p - r[r.Count - 1]).sqrMagnitude > 0.01f) r.Add(p);
            if (r.Count > 1 && (r[0] - r[r.Count - 1]).sqrMagnitude < 0.01f) r.RemoveAt(r.Count - 1);
            if (SignedArea(r) < 0) r.Reverse(); // counter-clockwise seen from above: walls face out
            return r;
        }

        static float SignedArea(List<Vector2> r)
        {
            float a = 0;
            for (int i = 0; i < r.Count; i++) { var p = r[i]; var q = r[(i + 1) % r.Count]; a += p.x * q.y - q.x * p.y; }
            return a / 2;
        }

        static Vector2 Centroid(List<Vector2> r)
        {
            var c = Vector2.zero;
            foreach (var p in r) c += p;
            return c / Mathf.Max(1, r.Count);
        }

        static Rect BoundsOf(List<Vector2> r)
        {
            float x0 = float.MaxValue, z0 = float.MaxValue, x1 = float.MinValue, z1 = float.MinValue;
            foreach (var p in r) { x0 = Mathf.Min(x0, p.x); z0 = Mathf.Min(z0, p.y); x1 = Mathf.Max(x1, p.x); z1 = Mathf.Max(z1, p.y); }
            return Rect.MinMaxRect(x0, z0, x1, z1);
        }

        static bool Inside(List<Vector2> r, Vector2 p)
        {
            bool inside = false;
            for (int i = 0, j = r.Count - 1; i < r.Count; j = i++)
                if ((r[i].y > p.y) != (r[j].y > p.y) && p.x < (r[j].x - r[i].x) * (p.y - r[i].y) / (r[j].y - r[i].y) + r[i].x) inside = !inside;
            return inside;
        }

        static float DistToRing(List<Vector2> r, Vector2 p)
        {
            float best = float.MaxValue;
            for (int i = 0; i < r.Count; i++)
            {
                var a = r[i]; var b = r[(i + 1) % r.Count];
                var ab = b - a;
                float t = Mathf.Clamp01(Vector2.Dot(p - a, ab) / Mathf.Max(1e-6f, ab.sqrMagnitude));
                best = Mathf.Min(best, (a + ab * t - p).magnitude);
            }
            return best;
        }

        // ear clipping for a counter-clockwise simple polygon; triangles come back counter-clockwise
        static List<(int a, int b, int c)> Triangulate(List<Vector2> r)
        {
            var res = new List<(int, int, int)>();
            var idx = Enumerable.Range(0, r.Count).ToList();
            int guard = 0;
            while (idx.Count > 3 && guard++ < 10000)
            {
                bool clipped = false;
                for (int i = 0; i < idx.Count; i++)
                {
                    int ia = idx[(i + idx.Count - 1) % idx.Count], ib = idx[i], ic = idx[(i + 1) % idx.Count];
                    var a = r[ia]; var b = r[ib]; var c = r[ic];
                    float cross = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
                    if (cross <= 1e-6f) continue; // reflex
                    bool empty = true;
                    foreach (var k in idx)
                    {
                        if (k == ia || k == ib || k == ic) continue;
                        if (InTri(r[k], a, b, c)) { empty = false; break; }
                    }
                    if (!empty) continue;
                    res.Add((ia, ib, ic));
                    idx.RemoveAt(i);
                    clipped = true;
                    break;
                }
                if (!clipped) break; // degenerate outline: give up on the rest
            }
            if (idx.Count == 3) res.Add((idx[0], idx[1], idx[2]));
            return res;
        }

        static bool InTri(Vector2 p, Vector2 a, Vector2 b, Vector2 c)
        {
            float d1 = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y);
            float d2 = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y);
            float d3 = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y);
            bool neg = d1 < 0 || d2 < 0 || d3 < 0, pos = d1 > 0 || d2 > 0 || d3 > 0;
            return !(neg && pos);
        }

        // ------------------------------------------------------------------ instanced houses
        // Houses and sheds are drawn as instances of template meshes: the footprint is snapped to a 1 m (house)
        // or 0.5 m (shed) grid, the template is built once by the kit, and each instance is scaled back to its
        // real footprint (a few percent at most) and given its own wall colour.

        const string KitDir = "Assets/DNWM/Generated/Meshes/HouseKit";
        static Dictionary<string, int> templateIndex;
        static List<DNWM.InstancedBuildings.Template> templates;
        static List<Material> wallMats;
        static List<Material> roofMats;
        static List<(int t, int w, int r, Vector3 p, float yaw, float sx, float sz)> instances;
        static Material templateWall, templateRoof;

        // asphalt shingle roofs seen around Tacoma (weights out of 100)
        // asphalt and cedar shingle roofs seen around Tacoma: (texture, tile m, tint, weight out of 100)
        static readonly (string set, float tile, Color tint, int weight)[] RoofPalette =
        {
            ("grey_roof_01", 3f, new Color(0.62f, 0.62f, 0.64f), 26),     // charcoal asphalt shingles
            ("grey_roof_01", 3f, new Color(0.9f, 0.88f, 0.86f), 14),      // weathered grey
            ("roof_slates_02", 3f, new Color(0.95f, 0.92f, 0.9f), 16),    // weathered shingles
            ("roof_slates_02", 3f, new Color(0.85f, 0.72f, 0.6f), 12),    // brown shingles
            ("roof_slates_02", 3f, new Color(0.72f, 0.8f, 0.72f), 8),     // green-grey shingles
            ("roof_slates_03", 3f, new Color(0.8f, 0.8f, 0.82f), 14),     // slate grey
            ("acg_roofingtiles013b", 2.5f, new Color(0.92f, 0.92f, 0.92f), 10),
        };

        static Material PickRoof(Random rnd)
        {
            int roll = rnd.Next(100);
            foreach (var r in RoofPalette)
            {
                if (roll < r.weight) return Mats.PBR(r.set, r.tile, r.tint, 0.3f, 1f, "_" + ColorUtility.ToHtmlStringRGB(r.tint));
                roll -= r.weight;
            }
            return Mats.Shingles;
        }

        static void ResetInstanced()
        {
            templateIndex = new Dictionary<string, int>();
            templates = new List<DNWM.InstancedBuildings.Template>();
            wallMats = new List<Material>();
            roofMats = new List<Material>();
            instances = new List<(int, int, int, Vector3, float, float, float)>();
            templateWall = Mats.Plain("Template_Wall", Color.magenta);
            templateRoof = Mats.Plain("Template_Roof", Color.cyan);
            if (AssetDatabase.IsValidFolder(KitDir)) AssetDatabase.DeleteAsset(KitDir);
            Directory.CreateDirectory(KitDir);
            AssetDatabase.Refresh();
        }

        // where the instanced house's door and porch steps really are: the template is built at quantised
        // width/depth with its own door slot, then the instance is stretched to the footprint
        static (float doorX, float stepsOut) InstancedDoor(BuildingSpec spec)
        {
            float wq = Mathf.Clamp(Mathf.Round(spec.W), 4f, 16f);
            float dq = Mathf.Clamp(Mathf.Round(spec.D / 1.5f) * 1.5f, 4.5f, 18f);
            int slot = spec.DoorX < -0.5f ? -1 : spec.DoorX > 0.5f ? 1 : 0;
            if (wq < 4.5f) slot = 0;
            float tx = slot * Mathf.Max(0, wq / 4f);
            if (wq >= 4.5f) tx = Mathf.Clamp(tx, -wq / 2 + 1.6f, wq / 2 - 1.6f);
            return (tx * spec.W / wq, 2.7f * spec.D / dq); // deck 1.8 m + three 0.3 m steps
        }

        static bool AddInstanced(BuildingSpec spec, bool shed)
        {
            if (spec.W < 2.5f || spec.D < 2.5f) return false;
            float step = shed ? 0.5f : 1f;
            float wq = Mathf.Clamp(Mathf.Round(spec.W / step) * step, shed ? 2.5f : 4f, shed ? 9f : 16f);
            float dq = Mathf.Clamp(Mathf.Round(spec.D / (step * 1.5f)) * step * 1.5f, shed ? 2.5f : 4.5f, shed ? 12f : 18f);
            int slot = spec.DoorX < -0.5f ? -1 : spec.DoorX > 0.5f ? 1 : 0;
            if (wq < 4.5f) slot = 0;
            string key = $"{(shed ? "shed" : "house")}_{wq:0.0}_{dq:0.0}_{spec.Floors}_{slot}";
            if (!templateIndex.TryGetValue(key, out int ti))
            {
                var t = new BuildingSpec
                {
                    Name = key, Pos = Vector3.zero, Yaw = 0, W = wq, D = dq, Floors = spec.Floors, GroundH = spec.GroundH, FloorH = spec.FloorH,
                    Style = spec.Style, WallMat = templateWall, RoofMat = shed ? null : templateRoof, ShopFront = spec.ShopFront, Cornice = spec.Cornice, Parapet = spec.Parapet,
                    WindowsOnSides = spec.WindowsOnSides, GarageW = Mathf.Min(wq - 0.8f, 2.8f), GarageH = spec.GarageH,
                    GarageDoors = spec.GarageDoors != null && wq > 3.4f ? new[] { 0f } : null, DoorW = spec.DoorW,
                    DoorX = slot * Mathf.Max(0, wq / 4f), Seed = key.GetHashCode() & 0x7fffffff, Sign = null, Interior = false, RoofProps = false
                };
                if (!shed && wq >= 4.5f) t.DoorX = Mathf.Clamp(t.DoorX, -wq / 2 + 1.6f, wq / 2 - 1.6f);
                ti = templates.Count;
                templates.Add(BuildTemplate(t));
                templateIndex[key] = ti;
            }
            int wi = wallMats.IndexOf(spec.WallMat);
            if (wi < 0) { wi = wallMats.Count; wallMats.Add(spec.WallMat); }
            var roof = shed ? null : PickRoof(new Random(spec.Seed));
            int ri = roof == null ? 0 : roofMats.IndexOf(roof);
            if (roof != null && ri < 0) { ri = roofMats.Count; roofMats.Add(roof); }
            instances.Add((ti, wi, ri, spec.Pos, spec.Yaw, spec.W / wq, spec.D / dq));
            return true;
        }

        static DNWM.InstancedBuildings.Template BuildTemplate(BuildingSpec t)
        {
            var tmp = new GameObject("template").transform;
            Kit.Build(t, tmp);
            return TemplateFrom(tmp, t.Name);
        }

        static DNWM.InstancedBuildings.Template TemplateFrom(Transform tmp, string name)
        {
            var byMat = new Dictionary<Material, List<CombineInstance>>();
            foreach (var mf in tmp.GetComponentsInChildren<MeshFilter>(true))
            {
                var mr = mf.GetComponent<MeshRenderer>();
                if (mr == null || mf.sharedMesh == null) continue;
                var mats = mr.sharedMaterials;
                for (int s = 0; s < mf.sharedMesh.subMeshCount && s < mats.Length; s++)
                {
                    if (mats[s] == null) continue;
                    if (!byMat.TryGetValue(mats[s], out var l)) byMat[mats[s]] = l = new List<CombineInstance>();
                    l.Add(new CombineInstance { mesh = mf.sharedMesh, subMeshIndex = s, transform = mf.transform.localToWorldMatrix });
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
            var mesh = new Mesh { name = name };
            mesh.CombineMeshes(parts.ToArray(), false, false);
            mesh.RecalculateBounds();
            mesh.Optimize();
            MeshLodUtility.GenerateMeshLods(mesh, 4); // meshoptimizer-simplified levels for distant instances
            AssetDatabase.CreateAsset(mesh, $"{KitDir}/{name}.asset");
            foreach (var p in parts) Object.DestroyImmediate(p.mesh);
            Object.DestroyImmediate(tmp.gameObject);
            foreach (var m in order) if (m) m.enableInstancing = true;
            return new DNWM.InstancedBuildings.Template
            {
                mesh = mesh, materials = order.ToArray(), wallSlot = order.IndexOf(templateWall), roofSlot = order.IndexOf(templateRoof)
            };
        }

        static void FinishInstanced(Transform root)
        {
            var go = new GameObject("Houses (instanced)");
            go.transform.SetParent(root, false);
            var ib = go.AddComponent<DNWM.InstancedBuildings>();
            foreach (var m in wallMats.Concat(roofMats)) if (m) m.enableInstancing = true;
            ib.templates = templates.ToArray();
            ib.walls = wallMats.ToArray();
            ib.roofs = roofMats.ToArray();
            ib.chunkSize = Chunk;
            var buf = new byte[instances.Count * DNWM.InstancedBuildings.Stride];
            for (int i = 0; i < instances.Count; i++)
            {
                var x = instances[i];
                DNWM.InstancedBuildings.Write(buf, i, x.t, x.w, x.r, x.p, x.yaw, x.sx, x.sz);
            }
            ib.packed = buf;
            ib.Rebuild();
            Debug.Log($"[DNWM] instanced houses: {instances.Count} from {templates.Count} templates, {wallMats.Count} wall materials");
        }

        // ------------------------------------------------------------------ yards and street furniture
        // Houses keep a record of their footprint so their yards can be dressed once every building and street exists:
        // a cedar privacy fence around the back yard, foundation shrubs along the front, wheelie bins at the side.
        // Street furniture comes from OpenStreetMap (tools/osm_barriers.py): hydrants, utility poles with their wires,
        // stop signs.

        static readonly List<(Vector2 c, Vector2 n, float W, float D, float y, float doorX, float stepsOut)> houses = new List<(Vector2, Vector2, float, float, float, float, float)>();
        const string StreetData = "C:/AI/datasets/osm/tacoma_street.txt";
        const string SD = "Assets/SurrounDead - Free Sample/Prefabs/";
        const string PH = "Assets/DNWM/Generated/Props/";
        const string ShrubPrefab = "Assets/ZNS3D/FREE_VEGETATION_PACK/PREFABS/Shrub.prefab";

        static bool OnRoad(Vector2 p, float clear) => NearestRoad(p, out _) < clear;

        // the line between two neighbouring front yards: a white or natural picket fence, or a low hedge,
        // from the front walls out to the sidewalk
        static int FrontYardBoundaries()
        {
            var grid = new Dictionary<Vector2Int, List<int>>();
            Vector2Int C(Vector2 p) => new Vector2Int(Mathf.FloorToInt(p.x / 25f), Mathf.FloorToInt(p.y / 25f));
            for (int i = 0; i < houses.Count; i++)
            {
                var k = C(houses[i].c);
                if (!grid.TryGetValue(k, out var l)) grid[k] = l = new List<int>();
                l.Add(i);
            }
            var white = Mats.Paint("Picket_White", new Color(0.88f, 0.88f, 0.85f));
            var wood = Mats.PBR("white_planks_clean", 1.8f, new Color(0.72f, 0.56f, 0.42f), 0.15f, 1f, "_fence");
            var done = new HashSet<(int, int)>();
            int count = 0;
            for (int i = 0; i < houses.Count; i++)
            {
                var hi = houses[i];
                var n = hi.n; var s = new Vector2(n.y, -n.x);
                foreach (float sg in new[] { -1f, 1f })
                {
                    var dir = s * sg;
                    int best = -1; float bestAlong = 25f;
                    var k = C(hi.c);
                    for (int dz = -1; dz <= 1; dz++)
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        if (!grid.TryGetValue(new Vector2Int(k.x + dx, k.y + dz), out var l)) continue;
                        foreach (int j in l)
                        {
                            if (j == i) continue;
                            var v = houses[j].c - hi.c;
                            float along = Vector2.Dot(v, dir), across = Vector2.Dot(v, n);
                            if (along < 3f || along >= bestAlong || Mathf.Abs(across) > 8f || Vector2.Dot(houses[j].n, n) < 0.7f) continue;
                            best = j; bestAlong = along;
                        }
                    }
                    if (best < 0 || !done.Add((Mathf.Min(i, best), Mathf.Max(i, best)))) continue;
                    var hj = houses[best];
                    float hwi = hi.W / 2, hwj = hj.W / 2;
                    float gap = bestAlong - hwi - hwj;
                    if (gap < 1.2f) continue;
                    float off = hwi + gap / 2;
                    float frontD = Mathf.Max(hi.D, hj.D) / 2;
                    var root = hi.c + dir * off + n * frontD;
                    float end = -1f;
                    for (float t = 0.5f; t < 20f; t += 0.5f)
                    {
                        var q = root + n * t;
                        int cov = TerrainBuilder.Cover(q.x, q.y);
                        if (cov == 8 || cov == 255) break;
                        if (NearWalkEdge(q, 0.8f)) { end = t - 0.6f; break; }
                        if (NearestStreet(q, out _, out _, out float shw) <= shw + 1.2f) { end = t - 0.6f; break; }
                    }
                    if (end < 1.5f) continue;
                    float h = Hash01(root * 2.3f);
                    if (h < 0.3f)
                    {
                        for (float t = 0.3f; t < end; t += 0.5f)
                        {
                            var q = root + n * t;
                            AddProp(ShrubPrefab, new Vector3(q.x, H(q) - 0.05f, q.y), Hash01(q * 1.9f) * 360f, null, 0.36f + Hash01(q * 4.1f) * 0.08f);
                        }
                    }
                    else
                    {
                        var mat = h < 0.75f ? white : wood;
                        string key = h < 0.75f ? "picket_white" : "picket_wood";
                        int panels = Mathf.Max(1, Mathf.CeilToInt(end / 2.4f));
                        float pl = end / panels;
                        float yaw = Yaw(n) - 90f; // local +x runs along +n
                        for (int p = 0; p < panels; p++)
                        {
                            var q = root + n * (pl * (p + 0.5f));
                            float y = Mathf.Min(H(root + n * (pl * p)), H(root + n * (pl * (p + 1))));
                            AddMeshProp(key, mb => PicketPanel(mb, mat), new Vector3(q.x, y, q.y), yaw, pl / 2.4f);
                        }
                    }
                    count++;
                }
            }
            return count;
        }

        static void DressYards(System.Func<Vector2, string, Transform> chunkOf)
        {
            var builders = new Dictionary<Transform, MB>();
            MB Get(Vector2 p) { var t = chunkOf(p, "Yards"); if (!builders.TryGetValue(t, out var mb)) builders[t] = mb = new MB(); return mb; }
            var boards = new[]
            {
                // cedar boards, and the silver grey of boards left to weather
                Mats.PBR("white_planks_clean", 1.8f, new Color(0.78f, 0.6f, 0.45f), 0.15f, 1f, "_fence"),
                Mats.PBR("white_planks_clean", 1.8f, new Color(0.66f, 0.64f, 0.6f), 0.15f, 1f, "_fence"),
            };
            var post = Mats.PBR("dark_wooden_planks", 1f, new Color(0.7f, 0.62f, 0.55f), 0.2f);
            // fence panels already standing, hashed on a 4 m grid by their midpoint
            var fenced = new Dictionary<Vector2Int, List<(Vector2 mid, Vector2 dir)>>();
            Vector2Int Cell(Vector2 q) => new Vector2Int(Mathf.FloorToInt(q.x / 4f), Mathf.FloorToInt(q.y / 4f));
            int fences = 0, shrubs = 0, bins = 0;

            bool Clear(Vector2 q)
            {
                int cov = TerrainBuilder.Cover(q.x, q.y);
                // not on buildings, water, alleys, driveways or parking (asphalt), nor on the street verge
                return cov != 8 && cov != 255 && cov != 5 && !OnRoad(q, 7.5f);
            }
            // a fence run, cut where it would cross a building, a street or a fence already standing
            void Fence(Vector2 a, Vector2 b, Material m)
            {
                float len = (b - a).magnitude;
                if (len < 0.8f) return;
                var dir = (b - a) / len;
                var nrm = new Vector2(-dir.y, dir.x);
                int steps = Mathf.Max(1, Mathf.CeilToInt(len / 2.4f));
                for (int k = 0; k < steps; k++)
                {
                    var p0 = a + dir * (len * k / steps);
                    var p1 = a + dir * (len * (k + 1) / steps);
                    var mid = (p0 + p1) / 2;
                    if (!Clear(p0) || !Clear(p1) || !Clear(mid)) continue;
                    var cm = Cell(mid);
                    bool twin = false;
                    for (int gx = -1; gx <= 1 && !twin; gx++)
                        for (int gz = -1; gz <= 1 && !twin; gz++)
                            if (fenced.TryGetValue(new Vector2Int(cm.x + gx, cm.y + gz), out var near))
                                foreach (var f in near)
                                    if ((f.mid - mid).sqrMagnitude < 1.6f && Mathf.Abs(Vector2.Dot(f.dir, dir)) > 0.9f) { twin = true; break; }
                    if (twin) continue;
                    float y0 = H(p0) - 0.05f, y1 = H(p1) - 0.05f;
                    const float h = 1.85f;
                    var mb = Get(mid);
                    float seg = (p1 - p0).magnitude;
                    // boards: the siding's planks stand upright (u along the height, v along the run), both faces
                    foreach (float side in new[] { 1f, -1f })
                    {
                        var o = nrm * 0.012f * side;
                        var A = new Vector3(p0.x + o.x, y0, p0.y + o.y); var B = new Vector3(p1.x + o.x, y1, p1.y + o.y);
                        var up = Vector3.up * h;
                        var r = new Rect(0f, len * k / steps / 1.8f, h / 1.8f, seg / 1.8f);
                        if (side > 0) mb.QuadUV(m, A, B, B + up, A + up, r);
                        else mb.QuadUV(m, B, A, A + up, B + up, new Rect(r.xMin, r.yMin, r.width, r.height));
                    }
                    // one post per panel (the boards hide the rails)
                    mb.Box(post, new Vector3(p0.x - nrm.x * 0.06f, y0 + 1f, p0.y - nrm.y * 0.06f), new Vector3(0.09f, 2f, 0.09f), Yaw(dir));
                    if (!fenced.TryGetValue(cm, out var list)) fenced[cm] = list = new List<(Vector2, Vector2)>();
                    list.Add((mid, dir));
                    fences++;
                }
            }

            var walkMat = Mats.Sidewalk;
            int frontWalks = 0;
            foreach (var hs in houses)
            {
                var n = hs.n; var s = new Vector2(n.y, -n.x);
                float hw = hs.W / 2, hd = hs.D / 2;
                // front walk: a concrete path from the porch steps straight out to the sidewalk
                {
                    // the house's local x axis is -s (yaw faces -n), so the door sits at -s * doorX
                    // start under the lowest step so the path visibly runs out of the stairs
                    var start = hs.c - s * hs.doorX + n * (hd + hs.stepsOut - 0.25f);
                    float end = -1f;
                    for (float t = 0.5f; t < 25f; t += 0.4f)
                    {
                        var q = start + n * t;
                        int cov = TerrainBuilder.Cover(q.x, q.y);
                        if (cov == 8 || cov == 255) break;
                        if (NearWalkEdge(q, 0.5f)) { end = t + 0.15f; break; }
                    }
                    // streets without a sidewalk: run the path to the edge of the pavement instead
                    if (end < 0)
                        for (float t = 0.5f; t < 25f; t += 0.5f)
                        {
                            var q = start + n * t;
                            int cov = TerrainBuilder.Cover(q.x, q.y);
                            if (cov == 8 || cov == 255) break;
                            if (NearestStreet(q, out _, out _, out float shw) <= shw + 0.2f) { end = t; break; }
                        }
                    if (end > 0)
                    {
                        var mb = Get(start + n * end / 2);
                        int k = Mathf.Max(1, Mathf.CeilToInt(end / 0.5f));
                        for (int i = 0; i < k; i++)
                        {
                            var p0 = start + n * (end * i / k); var p1 = start + n * (end * (i + 1) / k);
                            var l0 = p0 - s * 0.55f; var r0 = p0 + s * 0.55f; var l1 = p1 - s * 0.55f; var r1 = p1 + s * 0.55f;
                            float y0 = Mathf.Max(H(p0), Mathf.Max(H(l0), H(r0))) + 0.1f, y1 = Mathf.Max(H(p1), Mathf.Max(H(l1), H(r1))) + 0.1f;
                            mb.Quad(walkMat, new Vector3(l0.x, y0, l0.y), new Vector3(l1.x, y1, l1.y), new Vector3(r1.x, y1, r1.y), new Vector3(r0.x, y0, r0.y));
                            // edges down into the lawn
                            mb.QuadFacing(walkMat, new Vector3(l0.x, y0 - 0.15f, l0.y), new Vector3(l0.x, y0, l0.y), new Vector3(l1.x, y1, l1.y), new Vector3(l1.x, y1 - 0.15f, l1.y), new Vector3(-s.x, 0, -s.y));
                            mb.QuadFacing(walkMat, new Vector3(r1.x, y1 - 0.15f, r1.y), new Vector3(r1.x, y1, r1.y), new Vector3(r0.x, y0, r0.y), new Vector3(r0.x, y0 - 0.15f, r0.y), new Vector3(s.x, 0, s.y));
                        }
                        frontWalks++;
                    }
                }
                float r = Hash01(hs.c * 1.37f);
                // back yard: side fences from the house's flanks to the rear line, 7 to 11 m behind the house
                if (r < 0.7f)
                {
                    float back = 7f + Hash01(hs.c * 2.11f) * 4f, wing = 1.5f + Hash01(hs.c * 3.7f) * 1.5f;
                    var m = boards[Hash01(hs.c * 5.3f) < 0.65f ? 0 : 1];
                    Vector2 P(float x, float z) => hs.c + s * x + n * z;
                    Fence(P(-hw, -hd * 0.3f), P(-hw - wing, -hd * 0.3f), m);
                    Fence(P(-hw - wing, -hd * 0.3f), P(-hw - wing, -hd - back), m);
                    Fence(P(-hw - wing, -hd - back), P(hw + wing, -hd - back), m);
                    Fence(P(hw + wing, -hd - back), P(hw + wing, -hd * 0.3f), m);
                    Fence(P(hw + wing, -hd * 0.3f), P(hw, -hd * 0.3f), m);
                }
                // foundation shrubs under the front windows, leaving the door path free
                for (float x = -hw + 1f; x <= hw - 1f; x += 1.7f)
                {
                    if (Mathf.Abs(x + hs.doorX) < 1.3f) continue;
                    var q = hs.c + s * x + n * (hd + 0.95f);
                    if (Hash01(q) < 0.25f || !Clear(q)) continue;
                    AddProp(ShrubPrefab, new Vector3(q.x, H(q) - 0.05f, q.y), Hash01(q * 1.9f) * 360f, null, 0.36f + Hash01(q * 4.1f) * 0.18f);
                    shrubs++;
                }
                // a condenser on a pad against the back wall, garden furniture in some back yards
                if (Hash01(hs.c * 7.7f) < 0.5f)
                {
                    var q = hs.c + s * (Hash01(hs.c * 8.3f) - 0.5f) * hs.W * 0.7f - n * (hd + 0.6f);
                    if (Clear(q)) AddProp(PH + "exterior_aircon_unit.prefab", new Vector3(q.x, H(q), q.y), Yaw(-n));
                }
                if (r < 0.7f)
                {
                    float pick = Hash01(hs.c * 9.1f);
                    var q = hs.c + s * (Hash01(hs.c * 9.9f) - 0.5f) * hs.W - n * (hd + 4f + Hash01(hs.c * 10.3f) * 2.5f);
                    string item = pick < 0.25f ? "wooden_picnic_table" : pick < 0.4f ? "outdoor_table_chair_set_01" : pick < 0.47f ? "old_tyre" : pick < 0.53f ? "propane_tank" : null;
                    if (item != null && Clear(q)) AddProp(PH + item + ".prefab", new Vector3(q.x, H(q), q.y), Hash01(q) * 360f);
                }
                // wheelie bins by the side of the house, near the front corner
                if (r > 0.35f)
                {
                    float sideSign = Hash01(hs.c * 6.1f) < 0.5f ? -1f : 1f;
                    for (int k = 0; k < (r > 0.75f ? 2 : 1); k++)
                    {
                        var q = hs.c + s * sideSign * (hw + 0.6f) + n * (hd - 1.2f - k * 0.85f);
                        if (!Clear(q)) continue;
                        AddProp(SD + "trashCan01.prefab", new Vector3(q.x, H(q), q.y), Yaw(n) + 180f + (Hash01(q) - 0.5f) * 20f);
                        bins++;
                    }
                }
            }
            int bounds = FrontYardBoundaries();
            foreach (var kv in builders) kv.Value.Build(kv.Key.name, kv.Key, false);
            Debug.Log($"[DNWM] yards: {bounds} front-yard boundaries, {frontWalks} front walks, {fences} fence panels, {shrubs} shrubs, {bins} bins around {houses.Count} houses");
        }

        // US mast-arm traffic signals: for every street leaving the signalised junction, a galvanised pole on the
        // right-hand corner of the approach with an arm over its lanes and three-lamp heads facing the traffic
        static readonly List<Vector2> signalNodes = new List<Vector2>();
        static int TrafficSignals(Vector2 node, System.Func<Vector2, MB> get)
        {
            var dirs = new List<(Vector2 d, float hw)>();
            var (cx, cz) = ((int)Mathf.Floor(node.x / 25f), (int)Mathf.Floor(node.y / 25f));
            for (int dz = -1; dz <= 1; dz++)
            for (int dx = -1; dx <= 1; dx++)
            {
                if (!roadGrid.TryGetValue((cx + dx, cz + dz), out var l)) continue;
                foreach (var r in l)
                {
                    if (r.halfW < 2.4f) continue;
                    var off = r.p - node;
                    float dist = off.magnitude;
                    if (dist < 5f || dist > 13f) continue;
                    var d = off / dist;
                    if (Mathf.Abs(Vector2.Dot(d, r.dir)) < 0.8f) continue; // a sample of the street that leaves here
                    if (dirs.Any(o => Vector2.Dot(o.d, d) > 0.85f)) continue;
                    dirs.Add((d, r.halfW));
                }
            }
            if (dirs.Count < 2) return 0;
            signalNodes.Add(node);
            var mb = get(node);
            var pole = Mats.Plain("Signal_Pole", new Color(0.55f, 0.56f, 0.55f), 0.45f, 0.7f);
            var body = Mats.Plain("Signal_Body", new Color(0.55f, 0.45f, 0.08f), 0.4f, 0.2f);
            var lens = Mats.Plain("Signal_Lens", new Color(0.04f, 0.04f, 0.04f), 0.9f, 0f);
            var red = Mats.Emissive("Signal_Red", new Color(0.6f, 0.05f, 0.03f), new Color(1f, 0.08f, 0.04f), 3f);
            int n = 0;
            foreach (var (d, hw) in dirs)
            {
                float cross = dirs.Where(o => Mathf.Abs(Vector2.Dot(o.d, d)) < 0.6f).Select(o => o.hw).DefaultIfEmpty(hw).Max();
                var right = new Vector2(-d.y, d.x); // right-hand side of traffic coming in along -d
                var p = node + d * (cross + 2.5f) + right * (hw + 1.3f);
                int cov = TerrainBuilder.Cover(p.x, p.y);
                if (cov == 8 || cov == 255) continue;
                float y = H(p), top = 6.6f;
                mb.Cylinder(pole, new Vector3(p.x, y - 0.3f, p.y), 0.14f, top + 0.3f, 8);
                float arm = Mathf.Clamp(hw * 1.5f + 1.3f, 5f, 12f);
                var end = p - right * arm;
                mb.Tube(pole, new Vector3(p.x, y + top - 0.25f, p.y), new Vector3(end.x, y + top - 0.05f, end.y), 0.08f, 6);
                // heads over the lanes, lenses toward the oncoming traffic (+d)
                float yaw = Yaw(d);
                for (float t = 1.3f + 1.3f; t < arm - 0.2f; t += 3.4f)
                {
                    var h = p - right * t;
                    var hc = new Vector3(h.x, y + top - 0.75f, h.y);
                    mb.Box(body, hc, new Vector3(0.36f, 1.05f, 0.26f), yaw, MB.F.All);
                    for (int k = 0; k < 3; k++)
                    {
                        var lc = hc + new Vector3(d.x, 0, d.y) * 0.14f + Vector3.up * (0.33f - k * 0.33f);
                        mb.Box(k == 0 ? red : lens, lc, new Vector3(0.22f, 0.22f, 0.03f), yaw, MB.F.All);
                        mb.Box(body, lc + new Vector3(d.x, 0, d.y) * 0.1f + Vector3.up * 0.1f, new Vector3(0.26f, 0.03f, 0.2f), yaw, MB.F.All); // visor
                    }
                    n++;
                }
            }
            return n > 0 ? 1 : 0;
        }

        // a surface parking lot: painted stalls in back-to-back rows along its longest side, about half of them taken
        static int ParkingLot(List<Vector2> ring, System.Func<Vector2, string, Transform> chunkOf)
        {
            int longest = 0; float best = 0;
            for (int i = 0; i < ring.Count; i++)
            {
                float l = (ring[(i + 1) % ring.Count] - ring[i]).sqrMagnitude;
                if (l > best) { best = l; longest = i; }
            }
            var d = (ring[(longest + 1) % ring.Count] - ring[longest]).normalized;
            var e = new Vector2(-d.y, d.x);
            float d0 = float.MaxValue, d1 = float.MinValue, e0 = float.MaxValue, e1 = float.MinValue;
            foreach (var q in ring) { float u = Vector2.Dot(q, d), v = Vector2.Dot(q, e); d0 = Mathf.Min(d0, u); d1 = Mathf.Max(d1, u); e0 = Mathf.Min(e0, v); e1 = Mathf.Max(e1, v); }
            if (d1 - d0 < 8f || e1 - e0 < 6f) return 0;
            var paint = Mats.RoadPaintWhite;
            const float stallW = 2.7f, stallL = 5.4f, aisle = 7f;
            int cars = 0;
            bool Ok(Vector2 q) => Inside(ring, q) && DistToRing(ring, q) > 0.25f && TerrainBuilder.Cover(q.x, q.y) != 8;
            Vector2 W(float u, float v) => d * u + e * v;
            for (float o = e0 + 0.4f; o + stallL <= e1 - 0.3f; o += stallL * 2 + aisle)
                foreach (var (r0, nose) in new[] { (o, -1f), (o + stallL + aisle, 1f) })
                {
                    if (r0 + stallL > e1 - 0.3f) continue;
                    for (float u = d0 + 0.8f; u + stallW <= d1 - 0.8f; u += stallW)
                    {
                        Vector2 A = W(u, r0), B = W(u + stallW, r0), C = W(u + stallW, r0 + stallL), D = W(u, r0 + stallL);
                        if (!Ok(A) || !Ok(B) || !Ok(C) || !Ok(D)) continue;
                        var mb = ParkingMB(chunkOf, (A + C) / 2);
                        foreach (float lu in new[] { u, u + stallW })
                        {
                            Vector2 p0 = W(lu - 0.05f, r0 + (nose < 0 ? 0f : 0.6f)), p1 = W(lu + 0.05f, r0 + stallL - (nose < 0 ? 0.6f : 0f));
                            Vector2 a0 = W(lu - 0.05f, r0 + (nose < 0 ? 0f : 0.6f)), a1 = W(lu - 0.05f, r0 + stallL - (nose < 0 ? 0.6f : 0f));
                            Vector2 b0 = W(lu + 0.05f, r0 + (nose < 0 ? 0f : 0.6f)), b1 = W(lu + 0.05f, r0 + stallL - (nose < 0 ? 0.6f : 0f));
                            float y0 = Mathf.Max(H(a0), H(b0)) + 0.13f, y1 = Mathf.Max(H(a1), H(b1)) + 0.13f;
                            mb.QuadFacing(paint, new Vector3(a0.x, y0, a0.y), new Vector3(a1.x, y1, a1.y), new Vector3(b1.x, y1, b1.y), new Vector3(b0.x, y0, b0.y), Vector3.up);
                        }
                        var c = (A + C) / 2;
                        MarkStall(c);
                        float h = Hash01(c * 1.31f);
                        if (h < 0.5f)
                        {
                            var face = e * nose;
                            float hm = Hash01(c * 3.1f);
                            var pos = new Vector3(c.x, H(c), c.y);
                            float yaw = Yaw(face) + (Hash01(c * 5.3f) - 0.5f) * 6f;
                            if (hm < 0.78f) AddProp(SedanModels[(int)(hm / 0.78f * SedanModels.Length) % SedanModels.Length], pos, yaw, PickPaint(Hash01(c * 7.7f)));
                            else AddProp(PickupModels[(int)((hm - 0.78f) / 0.22f * PickupModels.Length) % PickupModels.Length], pos, yaw);
                            cars++;
                        }
                    }
                }
            return cars;
        }

        // stalls already laid out, on a 10 m grid, so aisle parking does not double the OSM lots
        static readonly Dictionary<Vector2Int, List<Vector2>> stalls = new Dictionary<Vector2Int, List<Vector2>>();
        static Vector2Int Cell10(Vector2 p) => new Vector2Int(Mathf.FloorToInt(p.x / 10f), Mathf.FloorToInt(p.y / 10f));
        static void MarkStall(Vector2 c)
        {
            var k = Cell10(c);
            if (!stalls.TryGetValue(k, out var l)) stalls[k] = l = new List<Vector2>();
            l.Add(c);
        }
        static bool NearStall(Vector2 c, float r)
        {
            var k = Cell10(c);
            for (int dz = -1; dz <= 1; dz++)
            for (int dx = -1; dx <= 1; dx++)
                if (stalls.TryGetValue(new Vector2Int(k.x + dx, k.y + dz), out var l))
                    foreach (var q in l) if ((q - c).sqrMagnitude < r * r) return true;
            return false;
        }

        // service roads crossing paved ground are parking aisles: perpendicular stalls on both sides where the
        // land cover is asphalt (lots OSM maps only as multipolygons or not at all)
        static int AisleParking(System.Func<Vector2, string, Transform> chunkOf)
        {
            var paint = Mats.RoadPaintWhite;
            const float stallW = 2.7f, stallL = 5.2f;
            int cars = 0;
            bool Paved(Vector2 q) => InLot(q);
            foreach (var w in ways)
            {
                if (w.Kind != "service" || w.Bridge || w.Tunnel || !Region.Contains(w.Pts[0])) continue;
                float hw = Mathf.Max(3f, w.Width / 2);
                for (int i = 0; i + 1 < w.Pts.Count; i++)
                {
                    var a = w.Pts[i]; var b = w.Pts[i + 1];
                    float len = (b - a).magnitude;
                    if (len < stallW * 2) continue;
                    var d = (b - a) / len; var n = new Vector2(-d.y, d.x);
                    for (float t = stallW; t + stallW <= len - stallW * 0.5f; t += stallW)
                        foreach (float side in new[] { -1f, 1f })
                        {
                            var p = a + d * (t + stallW / 2);
                            var c = p + n * side * (hw + stallL / 2);
                            var tip = p + n * side * (hw + stallL);
                            if (!Paved(c) || !Paved(tip) || !Paved(p + n * side * hw)) continue;
                            if (NearestRoad(c, out _) < 10f || NearStall(c, 4.5f) || NearStall(tip, 4.5f)) continue;
                            if (TerrainBuilder.Cover(c.x - d.x * 1.4f, c.y - d.y * 1.4f) == 8 || TerrainBuilder.Cover(c.x + d.x * 1.4f, c.y + d.y * 1.4f) == 8) continue;
                            MarkStall(c);
                            var mb = ParkingMB(chunkOf, c);
                            foreach (float lu in new[] { -stallW / 2, stallW / 2 })
                            {
                                Vector2 a0 = c + d * (lu - 0.05f) - n * side * (stallL / 2 - 0.5f), a1 = c + d * (lu - 0.05f) + n * side * stallL / 2;
                                Vector2 b0 = c + d * (lu + 0.05f) - n * side * (stallL / 2 - 0.5f), b1 = c + d * (lu + 0.05f) + n * side * stallL / 2;
                                float y0 = Mathf.Max(H(a0), H(b0)) + 0.13f, y1 = Mathf.Max(H(a1), H(b1)) + 0.13f;
                                mb.QuadFacing(paint, new Vector3(a0.x, y0, a0.y), new Vector3(a1.x, y1, a1.y), new Vector3(b1.x, y1, b1.y), new Vector3(b0.x, y0, b0.y), Vector3.up);
                            }
                            if (Hash01(c * 1.31f) < 0.45f)
                            {
                                float hm = Hash01(c * 3.1f);
                                var pos = new Vector3(c.x, H(c), c.y);
                                float yaw = Yaw(n * side) + (Hash01(c * 5.3f) - 0.5f) * 6f;
                                if (hm < 0.78f) AddProp(SedanModels[(int)(hm / 0.78f * SedanModels.Length) % SedanModels.Length], pos, yaw, PickPaint(Hash01(c * 7.7f)));
                                else AddProp(PickupModels[(int)((hm - 0.78f) / 0.22f * PickupModels.Length) % PickupModels.Length], pos, yaw);
                                cars++;
                            }
                        }
                }
            }
            return cars;
        }

        const string PavedData = "C:/AI/datasets/osm/tacoma_paved.txt"; // tools/osm_paved.py

        // surface lots as real meshes with crisp edges and a concrete curb: the 2.5 m land-cover grid alone
        // gives them stair-stepped, blurred borders
        static readonly Dictionary<Vector2Int, List<List<Vector2>>> lotGrid = new Dictionary<Vector2Int, List<List<Vector2>>>();
        static bool InLot(Vector2 q) =>
            lotGrid.TryGetValue(new Vector2Int(Mathf.FloorToInt(q.x / 50f), Mathf.FloorToInt(q.y / 50f)), out var l) && l.Any(r => Inside(r, q));

        static readonly List<List<Vector2>> lotRings = new List<List<Vector2>>();
        static void LoadLots()
        {
            lotGrid.Clear(); lotRings.Clear();
            if (!File.Exists(PavedData)) return;
            foreach (var line in File.ReadAllLines(PavedData))
            {
                var ring = CleanRing(ParsePts(line));
                if (ring.Count < 3 || !ring.Any(q => Region.Contains(q))) continue;
                lotRings.Add(ring);
                var bb = BoundsOf(ring);
                for (int gx = Mathf.FloorToInt(bb.xMin / 50f); gx <= Mathf.FloorToInt(bb.xMax / 50f); gx++)
                for (int gz = Mathf.FloorToInt(bb.yMin / 50f); gz <= Mathf.FloorToInt(bb.yMax / 50f); gz++)
                {
                    var key = new Vector2Int(gx, gz);
                    if (!lotGrid.TryGetValue(key, out var l)) lotGrid[key] = l = new List<List<Vector2>>();
                    l.Add(ring);
                }
            }
        }

        static int PavedLots(System.Func<Vector2, string, Transform> chunkOf)
        {
            var lot = Mats.Asphalt;
            var curbM = Mats.Curb;
            int n = 0;
            foreach (var ring in lotRings)
            {
                var c0 = Centroid(ring);
                var mb = ParkingMB(chunkOf, c0);
                Vector3 V3(Vector2 q) => new Vector3(q.x, H(q) + 0.07f, q.y);
                void Emit(Vector2 a, Vector2 b, Vector2 c, int depth)
                {
                    float la = (b - a).sqrMagnitude, lb = (c - b).sqrMagnitude, lc = (a - c).sqrMagnitude;
                    if (depth < 9 && Mathf.Max(la, Mathf.Max(lb, lc)) > 9f)
                    {
                        // split the longest edge
                        if (la >= lb && la >= lc) { var m = (a + b) / 2; Emit(a, m, c, depth + 1); Emit(m, b, c, depth + 1); }
                        else if (lb >= lc) { var m = (b + c) / 2; Emit(a, b, m, depth + 1); Emit(a, m, c, depth + 1); }
                        else { var m = (c + a) / 2; Emit(a, b, m, depth + 1); Emit(m, b, c, depth + 1); }
                        return;
                    }
                    Vector3 A = V3(a), B = V3(b), C = V3(c);
                    if (Vector3.Cross(B - A, C - A).y < 0) mb.Tri(lot, A, C, B); else mb.Tri(lot, A, B, C);
                }
                foreach (var t in Triangulate(ring)) Emit(ring[t.a], ring[t.b], ring[t.c], 0);
                // curb along the edges that do not meet a street (driveways stay open)
                for (int i = 0; i < ring.Count; i++)
                {
                    Vector2 a = ring[i], b = ring[(i + 1) % ring.Count];
                    float len = (b - a).magnitude;
                    if (len < 0.5f) continue;
                    var d = (b - a) / len;
                    for (float t = 0; t < len; t += 2f)
                    {
                        float t1 = Mathf.Min(len, t + 2f);
                        var m = a + d * ((t + t1) / 2);
                        if (NearestRoad(m, out _) < 9f) continue;
                        mb.Box(curbM, new Vector3(m.x, H(m) + 0.08f, m.y), new Vector3(0.22f, 0.22f, t1 - t + 0.05f), Yaw(d), MB.F.All);
                    }
                }
                n++;
            }
            return n;
        }

        static readonly Dictionary<Transform, MB> parkingBuilders = new Dictionary<Transform, MB>();
        static MB ParkingMB(System.Func<Vector2, string, Transform> chunkOf, Vector2 p)
        {
            var t = chunkOf(p, "Parking");
            if (!parkingBuilders.TryGetValue(t, out var mb)) parkingBuilders[t] = mb = new MB();
            return mb;
        }

        static float SegDist(Vector2 p, Vector2 a, Vector2 b)
        {
            var ab = b - a;
            float t = Mathf.Clamp01(Vector2.Dot(p - a, ab) / Mathf.Max(1e-6f, ab.sqrMagnitude));
            return (p - (a + ab * t)).magnitude;
        }

        static void StreetFurniture(System.Func<Vector2, string, Transform> chunkOf)
        {
            if (!File.Exists(StreetData)) { Debug.LogWarning("[DNWM] no street furniture data " + StreetData); return; }
            var builders = new Dictionary<Transform, MB>();
            MB Get(Vector2 p) { var t = chunkOf(p, "Wires"); if (!builders.TryGetValue(t, out var mb)) builders[t] = mb = new MB(); return mb; }
            var wire = Mats.Plain("Wire", new Color(0.05f, 0.05f, 0.05f), 0.3f, 0f);
            var poles = new List<(Vector2 p, Vector2 dir)>();
            var lines = new List<List<Vector2>>();
            int hydrants = 0, stops = 0, lots = 0, signals = 0, furniture = 0;
            Vector2 V(string t) { var a = t.Split(','); return new Vector2(float.Parse(a[0], CultureInfo.InvariantCulture), float.Parse(a[1], CultureInfo.InvariantCulture)); }
            foreach (var line in File.ReadLines(StreetData))
            {
                var f = line.Split('|');
                if (f.Length < 4) continue;
                if (f[0] == "A" && f[1] == "parking")
                {
                    var ring = f[3].Split(';').Select(V).ToList();
                    if (ring.Count > 3 && (ring[0] - ring[ring.Count - 1]).sqrMagnitude < 0.01f) ring.RemoveAt(ring.Count - 1);
                    if (ring.Count >= 3 && Region.Contains(ring[0])) lots += ParkingLot(ring, chunkOf);
                }
                else if (f[0] == "L" && (f[1] == "power_line" || f[1] == "power_minor_line"))
                {
                    var pts = f[3].Split(';').Select(V).ToList();
                    if (pts.Any(q => Region.Contains(q))) lines.Add(pts);
                }
                else if (f[0] == "P")
                {
                    var q = V(f[3]);
                    if (!Region.Contains(q)) continue;
                    if (f[1] == "hydrant")
                    {
                        // hydrants stand at the back of the curb
                        float d = NearestRoad(q, out var at);
                        var dir = d > 0.01f ? (q - at) / d : Vector2.up;
                        AddProp(SD + "fireHydrant.prefab", new Vector3(q.x, H(q) + 0.12f, q.y), Yaw(-dir), null, 1.1f);
                        hydrants++;
                    }
                    else if (f[1] == "power_pole") poles.Add((q, Vector2.zero));
                    else if (f[1] == "traffic_signals") signals += TrafficSignals(q, Get);
                    else if (f[1] == "bus_stop" || f[1] == "bench")
                    {
                        // at the back of the sidewalk, facing the street
                        if (NearestStreet(q, out var at, out var sdir, out float shw) > 25f) continue;
                        var nrm = new Vector2(-sdir.y, sdir.x);
                        if (Vector2.Dot(nrm, q - at) < 0) nrm = -nrm;
                        var spot = at + nrm * (shw + (f[1] == "bench" ? 2.6f : 1.0f));
                        int cov = TerrainBuilder.Cover(spot.x, spot.y);
                        if (cov == 8 || cov == 255) continue;
                        if (f[1] == "bus_stop")
                        {
                            AddProp("Assets/Old Sign Roads/Prefabs/road_sign_metal_pole.prefab", new Vector3(spot.x, H(spot), spot.y), 0f);
                            AddProp("Assets/Old Sign Roads/Prefabs/road_sign_bus_stop.prefab", new Vector3(spot.x, H(spot) + 2.3f, spot.y), Yaw(sdir));
                            var bench = at + nrm * (shw + 2.6f) + sdir * 2f;
                            if (TerrainBuilder.Cover(bench.x, bench.y) != 8) AddProp(PH + "painted_wooden_bench.prefab", new Vector3(bench.x, H(bench), bench.y), Yaw(-nrm));
                        }
                        else AddProp(PH + "painted_wooden_bench.prefab", new Vector3(spot.x, H(spot), spot.y), Yaw(-nrm));
                        furniture++;
                    }
                }
            }
            // every vertex of a power line is a pole; orient poles across their line
            foreach (var l in lines)
                for (int i = 0; i < l.Count; i++)
                {
                    var d = (l[Mathf.Min(i + 1, l.Count - 1)] - l[Mathf.Max(i - 1, 0)]).normalized;
                    int near = poles.FindIndex(o => (o.p - l[i]).sqrMagnitude < 9f);
                    if (near >= 0) poles[near] = (poles[near].p, d); else poles.Add((l[i], d));
                }
            const float poleScale = 1.5f, armY = 6.0f * poleScale - 0.15f;
            var placed = new Dictionary<Vector2Int, Vector3>();
            foreach (var (p, d0) in poles)
            {
                if (!Region.Contains(p) || TerrainBuilder.Cover(p.x, p.y) == 8) continue;
                var d = d0;
                if (d == Vector2.zero) { NearestRoad(p, out var at); var to = at - p; d = to.sqrMagnitude > 0.01f ? new Vector2(-to.y, to.x).normalized : Vector2.up; }
                AddProp(SD + "power_pole02_B.prefab", new Vector3(p.x, H(p) - 0.2f, p.y), Yaw(d), null, poleScale);
            }
            // three conductors per span, sagging 1.5 % of the span
            int spans = 0;
            foreach (var l in lines)
                for (int i = 0; i + 1 < l.Count; i++)
                {
                    var a = l[i]; var b = l[i + 1];
                    float len = (b - a).magnitude;
                    if (len < 5f || len > 90f || !Region.Contains(a)) continue;
                    var d = (b - a) / len; var right = new Vector2(d.y, -d.x);
                    float ya = H(a) - 0.2f + armY, yb = H(b) - 0.2f + armY;
                    var mb = Get((a + b) / 2);
                    foreach (float off in new[] { 0.35f, 1.3f, 2.25f })
                    {
                        Vector3 W(float t)
                        {
                            var q = Vector2.Lerp(a, b, t) + right * off;
                            return new Vector3(q.x, Mathf.Lerp(ya, yb, t) - 4f * 0.015f * len * t * (1 - t), q.y);
                        }
                        const int segs = 8;
                        for (int k = 0; k < segs; k++) mb.Tube(wire, W(k / (float)segs), W((k + 1) / (float)segs), 0.014f, 4);
                    }
                    spans++;
                }
            foreach (var kv in builders) kv.Value.Build(kv.Key.name, kv.Key, false);
            int paved = PavedLots(chunkOf);
            int aisleCars = AisleParking(chunkOf);
            foreach (var kv in parkingBuilders) kv.Value.Build(kv.Key.name, kv.Key, false);
            stalls.Clear();
            parkingBuilders.Clear();
            Debug.Log($"[DNWM] street furniture: {hydrants} hydrants, {poles.Count} utility poles, {spans} wire spans, {stops} stop signs, {lots} parked cars in lots, {aisleCars} along parking aisles, {signals} signal masts, {furniture} benches and bus stops, {paved} paved lot surfaces");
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

        static Vector3 SignalShot()
        {
            var target = new Vector2(1100, 3300);
            var best = signalNodes.Count == 0 ? target : signalNodes.OrderBy(n => (n - target).sqrMagnitude).First();
            return At(best.x, best.y) + Vector3.up * 3f;
        }
        static Vector3 At(float x, float z) => new Vector3(x, Mathf.Max(0f, TerrainBuilder.Elevation(x, z)), z);

        // a parked RMCar26 near p (for close-up review shots)
        static Vector3 NearestCar(Vector2 p)
        {
            Vector3 best = At(p.x, p.y);
            float bd = float.MaxValue;
            foreach (var i in instances)
            {
                var t = templates[i.Item1];
                if (t.mesh == null || !t.mesh.name.StartsWith("prop_RMCar26")) continue;
                var q = new Vector2(i.Item4.x, i.Item4.z);
                // in the open: no street tree canopy between the review camera and the car
                if (streetTrees.Exists(st => (st - q).sqrMagnitude < 14f * 14f)) continue;
                float d = (q - p).sqrMagnitude;
                if (d < bd) { bd = d; best = i.Item4; }
            }
            return best;
        }

        // first instance whose template mesh name contains the text (shots of props after a build)
        static Vector3 FindInstance(string contains, Vector2 near)
        {
            var ib = Object.FindFirstObjectByType<DNWM.InstancedBuildings>();
            Vector3 best = At(near.x, near.y); float bd = float.MaxValue;
            if (ib == null) return best;
            for (int i = 0; i < ib.Count; i++)
            {
                ib.Read(i, out int t, out _, out var p, out _, out _);
                if (t >= ib.templates.Length || ib.templates[t].mesh == null || !ib.templates[t].mesh.name.Contains(contains)) continue;
                float d = (new Vector2(p.x, p.z) - near).sqrMagnitude;
                if (d < bd) { bd = d; best = p; }
            }
            return best;
        }

        // re-shoot an existing build: -executeMethod DNWM.EditorTools.TacomaCity.BatchShots
        public static void BatchShots()
        {
            EditorSceneManager.OpenScene(TerrainBuilder.ScenePath, OpenSceneMode.Single);
            var shrub = FindInstance("Shrub", new Vector2(560, 80));
            var bin = FindInstance("trashCan01", new Vector2(560, 80));
            var pole = FindInstance("power_pole", new Vector2(560, 80));
            Debug.Log($"[DNWM] shrub {shrub} bin {bin} pole {pole}");
            Shots.Capture("city", new[]
            {
                ("c13_yard", bin, 210f, 40f, 32f, 40f),
                ("c14_bins", bin, 210f, 35f, 10f, 35f),
                ("c15_pole", pole + Vector3.up * 5f, 135f, 12f, 30f, 45f),
                ("c07_houses_close", At(820, -250), 200f, 38f, 45f, 35f),
            });
            EditorApplication.Exit(0);
        }

        public static void BatchBuild()
        {
            try
            {
                Build();
                var car = NearestCar(new Vector2(350, 300));
                var bin = FindInstance("trashCan01", new Vector2(560, 80));
                var pole = FindInstance("power_pole", new Vector2(560, 80));
                Debug.Log($"[DNWM] close-up car at {car}, bin {bin}, pole {pole}");
                // the house nearest the bin, seen from its front walk
                var hs = houses.OrderBy(h => (h.c - new Vector2(bin.x, bin.z)).sqrMagnitude).First();
                var front = hs.c + hs.n * (hs.D / 2);
                var houseT = new Vector3(front.x, hs.y + 2.2f, front.y);
                float houseYaw = Yaw(-hs.n);
                Shots.Capture("city", new[]
                {
                    ("c11_car_close", car + Vector3.up * 0.6f, 35f, 28f, 9f, 35f),
                    ("c16_house_front", houseT, houseYaw + 25f, 28f, 24f, 40f),
                    ("c17_house_iso", houseT, houseYaw + 35f, 40f, 30f, 35f),
                    ("c13_yard", bin, 210f, 40f, 32f, 40f),
                    ("c14_bins", bin, 210f, 35f, 10f, 35f),
                    ("c15_pole", pole + Vector3.up * 5f, 135f, 12f, 30f, 45f),
                    ("c12_car_iso", car, 45f, 45f, 30f, 30f),
                    ("c01_s38th_strip", At(600, 30), 45f, 45f, 110f, 30f),
                    ("c02_s38th_close", At(590, 20), 135f, 38f, 35f, 35f),
                    ("c03_crossing", At(470, 40), 45f, 40f, 45f, 35f),
                    ("c04_district", At(650, 100), 30f, 50f, 1200f, 35f),
                    ("c09_downtown", At(1100, 3300), 60f, 42f, 350f, 35f),
                    ("c18_downtown_close", At(1100, 3300), 60f, 30f, 140f, 40f),
                    ("c19_signal", SignalShot(), 40f, 18f, 34f, 45f),
                    ("c20_shops", SignalShot() + Vector3.down * 1f, 220f, 8f, 22f, 55f),
                    ("c10_city_wide", At(800, 1800), 30f, 50f, 2400f, 35f),
                    ("c08_i5_bridges", At(900, 600), 300f, 35f, 300f, 35f),
                    ("c05_houses", At(350, 300), 45f, 45f, 90f, 30f),
                    ("c06_street_level", At(560, 10), 20f, 25f, 40f, 40f),
                    ("c07_houses_close", At(820, -250), 200f, 38f, 45f, 35f),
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
