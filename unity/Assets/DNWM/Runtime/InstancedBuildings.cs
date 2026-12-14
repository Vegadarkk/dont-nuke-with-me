// Draws tens of thousands of small buildings (houses, sheds, garages) and street props as GPU instances of a few
// hundred template meshes. Each instance stores a template, a wall and a roof material, a position, a yaw and a
// footprint scale, packed in one byte array (28 bytes each) so the scene stays small.
//
// Rendering goes through a BatchRendererGroup: every instance matrix lives once in a GPU buffer, and for each view
// (camera or shadow cascade) the culling callback lists the visible instances of each (mesh, submesh, material,
// mesh LOD) as one draw command. That keeps the CPU cost per draw tiny, whereas one Graphics.RenderMeshInstanced
// call per group cost more than the GPU work once wall and roof variety split the groups into a few houses each.
// Culling is done per 200 m chunk; the mesh LOD (Unity mesh LODs, see MeshLodUtility) follows the chunk distance,
// one level coarser for shadows. Materials whose shader has no DOTS instancing variant fall back to
// Graphics.RenderMeshInstanced. Works in edit mode, in play mode and for cameras rendered by script.
using System;
using System.Collections.Generic;
using Unity.Collections;
using Unity.Collections.LowLevel.Unsafe;
using Unity.Jobs;
using UnityEngine;
using UnityEngine.Rendering;

namespace DNWM
{
    [ExecuteAlways]
    public class InstancedBuildings : MonoBehaviour
    {
        [Serializable]
        public class Template
        {
            public Mesh mesh;
            public Material[] materials;
            [Tooltip("Submesh drawn with the per-instance wall material, -1 if none.")]
            public int wallSlot = -1;
            [Tooltip("Submesh drawn with the per-instance roof material, -1 if none.")]
            public int roofSlot = -1;
            [Tooltip("Props: the instance scale applies to all three axes (buildings scale in plan only).")]
            public bool uniformScale;
        }

        public Template[] templates = Array.Empty<Template>();
        public Material[] walls = Array.Empty<Material>();
        public Material[] roofs = Array.Empty<Material>();
        public float chunkSize = 200f;
        [Tooltip("Chunks farther than this from the camera are skipped.")]
        public float maxDistance = 5000f;
        public ShadowCastingMode shadows = ShadowCastingMode.On;
        [Tooltip("Camera distance at which each mesh LOD level starts (level 0 = full detail).")]
        public float[] lodDistances = { 0f, 140f, 280f, 560f };
        [HideInInspector] public byte[] packed = Array.Empty<byte>();

        public const int Stride = 28;
        public int Count => packed.Length / Stride;
        public static int DrawCalls, DrawnInstances; // camera views since the last reset, for profiling

        // a (template, submesh, material) triple: one draw command per visible LOD level and shadow split mask
        struct DrawKey { public int template, submesh, material; public bool brg; }
        // instances of one draw key inside one chunk
        struct Run { public int key, start, count; }
        class Chunk { public Bounds bounds; public Run[] runs; public int[] instances; }

        Chunk[] chunks;
        List<DrawKey> keys;
        List<Material> materials;
        Matrix4x4[] matrices;

        BatchRendererGroup brg;
        GraphicsBuffer instanceBuffer;
        BatchID batch;
        BatchMeshID[] meshIds;
        BatchMaterialID[] materialIds;

        // per-callback scratch: bucket per (key, lod, split mask)
        readonly Dictionary<long, int> bucketOf = new Dictionary<long, int>();
        readonly List<List<int>> buckets = new List<List<int>>();
        readonly List<long> bucketKeys = new List<long>();

        // fallback path (materials without DOTS instancing)
        readonly Plane[] planes = new Plane[6];
        readonly Dictionary<long, List<Matrix4x4>> visible = new Dictionary<long, List<Matrix4x4>>();
        static readonly Matrix4x4[] scratch = new Matrix4x4[1023];
        bool anyFallback;

        // wall and roof material indices share one ushort: low byte wall, high byte roof
        public static void Write(byte[] buf, int i, int template, int wall, int roof, Vector3 pos, float yaw, float sx, float sz)
        {
            int o = i * Stride;
            BitConverter.TryWriteBytes(new Span<byte>(buf, o, 2), (ushort)template);
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 2, 2), (ushort)((wall & 0xff) | (roof & 0xff) << 8));
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 4, 4), pos.x);
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 8, 4), pos.y);
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 12, 4), pos.z);
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 16, 4), yaw);
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 20, 4), sx);
            BitConverter.TryWriteBytes(new Span<byte>(buf, o + 24, 4), sz);
        }

        public void Read(int i, out int template, out int wall, out Vector3 pos, out float yaw, out Vector2 scale)
        {
            int o = i * Stride;
            template = BitConverter.ToUInt16(packed, o);
            wall = BitConverter.ToUInt16(packed, o + 2);
            pos = new Vector3(BitConverter.ToSingle(packed, o + 4), BitConverter.ToSingle(packed, o + 8), BitConverter.ToSingle(packed, o + 12));
            yaw = BitConverter.ToSingle(packed, o + 16);
            scale = new Vector2(BitConverter.ToSingle(packed, o + 20), BitConverter.ToSingle(packed, o + 24));
        }

        public void Rebuild() { Teardown(); if (isActiveAndEnabled) Setup(); }

        void OnEnable() => Setup();
        void OnDisable() => Teardown();
        void OnValidate() { if (isActiveAndEnabled && brg != null) { Teardown(); Setup(); } }

        static bool SupportsDots(Material m)
        {
            if (m == null || m.shader == null) return false;
            foreach (var k in m.shader.keywordSpace.keywordNames) if (k == "DOTS_INSTANCING_ON") return true;
            return false;
        }

        void Setup()
        {
            Teardown();
            Unpack();
            RenderPipelineManager.beginCameraRendering += DrawFallback;
            if (matrices.Length == 0) return;

            brg = new BatchRendererGroup(OnPerformCulling, IntPtr.Zero);
            var all = new Bounds();
            for (int c = 0; c < chunks.Length; c++) { if (c == 0) all = chunks[c].bounds; else all.Encapsulate(chunks[c].bounds); }
            brg.SetGlobalBounds(all);
            meshIds = new BatchMeshID[templates.Length];
            for (int t = 0; t < templates.Length; t++) if (templates[t].mesh) meshIds[t] = brg.RegisterMesh(templates[t].mesh);
            materialIds = new BatchMaterialID[materials.Count];
            for (int m = 0; m < materials.Count; m++) if (SupportsDots(materials[m])) materialIds[m] = brg.RegisterMaterial(materials[m]);

            // raw buffer: 64 zero bytes, then objectToWorld and worldToObject as packed 3x4 matrices
            int n = matrices.Length;
            int o2w = 64, w2o = o2w + n * 48, bytes = w2o + n * 48;
            instanceBuffer = new GraphicsBuffer(GraphicsBuffer.Target.Raw, bytes / 4, 4);
            var data = new float[bytes / 4];
            for (int i = 0; i < n; i++)
            {
                Pack(data, (o2w + i * 48) / 4, matrices[i]);
                Pack(data, (w2o + i * 48) / 4, matrices[i].inverse);
            }
            instanceBuffer.SetData(data);
            var meta = new NativeArray<MetadataValue>(2, Allocator.Temp);
            meta[0] = new MetadataValue { NameID = Shader.PropertyToID("unity_ObjectToWorld"), Value = 0x80000000 | (uint)o2w };
            meta[1] = new MetadataValue { NameID = Shader.PropertyToID("unity_WorldToObject"), Value = 0x80000000 | (uint)w2o };
            batch = brg.AddBatch(meta, instanceBuffer.bufferHandle);
            meta.Dispose();
        }

        static void Pack(float[] d, int o, Matrix4x4 m)
        {
            d[o] = m.m00; d[o + 1] = m.m10; d[o + 2] = m.m20;
            d[o + 3] = m.m01; d[o + 4] = m.m11; d[o + 5] = m.m21;
            d[o + 6] = m.m02; d[o + 7] = m.m12; d[o + 8] = m.m22;
            d[o + 9] = m.m03; d[o + 10] = m.m13; d[o + 11] = m.m23;
        }

        void Teardown()
        {
            RenderPipelineManager.beginCameraRendering -= DrawFallback;
            brg?.Dispose();
            brg = null;
            instanceBuffer?.Release();
            instanceBuffer = null;
            chunks = null;
        }

        void Unpack()
        {
            keys = new List<DrawKey>();
            materials = new List<Material>();
            var keyOf = new Dictionary<(int, int, int), int>();
            var matOf = new Dictionary<Material, int>();
            int MatIndex(Material m)
            {
                if (!matOf.TryGetValue(m, out int i)) { i = materials.Count; materials.Add(m); matOf[m] = i; }
                return i;
            }
            var mats = new List<Matrix4x4>();
            var byChunk = new Dictionary<(int, int), List<(int key, int inst)>>();
            var bounds = new Dictionary<(int, int), Bounds>();
            var local = transform.localToWorldMatrix;
            anyFallback = false;
            for (int i = 0; i < Count; i++)
            {
                Read(i, out int t, out int wr, out var p, out float yaw, out var s);
                if (t >= templates.Length || templates[t].mesh == null) continue;
                var tp = templates[t];
                int wall = wr & 0xff, roof = wr >> 8;
                var m = local * Matrix4x4.TRS(p, Quaternion.Euler(0, yaw, 0), new Vector3(s.x, tp.uniformScale ? s.x : 1, s.y));
                int inst = mats.Count;
                mats.Add(m);
                var ck = ((int)Mathf.Floor(p.x / chunkSize), (int)Mathf.Floor(p.z / chunkSize));
                if (!byChunk.TryGetValue(ck, out var list)) byChunk[ck] = list = new List<(int, int)>();
                for (int sm = 0; sm < tp.mesh.subMeshCount && sm < tp.materials.Length; sm++)
                {
                    var mat = sm == tp.wallSlot && wall < walls.Length ? walls[wall]
                        : sm == tp.roofSlot && roof < roofs.Length ? roofs[roof] : tp.materials[sm];
                    if (mat == null) continue;
                    int mi = MatIndex(mat);
                    if (!keyOf.TryGetValue((t, sm, mi), out int k))
                    {
                        k = keys.Count;
                        bool dots = SupportsDots(mat);
                        anyFallback |= !dots;
                        keys.Add(new DrawKey { template = t, submesh = sm, material = mi, brg = dots });
                        keyOf[(t, sm, mi)] = k;
                    }
                    list.Add((k, inst));
                }
                var b = GeometryUtility.CalculateBounds(BoxCorners(tp.mesh.bounds), m);
                if (bounds.TryGetValue(ck, out var cb)) { cb.Encapsulate(b); bounds[ck] = cb; } else bounds[ck] = b;
            }
            matrices = mats.ToArray();
            var result = new List<Chunk>();
            foreach (var kv in byChunk)
            {
                var l = kv.Value;
                l.Sort((a, b) => a.key != b.key ? a.key.CompareTo(b.key) : a.inst.CompareTo(b.inst));
                var runs = new List<Run>();
                var inst = new int[l.Count];
                for (int i = 0; i < l.Count; i++)
                {
                    inst[i] = l[i].inst;
                    if (runs.Count == 0 || runs[runs.Count - 1].key != l[i].key) runs.Add(new Run { key = l[i].key, start = i, count = 1 });
                    else { var r = runs[runs.Count - 1]; r.count++; runs[runs.Count - 1] = r; }
                }
                result.Add(new Chunk { bounds = bounds[kv.Key], runs = runs.ToArray(), instances = inst });
            }
            chunks = result.ToArray();
        }

        static Vector3[] BoxCorners(Bounds b)
        {
            var c = new Vector3[8];
            for (int i = 0; i < 8; i++)
                c[i] = b.center + Vector3.Scale(b.extents, new Vector3((i & 1) == 0 ? -1 : 1, (i & 2) == 0 ? -1 : 1, (i & 4) == 0 ? -1 : 1));
            return c;
        }

        static bool Inside(NativeArray<Plane> p, int offset, int count, Bounds b)
        {
            for (int i = offset; i < offset + count; i++)
            {
                var n = p[i].normal;
                float r = b.extents.x * Mathf.Abs(n.x) + b.extents.y * Mathf.Abs(n.y) + b.extents.z * Mathf.Abs(n.z);
                if (Vector3.Dot(n, b.center) + p[i].distance + r < 0) return false;
            }
            return true;
        }

        int Lod(float d)
        {
            int lod = 0, max = lodDistances.Length - 1;
            while (lod < max && d >= lodDistances[lod + 1]) lod++;
            return lod;
        }

        unsafe JobHandle OnPerformCulling(BatchRendererGroup group, BatchCullingContext ctx, BatchCullingOutput output, IntPtr user)
        {
            if (chunks == null || (ctx.viewType != BatchCullingViewType.Camera && ctx.viewType != BatchCullingViewType.Light)) return default;
            bool shadow = ctx.viewType == BatchCullingViewType.Light;
            if (shadow && shadows == ShadowCastingMode.Off) return default;
            var camPos = ctx.lodParameters.cameraPosition;
            float maxD2 = maxDistance * maxDistance;
            foreach (var l in buckets) l.Clear();
            bucketOf.Clear();
            bucketKeys.Clear();
            int used = 0, total = 0;
            var splits = ctx.cullingSplits;
            foreach (var c in chunks)
            {
                var b = c.bounds;
                if (b.SqrDistance(camPos) > maxD2) continue;
                if (!shadow) b.Expand(new Vector3(2, 0, 2));
                uint mask = 0;
                for (int s = 0; s < splits.Length && s < 8; s++)
                    if (Inside(ctx.cullingPlanes, splits[s].cullingPlaneOffset, splits[s].cullingPlaneCount, b)) mask |= 1u << s;
                if (mask == 0) continue;
                int lod = Lod(Mathf.Sqrt(c.bounds.SqrDistance(camPos))) + (shadow ? 1 : 0);
                foreach (var r in c.runs)
                {
                    var k = keys[r.key];
                    if (!k.brg) continue;
                    var mesh = templates[k.template].mesh;
                    int l = Mathf.Min(lod, Mathf.Max(0, mesh.lodCount - 1));
                    long bk = ((long)r.key << 16) | ((long)l << 8) | mask;
                    if (!bucketOf.TryGetValue(bk, out int bi))
                    {
                        bi = used++;
                        if (bi == buckets.Count) buckets.Add(new List<int>(64));
                        bucketOf[bk] = bi;
                        bucketKeys.Add(bk);
                    }
                    var list = buckets[bi];
                    for (int i = r.start; i < r.start + r.count; i++) list.Add(c.instances[i]);
                    total += r.count;
                }
            }
            if (used == 0) return default;

            var cmds = (BatchCullingOutputDrawCommands*)output.drawCommands.GetUnsafePtr();
            cmds->drawCommands = (BatchDrawCommand*)UnsafeUtility.Malloc(UnsafeUtility.SizeOf<BatchDrawCommand>() * used, UnsafeUtility.AlignOf<BatchDrawCommand>(), Allocator.TempJob);
            cmds->drawRanges = (BatchDrawRange*)UnsafeUtility.Malloc(UnsafeUtility.SizeOf<BatchDrawRange>(), UnsafeUtility.AlignOf<BatchDrawRange>(), Allocator.TempJob);
            cmds->visibleInstances = (int*)UnsafeUtility.Malloc(4 * total, 4, Allocator.TempJob);
            cmds->drawCommandPickingEntityIds = null;
            cmds->instanceSortingPositions = null;
            cmds->instanceSortingPositionFloatCount = 0;
            cmds->drawCommandCount = used;
            cmds->drawRangeCount = 1;
            cmds->visibleInstanceCount = total;
            int offset = 0;
            for (int i = 0; i < used; i++)
            {
                long bk = bucketKeys[i];
                var k = keys[(int)(bk >> 16)];
                var list = buckets[i];
                for (int j = 0; j < list.Count; j++) cmds->visibleInstances[offset + j] = list[j];
                cmds->drawCommands[i] = new BatchDrawCommand
                {
                    visibleOffset = (uint)offset, visibleCount = (uint)list.Count, batchID = batch,
                    materialID = materialIds[k.material], meshID = meshIds[k.template], submeshIndex = (ushort)k.submesh,
                    activeMeshLod = (ushort)((bk >> 8) & 0xff), splitVisibilityMask = (ushort)(bk & 0xff),
                    flags = BatchDrawCommandFlags.None, sortingPosition = 0
                };
                offset += list.Count;
            }
            cmds->drawRanges[0] = new BatchDrawRange
            {
                drawCommandsType = BatchDrawCommandType.Direct, drawCommandsBegin = 0, drawCommandsCount = (uint)used,
                filterSettings = new BatchFilterSettings
                {
                    renderingLayerMask = 0xffffffff, layer = (byte)gameObject.layer, motionMode = MotionVectorGenerationMode.Camera,
                    shadowCastingMode = shadows, receiveShadows = true, staticShadowCaster = false, allDepthSorted = false
                }
            };
            if (!shadow) { DrawCalls += used; DrawnInstances += total; }
            return default;
        }

        // materials whose shader cannot be drawn by the BatchRendererGroup
        void DrawFallback(ScriptableRenderContext ctx, Camera cam)
        {
            if (!anyFallback || chunks == null || !isActiveAndEnabled || cam.cameraType == CameraType.Preview || cam.cameraType == CameraType.Reflection) return;
            GeometryUtility.CalculateFrustumPlanes(cam, planes);
            var camPos = cam.transform.position;
            float maxD2 = maxDistance * maxDistance;
            foreach (var l in visible.Values) l.Clear();
            var drawBounds = new Bounds(camPos, Vector3.zero);
            bool any = false;
            foreach (var c in chunks)
            {
                var b = c.bounds;
                b.Expand(new Vector3(60, 0, 60)); // let buildings just outside the frame still cast shadows into it
                if (b.SqrDistance(camPos) > maxD2 || !GeometryUtility.TestPlanesAABB(planes, b)) continue;
                if (!any) { drawBounds = b; any = true; } else drawBounds.Encapsulate(b);
                int lod = Lod(Mathf.Sqrt(c.bounds.SqrDistance(camPos)));
                foreach (var r in c.runs)
                {
                    if (keys[r.key].brg) continue;
                    long g = ((long)lod << 32) | (uint)r.key;
                    if (!visible.TryGetValue(g, out var list)) visible[g] = list = new List<Matrix4x4>();
                    for (int i = r.start; i < r.start + r.count; i++) list.Add(matrices[c.instances[i]]);
                }
            }
            if (!any) return;
            foreach (var kv in visible)
            {
                var list = kv.Value;
                if (list.Count == 0) continue;
                var k = keys[(int)(kv.Key & 0xffffffff)];
                var mesh = templates[k.template].mesh;
                var rp = new RenderParams(materials[k.material])
                {
                    camera = cam, worldBounds = drawBounds, shadowCastingMode = shadows, receiveShadows = true, layer = gameObject.layer,
                    forceMeshLod = (short)Mathf.Min((int)(kv.Key >> 32), Mathf.Max(0, mesh.lodCount - 1))
                };
                for (int start = 0; start < list.Count; start += scratch.Length)
                {
                    int n = Mathf.Min(scratch.Length, list.Count - start);
                    list.CopyTo(start, scratch, 0, n);
                    Graphics.RenderMeshInstanced(rp, mesh, k.submesh, scratch, n);
                    DrawCalls++; DrawnInstances += n;
                }
            }
        }
    }
}
