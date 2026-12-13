// Marker for a point taken from the Spark draft layout (interaction point, spawn, street spot, exit).
// Holds the same kind / locationId / radius so the ported mechanics can find and wire it.
using UnityEngine;

namespace DNWM
{
    public class SparkPoint : MonoBehaviour
    {
        public string kind;
        public string locationId;
        public float radius = 1f;

        void OnDrawGizmos()
        {
            Gizmos.color = kind switch
            {
                "teleport" => new Color(0.2f, 0.8f, 1f, 0.8f),
                "person" => new Color(1f, 0.85f, 0.2f, 0.8f),
                "manhole" => new Color(0.6f, 0.4f, 0.2f, 0.8f),
                "shelter" => new Color(0.3f, 1f, 0.4f, 0.8f),
                "spawn" => new Color(1f, 0.3f, 0.9f, 0.9f),
                _ => new Color(1f, 1f, 1f, 0.6f)
            };
            Gizmos.DrawWireSphere(transform.position, Mathf.Max(0.3f, radius));
        }
    }
}
