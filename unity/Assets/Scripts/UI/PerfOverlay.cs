using ArenaBrawler.Core;
using Unity.Profiling;
using UnityEngine;

namespace ArenaBrawler.UI
{
    // Always-on overlay: FPS, worst frame, CPU/GPU frame, draw calls,
    // triangles, active particles, preset. Flint scores from these numbers.
    public sealed class PerfOverlay : MonoBehaviour
    {
        private float _fpsSmooth;
        private float _worstMs;
        private float _worstResetAt;
        private ProfilerRecorder _drawCalls;
        private ProfilerRecorder _triangles;
        private bool _recordersOn;
        private GUIStyle _style;

        private void OnEnable()
        {
            try
            {
                _drawCalls = ProfilerRecorder.StartNew(ProfilerCategory.Render, "Draw Calls Count");
                _triangles = ProfilerRecorder.StartNew(ProfilerCategory.Render, "Triangles Count");
                _recordersOn = true;
            }
            catch { _recordersOn = false; }
            FrameTimingManager.CaptureFrameTimings();
        }

        private void OnDisable()
        {
            if (_recordersOn) { _drawCalls.Dispose(); _triangles.Dispose(); }
        }

        private void Update()
        {
            float dt = Time.unscaledDeltaTime;
            if (dt > 0f)
            {
                float fps = 1f / dt;
                _fpsSmooth = _fpsSmooth <= 0f ? fps : Mathf.Lerp(_fpsSmooth, fps, 0.08f);
                float ms = dt * 1000f;
                if (ms > _worstMs) _worstMs = ms;
                if (Time.realtimeSinceStartup > _worstResetAt)
                {
                    _worstResetAt = Time.realtimeSinceStartup + 2f;
                    _worstMs = ms;
                }
            }
        }

        private void OnGUI()
        {
            if (_style == null)
            {
                _style = new GUIStyle(GUI.skin.label)
                {
                    fontSize = 15,
                    fontStyle = FontStyle.Bold,
                };
                _style.normal.textColor = Color.white;
            }
            string cpu = "n/a", gpu = "n/a";
            var timings = new FrameTiming[1];
            if (FrameTimingManager.GetLatestTimings(1, timings) > 0)
            {
                cpu = timings[0].cpuFrameTime.ToString("F1");
                gpu = timings[0].gpuFrameTime.ToString("F1");
            }
            string draws = _recordersOn ? _drawCalls.LastValue.ToString() : "n/a";
            string tris = _recordersOn ? (_triangles.LastValue / 1000) + "k" : "n/a";
            string text = string.Format(
                "FPS {0:F0}  worst {1:F1}ms  CPU {2}ms  GPU {3}ms\n" +
                "draws {4}  tris {5}  particles {6}  preset {7}  {8}x{9}",
                _fpsSmooth, _worstMs, cpu, gpu, draws, tris,
                BurstPool.ActiveParticles, QualityController.PresetName,
                Screen.width, Screen.height);
            var rect = new Rect(10, 8, 560, 48);
            GUI.color = new Color(0f, 0f, 0f, 0.55f);
            GUI.Box(rect, GUIContent.none);
            GUI.color = Color.white;
            GUI.Label(new Rect(16, 10, 550, 44), text, _style);
        }
    }

    // Presets that actually change cost: resolution, shadows, particle cap.
    public static class QualityController
    {
        public static string PresetName = "Standard";
        public static bool ShadowsOn = true;

        public static void ApplyLow()
        {
            PresetName = "Low 720p";
            Screen.SetResolution(1280, 720, FullScreenMode.Windowed);
            QualitySettings.shadowDistance = 0f;
            QualitySettings.shadows = ShadowQuality.Disable;
            ShadowsOn = false;
            BurstPool.ParticleCap = 60;
            Application.targetFrameRate = 30;
        }

        public static void ApplyStandard()
        {
            PresetName = "Standard 1080p";
            Screen.SetResolution(1920, 1080, FullScreenMode.Windowed);
            QualitySettings.shadowDistance = 35f;
            QualitySettings.shadows = ShadowQuality.All;
            ShadowsOn = true;
            BurstPool.ParticleCap = 220;
            Application.targetFrameRate = 60;
        }

        public static void ToggleShadows()
        {
            ShadowsOn = !ShadowsOn;
            QualitySettings.shadows = ShadowsOn ? ShadowQuality.All : ShadowQuality.Disable;
            QualitySettings.shadowDistance = ShadowsOn ? 35f : 0f;
        }

        public static void CycleParticles()
        {
            BurstPool.ParticleCap = BurstPool.ParticleCap >= 220 ? 60
                : BurstPool.ParticleCap >= 60 ? 0 : 220;
        }
    }
}
