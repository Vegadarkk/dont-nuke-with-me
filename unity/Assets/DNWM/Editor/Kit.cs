// Building kit: walls with real openings (recessed windows, shop fronts, doors, roll-up doors),
// cornices, parapets, flat and gable roofs, awnings and signs. Every building is built in a local
// frame: origin = centre of the front facade at ground level, front faces local -z, depth goes +z.
using System;
using System.Collections.Generic;
using TMPro;
using UnityEditor;
using UnityEngine;
using Random = System.Random;

namespace DNWM.EditorTools
{
    public enum OpeningKind { Window, Shop, Door, GlassDoor, Garage, Vent }

    public struct Opening
    {
        public Rect R; // x = along the wall (metres from its left end seen from outside), y = height
        public OpeningKind Kind;
        public Material Glass;
        public bool Bars;

        public Opening(float u0, float y0, float w, float h, OpeningKind k, Material glass = null)
        {
            R = new Rect(u0, y0, w, h);
            Kind = k;
            Glass = glass;
            Bars = false;
        }
    }

    public enum Style { Commercial, Civic, BigBox, Industrial, House }

    public class BuildingSpec
    {
        public string Name;
        public Vector3 Pos; // world position of the front facade centre at ground level
        public float Yaw; // degrees; 0 = front faces south (-z)
        public float W = 10, D = 10;
        public int Floors = 1;
        public float GroundH = 4.4f, FloorH = 3.3f;
        public Style Style = Style.Commercial;
        public Material WallMat, SideMat, TrimMat, RoofMat;
        public bool ShopFront = true;
        public float DoorX; // door centre, local x
        public float DoorW = 1.8f;
        public string Sign;
        public Color SignBoard = new Color(0.1f, 0.1f, 0.12f);
        public Color SignText = Color.white;
        public bool SignLit = true;
        public bool Awning;
        public Color AwningColor = new Color(0.55f, 0.1f, 0.1f);
        public bool Cornice = true;
        public float Parapet = 0.9f;
        public bool WindowsOnSides = true;
        public bool BarsOnWindows;
        public float[] GarageDoors; // local x centres of roll-up doors on the front
        public float GarageW = 3.6f, GarageH = 3.6f;
        public int Seed = 1;
        public bool RoofProps = true;
        public bool Interior = true; // shallow lit shop interior behind the glass
        public Color InteriorTint = new Color(0.9f, 0.86f, 0.78f);
        public float TotalH => GroundH + (Floors - 1) * FloorH;
    }

    public static class Kit
    {
        static readonly Vector3 Up = Vector3.up;
        // house style: painted window frames and flat casing boards around openings (null = commercial look)
        static Material frameOverride, casing;

        // ------------------------------------------------------------------ walls
        /// <summary>
        /// Wall whose outer face starts at o (left end seen from outside, y = 0 of the band), facing nOut.
        /// Openings are cut through; reveals, glass, frames and sills are added.
        /// </summary>
        public static void Wall(MB mb, Vector3 o, Vector3 nOut, float len, float y0, float y1, List<Opening> ops,
            Material outer, float thick = 0.3f, Material inner = null, Random rnd = null)
        {
            var u = Vector3.Cross(nOut, Up).normalized;
            Vector3 P(float a, float y, float depth = 0) => o + u * a + Up * y - nOut * depth;

            var ys = new List<float> { y0, y1 };
            foreach (var op in ops)
            {
                ys.Add(Mathf.Clamp(op.R.yMin, y0, y1));
                ys.Add(Mathf.Clamp(op.R.yMax, y0, y1));
            }
            ys.Sort();
            for (int i = 0; i < ys.Count - 1; i++)
            {
                float ya = ys[i], yb = ys[i + 1];
                if (yb - ya < 0.001f) continue;
                float mid = (ya + yb) * 0.5f;
                var cuts = new List<Vector2>();
                foreach (var op in ops)
                    if (mid > op.R.yMin && mid < op.R.yMax)
                        cuts.Add(new Vector2(Mathf.Max(0, op.R.xMin), Mathf.Min(len, op.R.xMax)));
                cuts.Sort((p, q) => p.x.CompareTo(q.x));
                float a = 0;
                foreach (var c in cuts)
                {
                    if (c.x > a + 0.001f) Seg(a, c.x);
                    a = Mathf.Max(a, c.y);
                }
                if (len > a + 0.001f) Seg(a, len);

                void Seg(float s0, float s1)
                {
                    mb.Quad(outer, P(s0, ya), P(s0, yb), P(s1, yb), P(s1, ya));
                    if (inner != null)
                        mb.Quad(inner, P(s1, ya, thick), P(s1, yb, thick), P(s0, yb, thick), P(s0, ya, thick));
                }
            }

            foreach (var op in ops) OpeningDetail(mb, o, nOut, u, op, outer, thick, rnd);
        }

        static void OpeningDetail(MB mb, Vector3 o, Vector3 nOut, Vector3 u, Opening op, Material reveal, float thick,
            Random rnd)
        {
            var r = op.R;
            Vector3 P(float a, float y, float depth = 0) => o + u * a + Up * y - nOut * depth;
            float recess = op.Kind == OpeningKind.Window ? Mathf.Min(0.16f, thick - 0.02f) :
                op.Kind == OpeningKind.Garage ? 0.12f : 0.1f;

            // reveals (jambs, head, sill) from the outer face to the glass plane
            mb.QuadFacing(reveal, P(r.xMin, r.yMin), P(r.xMin, r.yMax), P(r.xMin, r.yMax, recess),
                P(r.xMin, r.yMin, recess), u);
            mb.QuadFacing(reveal, P(r.xMax, r.yMin), P(r.xMax, r.yMax), P(r.xMax, r.yMax, recess),
                P(r.xMax, r.yMin, recess), -u);
            mb.QuadFacing(reveal, P(r.xMin, r.yMax), P(r.xMax, r.yMax), P(r.xMax, r.yMax, recess),
                P(r.xMin, r.yMax, recess), -Up);
            if (op.Kind == OpeningKind.Window || op.Kind == OpeningKind.Shop)
                mb.QuadFacing(Mats.Trim, P(r.xMin, r.yMin), P(r.xMax, r.yMin), P(r.xMax, r.yMin, recess),
                    P(r.xMin, r.yMin, recess), Up);

            var frame = frameOverride ?? Mats.Frame;
            if (casing != null && op.Kind != OpeningKind.Vent)
            {
                // flat casing boards proud of the siding, a deeper head board on top
                const float cw = 0.11f, cd = 0.035f;
                BoxOn(mb, casing, o, nOut, u, new Rect(r.xMin - cw, r.yMin, cw, r.height), -cd, cd);
                BoxOn(mb, casing, o, nOut, u, new Rect(r.xMax, r.yMin, cw, r.height), -cd, cd);
                BoxOn(mb, casing, o, nOut, u, new Rect(r.xMin - cw - 0.03f, r.yMax, r.width + 2 * cw + 0.06f, 0.16f), -cd - 0.01f, cd + 0.01f);
                BoxOn(mb, casing, o, nOut, u, new Rect(r.xMin - cw - 0.04f, r.yMax + 0.16f, r.width + 2 * cw + 0.08f, 0.03f), -cd - 0.04f, cd + 0.04f);
            }
            switch (op.Kind)
            {
                case OpeningKind.Window:
                {
                    var glass = op.Glass ?? Mats.WindowDark;
                    mb.QuadFacing(glass, P(r.xMin, r.yMin, recess), P(r.xMin, r.yMax, recess),
                        P(r.xMax, r.yMax, recess), P(r.xMax, r.yMin, recess), nOut);
                    FrameRect(mb, frame, o, nOut, u, r, recess - 0.02f, 0.06f, 0.05f);
                    // mullion + transom (double-hung look)
                    float mx = r.center.x, ty = r.yMin + r.height * 0.55f;
                    BoxOn(mb, frame, o, nOut, u, new Rect(mx - 0.025f, r.yMin, 0.05f, r.height), recess - 0.03f, 0.04f);
                    BoxOn(mb, frame, o, nOut, u, new Rect(r.xMin, ty - 0.025f, r.width, 0.05f), recess - 0.03f, 0.04f);
                    // protruding sill
                    BoxOn(mb, Mats.Trim, o, nOut, u, new Rect(r.xMin - 0.08f, r.yMin - 0.07f, r.width + 0.16f, 0.07f),
                        -0.07f, 0.07f + recess);
                    if (op.Bars)
                        for (float bx = r.xMin + 0.15f; bx < r.xMax - 0.05f; bx += 0.15f)
                            BoxOn(mb, Mats.TrimDark, o, nOut, u, new Rect(bx - 0.012f, r.yMin, 0.024f, r.height), -0.04f, 0.024f);
                    break;
                }
                case OpeningKind.Shop:
                {
                    mb.QuadFacing(op.Glass ?? Mats.ShopGlass, P(r.xMin, r.yMin, recess), P(r.xMin, r.yMax, recess),
                        P(r.xMax, r.yMax, recess), P(r.xMax, r.yMin, recess), nOut);
                    FrameRect(mb, Mats.TrimDark, o, nOut, u, r, recess - 0.02f, 0.08f, 0.06f);
                    int n = Mathf.Max(1, Mathf.RoundToInt(r.width / 1.6f));
                    for (int i = 1; i < n; i++)
                    {
                        float x = r.xMin + r.width * i / n;
                        BoxOn(mb, Mats.TrimDark, o, nOut, u, new Rect(x - 0.035f, r.yMin, 0.07f, r.height), recess - 0.04f, 0.06f);
                    }
                    if (op.Bars)
                        for (float bx = r.xMin + 0.2f; bx < r.xMax - 0.05f; bx += 0.2f)
                            BoxOn(mb, Mats.TrimDark, o, nOut, u, new Rect(bx - 0.015f, r.yMin, 0.03f, r.height), -0.05f, 0.03f);
                    break;
                }
                case OpeningKind.GlassDoor:
                case OpeningKind.Door:
                {
                    bool glassy = op.Kind == OpeningKind.GlassDoor;
                    var leaf = glassy ? (op.Glass ?? Mats.ShopGlass) : (op.Glass ?? Mats.Paint("Door", new Color(0.2f, 0.22f, 0.25f)));
                    mb.QuadFacing(leaf, P(r.xMin, r.yMin, recess), P(r.xMin, r.yMax, recess),
                        P(r.xMax, r.yMax, recess), P(r.xMax, r.yMin, recess), nOut);
                    FrameRect(mb, Mats.TrimDark, o, nOut, u, r, recess - 0.02f, 0.07f, 0.06f);
                    if (r.width > 1.3f)
                        BoxOn(mb, Mats.TrimDark, o, nOut, u, new Rect(r.center.x - 0.04f, r.yMin, 0.08f, r.height), recess - 0.04f, 0.06f);
                    if (glassy)
                        BoxOn(mb, Mats.TrimDark, o, nOut, u, new Rect(r.xMin, r.yMin + 2.15f, r.width, 0.07f), recess - 0.04f, 0.06f);
                    // handles and kick plate
                    var steel = Mats.Plain("Steel_Brushed", new Color(0.7f, 0.7f, 0.72f), 0.7f, 0.9f);
                    float hx = r.width > 1.3f ? r.center.x : r.xMax - 0.12f;
                    BoxOn(mb, steel, o, nOut, u, new Rect(hx - 0.16f, 0.95f, 0.04f, 0.4f), recess - 0.08f, 0.05f);
                    if (r.width > 1.3f) BoxOn(mb, steel, o, nOut, u, new Rect(hx + 0.12f, 0.95f, 0.04f, 0.4f), recess - 0.08f, 0.05f);
                    break;
                }
                case OpeningKind.Garage:
                {
                    var door = op.Glass ?? Mats.Corrugated;
                    mb.QuadFacing(door, P(r.xMin, r.yMin, recess), P(r.xMin, r.yMax, recess),
                        P(r.xMax, r.yMax, recess), P(r.xMax, r.yMin, recess), nOut);
                    for (float y = r.yMin + 0.3f; y < r.yMax; y += 0.3f)
                        BoxOn(mb, Mats.Plain("Garage_Rib", new Color(0.55f, 0.56f, 0.58f), 0.5f, 0.6f), o, nOut, u,
                            new Rect(r.xMin, y, r.width, 0.03f), recess - 0.02f, 0.02f);
                    FrameRect(mb, Mats.TrimDark, o, nOut, u, r, recess - 0.02f, 0.1f, 0.1f);
                    break;
                }
                case OpeningKind.Vent:
                {
                    mb.QuadFacing(Mats.TrimDark, P(r.xMin, r.yMin, recess), P(r.xMin, r.yMax, recess),
                        P(r.xMax, r.yMax, recess), P(r.xMax, r.yMin, recess), nOut);
                    for (float y = r.yMin + 0.06f; y < r.yMax; y += 0.08f)
                        BoxOn(mb, Mats.Plain("Louvre", new Color(0.45f, 0.46f, 0.47f), 0.4f, 0.5f), o, nOut, u,
                            new Rect(r.xMin, y, r.width, 0.025f), recess - 0.01f, 0.05f);
                    break;
                }
            }
        }

        /// <summary>Box glued on a wall plane: rect in (u, y), from depth d0 (into the wall; negative = proud) with thickness t.</summary>
        public static void BoxOn(MB mb, Material m, Vector3 o, Vector3 nOut, Vector3 u, Rect r, float d0, float t)
        {
            var c = o + u * r.center.x + Up * r.center.y - nOut * (d0 + t * 0.5f);
            var yaw = Quaternion.LookRotation(-nOut, Up).eulerAngles.y;
            mb.Box(m, c, new Vector3(r.width, r.height, t), yaw, MB.F.All);
        }

        static void FrameRect(MB mb, Material m, Vector3 o, Vector3 nOut, Vector3 u, Rect r, float depth, float w, float t)
        {
            BoxOn(mb, m, o, nOut, u, new Rect(r.xMin, r.yMin, w, r.height), depth - t, t);
            BoxOn(mb, m, o, nOut, u, new Rect(r.xMax - w, r.yMin, w, r.height), depth - t, t);
            BoxOn(mb, m, o, nOut, u, new Rect(r.xMin, r.yMax - w, r.width, w), depth - t, t);
            BoxOn(mb, m, o, nOut, u, new Rect(r.xMin, r.yMin, r.width, w), depth - t, t);
        }

        // ------------------------------------------------------------------ helpers
        public static Material RandomUpperGlass(Random rnd)
        {
            double p = rnd.NextDouble();
            if (p < 0.45) return Mats.WindowDark;
            if (p < 0.75) return Mats.WindowBlue;
            if (p < 0.93) return Mats.Blinds;
            return Mats.WindowWarm;
        }

        static List<Opening> WindowRow(float len, float sillY, float h, float w, float spacing, Random rnd, bool bars,
            float margin = 0.9f, Func<float, bool> skip = null)
        {
            var list = new List<Opening>();
            int n = Mathf.Max(1, Mathf.FloorToInt((len - 2 * margin + 0.6f) / spacing));
            float step = (len - 2 * margin) / n;
            for (int i = 0; i < n; i++)
            {
                float cx = margin + step * (i + 0.5f);
                if (skip != null && skip(cx)) continue;
                var op = new Opening(cx - w / 2, sillY, w, h, OpeningKind.Window, RandomUpperGlass(rnd)) { Bars = bars };
                list.Add(op);
            }
            return list;
        }

        // ------------------------------------------------------------------ building
        public static GameObject Build(BuildingSpec s, Transform parent)
        {
            var root = new GameObject(s.Name);
            root.transform.SetParent(parent, false);
            root.transform.position = s.Pos;
            root.transform.rotation = Quaternion.Euler(0, s.Yaw, 0);
            var rnd = new Random(s.Seed);
            if (s.Style == Style.House)
            {
                BuildHouse(s, root.transform, rnd);
                return root;
            }

            var wall = s.WallMat ?? Mats.PBR("acg_bricks059", 1.3f, Color.white, 0.6f);
            var side = s.SideMat ?? wall;
            var trim = s.TrimMat ?? Mats.Trim;
            float H = s.TotalH, W = s.W, D = s.D, hw = W / 2;
            const float T = 0.3f;

            var shell = new MB();
            var details = new MB();

            // ---- front
            var front = new List<Opening>();
            float glassTop = s.GroundH - 1.15f;
            if (s.GarageDoors != null)
                foreach (var gx in s.GarageDoors)
                    front.Add(new Opening(gx + hw - s.GarageW / 2, 0, s.GarageW, s.GarageH, OpeningKind.Garage));
            if (s.ShopFront)
            {
                float doorU = s.DoorX + hw;
                var door = new Opening(doorU - s.DoorW / 2, 0, s.DoorW, 2.5f, OpeningKind.GlassDoor) { Bars = false };
                front.Add(door);
                // display windows on both sides of the door, between 0.4 m piers
                AddShopBays(front, 0.45f, doorU - s.DoorW / 2 - 0.35f, glassTop, s.BarsOnWindows);
                AddShopBays(front, doorU + s.DoorW / 2 + 0.35f, W - 0.45f, glassTop, s.BarsOnWindows);
                // transom over the door
                front.Add(new Opening(doorU - s.DoorW / 2, 2.62f, s.DoorW, glassTop - 2.62f, OpeningKind.Shop));
            }
            else
            {
                float doorU = s.DoorX + hw;
                front.Add(new Opening(doorU - s.DoorW / 2, 0, s.DoorW, 2.6f,
                    s.Style == Style.Industrial ? OpeningKind.Door : OpeningKind.GlassDoor));
                front.AddRange(WindowRow(W, 1.0f, Mathf.Min(1.9f, s.GroundH - 1.8f), 1.4f, 3.0f, rnd, s.BarsOnWindows,
                    0.9f, x => Mathf.Abs(x - doorU) < s.DoorW / 2 + 1.0f ||
                              (s.GarageDoors != null && Array.Exists(s.GarageDoors, g => Mathf.Abs(x - (g + hw)) < s.GarageW / 2 + 0.9f))));
            }
            for (int f = 1; f < s.Floors; f++)
            {
                float fy = s.GroundH + (f - 1) * s.FloorH;
                front.AddRange(WindowRow(W, fy + 0.85f, 1.65f, s.Style == Style.Civic ? 2.2f : 1.3f,
                    s.Style == Style.Civic ? 3.0f : 2.8f, rnd, false));
            }
            Wall(shell, new Vector3(-hw, 0, 0), Vector3.back, W, 0, H, front, wall, T, null, rnd);

            // ---- sides and back
            var sideOps = new List<Opening>();
            var backOps = new List<Opening>();
            if (s.WindowsOnSides)
                for (int f = 1; f < s.Floors; f++)
                {
                    float fy = s.GroundH + (f - 1) * s.FloorH;
                    sideOps.AddRange(WindowRow(D, fy + 0.85f, 1.6f, 1.2f, 3.4f, rnd, false, 1.2f));
                }
            for (int f = 1; f < s.Floors; f++)
            {
                float fy = s.GroundH + (f - 1) * s.FloorH;
                backOps.AddRange(WindowRow(W, fy + 0.85f, 1.5f, 1.1f, 3.2f, rnd, false, 1.2f));
            }
            backOps.Add(new Opening(W * 0.25f - 0.5f, 0, 1.0f, 2.2f, OpeningKind.Door,
                Mats.Paint("BackDoor", new Color(0.32f, 0.3f, 0.28f))));
            if (s.Floors == 1 && W > 8)
                backOps.Add(new Opening(W * 0.6f, 2.6f, 0.9f, 0.6f, OpeningKind.Vent));
            var leftOps = new List<Opening>(sideOps);
            var rightOps = new List<Opening>();
            if (s.WindowsOnSides)
                for (int f = 1; f < s.Floors; f++)
                {
                    float fy = s.GroundH + (f - 1) * s.FloorH;
                    rightOps.AddRange(WindowRow(D, fy + 0.85f, 1.6f, 1.2f, 3.4f, rnd, false, 1.2f));
                }
            Wall(shell, new Vector3(hw, 0, 0), Vector3.right, D, 0, H, rightOps, side, T, null, rnd);
            Wall(shell, new Vector3(hw, 0, D), Vector3.forward, W, 0, H, backOps, side, T, null, rnd);
            Wall(shell, new Vector3(-hw, 0, D), Vector3.left, D, 0, H, leftOps, side, T, null, rnd);

            // ---- roof slab, parapet with coping, cornice and floor bands
            var roofMat = s.RoofMat ?? Mats.RoofGravel;
            float pH = s.Parapet;
            shell.BoxMinMax(roofMat, new Vector3(-hw + T, H - 0.25f, T), new Vector3(hw - T, H, D - T), MB.F.Top);
            if (pH > 0.05f)
            {
                // parapet: outer faces continue the walls, inner faces in a plainer render
                var inner = Mats.PBR("concrete_wall_008", 3f, new Color(0.7f, 0.7f, 0.7f), 0.4f);
                shell.Box(wall, new Vector3(0, H + pH / 2, 0.125f), new Vector3(W, pH, 0.25f), 0, MB.F.Front | MB.F.Left | MB.F.Right);
                shell.Box(side, new Vector3(0, H + pH / 2, D - 0.125f), new Vector3(W, pH, 0.25f), 0, MB.F.Back | MB.F.Left | MB.F.Right);
                shell.Box(side, new Vector3(-hw + 0.125f, H + pH / 2, D / 2), new Vector3(0.25f, pH, D), 0, MB.F.Left);
                shell.Box(side, new Vector3(hw - 0.125f, H + pH / 2, D / 2), new Vector3(0.25f, pH, D), 0, MB.F.Right);
                shell.Box(inner, new Vector3(0, H + pH / 2, 0.25f + 0.001f), new Vector3(W - 0.5f, pH, 0.002f), 0, MB.F.Back);
                shell.Box(inner, new Vector3(0, H + pH / 2, D - 0.25f - 0.001f), new Vector3(W - 0.5f, pH, 0.002f), 0, MB.F.Front);
                shell.Box(inner, new Vector3(-hw + 0.25f + 0.001f, H + pH / 2, D / 2), new Vector3(0.002f, pH, D - 0.5f), 0, MB.F.Right);
                shell.Box(inner, new Vector3(hw - 0.25f - 0.001f, H + pH / 2, D / 2), new Vector3(0.002f, pH, D - 0.5f), 0, MB.F.Left);
                // coping
                float cy = H + pH + 0.04f;
                details.Box(trim, new Vector3(0, cy, 0.12f), new Vector3(W + 0.08f, 0.08f, 0.34f));
                details.Box(trim, new Vector3(0, cy, D - 0.12f), new Vector3(W + 0.08f, 0.08f, 0.34f));
                details.Box(trim, new Vector3(-hw + 0.12f, cy, D / 2), new Vector3(0.34f, 0.08f, D));
                details.Box(trim, new Vector3(hw - 0.12f, cy, D / 2), new Vector3(0.34f, 0.08f, D));
            }
            if (s.Cornice)
            {
                float cy = H - 0.05f;
                details.Box(trim, new Vector3(0, cy, -0.15f), new Vector3(W + 0.3f, 0.35f, 0.32f), 0, MB.F.All);
                details.Box(trim, new Vector3(0, cy - 0.28f, -0.08f), new Vector3(W + 0.1f, 0.2f, 0.18f), 0, MB.F.All);
            }
            for (int f = 1; f < s.Floors; f++)
            {
                float fy = s.GroundH + (f - 1) * s.FloorH;
                details.Box(trim, new Vector3(0, fy, -0.06f), new Vector3(W + 0.04f, 0.18f, 0.14f), 0, MB.F.All);
            }
            // base plinth
            // reaches 2.5 m below the floor: buildings stand on the uphill side of sloped lots
            details.Box(Mats.PBR("concrete_wall_008", 2f, new Color(0.62f, 0.62f, 0.6f), 0.4f),
                new Vector3(0, -1.05f, D / 2), new Vector3(W + 0.08f, 2.9f, D + 0.08f), 0,
                MB.F.Front | MB.F.Back | MB.F.Left | MB.F.Right | MB.F.Top);

            // ---- storefront dressing: sign band, awning, interior
            if (s.ShopFront || !string.IsNullOrEmpty(s.Sign))
            {
                float sy0 = glassTop + 0.18f, sy1 = s.GroundH - 0.2f;
                if (!s.ShopFront)
                {
                    sy0 = s.GroundH + 0.1f;
                    sy1 = sy0 + 0.9f;
                }
                float signW = Mathf.Min(W - 1.2f, 1.2f + (s.Sign?.Length ?? 6) * 0.55f);
                var board = Mats.Paint("Sign_" + ColorUtility.ToHtmlStringRGB(s.SignBoard), s.SignBoard);
                details.Box(board, new Vector3(s.ShopFront ? 0 : s.DoorX, (sy0 + sy1) / 2, -0.09f),
                    new Vector3(signW, sy1 - sy0, 0.12f), 0, MB.F.All);
                if (!string.IsNullOrEmpty(s.Sign))
                    SignText(root.transform, s.Sign, new Vector3(s.ShopFront ? 0 : s.DoorX, (sy0 + sy1) / 2, -0.16f), 0,
                        signW - 0.3f, (sy1 - sy0) * 0.72f, s.SignText, s.SignLit);
            }
            if (s.Awning && s.ShopFront)
                Awning(details, -hw + 0.3f, hw - 0.3f, glassTop + 0.12f, 1.5f, s.AwningColor);
            if (s.ShopFront && s.Interior)
                ShopInterior(details, W, glassTop, s.InteriorTint, rnd);

            shell.Build("Shell", root.transform, true);
            details.Build("Details", root.transform);
            if (s.RoofProps) RoofProps(root.transform, s, rnd);
            return root;
        }

        static void AddShopBays(List<Opening> list, float u0, float u1, float top, bool bars)
        {
            float len = u1 - u0;
            if (len < 0.8f) return;
            int n = Mathf.Max(1, Mathf.RoundToInt(len / 4.2f));
            float pier = 0.4f, w = (len - pier * (n - 1)) / n;
            for (int i = 0; i < n; i++)
                list.Add(new Opening(u0 + i * (w + pier), 0.55f, w, top - 0.55f, OpeningKind.Shop) { Bars = bars });
        }

        public static void Awning(MB mb, float x0, float x1, float y, float depth, Color c)
        {
            var cloth = Mats.Plain("Awning_" + ColorUtility.ToHtmlStringRGB(c), c, 0.15f);
            var stripe = Mats.Plain("Awning_Stripe", new Color(0.92f, 0.9f, 0.85f), 0.15f);
            float drop = 0.55f;
            int n = Mathf.Max(2, Mathf.RoundToInt((x1 - x0) / 0.5f));
            for (int i = 0; i < n; i++)
            {
                float a = Mathf.Lerp(x0, x1, (float)i / n), b = Mathf.Lerp(x0, x1, (float)(i + 1) / n);
                var m = i % 2 == 0 ? cloth : stripe;
                var p0 = new Vector3(a, y + 0.6f, -0.02f);
                var p1 = new Vector3(a, y + 0.6f - drop, -depth);
                var p2 = new Vector3(b, y + 0.6f - drop, -depth);
                var p3 = new Vector3(b, y + 0.6f, -0.02f);
                mb.QuadFacing(m, p0, p1, p2, p3, new Vector3(0, 1, -0.4f));
                mb.QuadFacing(m, p0, p1, p2, p3, new Vector3(0, -1, 0.4f));
                // valance
                mb.QuadFacing(m, p1, p1 + Vector3.down * 0.25f, p2 + Vector3.down * 0.25f, p2, Vector3.back);
                mb.QuadFacing(m, p1, p1 + Vector3.down * 0.25f, p2 + Vector3.down * 0.25f, p2, Vector3.forward);
            }
            mb.Box(Mats.TrimDark, new Vector3((x0 + x1) / 2, y + 0.6f - drop, -depth + 0.02f), new Vector3(x1 - x0, 0.04f, 0.04f), 0, MB.F.All);
        }

        static void ShopInterior(MB mb, float W, float top, Color tint, Random rnd)
        {
            float d = 3.2f, hw = W / 2 - 0.3f;
            var floor = Mats.PBR("floor_tiles_06", 2f, new Color(0.9f, 0.9f, 0.88f), 0.8f);
            var back = Mats.Emissive("Shop_BackWall_" + ColorUtility.ToHtmlStringRGB(tint), tint * 0.7f, tint, 0.35f);
            mb.BoxMinMax(floor, new Vector3(-hw, 0.01f, 0.3f), new Vector3(hw, 0.02f, d), MB.F.Top);
            mb.Quad(back, new Vector3(-hw, 0, d), new Vector3(-hw, top + 0.6f, d), new Vector3(hw, top + 0.6f, d), new Vector3(hw, 0, d));
            var sideWall = Mats.Plain("Shop_SideWall", tint * 0.85f, 0.2f);
            mb.QuadFacing(sideWall, new Vector3(-hw, 0, 0.3f), new Vector3(-hw, top + 0.6f, 0.3f),
                new Vector3(-hw, top + 0.6f, d), new Vector3(-hw, 0, d), Vector3.right);
            mb.QuadFacing(sideWall, new Vector3(hw, 0, 0.3f), new Vector3(hw, top + 0.6f, 0.3f),
                new Vector3(hw, top + 0.6f, d), new Vector3(hw, 0, d), Vector3.left);
            mb.QuadFacing(Mats.Plain("Shop_Ceiling", new Color(0.85f, 0.85f, 0.83f), 0.2f),
                new Vector3(-hw, top + 0.6f, 0.3f), new Vector3(-hw, top + 0.6f, d), new Vector3(hw, top + 0.6f, d),
                new Vector3(hw, top + 0.6f, 0.3f), Vector3.down);
            var lightPanel = Mats.Emissive("Ceiling_Panel", Color.white, new Color(1f, 0.96f, 0.9f), 2.2f);
            for (float x = -hw + 1.2f; x < hw - 0.6f; x += 2.4f)
                mb.Box(lightPanel, new Vector3(x, top + 0.57f, 1.6f), new Vector3(1.2f, 0.04f, 0.3f), 0, MB.F.Bottom);
            // shelving units with coloured product rows
            var shelf = Mats.Plain("Shelf_Metal", new Color(0.82f, 0.82f, 0.8f), 0.5f, 0.6f);
            Color[] prod = { new Color(0.8f, 0.2f, 0.15f), new Color(0.95f, 0.75f, 0.2f), new Color(0.2f, 0.45f, 0.75f),
                new Color(0.25f, 0.6f, 0.3f), new Color(0.9f, 0.9f, 0.85f), new Color(0.6f, 0.35f, 0.2f) };
            for (float x = -hw + 0.8f; x < hw - 0.5f; x += 2.0f)
            {
                mb.Box(shelf, new Vector3(x, 0.9f, d - 0.3f), new Vector3(1.4f, 1.8f, 0.5f), 0, MB.F.Front | MB.F.Top | MB.F.Left | MB.F.Right);
                for (int k = 0; k < 4; k++)
                {
                    var pc = prod[rnd.Next(prod.Length)];
                    mb.Box(Mats.Plain("Product_" + ColorUtility.ToHtmlStringRGB(pc), pc, 0.35f),
                        new Vector3(x, 0.3f + k * 0.42f, d - 0.56f), new Vector3(1.3f, 0.28f, 0.04f), 0, MB.F.Front | MB.F.Top);
                }
            }
            // counter near the window
            if (W > 7)
                mb.Box(Mats.Plain("Counter_Wood", new Color(0.45f, 0.32f, 0.22f), 0.4f), new Vector3(hw - 1.4f, 0.5f, 1.4f),
                    new Vector3(1.8f, 1f, 0.6f), 0, MB.F.NoBottom);
        }

        // ------------------------------------------------------------------ roof dressing
        static GameObject roofAc, roofVent;

        static void RoofProps(Transform root, BuildingSpec s, Random rnd)
        {
            var mb = new MB();
            float H = s.TotalH;
            var metal = Mats.Plain("Roof_Metal", new Color(0.62f, 0.63f, 0.64f), 0.45f, 0.6f);
            int count = Mathf.Clamp(Mathf.RoundToInt(s.W * s.D / 60f), 1, 6);
            for (int i = 0; i < count; i++)
            {
                float x = (float)(rnd.NextDouble() - 0.5) * (s.W - 3f);
                float z = 1.5f + (float)rnd.NextDouble() * (s.D - 3f);
                if (rnd.NextDouble() < 0.5)
                {
                    // packaged HVAC unit on a curb
                    mb.Box(metal, new Vector3(x, H + 0.1f, z), new Vector3(1.9f, 0.2f, 1.3f));
                    mb.Box(metal, new Vector3(x, H + 0.75f, z), new Vector3(1.8f, 1.1f, 1.2f));
                    mb.Cylinder(Mats.TrimDark, new Vector3(x + 0.4f, H + 1.3f, z), 0.4f, 0.04f, 16);
                }
                else
                {
                    mb.Cylinder(metal, new Vector3(x, H, z), 0.18f, 0.7f, 10);
                    mb.Cylinder(metal, new Vector3(x, H + 0.7f, z), 0.3f, 0.12f, 10, true, 0.05f);
                }
            }
            // roof hatch
            mb.Box(metal, new Vector3(s.W / 2 - 1.5f, H + 0.25f, s.D - 1.5f), new Vector3(0.9f, 0.5f, 0.9f));
            mb.Build("RoofProps", root);
        }

        // ------------------------------------------------------------------ signs
        public static TextMeshPro SignText(Transform parent, string text, Vector3 localPos, float yaw, float w, float h,
            Color c, bool lit)
        {
            var go = new GameObject("Sign_" + text);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPos;
            go.transform.localRotation = Quaternion.Euler(0, yaw, 0);
            var tmp = go.AddComponent<TextMeshPro>();
            if (tmp.font == null)
                tmp.font = AssetDatabase.LoadAssetAtPath<TMP_FontAsset>("Assets/TextMesh Pro/Resources/Fonts & Materials/LiberationSans SDF.asset");
            tmp.text = text;
            tmp.enableAutoSizing = true;
            tmp.fontSizeMin = 0.5f;
            tmp.fontSizeMax = 40f;
            tmp.fontStyle = FontStyles.Bold;
            tmp.alignment = TextAlignmentOptions.Center;
            tmp.rectTransform.sizeDelta = new Vector2(w, h);
            tmp.color = c;
            tmp.textWrappingMode = TextWrappingModes.NoWrap;
            if (lit)
            {
                var mat = new Material(tmp.fontSharedMaterial);
                mat.SetColor(ShaderUtilities.ID_FaceColor, c * 1.8f);
                mat.name = "SignLit";
                tmp.fontSharedMaterial = SaveSignMat(mat, c);
            }
            return tmp;
        }

        static readonly Dictionary<string, Material> signMats = new Dictionary<string, Material>();

        static Material SaveSignMat(Material m, Color c)
        {
            var key = ColorUtility.ToHtmlStringRGB(c);
            if (signMats.TryGetValue(key, out var e)) return e;
            System.IO.Directory.CreateDirectory("Assets/DNWM/Materials");
            var path = "Assets/DNWM/Materials/TMP_SignLit_" + key + ".mat";
            AssetDatabase.DeleteAsset(path);
            AssetDatabase.CreateAsset(m, path);
            return signMats[key] = m;
        }

        public static void ClearSignCache() => signMats.Clear();

        // ------------------------------------------------------------------ houses
        static void BuildHouse(BuildingSpec s, Transform root, Random rnd)
        {
            var shell = new MB();
            var det = new MB();
            var siding = s.WallMat ?? Mats.PBR("weathered_plank_siding", 2.5f, Color.white, 0.4f);
            var trim = Mats.FrameWhite;
            frameOverride = trim; casing = trim;
            try { BuildHouseBody(s, root, rnd, shell, det, siding, trim); }
            finally { frameOverride = null; casing = null; }
        }

        static void BuildHouseBody(BuildingSpec s, Transform root, Random rnd, MB shell, MB det, Material siding, Material trim)
        {
            float W = s.W, D = s.D, hw = W / 2, wallH = s.GroundH + (s.Floors - 1) * s.FloorH;
            float baseH = 0.6f; // raised floor on a foundation
            // foundation
            shell.BoxMinMax(Mats.PBR("concrete_wall_008", 2f, new Color(0.6f, 0.6f, 0.58f), 0.3f),
                new Vector3(-hw, -2.5f, 0), new Vector3(hw, baseH, D), MB.F.NoBottom);
            float doorU = s.DoorX + hw;
            var front = new List<Opening> { new Opening(doorU - 0.5f, 0, 1.0f, 2.1f, OpeningKind.Door,
                Mats.Paint("HouseDoor_" + s.Seed % 4, HouseDoorColors[s.Seed % 4])) };
            front.AddRange(WindowRow(W, 0.9f, 1.5f, 1.2f, 2.6f, rnd, false, 0.9f, x => Mathf.Abs(x - doorU) < 1.5f));
            for (int f = 1; f < s.Floors; f++)
                front.AddRange(WindowRow(W, s.GroundH + (f - 1) * s.FloorH + 0.8f, 1.4f, 1.1f, 2.6f, rnd, false));
            var o = new Vector3(0, baseH, 0);
            Wall(shell, o + new Vector3(-hw, 0, 0), Vector3.back, W, 0, wallH, front, siding, 0.2f, null, rnd);
            var sideOps = WindowRow(D, 0.9f, 1.3f, 1.0f, 3.0f, rnd, false, 1.2f);
            Wall(shell, o + new Vector3(hw, 0, 0), Vector3.right, D, 0, wallH, sideOps, siding, 0.2f, null, rnd);
            var backOps = WindowRow(W, 0.9f, 1.3f, 1.0f, 2.8f, rnd, false, 1.2f);
            backOps.Add(new Opening(W * 0.7f - 0.45f, 0, 0.9f, 2.1f, OpeningKind.Door, Mats.Paint("HouseBackDoor", new Color(0.85f, 0.85f, 0.8f))));
            Wall(shell, o + new Vector3(hw, 0, D), Vector3.forward, W, 0, wallH,
                backOps.FindAll(op => op.Kind == OpeningKind.Door || op.R.xMax < W * 0.7f - 0.6f || op.R.xMin > W * 0.7f + 0.6f), siding, 0.2f, null, rnd);
            Wall(shell, o + new Vector3(-hw, 0, D), Vector3.left, D, 0, wallH,
                WindowRow(D, 0.9f, 1.3f, 1.0f, 3.0f, rnd, false, 1.2f), siding, 0.2f, null, rnd);
            // corner boards and trim
            foreach (var cx in new[] { -hw, hw })
            foreach (var cz in new[] { 0f, D })
                det.Box(trim, new Vector3(cx, baseH + wallH / 2, cz), new Vector3(0.16f, wallH, 0.16f), 0, MB.F.All);
            det.Box(trim, new Vector3(0, baseH + wallH - 0.08f, -0.05f), new Vector3(W + 0.1f, 0.16f, 0.1f), 0, MB.F.All);
            // gable roof (ridge along x), overhang 0.45
            var roof = s.RoofMat ?? Mats.Shingles;
            float ov = 0.45f, pitchH = D * 0.42f, ry = baseH + wallH;
            var a0 = new Vector3(-hw - ov, ry - 0.2f, -ov);
            var a1 = new Vector3(hw + ov, ry - 0.2f, -ov);
            var r0 = new Vector3(-hw - ov, ry + pitchH, D / 2);
            var r1 = new Vector3(hw + ov, ry + pitchH, D / 2);
            var b0 = new Vector3(-hw - ov, ry - 0.2f, D + ov);
            var b1 = new Vector3(hw + ov, ry - 0.2f, D + ov);
            shell.QuadFacing(roof, a0, r0, r1, a1, new Vector3(0, 1, -1));
            shell.QuadFacing(roof, b1, r1, r0, b0, new Vector3(0, 1, 1));
            var soffit = Mats.Plain("Soffit", new Color(0.8f, 0.8f, 0.77f), 0.2f);
            shell.QuadFacing(soffit, a0, r0, r1, a1, new Vector3(0, -1, 1));
            shell.QuadFacing(soffit, b1, r1, r0, b0, new Vector3(0, -1, -1));
            // fascia boards along the eaves
            det.Box(trim, new Vector3(0, ry - 0.28f, -ov), new Vector3(W + 2 * ov, 0.2f, 0.05f), 0, MB.F.All);
            det.Box(trim, new Vector3(0, ry - 0.28f, D + ov), new Vector3(W + 2 * ov, 0.2f, 0.05f), 0, MB.F.All);
            // gable ends
            foreach (var sx in new[] { -hw, hw })
            {
                var g0 = new Vector3(sx, ry, 0);
                var g1 = new Vector3(sx, ry + pitchH * (D / 2) / (D / 2 + ov) + 0.05f, D / 2);
                var g2 = new Vector3(sx, ry, D);
                if (sx < 0) shell.Tri(siding, g0, g2, g1); else shell.Tri(siding, g0, g1, g2);
                var fix = sx < 0 ? Vector3.left : Vector3.right;
                // make sure the gable faces outward
                var tn = Vector3.Cross(g1 - g0, g2 - g0);
                if (Vector3.Dot(tn, fix) < 0) shell.Tri(siding, g0, g2, g1);
            }
            // chimney
            if (rnd.NextDouble() < 0.6)
                shell.BoxMinMax(Mats.PBR("red_brick", 2f, new Color(0.8f, 0.75f, 0.72f), 0.4f),
                    new Vector3(hw - 1.6f, ry, D * 0.6f), new Vector3(hw - 0.9f, ry + pitchH + 0.9f, D * 0.6f + 0.7f));
            // porch: deck, steps, posts, small roof
            var deck = Mats.PBR("wood_floor", 2f, new Color(0.75f, 0.72f, 0.68f), 0.4f);
            float pw = Mathf.Min(W - 1f, 4.2f), pd = 1.8f, px = s.DoorX;
            shell.BoxMinMax(deck, new Vector3(px - pw / 2, 0, -pd), new Vector3(px + pw / 2, baseH, 0), MB.F.NoBottom);
            for (int st = 1; st <= 3; st++)
                shell.BoxMinMax(Mats.Concrete, new Vector3(px - 0.7f, 0, -pd - st * 0.3f),
                    new Vector3(px + 0.7f, baseH - st * baseH / 4f, -pd - (st - 1) * 0.3f), MB.F.NoBottom);
            foreach (var sx in new[] { px - pw / 2 + 0.12f, px + pw / 2 - 0.12f })
                det.Box(trim, new Vector3(sx, baseH + 1.3f, -pd + 0.12f), new Vector3(0.14f, 2.6f, 0.14f), 0, MB.F.All);
            det.QuadFacing(roof, new Vector3(px - pw / 2 - 0.2f, baseH + 2.6f, -pd - 0.3f), new Vector3(px - pw / 2 - 0.2f, baseH + 3.1f, 0),
                new Vector3(px + pw / 2 + 0.2f, baseH + 3.1f, 0), new Vector3(px + pw / 2 + 0.2f, baseH + 2.6f, -pd - 0.3f), new Vector3(0, 1, -0.3f));
            det.QuadFacing(soffit, new Vector3(px - pw / 2 - 0.2f, baseH + 2.6f, -pd - 0.3f), new Vector3(px - pw / 2 - 0.2f, baseH + 3.1f, 0),
                new Vector3(px + pw / 2 + 0.2f, baseH + 3.1f, 0), new Vector3(px + pw / 2 + 0.2f, baseH + 2.6f, -pd - 0.3f), new Vector3(0, -1, 0.3f));
            // porch railing: balusters between a bottom and a hand rail, open where the steps come up
            void Railing(Vector3 a, Vector3 b, float gapC, float gapW)
            {
                var d = b - a; float len = d.magnitude; var dir = d / len;
                float yaw = Mathf.Atan2(dir.x, dir.z) * Mathf.Rad2Deg;
                for (float t = 0.1f; t < len - 0.05f; t += 0.13f)
                {
                    var q = a + dir * t;
                    if (gapW > 0 && Mathf.Abs(q.x - gapC) < gapW) continue;
                    det.Box(trim, q + Vector3.up * (baseH + 0.48f), new Vector3(0.04f, 0.8f, 0.04f), yaw, MB.F.All);
                }
                foreach (float ry in new[] { 0.1f, 0.9f })
                {
                    if (gapW > 0)
                    {
                        float l0 = Mathf.Min(a.x, b.x), l1 = Mathf.Max(a.x, b.x), g0 = gapC - gapW, g1 = gapC + gapW;
                        if (g0 - l0 > 0.05f) det.Box(trim, new Vector3((l0 + g0) / 2, baseH + ry, a.z), new Vector3(g0 - l0, 0.07f, 0.07f), 0, MB.F.All);
                        if (l1 - g1 > 0.05f) det.Box(trim, new Vector3((g1 + l1) / 2, baseH + ry, a.z), new Vector3(l1 - g1, 0.07f, 0.07f), 0, MB.F.All);
                    }
                    else det.Box(trim, (a + b) / 2 + Vector3.up * (baseH + ry), new Vector3(0.07f, 0.07f, len), yaw, MB.F.All);
                }
            }
            Railing(new Vector3(px - pw / 2 + 0.12f, 0, -pd + 0.12f), new Vector3(px + pw / 2 - 0.12f, 0, -pd + 0.12f), px, 0.75f);
            Railing(new Vector3(px - pw / 2 + 0.12f, 0, -pd + 0.12f), new Vector3(px - pw / 2 + 0.12f, 0, -0.05f), 0, 0);
            Railing(new Vector3(px + pw / 2 - 0.12f, 0, -pd + 0.12f), new Vector3(px + pw / 2 - 0.12f, 0, -0.05f), 0, 0);
            // gutters along both eaves and a downspout at each corner
            var gutter = Mats.Plain("Gutter", new Color(0.88f, 0.88f, 0.86f), 0.5f, 0.1f);
            foreach (float gz in new[] { -ov - 0.06f, D + ov + 0.06f })
            {
                det.Box(gutter, new Vector3(0, ry - 0.3f, gz), new Vector3(W + 2 * ov, 0.13f, 0.12f), 0, MB.F.All);
                float wz = gz < 0 ? -0.07f : D + 0.07f;
                foreach (float dx in new[] { -hw + 0.2f, hw - 0.2f })
                {
                    det.Box(gutter, new Vector3(dx, (ry - 0.3f) / 2 - 0.05f, wz), new Vector3(0.08f, ry - 0.3f, 0.08f), 0, MB.F.All);
                    det.Box(gutter, new Vector3(dx, ry - 0.32f, (wz + gz) / 2), new Vector3(0.08f, 0.08f, Mathf.Abs(gz - wz)), 0, MB.F.All);
                }
            }
            // ridge cap
            det.Box(Mats.Plain("RidgeCap", new Color(0.18f, 0.18f, 0.19f), 0.25f), new Vector3(0, ry + pitchH + 0.02f, D / 2),
                new Vector3(W + 2 * ov, 0.08f, 0.32f), 0, MB.F.All);
            // shutters beside the front windows on some houses
            if (rnd.NextDouble() < 0.45)
            {
                var shutter = Mats.Paint("Shutter_" + s.Seed % 3, ShutterColors[s.Seed % 3]);
                var fo = new Vector3(-hw, baseH, 0);
                foreach (var op in front)
                {
                    if (op.Kind != OpeningKind.Window) continue;
                    var r = op.R;
                    foreach (float sx in new[] { r.xMin - 0.11f - 0.42f, r.xMax + 0.11f })
                        BoxOn(det, shutter, fo, Vector3.back, Vector3.right, new Rect(sx, r.yMin - 0.02f, 0.42f, r.height + 0.04f), -0.06f, 0.035f);
                }
            }
            // porch light
            det.Box(Mats.Emissive("PorchLight", new Color(1f, 0.9f, 0.7f), new Color(1f, 0.8f, 0.55f), 2f),
                new Vector3(px + 0.85f, baseH + 2.0f, -0.08f), new Vector3(0.16f, 0.24f, 0.12f), 0, MB.F.All);
            shell.Build("Shell", root, true);
            det.Build("Details", root);
        }

        static readonly Color[] ShutterColors = { new Color(0.08f, 0.1f, 0.09f), new Color(0.1f, 0.16f, 0.24f), new Color(0.22f, 0.12f, 0.1f) };

        static readonly Color[] HouseDoorColors =
        {
            new Color(0.45f, 0.1f, 0.1f), new Color(0.12f, 0.22f, 0.35f), new Color(0.15f, 0.3f, 0.2f), new Color(0.2f, 0.2f, 0.2f)
        };
    }
}
