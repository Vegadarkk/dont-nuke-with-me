// Isometric camera: pans with ZQSD/WASD or arrows (physical keys, so AZERTY and QWERTY both work),
// A/E (QWERTY Q/E) rotate, wheel or triggers zoom, DualSense/gamepad: left stick pans, right stick rotates.
// Zoom is clamped between a close "detail" view and a far limit that keeps the frame cost bounded:
// pitch, far clip and shadow distance follow the zoom, and the focus point follows the real terrain height.
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.Rendering.Universal;

namespace DNWM
{
    [ExecuteAlways]
    public class IsoViewCamera : MonoBehaviour
    {
        public Vector3 target = Vector3.zero;
        [Tooltip("Current distance from the focus point, in metres.")]
        public float distance = 45f;
        public float yaw = 45f;
        public float panSpeed = 18f;

        [Header("Zoom limits")]
        [Tooltip("Closest view: street level details (characters, shop fronts).")]
        public float minDistance = 9f;
        [Tooltip("Farthest view: a few blocks around the player. Past this the frame cost grows too fast.")]
        public float maxDistance = 140f;
        public float zoomSmoothing = 10f;

        [Header("Angle follows zoom")]
        public float pitchClose = 36f;
        public float pitchFar = 55f;

        [Header("Cost follows zoom")]
        public float shadowDistanceClose = 60f;
        public float shadowDistanceFar = 220f;
        public LayerMask groundMask = ~0;

        float wantedDistance = -1f;

        public float Pitch => Mathf.Lerp(pitchClose, pitchFar, Mathf.InverseLerp(minDistance, maxDistance, distance));

        public void Apply()
        {
            distance = Mathf.Clamp(distance, minDistance, maxDistance);
            var rot = Quaternion.Euler(Pitch, yaw, 0);
            transform.SetPositionAndRotation(target - rot * Vector3.forward * distance, rot);
            var cam = GetComponent<Camera>();
            if (cam != null)
            {
                cam.nearClipPlane = Mathf.Max(0.1f, distance * 0.02f);
                cam.farClipPlane = distance * 6f + 400f;
            }
            if (UnityEngine.Rendering.GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset urp)
                urp.shadowDistance = Mathf.Lerp(shadowDistanceClose, shadowDistanceFar, Mathf.InverseLerp(minDistance, maxDistance, distance));
        }

        void LateUpdate()
        {
            if (!Application.isPlaying)
            {
                Apply();
                return;
            }
            if (wantedDistance < 0) wantedDistance = distance;
            var kb = Keyboard.current;
            var pad = Gamepad.current;
            Vector2 move = Vector2.zero;
            float rotate = 0, zoom = 0;
            if (kb != null)
            {
                if (kb.wKey.isPressed || kb.upArrowKey.isPressed) move.y += 1;
                if (kb.sKey.isPressed || kb.downArrowKey.isPressed) move.y -= 1;
                if (kb.dKey.isPressed || kb.rightArrowKey.isPressed) move.x += 1;
                if (kb.aKey.isPressed || kb.leftArrowKey.isPressed) move.x -= 1;
                if (kb.qKey.isPressed) rotate -= 1;
                if (kb.eKey.isPressed) rotate += 1;
            }
            if (Mouse.current != null) zoom -= Mouse.current.scroll.ReadValue().y * 0.0015f;
            if (pad != null)
            {
                move += pad.leftStick.ReadValue();
                rotate += pad.rightStick.ReadValue().x;
                zoom += (pad.leftTrigger.ReadValue() - pad.rightTrigger.ReadValue()) * 1.5f * Time.deltaTime;
            }
            var fwd = Quaternion.Euler(0, yaw, 0) * Vector3.forward;
            var right = Quaternion.Euler(0, yaw, 0) * Vector3.right;
            float speed = panSpeed * (distance / 45f);
            target += (fwd * move.y + right * move.x) * speed * Time.deltaTime;
            if (Physics.Raycast(target + Vector3.up * 500f, Vector3.down, out var hit, 1000f, groundMask, QueryTriggerInteraction.Ignore))
                target.y = Mathf.Lerp(target.y, hit.point.y, 1f - Mathf.Exp(-8f * Time.deltaTime));
            yaw += rotate * 90f * Time.deltaTime;
            wantedDistance = Mathf.Clamp(wantedDistance * (1f + zoom), minDistance, maxDistance);
            distance = Mathf.Lerp(distance, wantedDistance, 1f - Mathf.Exp(-zoomSmoothing * Time.deltaTime));
            Apply();
        }
    }
}
