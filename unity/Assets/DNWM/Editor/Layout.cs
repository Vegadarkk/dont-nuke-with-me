// Scene layout exported from the Unity Spark draft (spark/scene/SCENE_LAYOUT.lua -> Data/scene_layout.json).
// Positions are Unity world metres (+y up, +z north, +x east). Read-only data for the map builders.
using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEngine;

namespace DNWM.EditorTools
{
    [Serializable]
    public class LRow
    {
        public string name;
        public float[] pos;
        public float[] rot;
        public float[] scale;
        public float[] size;
        public string kind;
        public string locationId;
        public float radius;
        public string group;
        public int children;

        public Vector3 P => new Vector3(pos[0], pos[1], pos[2]);
        public Vector3 R => new Vector3(rot[0], rot[1], rot[2]);
        public Vector3 S => new Vector3(scale[0], scale[1], scale[2]);
        public bool HasSize => size != null && size.Length == 3;
        public Vector3 Size => HasSize ? new Vector3(size[0], size[1], size[2]) : Vector3.zero;
    }

    [Serializable]
    public class LScene
    {
        public string name;
        public string title;
        public List<LRow> roots;
        public List<LRow> structures;
        public List<LRow> roads;
        public List<LRow> points;
        public List<LRow> spawns;

        public IEnumerable<LRow> All => roots.Concat(structures).Concat(roads).Concat(points).Concat(spawns);

        public LRow Structure(string name, string group = null) =>
            structures.FirstOrDefault(r => r.name == name && (group == null || r.group == group));

        public LRow Point(string locationId) => points.FirstOrDefault(r => r.locationId == locationId);
        public LRow Root(string name) => roots.FirstOrDefault(r => r.name == name);
        public LRow Road(string name) => roads.FirstOrDefault(r => r.name == name);
    }

    [Serializable]
    public class LData
    {
        public List<LScene> scenes;
    }

    public static class Layout
    {
        const string PathJson = "Assets/DNWM/Data/scene_layout.json";
        static LData data;

        public static LScene Scene(string name)
        {
            if (data == null)
            {
                var ta = AssetDatabase.LoadAssetAtPath<TextAsset>(PathJson);
                data = JsonUtility.FromJson<LData>(ta.text);
            }
            return data.scenes.First(s => s.name == name);
        }
    }
}
