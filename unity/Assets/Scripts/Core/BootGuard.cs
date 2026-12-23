using System;
using System.IO;
using UnityEngine;

namespace ArenaBrawler.Core
{
    // First-frame failsafe: runs before scene load, bright clear color,
    // on-screen boot log, boot-log.txt next to exe. Never silent black.
    public sealed class BootGuard : MonoBehaviour
    {
        private static string _logPath;
        private static string _lines = "";
        private static bool _ready;
        private float _start;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
        private static void Init()
        {
            var go = new GameObject("BootGuard");
            DontDestroyOnLoad(go);
            go.AddComponent<BootGuard>();
        }

        public static void Log(string msg)
        {
            string line = "[" + Time.realtimeSinceStartup.ToString("F2") + "s] " + msg;
            _lines += line + "\n";
            if (_lines.Length > 4000) _lines = _lines.Substring(_lines.Length - 4000);
            Debug.Log("[Boot] " + msg);
            try
            {
                if (_logPath == null)
                {
                    string dir = Path.GetDirectoryName(Application.dataPath);
                    _logPath = Path.Combine(dir ?? Application.persistentDataPath, "boot-log.txt");
                }
                File.AppendAllText(_logPath, line + "\n");
            }
            catch { try { File.AppendAllText(Path.Combine(Application.persistentDataPath, "boot-log.txt"), line + "\n"); } catch { } }
        }

        public static void MarkReady() { _ready = true; Log("READY - game running"); }

        private void Awake()
        {
            _start = Time.realtimeSinceStartup;
            Application.logMessageReceived += OnLog;
            try { if (_logPath == null) { string d = Path.GetDirectoryName(Application.dataPath); _logPath = Path.Combine(d ?? Application.persistentDataPath, "boot-log.txt"); } File.WriteAllText(_logPath, "Arena Brawler v0.1.2 boot log\n"); } catch { }
            Log("BootGuard awake. Unity " + Application.unityVersion);
            Log("GPU: " + SystemInfo.graphicsDeviceName + " / " + SystemInfo.graphicsDeviceType + " / " + SystemInfo.graphicsDeviceVersion);
            Log("Screen: " + Screen.width + "x" + Screen.height + " fullscreen=" + Screen.fullScreen);
            // Windowed 1280x720: avoid exclusive-fullscreen black on old GPUs.
            try { UI.QualityController.AutoDetect(); Log("Quality auto: " + UI.QualityController.PresetName + " VRAM=" + SystemInfo.graphicsMemorySize + "MB (F8 cycles Low/Standard/High)"); } catch (Exception e) { Log("SetResolution failed: " + e.Message); }
            // Bright failsafe camera until game camera exists.
            var camGo = new GameObject("BootCamera");
            DontDestroyOnLoad(camGo);
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.10f, 0.25f, 0.45f); // blue, never black
            cam.depth = -100;
            Log("Boot camera up (blue). Waiting for Bootstrap...");
        }

        private void OnLog(string cond, string stack, LogType type)
        {
            if (type == LogType.Exception || type == LogType.Error)
                Log(type + ": " + cond);
        }

        private void OnGUI()
        {
            if (_ready && Time.realtimeSinceStartup - _start > 3f) return;
            GUI.color = new Color(0, 0, 0, 0.55f);
            GUI.Box(new Rect(8, 8, 760, 300), GUIContent.none);
            GUI.color = Color.white;
            var style = new GUIStyle(GUI.skin.label) { fontSize = 16, fontStyle = FontStyle.Bold };
            GUI.Label(new Rect(16, 12, 740, 28), _ready ? "ARENA BRAWLER v0.1.2" : "ARENA BRAWLER v0.1.2 - LOADING (if stuck, send boot-log.txt)", style);
            var small = new GUIStyle(GUI.skin.label) { fontSize = 13 };
            GUI.Label(new Rect(16, 44, 740, 260), _lines, small);
        }
    }
}
