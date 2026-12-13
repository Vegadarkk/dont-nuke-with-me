// Vehicles built from extruded side profiles: sedans, SUVs, pickups, vans, police cars, an ambulance,
// fire engines and box trucks, with car paint, tinted glass, wheels and lit head/tail lights.
// A vehicle is a prefab saved under Assets/DNWM/Generated/Vehicles and reused for every instance.
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;

namespace DNWM.EditorTools
{
    public enum VKind { Sedan, Hatch, SUV, Pickup, Van, Police, Ambulance, FireEngine, BoxTruck, OldPickup }

    public static class Vehicles
    {
        const string Folder = "Assets/DNWM/Generated/Vehicles";
        static readonly Dictionary<string, GameObject> prefabs = new Dictionary<string, GameObject>();

        public static void Reset()
        {
            prefabs.Clear();
            if (AssetDatabase.IsValidFolder(Folder)) AssetDatabase.DeleteAsset(Folder);
            System.IO.Directory.CreateDirectory(Folder);
            AssetDatabase.Refresh();
        }

        static Material Paint(Color c) =>
            Mats.Plain("CarPaint_" + ColorUtility.ToHtmlStringRGB(c), c, 0.82f, 0.35f);

        static Material GlassM => Mats.Plain("Car_Glass", new Color(0.05f, 0.07f, 0.09f), 0.96f, 0.4f);
        static Material Rubber => Mats.Plain("Car_Rubber", new Color(0.05f, 0.05f, 0.05f), 0.25f);
        static Material Chrome => Mats.Plain("Car_Chrome", new Color(0.8f, 0.8f, 0.82f), 0.92f, 1f);
        static Material Plastic => Mats.Plain("Car_Trim", new Color(0.08f, 0.08f, 0.09f), 0.35f);
        static Material Head => Mats.Emissive("Car_Headlight", new Color(0.9f, 0.9f, 0.85f), new Color(1f, 0.97f, 0.9f), 1.2f);
        static Material Tail => Mats.Emissive("Car_Taillight", new Color(0.5f, 0.05f, 0.05f), new Color(1f, 0.08f, 0.05f), 0.9f);

        /// <summary>Extrude a convex profile (z, y) across x in [-w/2, w/2]. edgeMats[i] = material of edge i.</summary>
        static void Extrude(MB mb, Vector2[] prof, float w, Material cap, Material[] edgeMats, float x0 = 0)
        {
            float a = x0 - w / 2, b = x0 + w / 2;
            int n = prof.Length;
            Vector2 c = Vector2.zero;
            foreach (var p in prof) c += p;
            c /= n;
            for (int i = 0; i < n; i++)
            {
                var p0 = prof[i];
                var p1 = prof[(i + 1) % n];
                var mid = (p0 + p1) * 0.5f;
                var outDir = new Vector3(0, mid.y - c.y, mid.x - c.x);
                var m = edgeMats[i % edgeMats.Length];
                mb.QuadFacing(m, new Vector3(a, p0.y, p0.x), new Vector3(b, p0.y, p0.x), new Vector3(b, p1.y, p1.x),
                    new Vector3(a, p1.y, p1.x), outDir);
            }
            foreach (var side in new[] { a, b })
            {
                var facing = side < x0 ? Vector3.left : Vector3.right;
                for (int i = 1; i < n - 1; i++)
                {
                    var p0 = new Vector3(side, prof[0].y, prof[0].x);
                    var p1 = new Vector3(side, prof[i].y, prof[i].x);
                    var p2 = new Vector3(side, prof[i + 1].y, prof[i + 1].x);
                    var nn = Vector3.Cross(p1 - p0, p2 - p0);
                    if (Vector3.Dot(nn, facing) >= 0) mb.Tri(cap, p0, p1, p2);
                    else mb.Tri(cap, p0, p2, p1);
                }
            }
        }

        static void Wheel(MB mb, float x, float z, float r, float w)
        {
            var dir = x < 0 ? -1f : 1f;
            var a = new Vector3(x - dir * w / 2, r, z);
            var b = new Vector3(x + dir * w / 2, r, z);
            mb.Tube(Rubber, a, b, r, 16);
            // hub cap disc on the outer side
            var outer = new Vector3(x + dir * (w / 2 + 0.005f), r, z);
            for (int i = 0; i < 12; i++)
            {
                float a0 = i * Mathf.PI * 2 / 12, a1 = (i + 1) * Mathf.PI * 2 / 12;
                var p0 = outer + new Vector3(0, Mathf.Sin(a0), Mathf.Cos(a0)) * r * 0.62f;
                var p1 = outer + new Vector3(0, Mathf.Sin(a1), Mathf.Cos(a1)) * r * 0.62f;
                var n = Vector3.Cross(p0 - outer, p1 - outer);
                if (Vector3.Dot(n, new Vector3(dir, 0, 0)) >= 0) mb.Tri(Chrome, outer, p0, p1);
                else mb.Tri(Chrome, outer, p1, p0);
            }
        }

        public static GameObject Prefab(VKind kind, Color paint)
        {
            var key = kind + "_" + ColorUtility.ToHtmlStringRGB(paint);
            if (prefabs.TryGetValue(key, out var p) && p) return p;
            var mb = new MB();
            var body = Paint(paint);
            float W = 1.82f, L = 4.6f;
            switch (kind)
            {
                case VKind.Sedan:
                case VKind.Police:
                {
                    var bodyProf = new[] { new Vector2(-2.3f, 0.3f), new Vector2(-2.36f, 0.72f), new Vector2(-2.18f, 0.95f),
                        new Vector2(-1.15f, 1.0f), new Vector2(1.35f, 0.98f), new Vector2(2.22f, 0.82f), new Vector2(2.32f, 0.52f),
                        new Vector2(2.22f, 0.3f) };
                    Extrude(mb, bodyProf, W, body, new[] { body });
                    var cab = new[] { new Vector2(-1.3f, 0.98f), new Vector2(-0.8f, 1.43f), new Vector2(0.5f, 1.45f), new Vector2(1.28f, 0.98f) };
                    Extrude(mb, cab, W - 0.24f, GlassM, new[] { GlassM, body, GlassM, body });
                    // pillars
                    mb.Box(body, new Vector3(-(W - 0.24f) / 2 + 0.03f, 1.22f, -0.15f), new Vector3(0.07f, 0.44f, 0.1f), 0, MB.F.All);
                    mb.Box(body, new Vector3((W - 0.24f) / 2 - 0.03f, 1.22f, -0.15f), new Vector3(0.07f, 0.44f, 0.1f), 0, MB.F.All);
                    L = 4.7f;
                    if (kind == VKind.Police)
                    {
                        var white = Paint(new Color(0.92f, 0.92f, 0.92f));
                        mb.Box(white, new Vector3(-W / 2 - 0.002f, 0.62f, 0.1f), new Vector3(0.004f, 0.36f, 2.4f), 0, MB.F.Left);
                        mb.Box(white, new Vector3(W / 2 + 0.002f, 0.62f, 0.1f), new Vector3(0.004f, 0.36f, 2.4f), 0, MB.F.Right);
                        mb.Box(Plastic, new Vector3(0, 1.5f, -0.1f), new Vector3(1.2f, 0.1f, 0.3f), 0, MB.F.All);
                        mb.Box(Mats.Emissive("Police_Red", new Color(0.6f, 0.05f, 0.05f), new Color(1f, 0.1f, 0.08f), 2.5f),
                            new Vector3(-0.32f, 1.6f, -0.1f), new Vector3(0.5f, 0.12f, 0.26f), 0, MB.F.NoBottom);
                        mb.Box(Mats.Emissive("Police_Blue", new Color(0.05f, 0.1f, 0.6f), new Color(0.1f, 0.25f, 1f), 2.5f),
                            new Vector3(0.32f, 1.6f, -0.1f), new Vector3(0.5f, 0.12f, 0.26f), 0, MB.F.NoBottom);
                        mb.Box(Plastic, new Vector3(0, 0.5f, 2.36f), new Vector3(1.4f, 0.4f, 0.12f), 0, MB.F.All); // push bar
                    }
                    break;
                }
                case VKind.Hatch:
                {
                    var bodyProf = new[] { new Vector2(-1.95f, 0.3f), new Vector2(-2.0f, 0.95f), new Vector2(1.25f, 0.98f),
                        new Vector2(1.95f, 0.8f), new Vector2(2.02f, 0.5f), new Vector2(1.95f, 0.3f) };
                    Extrude(mb, bodyProf, 1.74f, body, new[] { body });
                    var cab = new[] { new Vector2(-1.95f, 0.95f), new Vector2(-1.8f, 1.48f), new Vector2(0.35f, 1.5f), new Vector2(1.2f, 0.98f) };
                    Extrude(mb, cab, 1.5f, GlassM, new[] { GlassM, body, GlassM, body });
                    W = 1.74f;
                    L = 4.0f;
                    break;
                }
                case VKind.SUV:
                {
                    var bodyProf = new[] { new Vector2(-2.4f, 0.4f), new Vector2(-2.45f, 1.05f), new Vector2(1.5f, 1.1f),
                        new Vector2(2.35f, 0.98f), new Vector2(2.42f, 0.6f), new Vector2(2.32f, 0.4f) };
                    Extrude(mb, bodyProf, 1.92f, body, new[] { body });
                    var cab = new[] { new Vector2(-2.38f, 1.05f), new Vector2(-2.3f, 1.75f), new Vector2(0.75f, 1.78f), new Vector2(1.45f, 1.1f) };
                    Extrude(mb, cab, 1.72f, GlassM, new[] { GlassM, body, GlassM, body });
                    mb.Box(Plastic, new Vector3(0, 0.45f, 0), new Vector3(1.96f, 0.2f, 4.0f), 0, MB.F.Left | MB.F.Right);
                    W = 1.92f;
                    L = 4.85f;
                    break;
                }
                case VKind.Pickup:
                case VKind.OldPickup:
                {
                    bool old = kind == VKind.OldPickup;
                    var bodyProf = new[] { new Vector2(-2.7f, 0.42f), new Vector2(-2.72f, 1.05f), new Vector2(0.3f, 1.08f),
                        new Vector2(old ? 2.35f : 2.5f, old ? 1.05f : 1.02f), new Vector2(2.6f, 0.65f), new Vector2(2.5f, 0.42f) };
                    Extrude(mb, bodyProf, 1.95f, body, new[] { body });
                    var cab = new[] { new Vector2(-0.95f, 1.06f), new Vector2(-0.9f, 1.78f), new Vector2(0.15f, 1.8f), new Vector2(0.75f, 1.07f) };
                    Extrude(mb, cab, 1.78f, GlassM, new[] { GlassM, body, GlassM, body });
                    // open bed: dark floor inset and walls
                    var bedFloor = Mats.Plain("Truck_Bed", new Color(0.08f, 0.08f, 0.08f), 0.2f);
                    mb.Box(bedFloor, new Vector3(0, 1.081f, -1.85f), new Vector3(1.75f, 0.002f, 1.65f), 0, MB.F.Top);
                    mb.Box(body, new Vector3(-0.9f, 1.28f, -1.8f), new Vector3(0.08f, 0.4f, 1.8f), 0, MB.F.All);
                    mb.Box(body, new Vector3(0.9f, 1.28f, -1.8f), new Vector3(0.08f, 0.4f, 1.8f), 0, MB.F.All);
                    mb.Box(body, new Vector3(0, 1.28f, -2.68f), new Vector3(1.88f, 0.4f, 0.08f), 0, MB.F.All);
                    if (old) mb.Box(Chrome, new Vector3(0, 0.62f, 2.62f), new Vector3(1.9f, 0.18f, 0.12f), 0, MB.F.All);
                    W = 1.95f;
                    L = 5.4f;
                    break;
                }
                case VKind.Van:
                case VKind.Ambulance:
                {
                    bool amb = kind == VKind.Ambulance;
                    var bodyProf = new[] { new Vector2(-2.7f, 0.4f), new Vector2(-2.72f, amb ? 2.55f : 2.15f), new Vector2(1.0f, amb ? 2.58f : 2.15f),
                        new Vector2(1.6f, 1.35f), new Vector2(2.55f, 1.05f), new Vector2(2.6f, 0.55f), new Vector2(2.5f, 0.4f) };
                    Extrude(mb, bodyProf, 2.0f, body, new[] { body });
                    // windshield and side windows as glass panels on the body
                    mb.QuadFacing(GlassM, new Vector3(-0.92f, 1.4f, 1.57f), new Vector3(-0.92f, amb ? 2.05f : 2.0f, 1.05f),
                        new Vector3(0.92f, amb ? 2.05f : 2.0f, 1.05f), new Vector3(0.92f, 1.4f, 1.57f), new Vector3(0, 0.6f, 1));
                    mb.Box(GlassM, new Vector3(-1.002f, 1.7f, 0.6f), new Vector3(0.004f, 0.55f, 0.9f), 0, MB.F.Left);
                    mb.Box(GlassM, new Vector3(1.002f, 1.7f, 0.6f), new Vector3(0.004f, 0.55f, 0.9f), 0, MB.F.Right);
                    if (amb)
                    {
                        var red = Paint(new Color(0.75f, 0.08f, 0.06f));
                        mb.Box(red, new Vector3(-1.003f, 1.3f, -0.8f), new Vector3(0.004f, 0.25f, 3.6f), 0, MB.F.Left);
                        mb.Box(red, new Vector3(1.003f, 1.3f, -0.8f), new Vector3(0.004f, 0.25f, 3.6f), 0, MB.F.Right);
                        mb.Box(Mats.Emissive("Police_Red", new Color(0.6f, 0.05f, 0.05f), new Color(1f, 0.1f, 0.08f), 2.5f),
                            new Vector3(0, 2.62f, 0.9f), new Vector3(1.4f, 0.1f, 0.2f), 0, MB.F.NoBottom);
                    }
                    W = 2.0f;
                    L = 5.4f;
                    break;
                }
                case VKind.BoxTruck:
                case VKind.FireEngine:
                {
                    bool fire = kind == VKind.FireEngine;
                    var cabProf = new[] { new Vector2(1.2f, 0.55f), new Vector2(1.2f, 2.7f), new Vector2(2.9f, 2.65f),
                        new Vector2(3.15f, 1.6f), new Vector2(3.2f, 0.55f) };
                    Extrude(mb, cabProf, 2.4f, body, new[] { body });
                    mb.QuadFacing(GlassM, new Vector3(-1.1f, 1.75f, 3.13f), new Vector3(-1.1f, 2.5f, 2.95f), new Vector3(1.1f, 2.5f, 2.95f),
                        new Vector3(1.1f, 1.75f, 3.13f), new Vector3(0, 0.3f, 1));
                    var boxMat = fire ? body : Paint(new Color(0.9f, 0.9f, 0.88f));
                    mb.BoxMinMax(boxMat, new Vector3(-1.25f, 0.6f, -4.3f), new Vector3(1.25f, fire ? 2.6f : 3.4f, 1.1f), MB.F.All);
                    mb.Box(Plastic, new Vector3(0, 0.45f, -0.6f), new Vector3(2.2f, 0.3f, 7.6f), 0, MB.F.All); // chassis
                    if (fire)
                    {
                        mb.Box(Chrome, new Vector3(0, 2.85f, -1.5f), new Vector3(0.9f, 0.18f, 5.4f), 0, MB.F.All); // ladder
                        for (float z = -4f; z < 1f; z += 0.45f) mb.Box(Chrome, new Vector3(0, 2.96f, z), new Vector3(0.9f, 0.05f, 0.06f), 0, MB.F.All);
                        var stripe = Paint(new Color(0.95f, 0.9f, 0.3f));
                        mb.Box(stripe, new Vector3(-1.252f, 1.2f, -1.6f), new Vector3(0.004f, 0.12f, 5.6f), 0, MB.F.Left);
                        mb.Box(stripe, new Vector3(1.252f, 1.2f, -1.6f), new Vector3(0.004f, 0.12f, 5.6f), 0, MB.F.Right);
                        mb.Box(Mats.Emissive("Police_Red", new Color(0.6f, 0.05f, 0.05f), new Color(1f, 0.1f, 0.08f), 2.5f),
                            new Vector3(0, 2.75f, 2.7f), new Vector3(1.6f, 0.12f, 0.22f), 0, MB.F.NoBottom);
                    }
                    Wheel(mb, -1.1f, 2.2f, 0.52f, 0.35f);
                    Wheel(mb, 1.1f, 2.2f, 0.52f, 0.35f);
                    Wheel(mb, -1.1f, -2.6f, 0.52f, 0.45f);
                    Wheel(mb, 1.1f, -2.6f, 0.52f, 0.45f);
                    mb.Box(Head, new Vector3(-0.85f, 1.0f, 3.2f), new Vector3(0.35f, 0.2f, 0.04f), 0, MB.F.All);
                    mb.Box(Head, new Vector3(0.85f, 1.0f, 3.2f), new Vector3(0.35f, 0.2f, 0.04f), 0, MB.F.All);
                    mb.Box(Tail, new Vector3(-1.0f, 0.9f, -4.31f), new Vector3(0.2f, 0.3f, 0.04f), 0, MB.F.All);
                    mb.Box(Tail, new Vector3(1.0f, 0.9f, -4.31f), new Vector3(0.2f, 0.3f, 0.04f), 0, MB.F.All);
                    return Save(mb, key);
                }
            }
            float wr = kind == VKind.SUV || kind == VKind.Pickup || kind == VKind.OldPickup || kind == VKind.Van || kind == VKind.Ambulance ? 0.38f : 0.33f;
            float wz = L / 2 - (kind == VKind.Hatch ? 0.7f : 0.85f);
            foreach (var sx in new[] { -1f, 1f })
            {
                Wheel(mb, sx * (W / 2 - 0.1f), wz, wr, 0.24f);
                Wheel(mb, sx * (W / 2 - 0.1f), -wz + (kind == VKind.Pickup || kind == VKind.OldPickup ? 0.1f : 0f), wr, 0.24f);
                // wheel arch shadow
                mb.Box(Plastic, new Vector3(sx * (W / 2 + 0.001f), wr + 0.05f, wz), new Vector3(0.002f, wr * 1.4f, wr * 2.3f), 0, sx < 0 ? MB.F.Left : MB.F.Right);
                mb.Box(Plastic, new Vector3(sx * (W / 2 + 0.001f), wr + 0.05f, -wz), new Vector3(0.002f, wr * 1.4f, wr * 2.3f), 0, sx < 0 ? MB.F.Left : MB.F.Right);
                // lights
                mb.Box(Head, new Vector3(sx * (W / 2 - 0.3f), 0.78f, L / 2 - 0.06f), new Vector3(0.42f, 0.14f, 0.1f), 0, MB.F.All);
                mb.Box(Tail, new Vector3(sx * (W / 2 - 0.25f), 0.85f, -L / 2 + 0.04f), new Vector3(0.36f, 0.16f, 0.1f), 0, MB.F.All);
                // mirror
                mb.Box(body, new Vector3(sx * (W / 2 + 0.06f), 1.05f, kind == VKind.Hatch ? 0.95f : 1.05f), new Vector3(0.12f, 0.1f, 0.16f), 0, MB.F.All);
            }
            // bumpers and grille
            mb.Box(Plastic, new Vector3(0, 0.42f, L / 2 - 0.02f), new Vector3(W - 0.05f, 0.18f, 0.1f), 0, MB.F.All);
            mb.Box(Plastic, new Vector3(0, 0.42f, -L / 2 + 0.02f), new Vector3(W - 0.05f, 0.18f, 0.1f), 0, MB.F.All);
            mb.Box(Plastic, new Vector3(0, 0.64f, L / 2 - 0.02f), new Vector3(W * 0.45f, 0.14f, 0.06f), 0, MB.F.All);
            // licence plates
            var plate = Mats.Plain("Plate_WA", new Color(0.9f, 0.92f, 0.95f), 0.4f);
            mb.Box(plate, new Vector3(0, 0.62f, -L / 2 - 0.0f), new Vector3(0.52f, 0.13f, 0.02f), 0, MB.F.All);
            return Save(mb, key);
        }

        static GameObject Save(MB mb, string key)
        {
            var tmp = new GameObject(key);
            var mesh = mb.ToMesh("Vehicle_" + key);
            AssetDatabase.CreateAsset(mesh, Folder + "/Vehicle_" + key + ".asset");
            tmp.AddComponent<MeshFilter>().sharedMesh = mesh;
            tmp.AddComponent<MeshRenderer>().sharedMaterials = MaterialsOf(mb);
            var col = tmp.AddComponent<BoxCollider>();
            col.center = mesh.bounds.center;
            col.size = mesh.bounds.size;
            var prefab = PrefabUtility.SaveAsPrefabAsset(tmp, Folder + "/" + key + ".prefab");
            Object.DestroyImmediate(tmp);
            prefabs[key] = prefab;
            return prefab;
        }

        static Material[] MaterialsOf(MB mb) => mb.Materials;

        public static GameObject Place(VKind kind, Color paint, Vector3 pos, float yaw, Transform parent, string name = null)
        {
            var go = (GameObject)PrefabUtility.InstantiatePrefab(Prefab(kind, paint), parent);
            go.name = name ?? kind.ToString();
            go.transform.SetPositionAndRotation(pos, Quaternion.Euler(0, yaw, 0));
            return go;
        }

        public static readonly Color[] Palette =
        {
            new Color(0.75f, 0.75f, 0.76f), new Color(0.1f, 0.1f, 0.11f), new Color(0.92f, 0.92f, 0.9f), new Color(0.45f, 0.06f, 0.06f),
            new Color(0.12f, 0.2f, 0.36f), new Color(0.4f, 0.42f, 0.44f), new Color(0.25f, 0.32f, 0.22f), new Color(0.6f, 0.5f, 0.36f),
            new Color(0.18f, 0.32f, 0.5f), new Color(0.55f, 0.55f, 0.5f)
        };
    }
}
