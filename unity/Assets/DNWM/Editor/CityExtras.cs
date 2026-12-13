// Harbor, street furniture (Poly Haven CC0 props), parked vehicles and the Spark point markers.
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEngine;
using Random = System.Random;

namespace DNWM.EditorTools
{
    public static partial class CityBuilder
    {
        // ------------------------------------------------------------------ harbor
        const float WaterY = -1.1f;

        static void BuildHarbor()
        {
            var mb = new MB();
            var water = Mats.Plain("Water_Bay", new Color(0.04f, 0.1f, 0.11f), 0.94f, 0f);
            mb.BoxMinMax(water, new Vector3(58.6f, WaterY - 0.1f, -360f), new Vector3(900f, WaterY, 400f), MB.F.Top);
            // concrete quay face and fender line along the east edge of the city
            var quay = Mats.PBR("concrete_wall_008", 3f, new Color(0.7f, 0.7f, 0.68f), 0.3f);
            mb.BoxMinMax(quay, new Vector3(58.6f, WaterY - 3f, -194f), new Vector3(59.4f, CurbH, 55f), MB.F.Right | MB.F.Top);
            var timber = Mats.PBR("dark_wooden_planks", 2f, new Color(0.6f, 0.55f, 0.5f), 0.3f);
            for (float z = -190f; z < 55f; z += 6f)
                mb.Box(timber, new Vector3(59.5f, WaterY + 0.6f, z), new Vector3(0.25f, 2.2f, 0.35f), 0, MB.F.All);
            // quay railing (Spark: Quay Wall at x 57.85)
            var rail = Mats.Plain("Quay_Rail", new Color(0.2f, 0.3f, 0.32f), 0.5f, 0.7f);
            for (float z = -192f; z < 55f; z += 2f)
                mb.Cylinder(rail, new Vector3(57.85f, CurbH, z), 0.035f, 1.05f, 8);
            mb.Tube(rail, new Vector3(57.85f, CurbH + 1.05f, -192f), new Vector3(57.85f, CurbH + 1.05f, 55f), 0.045f);
            mb.Tube(rail, new Vector3(57.85f, CurbH + 0.55f, -192f), new Vector3(57.85f, CurbH + 0.55f, 55f), 0.025f);
            // bollards
            var bollard = Mats.Plain("Bollard_Black", new Color(0.08f, 0.08f, 0.08f), 0.4f, 0.4f);
            for (float z = -180f; z < 55f; z += 18f)
                mb.Cylinder(bollard, new Vector3(58.3f, CurbH, z), 0.18f, 0.55f, 14, true, 0.14f);
            mb.Build("Quay", tHarbor, true);

            // Far Terminal (Spark: x 98..138, deck at y 1.2) on piles
            var t = new MB();
            var deck = Mats.PBR("concrete_floor_02", 5f, new Color(0.75f, 0.74f, 0.7f), 0.35f);
            t.BoxMinMax(deck, new Vector3(98f, 0f, -185.75f), new Vector3(138f, 1.2f, 147.25f), MB.F.All);
            for (float z = -183f; z < 146f; z += 8f)
            {
                t.Cylinder(quay, new Vector3(98.6f, WaterY - 2f, z), 0.4f, 2.1f, 10, false);
                t.Cylinder(quay, new Vector3(137.4f, WaterY - 2f, z), 0.4f, 2.1f, 10, false);
            }
            // crane rails and lane paint
            var steel = Mats.Plain("Rail_Steel", new Color(0.45f, 0.45f, 0.45f), 0.6f, 0.9f);
            foreach (var x in new[] { 100.5f, 116.5f })
                t.Box(steel, new Vector3(x, 1.22f, -19.25f), new Vector3(0.25f, 0.05f, 330f), 0, MB.F.Top);
            for (float z = -180f; z < 145f; z += 6f)
                t.Box(Mats.RoadPaintYellow, new Vector3(126f, 1.205f, z), new Vector3(0.15f, 0.004f, 3f), 0, MB.F.Top);
            t.Build("Far Terminal", tHarbor, true);

            // ship-to-shore cranes (Spark: Harbor Crane, 46 m long boom, 31.85 m high)
            var craneMat = Mats.Plain("Crane_Blue", new Color(0.12f, 0.33f, 0.55f), 0.45f, 0.4f);
            var craneRed = Mats.Plain("Crane_Red", new Color(0.7f, 0.12f, 0.08f), 0.45f, 0.4f);
            foreach (var c in L.structures.Where(r => r.name == "Harbor Crane"))
            {
                var p = c.P;
                var k = new MB();
                foreach (var lx in new[] { -4f, 12f })
                foreach (var lz in new[] { -4f, 4f })
                {
                    k.Box(craneMat, new Vector3(p.x + lx, p.y + 13f, p.z + lz), new Vector3(1.1f, 26f, 1.1f), 0, MB.F.NoBottom);
                    k.Box(steel, new Vector3(p.x + lx, p.y + 0.6f, p.z + lz), new Vector3(1.8f, 1.2f, 2.4f), 0, MB.F.NoBottom);
                }
                foreach (var lz in new[] { -4f, 4f })
                {
                    k.Box(craneMat, new Vector3(p.x + 4f, p.y + 12f, p.z + lz), new Vector3(16f, 1f, 1f), 0, MB.F.All);
                    k.Box(craneMat, new Vector3(p.x + 4f, p.y + 26f, p.z + lz), new Vector3(17f, 1.4f, 1.2f), 0, MB.F.All);
                    k.Box(craneMat, new Vector3(p.x + 4f - 23f + 8f, p.y + 28.5f, p.z + lz * 0.5f), new Vector3(46f, 1.4f, 1.0f), 0, MB.F.All);
                    k.Tube(craneMat, new Vector3(p.x + 8f, p.y + 26f, p.z + lz), new Vector3(p.x - 4f, p.y + 12f, p.z + lz), 0.3f);
                }
                // apex and stays
                k.Box(craneMat, new Vector3(p.x + 6f, p.y + 34f, p.z), new Vector3(1.2f, 10f, 1.2f), 0, MB.F.All);
                k.Tube(steel, new Vector3(p.x + 6f, p.y + 38.5f, p.z), new Vector3(p.x - 21f, p.y + 29f, p.z), 0.08f);
                k.Tube(steel, new Vector3(p.x + 6f, p.y + 38.5f, p.z), new Vector3(p.x + 25f, p.y + 29f, p.z), 0.08f);
                // machinery house and trolley
                k.Box(Mats.Plain("Crane_House", new Color(0.88f, 0.88f, 0.86f), 0.4f), new Vector3(p.x + 18f, p.y + 31f, p.z), new Vector3(7f, 4f, 6f), 0, MB.F.All);
                k.Box(craneRed, new Vector3(p.x - 6f, p.y + 27f, p.z), new Vector3(3f, 2f, 3.2f), 0, MB.F.All);
                k.Box(Mats.WindowBlue, new Vector3(p.x - 6f, p.y + 25.6f, p.z), new Vector3(2.2f, 1.6f, 2.2f), 0, MB.F.All);
                k.Box(Mats.Emissive("Crane_Beacon", Color.red, Color.red, 4f), new Vector3(p.x + 6f, p.y + 39.2f, p.z), new Vector3(0.4f, 0.4f, 0.4f), 0, MB.F.All);
                k.Build("Harbor Crane", tHarbor, true);
            }

            // shipping containers at the Spark positions, with doors and corrugation from the corrugated set
            var colors = new[] { new Color(0.62f, 0.16f, 0.1f), new Color(0.1f, 0.3f, 0.5f), new Color(0.15f, 0.42f, 0.25f), new Color(0.75f, 0.55f, 0.15f),
                new Color(0.4f, 0.42f, 0.45f), new Color(0.55f, 0.25f, 0.4f), new Color(0.9f, 0.9f, 0.88f) };
            var rnd = new Random(5);
            var cmb = new MB();
            foreach (var c in L.structures.Where(r => r.name == "Container"))
            {
                var col = colors[rnd.Next(colors.Length)];
                var m = Mats.PBR("corrugated_iron_02", 1.2f, col, 0.45f, 1f, "_" + ColorUtility.ToHtmlStringRGB(col));
                var s = c.Size;
                cmb.Box(m, c.P, s, 0, MB.F.All);
                // corner posts and end frames
                var frame = Mats.Plain("Container_Frame", col * 0.6f, 0.3f, 0.3f);
                foreach (var dz in new[] { -1f, 1f })
                    cmb.Box(frame, c.P + new Vector3(0, 0, dz * (s.z / 2 - 0.05f)), new Vector3(s.x + 0.06f, s.y + 0.06f, 0.12f), 0, MB.F.All);
            }
            cmb.Build("Containers", tHarbor, true);
            // a moored freighter in the bay beyond the terminal
            Freighter(new Vector3(160f, WaterY, -40f));
            // small boats at a pier south of the terminal
            var pier = new MB();
            pier.BoxMinMax(timber, new Vector3(59.4f, 0f, -150f), new Vector3(80f, 0.25f, -147f), MB.F.All);
            for (float x = 61f; x < 80f; x += 3f)
            foreach (var z in new[] { -150.2f, -146.8f })
                pier.Cylinder(timber, new Vector3(x, WaterY - 1f, z), 0.15f, 1.5f, 8, false);
            pier.Build("Small Boat Pier", tHarbor, true);
            Props.Place("lifebuoy", new Vector3(57.6f, CurbH + 0.2f, -20f), 90, tProps);
            Props.Place("lifebuoy", new Vector3(57.6f, CurbH + 0.2f, -100f), 90, tProps);
            for (int i = 0; i < 3; i++) Boat(new Vector3(66f + i * 5f, WaterY, i % 2 == 0 ? -153f : -144f), i);
        }

        static void Freighter(Vector3 p)
        {
            var mb = new MB();
            var hull = Mats.Plain("Hull_Black", new Color(0.08f, 0.08f, 0.09f), 0.4f, 0.2f);
            var red = Mats.Plain("Hull_Red", new Color(0.45f, 0.08f, 0.06f), 0.3f);
            var white = Mats.Plain("Ship_White", new Color(0.9f, 0.9f, 0.88f), 0.4f);
            float L2 = 75f, B = 14f;
            mb.Box(red, p + new Vector3(0, -1.5f, 0), new Vector3(B, 3f, L2 * 2), 0, MB.F.All);
            mb.Box(hull, p + new Vector3(0, 3.5f, 0), new Vector3(B, 7f, L2 * 2), 0, MB.F.All);
            mb.Box(hull, p + new Vector3(0, 3.5f, L2 + 6f), new Vector3(B * 0.6f, 7f, 12f), 0, MB.F.All);
            mb.Box(white, p + new Vector3(0, 13f, -L2 + 10f), new Vector3(B - 1f, 12f, 12f), 0, MB.F.All);
            mb.Box(Mats.WindowDark, p + new Vector3(0, 17.5f, -L2 + 3.95f), new Vector3(B - 2f, 1.5f, 0.02f), 0, MB.F.Front);
            mb.Box(red, p + new Vector3(0, 22f, -L2 + 8f), new Vector3(3f, 6f, 3f), 0, MB.F.All);
            var rnd = new Random(9);
            var cols = new[] { new Color(0.62f, 0.16f, 0.1f), new Color(0.1f, 0.3f, 0.5f), new Color(0.15f, 0.42f, 0.25f), new Color(0.75f, 0.55f, 0.15f) };
            for (float z = -L2 + 20f; z < L2 - 2f; z += 12.3f)
            for (int col = -2; col <= 2; col++)
            for (int lvl = 0; lvl < 1 + rnd.Next(3); lvl++)
            {
                var c = cols[rnd.Next(cols.Length)];
                mb.Box(Mats.PBR("corrugated_iron_02", 1.2f, c, 0.45f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c)),
                    p + new Vector3(col * 2.55f, 8.3f + lvl * 2.6f, z), new Vector3(2.45f, 2.6f, 12.1f), 0, MB.F.All);
            }
            mb.Build("Moored Freighter", tHarbor, true);
        }

        static void Boat(Vector3 p, int i)
        {
            var mb = new MB();
            var hull = Mats.Plain(i % 2 == 0 ? "Boat_White" : "Boat_Blue", i % 2 == 0 ? new Color(0.92f, 0.92f, 0.9f) : new Color(0.15f, 0.3f, 0.5f), 0.6f);
            mb.Box(hull, p + new Vector3(0, 0.4f, 0), new Vector3(2.4f, 1.2f, 7f), 0, MB.F.All);
            mb.Box(hull, p + new Vector3(0, 0.4f, 4f), new Vector3(1.4f, 1.2f, 1.2f), 45, MB.F.All);
            mb.Box(Mats.Plain("Boat_Cabin", new Color(0.85f, 0.85f, 0.82f), 0.5f), p + new Vector3(0, 1.6f, -0.8f), new Vector3(1.9f, 1.3f, 2.5f), 0, MB.F.All);
            mb.Box(Mats.WindowDark, p + new Vector3(0, 1.8f, 0.46f), new Vector3(1.7f, 0.6f, 0.02f), 0, MB.F.Back);
            mb.Build("Boat", tHarbor);
        }

        // ------------------------------------------------------------------ street furniture
        static bool InRoad(float x, float z)
        {
            foreach (var s in Streets)
                if (x > s.x0 + 0.1f && x < s.x1 - 0.1f && z > s.z0 + 0.1f && z < s.z1 - 0.1f) return true;
            return false;
        }

        static bool NearAny(Vector3 p, IEnumerable<Vector3> list, float d) => list.Any(q => (q - p).sqrMagnitude < d * d);

        static readonly List<Vector3> Doors = new List<Vector3>();

        static void BuildStreetFurniture()
        {
            Doors.Clear();
            foreach (var pt in L.points.Where(p => p.kind == "teleport" && p.P.z > -200 && p.P.z < 200 && p.P.x < 200))
                Doors.Add(pt.P);

            // street lamps on both sides of every street, every ~24 m, arm over the road
            var lampPf = Props.Prefab("street_lamp_01", 0.4f, 0.6f);
            var lb = Props.BoundsOf(lampPf);
            var armDir = new Vector3(lb.center.x, 0, lb.center.z);
            float armYaw = armDir.sqrMagnitude > 0.01f ? Mathf.Atan2(armDir.x, armDir.z) * Mathf.Rad2Deg : 0f;
            float armLen = Mathf.Max(0.5f, armDir.magnitude * 2f);
            var lamps = new List<(Vector3 pos, Vector3 toRoad)>();
            foreach (var s in Streets)
            {
                if (s.ns)
                    for (float z = s.z0 + 6f; z < s.z1 - 4f; z += 24f)
                    {
                        lamps.Add((new Vector3(s.x0 - 0.6f, CurbH, z), Vector3.right));
                        lamps.Add((new Vector3(s.x1 + 0.6f, CurbH, z + 12f), Vector3.left));
                    }
                else
                    for (float x = s.x0 + 8f; x < s.x1 - 4f; x += 24f)
                    {
                        lamps.Add((new Vector3(x, CurbH, s.z1 + 0.6f), Vector3.back));
                        lamps.Add((new Vector3(x + 12f, CurbH, s.z0 - 0.6f), Vector3.forward));
                    }
            }
            // hill streets
            for (float z = -188f; z < -98f; z += 22f)
                lamps.Add((new Vector3(-134.4f + 0.6f, 0, z), Vector3.left));
            foreach (var zs in new[] { -142f, -173f })
                for (float x = -170f; x < -118f; x += 22f)
                    lamps.Add((new Vector3(x, 0, zs - 4.6f), Vector3.forward));
            var placed = new List<Vector3>();
            foreach (var (pos0, toRoad) in lamps)
            {
                var pos = pos0;
                if (pos.x < -114f && pos.z < -94f) pos.y = HillH(pos.x, pos.z) + 0.15f;
                if (InRoad(pos.x, pos.z) || NearAny(pos, Doors, 3f) || NearAny(pos, placed, 8f)) continue;
                placed.Add(pos);
                float yaw = Mathf.Atan2(toRoad.x, toRoad.z) * Mathf.Rad2Deg - armYaw;
                var go = Props.Place("street_lamp_01", pos, yaw, tProps, 1f, 0.4f, 0.6f);
                if (go == null) break;
                var head = pos + toRoad * armLen + Vector3.up * (lb.size.y - 0.35f);
                var lgo = new GameObject("Lamp Light");
                lgo.transform.SetParent(tLights, false);
                lgo.transform.SetPositionAndRotation(head, Quaternion.Euler(90, 0, 0));
                var l = lgo.AddComponent<Light>();
                l.type = LightType.Spot;
                l.spotAngle = 120f;
                l.innerSpotAngle = 60f;
                l.range = 16f;
                l.intensity = 30f;
                l.color = new Color(1f, 0.82f, 0.6f);
                l.shadows = LightShadows.None;
            }

            // hydrants, trash cans, benches, utility boxes along the sidewalks
            var rnd = new Random(21);
            foreach (var s in Streets.Where(s => !s.ns))
                for (float x = s.x0 + 18f; x < s.x1 - 6f; x += 31f)
                {
                    var a = new Vector3(x, CurbH, s.z1 + 0.7f);
                    var b = new Vector3(x + 15f, CurbH, s.z0 - 0.7f);
                    if (!InRoad(a.x, a.z) && !NearAny(a, Doors, 2.5f) && !NearAny(a, placed, 2f)) Props.Place("fire_hydrant", a, rnd.Next(360), tProps);
                    if (!InRoad(b.x, b.z) && !NearAny(b, Doors, 2.5f) && !NearAny(b, placed, 2f)) Props.Place("metal_trash_can", b, rnd.Next(360), tProps);
                }
            foreach (var d in Doors.Where(d => d.y < 0.5f && d.z > -100f && d.z < 50f))
            {
                // a trash can beside most shop doors, on the street side
                var side = new Vector3(d.x + 2.6f, CurbH, d.z < 0 ? d.z - 1.6f : d.z - 1.6f);
                if (rnd.NextDouble() < 0.6 && !InRoad(side.x, side.z)) Props.Place("metal_trash_can", side, rnd.Next(360), tProps);
            }
            BusStop(new Vector3(-20.5f, CurbH, -13.45f));
            // cafe terrace on Dock St sidewalk, benches on the promenade
            for (int i = 0; i < 3; i++) Props.Place("outdoor_table_chair_set_01", new Vector3(33.5f + i * 3.2f, CurbH, -32.1f), i * 25, tProps);
            for (float z = -180f; z < 50f; z += 20f)
            {
                if (InRoad(55f, z)) continue;
                Props.Place("painted_wooden_bench", new Vector3(56.6f, CurbH, z), 90, tProps);
            }
            Props.Place("korean_public_payphone_01", new Vector3(-99.5f, CurbH, -67.6f), 180, tProps);
            Props.Place("utility_box_01", new Vector3(-6.8f, CurbH, 12.4f), 0, tProps);
            Props.Place("utility_box_02", new Vector3(6.8f, CurbH, -12.4f), 180, tProps);
            Props.Place("security_camera_01", new Vector3(-72.2f, 3.5f, -31f), 180, tProps);
            // dumpsters and crates in back alleys / service areas
            foreach (var p in new[] { new Vector3(-30f, CurbH, -16f), new Vector3(16f, CurbH, -16.5f), new Vector3(-15f, CurbH, 27f), new Vector3(36f, CurbH, 31f) })
            {
                Dumpster(p, rnd);
                Props.Place("cardboard_box_01", p + new Vector3(2.2f, 0, 0.3f), rnd.Next(360), tProps);
                Props.Place("trashbag", p + new Vector3(-1.9f, 0, 0.2f), rnd.Next(360), tProps);
            }
            // aircon units on several roofs handled by Kit roof props; road barriers at the quay ends of Main St and S 38th
            foreach (var z in new[] { -6f, -2f, 2f, 6f, -86f, -81f, -76f })
                Props.Place("concrete_road_barrier", new Vector3(57.6f, 0f, z), 90, tProps);
            // manholes (Spark manhole points get one each)
            foreach (var m in L.points.Where(p => p.kind == "manhole"))
                Props.Place("water_manhole_cover", new Vector3(m.P.x, InRoad(m.P.x, m.P.z) ? 0.005f : CurbH + 0.005f, m.P.z), 0, tProps);
            // vegetation: shrubs along building fronts on the hill and in the park, grass clumps
            var shrubs = new[] { "shrub_01", "shrub_02", "shrub_03", "shrub_04" };
            for (int i = 0; i < 70; i++)
            {
                float x = -172f + (float)rnd.NextDouble() * 54f, z = -193f + (float)rnd.NextDouble() * 98f;
                if (InHillStreet(x, z) || NearHouse(x, z)) continue;
                Props.Place(shrubs[rnd.Next(4)], new Vector3(x, HillH(x, z), z), rnd.Next(360), tProps, 0.8f + (float)rnd.NextDouble() * 0.6f);
            }
            for (int i = 0; i < 40; i++)
            {
                float x = -172f + (float)rnd.NextDouble() * 56f, z = -68f + (float)rnd.NextDouble() * 122f;
                if (InRoad(x, z) || x > -116f) continue;
                Props.Place("grass_medium_01", new Vector3(x, 0, z), rnd.Next(360), tProps, 1f + (float)rnd.NextDouble());
            }
        }

        static bool InHillStreet(float x, float z) =>
            (x > -147.5f && x < -133.5f) || Mathf.Abs(z + 142f) < 6f || Mathf.Abs(z + 173f) < 6f;

        static bool NearHouse(float x, float z)
        {
            foreach (var id in new[] { "house1_door", "house_hannah", "house3_door", "house4_door", "house5_door", "house6_door", "house7_door", "house8_door" })
            {
                var p = L.Point(id);
                if (p == null) continue;
                if (Mathf.Abs(x - p.P.x) < 9f && Mathf.Abs(z - p.P.z) < 12f) return true;
            }
            return x > -118f && z < -145f && z > -165f; // vault compound
        }

        static void BusStop(Vector3 p)
        {
            var mb = new MB();
            var frame = Mats.Plain("Shelter_Frame", new Color(0.18f, 0.2f, 0.22f), 0.5f, 0.7f);
            var glass = Mats.ClearGlass("Shelter_Glass", new Color(0.75f, 0.85f, 0.9f, 0.25f));
            // shelter faces the road (north), back panel to the south
            mb.Box(frame, p + new Vector3(0, 2.55f, -0.9f), new Vector3(4.2f, 0.12f, 1.8f), 0, MB.F.All);
            foreach (var x in new[] { -2f, 2f })
            foreach (var z in new[] { -1.7f, -0.1f })
                mb.Box(frame, p + new Vector3(x, 1.25f, z), new Vector3(0.08f, 2.5f, 0.08f), 0, MB.F.All);
            mb.Box(glass, p + new Vector3(0, 1.3f, -1.7f), new Vector3(3.9f, 2.2f, 0.02f), 0, MB.F.Front | MB.F.Back);
            mb.Box(glass, p + new Vector3(-2f, 1.3f, -0.9f), new Vector3(0.02f, 2.2f, 1.5f), 0, MB.F.Left | MB.F.Right);
            mb.Box(Mats.Emissive("Shelter_Ad", new Color(0.2f, 0.4f, 0.6f), new Color(0.6f, 0.8f, 1f), 1.2f), p + new Vector3(2f, 1.3f, -0.9f), new Vector3(0.1f, 1.8f, 1.2f), 0, MB.F.All);
            mb.Box(Mats.Plain("Shelter_Bench", new Color(0.35f, 0.25f, 0.18f), 0.3f), p + new Vector3(0, 0.45f, -1.45f), new Vector3(2.8f, 0.08f, 0.4f), 0, MB.F.All);
            // stop pole
            mb.Cylinder(frame, p + new Vector3(3f, 0, 0.3f), 0.04f, 2.7f, 8);
            mb.Box(Mats.Plain("Bus_Sign", new Color(0.1f, 0.35f, 0.7f), 0.4f), p + new Vector3(3f, 2.45f, 0.3f), new Vector3(0.5f, 0.5f, 0.03f), 0, MB.F.All);
            var go = mb.Build("Bus Stop", tProps, true);
            Kit.SignText(go.transform, "BUS", p + new Vector3(3f, 2.45f, 0.28f), 0, 0.45f, 0.2f, Color.white, false);
        }

        static void Dumpster(Vector3 p, Random rnd)
        {
            var mb = new MB();
            var green = Mats.Plain("Dumpster_Green", new Color(0.12f, 0.3f, 0.18f), 0.35f, 0.4f);
            mb.Box(green, p + new Vector3(0, 0.7f, 0), new Vector3(1.9f, 1.2f, 1.1f), (float)rnd.NextDouble() * 10f, MB.F.All);
            mb.Box(Mats.Plain("Dumpster_Lid", new Color(0.08f, 0.08f, 0.08f), 0.3f), p + new Vector3(0, 1.33f, 0), new Vector3(1.95f, 0.06f, 1.15f), 0, MB.F.All);
            mb.Build("Dumpster", tProps, true);
        }

        // ------------------------------------------------------------------ parked vehicles
        static void BuildParkedVehicles()
        {
            var rnd = new Random(42);
            var reserved = new List<Vector3>();
            // story vehicles at the Spark positions
            reserved.Add(Vehicles.Place(VKind.Sedan, new Color(0.25f, 0.28f, 0.32f), new Vector3(-44.7f, 0f, 9.75f), 270, tVehicles, "Aaron's Car").transform.position);
            reserved.Add(Vehicles.Place(VKind.Police, new Color(0.08f, 0.08f, 0.1f), new Vector3(-64f, 0f, 6.18f), 270, tVehicles, "Police Car Main St").transform.position);
            reserved.Add(Vehicles.Place(VKind.Police, new Color(0.08f, 0.08f, 0.1f), new Vector3(-36f, 0f, -74.32f), 90, tVehicles, "Police Car S 38th").transform.position);
            reserved.Add(Vehicles.Place(VKind.Ambulance, Color.white, new Vector3(31.5f, 0f, 9.9f), 270, tVehicles, "Ambulance 1").transform.position);
            reserved.Add(Vehicles.Place(VKind.Ambulance, Color.white, new Vector3(39.5f, 0f, 9.9f), 270, tVehicles, "Ambulance 2").transform.position);
            reserved.Add(Vehicles.Place(VKind.FireEngine, new Color(0.7f, 0.05f, 0.05f), new Vector3(47.1f, 0f, -72.6f), 180, tVehicles, "Engine 8").transform.position);
            reserved.Add(new Vector3(-20.5f, 0, -10f)); // bus stop kerb
            foreach (var s in Streets.Where(s => !s.ns && s.lanes >= 4))
            {
                float cz = (s.z0 + s.z1) / 2f;
                foreach (var side in new[] { -1, 1 })
                    for (float x = s.x0 + 6f; x < s.x1 - 6f; x += 6.4f)
                    {
                        var p = new Vector3(x, 0f, cz + side * 10f);
                        if (rnd.NextDouble() > 0.55 || NearIntersection(p) || NearAny(p, reserved, 6f)) continue;
                        Vehicles.Place(RandomCar(rnd), Vehicles.Palette[rnd.Next(Vehicles.Palette.Length)], p, side > 0 ? 270 : 90, tVehicles);
                    }
            }
            foreach (var s in Streets.Where(s => !s.ns && s.lanes == 2))
            {
                float cz = (s.z0 + s.z1) / 2f;
                foreach (var side in new[] { -1, 1 })
                    for (float x = s.x0 + 6f; x < s.x1 - 6f; x += 6.4f)
                    {
                        var p = new Vector3(x, 0f, cz + side * 4.75f);
                        if (rnd.NextDouble() > 0.4 || NearIntersection(p) || NearAny(p, reserved, 6f)) continue;
                        Vehicles.Place(RandomCar(rnd), Vehicles.Palette[rnd.Next(Vehicles.Palette.Length)], p, side > 0 ? 270 : 90, tVehicles);
                    }
            }
        }

        static bool NearIntersection(Vector3 p)
        {
            foreach (var s in Streets.Where(s => s.ns))
                if (p.x > s.x0 - 5f && p.x < s.x1 + 5f && p.z > s.z0 - 14f && p.z < s.z1 + 14f) return true;
            return p.x < -98f || p.x > 52f; // corners at S Yakima Ave and at the quay
        }

        // ------------------------------------------------------------------ Spark markers
        static void BuildSparkPoints()
        {
            var groups = new Dictionary<string, Transform>();
            foreach (var p in L.points.Concat(L.spawns))
            {
                var kind = string.IsNullOrEmpty(p.kind) ? "spawn" : p.kind;
                if (!groups.TryGetValue(kind, out var g))
                {
                    g = new GameObject(kind).transform;
                    g.SetParent(tPoints, false);
                    groups[kind] = g;
                }
                var go = new GameObject(string.IsNullOrEmpty(p.locationId) ? p.name : p.name + " [" + p.locationId + "]");
                go.transform.SetParent(g, false);
                go.transform.SetPositionAndRotation(p.P, Quaternion.Euler(p.R));
                var sp = go.AddComponent<SparkPoint>();
                sp.kind = kind;
                sp.locationId = p.locationId;
                sp.radius = p.radius > 0 ? p.radius : 1f;
            }
        }
    }
}
