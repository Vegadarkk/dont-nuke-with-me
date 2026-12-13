// Mesh builder: accumulates quads, boxes and cylinders per material into one mesh with submeshes.
// UVs are planar projections in metres (walls: along the wall x height; floors: x z), so tiled
// textures keep a real-world scale and stay continuous across pieces of the same building.
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace DNWM.EditorTools
{
    public class MB
    {
        readonly List<Vector3> v = new List<Vector3>();
        readonly List<Vector3> n = new List<Vector3>();
        readonly List<Vector2> uv = new List<Vector2>();
        readonly Dictionary<Material, List<int>> sub = new Dictionary<Material, List<int>>();
        readonly List<Material> order = new List<Material>();

        public Matrix4x4 M = Matrix4x4.identity; // applied to every added vertex
        public Vector2 UvOffset;

        public int VertexCount => v.Count;

        List<int> Tris(Material m)
        {
            if (!sub.TryGetValue(m, out var t))
            {
                t = new List<int>();
                sub[m] = t;
                order.Add(m);
            }
            return t;
        }

        static Vector2 Project(Vector3 p, Vector3 nrm)
        {
            if (Mathf.Abs(nrm.y) > 0.7f) return new Vector2(p.x, p.z);
            var h = Vector3.Cross(Vector3.up, nrm).normalized;
            return new Vector2(Vector3.Dot(p, h), p.y);
        }

        /// <summary>Quad a-b-c-d (clockwise seen from the front). UVs from local planar projection.</summary>
        public void Quad(Material m, Vector3 a, Vector3 b, Vector3 c, Vector3 d)
        {
            a = M.MultiplyPoint3x4(a);
            b = M.MultiplyPoint3x4(b);
            c = M.MultiplyPoint3x4(c);
            d = M.MultiplyPoint3x4(d);
            var nrm = Vector3.Cross(b - a, d - a).normalized;
            if (nrm == Vector3.zero) return;
            int i = v.Count;
            foreach (var p in new[] { a, b, c, d })
            {
                v.Add(p);
                n.Add(nrm);
                uv.Add(Project(p, nrm) + UvOffset);
            }
            var t = Tris(m);
            t.Add(i);
            t.Add(i + 1);
            t.Add(i + 2);
            t.Add(i);
            t.Add(i + 2);
            t.Add(i + 3);
        }

        /// <summary>Quad whose winding is fixed so its normal points along `facing`.</summary>
        public void QuadFacing(Material m, Vector3 a, Vector3 b, Vector3 c, Vector3 d, Vector3 facing)
        {
            var nrm = Vector3.Cross(b - a, d - a);
            if (Vector3.Dot(nrm, facing) >= 0) Quad(m, a, b, c, d);
            else Quad(m, d, c, b, a);
        }

        /// <summary>Quad with explicit 0..1 UVs (signs, decals).</summary>
        public void QuadUV(Material m, Vector3 a, Vector3 b, Vector3 c, Vector3 d, Rect r)
        {
            a = M.MultiplyPoint3x4(a);
            b = M.MultiplyPoint3x4(b);
            c = M.MultiplyPoint3x4(c);
            d = M.MultiplyPoint3x4(d);
            var nrm = Vector3.Cross(b - a, d - a).normalized;
            int i = v.Count;
            v.Add(a); v.Add(b); v.Add(c); v.Add(d);
            for (int k = 0; k < 4; k++) n.Add(nrm);
            uv.Add(new Vector2(r.xMin, r.yMin));
            uv.Add(new Vector2(r.xMin, r.yMax));
            uv.Add(new Vector2(r.xMax, r.yMax));
            uv.Add(new Vector2(r.xMax, r.yMin));
            var t = Tris(m);
            t.Add(i); t.Add(i + 1); t.Add(i + 2);
            t.Add(i); t.Add(i + 2); t.Add(i + 3);
        }

        public void Tri(Material m, Vector3 a, Vector3 b, Vector3 c)
        {
            a = M.MultiplyPoint3x4(a);
            b = M.MultiplyPoint3x4(b);
            c = M.MultiplyPoint3x4(c);
            var nrm = Vector3.Cross(b - a, c - a).normalized;
            int i = v.Count;
            foreach (var p in new[] { a, b, c })
            {
                v.Add(p);
                n.Add(nrm);
                uv.Add(Project(p, nrm) + UvOffset);
            }
            var t = Tris(m);
            t.Add(i); t.Add(i + 1); t.Add(i + 2);
        }

        [System.Flags]
        public enum F { None = 0, Top = 1, Bottom = 2, Front = 4, Back = 8, Left = 16, Right = 32, All = 63, NoBottom = 61 }

        /// <summary>Axis-aligned box (in the builder's frame) from min corner to max corner.</summary>
        public void BoxMinMax(Material m, Vector3 min, Vector3 max, F faces = F.NoBottom) =>
            Box(m, (min + max) * 0.5f, max - min, 0f, faces);

        /// <summary>Box centred at c with size s, rotated yawDeg around its centre. Front = -z.</summary>
        public void Box(Material m, Vector3 c, Vector3 s, float yawDeg = 0f, F faces = F.NoBottom, Material side = null)
        {
            var h = s * 0.5f;
            var q = Quaternion.Euler(0, yawDeg, 0);
            Vector3 P(float x, float y, float z) => c + q * new Vector3(x, y, z);
            var p000 = P(-h.x, -h.y, -h.z); var p100 = P(h.x, -h.y, -h.z);
            var p010 = P(-h.x, h.y, -h.z); var p110 = P(h.x, h.y, -h.z);
            var p001 = P(-h.x, -h.y, h.z); var p101 = P(h.x, -h.y, h.z);
            var p011 = P(-h.x, h.y, h.z); var p111 = P(h.x, h.y, h.z);
            var sm = side ?? m;
            if ((faces & F.Top) != 0) Quad(m, p010, p011, p111, p110);
            if ((faces & F.Bottom) != 0) Quad(m, p001, p000, p100, p101);
            if ((faces & F.Front) != 0) Quad(sm, p000, p010, p110, p100);
            if ((faces & F.Back) != 0) Quad(sm, p101, p111, p011, p001);
            if ((faces & F.Left) != 0) Quad(sm, p001, p011, p010, p000);
            if ((faces & F.Right) != 0) Quad(sm, p100, p110, p111, p101);
        }

        /// <summary>Vertical cylinder (or prism) from base centre b.</summary>
        public void Cylinder(Material m, Vector3 b, float r, float hgt, int seg = 12, bool cap = true, float rTop = -1)
        {
            if (rTop < 0) rTop = r;
            for (int i = 0; i < seg; i++)
            {
                float a0 = i * Mathf.PI * 2 / seg, a1 = (i + 1) * Mathf.PI * 2 / seg;
                var d0 = new Vector3(Mathf.Cos(a0), 0, Mathf.Sin(a0));
                var d1 = new Vector3(Mathf.Cos(a1), 0, Mathf.Sin(a1));
                Quad(m, b + d0 * r, b + d0 * rTop + Vector3.up * hgt, b + d1 * rTop + Vector3.up * hgt, b + d1 * r);
                if (cap)
                    Tri(m, b + Vector3.up * hgt, b + d1 * rTop + Vector3.up * hgt, b + d0 * rTop + Vector3.up * hgt);
            }
        }

        /// <summary>Cylinder between two arbitrary points (pipes, rails, poles).</summary>
        public void Tube(Material m, Vector3 a, Vector3 b, float r, int seg = 8)
        {
            var dir = (b - a).normalized;
            var side = Vector3.Cross(dir, Mathf.Abs(dir.y) > 0.9f ? Vector3.right : Vector3.up).normalized;
            var up = Vector3.Cross(side, dir);
            for (int i = 0; i < seg; i++)
            {
                float a0 = i * Mathf.PI * 2 / seg, a1 = (i + 1) * Mathf.PI * 2 / seg;
                var o0 = (side * Mathf.Cos(a0) + up * Mathf.Sin(a0)) * r;
                var o1 = (side * Mathf.Cos(a1) + up * Mathf.Sin(a1)) * r;
                Quad(m, a + o0, b + o0, b + o1, a + o1);
            }
        }

        public bool Empty => v.Count == 0;
        public Material[] Materials => order.ToArray();

        public Mesh ToMesh(string name)
        {
            var mesh = new Mesh { name = name, indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(v);
            mesh.SetNormals(n);
            mesh.SetUVs(0, uv);
            mesh.subMeshCount = order.Count;
            for (int i = 0; i < order.Count; i++) mesh.SetTriangles(sub[order[i]], i);
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();
            return mesh;
        }

        /// <summary>Create a GameObject (child of parent, at local origin) holding the mesh.</summary>
        public GameObject Build(string name, Transform parent, bool collider = false, bool isStatic = true)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            if (Empty) return go;
            var mesh = ToMesh(name);
            MeshStore.Save(mesh);
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterials = order.ToArray();
            mr.shadowCastingMode = ShadowCastingMode.On;
            if (collider) go.AddComponent<MeshCollider>().sharedMesh = mesh;
            if (isStatic) UnityEditor.GameObjectUtility.SetStaticEditorFlags(go,
                UnityEditor.StaticEditorFlags.BatchingStatic | UnityEditor.StaticEditorFlags.ContributeGI |
                UnityEditor.StaticEditorFlags.OccluderStatic | UnityEditor.StaticEditorFlags.OccludeeStatic |
                UnityEditor.StaticEditorFlags.ReflectionProbeStatic | UnityEditor.StaticEditorFlags.NavigationStatic);
            return go;
        }
    }

    /// <summary>Generated meshes are written as assets so scenes stay small and reload cleanly.</summary>
    public static class MeshStore
    {
        public static string Folder = "Assets/DNWM/Generated/Meshes/City";
        /// <summary>When set, meshes stay in memory (a chunk combiner saves the merged result instead).</summary>
        public static bool Disabled;
        static readonly HashSet<string> used = new HashSet<string>();

        public static void Begin(string folder)
        {
            Folder = folder;
            used.Clear();
            if (UnityEditor.AssetDatabase.IsValidFolder(folder)) UnityEditor.AssetDatabase.DeleteAsset(folder);
            System.IO.Directory.CreateDirectory(folder);
            UnityEditor.AssetDatabase.Refresh();
        }

        public static void Save(Mesh mesh)
        {
            if (Disabled) return;
            var baseName = mesh.name;
            foreach (var c in System.IO.Path.GetInvalidFileNameChars()) baseName = baseName.Replace(c, '_');
            var name = baseName;
            int k = 1;
            while (used.Contains(name)) name = baseName + "_" + (k++);
            used.Add(name);
            UnityEditor.AssetDatabase.CreateAsset(mesh, Folder + "/" + name + ".asset");
        }
    }
}
