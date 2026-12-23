using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace ArenaBrawler.EditorTools
{
    // First-open setup: create URP pipeline asset (no HDRP), assign it,
    // Low/Standard quality levels, scene in build settings.
    [InitializeOnLoad]
    public static class AutoSetup
    {
        static AutoSetup()
        {
            EditorApplication.delayCall += EnsureUrp;
        }

        [MenuItem("Arena/Setup URP + Quality")]
        public static void EnsureUrp()
        {
            const string dir = "Assets/Settings";
            const string assetPath = dir + "/ArenaUrpAsset.asset";
            var asset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(assetPath);
            if (asset == null)
            {
                if (!AssetDatabase.IsValidFolder(dir))
                    AssetDatabase.CreateFolder("Assets", "Settings");
                asset = UniversalRenderPipelineAsset.Create();
                // GT 440 budget: no HDR, no MSAA on asset, 1 shadow cascade feel
                asset.supportsHDR = false;
                asset.msaaSampleCount = 1;
                asset.shadowDistance = 35f;
                asset.shadowCascadeCount = 2;
                AssetDatabase.CreateAsset(asset, assetPath);
                AssetDatabase.SaveAssets();
                Debug.Log("[Arena] Created URP asset at " + assetPath);
            }
            // UniversalRenderPipelineAsset.Create() leaves renderer list empty
            // (log: "Default Renderer is missing") — create + assign renderer data.
            const string rendererPath = dir + "/ArenaRendererData.asset";
            var renderer = AssetDatabase.LoadAssetAtPath<UniversalRendererData>(rendererPath);
            if (renderer == null)
            {
                renderer = ScriptableObject.CreateInstance<UniversalRendererData>();
                renderer.name = "ArenaRendererData";
                AssetDatabase.CreateAsset(renderer, rendererPath);
                AssetDatabase.SaveAssets();
                Debug.Log("[Arena] Created renderer data at " + rendererPath);
            }
            var so = new SerializedObject(asset);
            var list = so.FindProperty("m_RendererDataList");
            if (list != null && (list.arraySize == 0 ||
                list.GetArrayElementAtIndex(0).objectReferenceValue == null))
            {
                list.arraySize = 1;
                list.GetArrayElementAtIndex(0).objectReferenceValue = renderer;
                so.FindProperty("m_DefaultRendererIndex").intValue = 0;
                so.ApplyModifiedPropertiesWithoutUndo();
                EditorUtility.SetDirty(asset);
                AssetDatabase.SaveAssets();
                Debug.Log("[Arena] Renderer data assigned to URP asset.");
            }
            if (GraphicsSettings.defaultRenderPipeline != asset)
            {
                GraphicsSettings.defaultRenderPipeline = asset;
                Debug.Log("[Arena] URP assigned as default render pipeline.");
            }
            for (int i = 0; i < QualitySettings.names.Length; i++)
                QualitySettings.SetQualityLevel(i, false);
        }


        // v0.1.2: real material assets in Resources so URP shaders ship in
        // player builds (Shader.Find alone gets stripped -> null crash).
        public static void EnsureMaterials()
        {
            const string dir = "Assets/Resources";
            if (!AssetDatabase.IsValidFolder(dir)) AssetDatabase.CreateFolder("Assets", "Resources");
            var defs = new[] {
                new[]{"ArenaLit","Universal Render Pipeline/Lit"},
                new[]{"ArenaUnlit","Universal Render Pipeline/Unlit"},
                new[]{"ArenaParticles","Universal Render Pipeline/Particles/Unlit"},
            };
            foreach (var d in defs)
            {
                string path = dir + "/" + d[0] + ".mat";
                if (AssetDatabase.LoadAssetAtPath<Material>(path) != null) continue;
                var sh = Shader.Find(d[1]);
                if (sh == null) throw new System.Exception("Shader not found in editor: " + d[1]);
                AssetDatabase.CreateAsset(new Material(sh), path);
                Debug.Log("[Arena] Created material " + path + " shader=" + d[1]);
            }
            // Always Included Shaders belt-and-braces
            var gs = AssetDatabase.LoadAssetAtPath<Object>("ProjectSettings/GraphicsSettings.asset");
            if (gs != null)
            {
                var so = new SerializedObject(gs);
                var list = so.FindProperty("m_AlwaysIncludedShaders");
                if (list != null)
                {
                    foreach (var d in defs)
                    {
                        var sh = Shader.Find(d[1]); bool found=false;
                        for(int i=0;i<list.arraySize;i++) if(list.GetArrayElementAtIndex(i).objectReferenceValue==sh) found=true;
                        if(!found){ list.arraySize++; list.GetArrayElementAtIndex(list.arraySize-1).objectReferenceValue=sh; }
                    }
                    so.ApplyModifiedPropertiesWithoutUndo();
                }
            }
            AssetDatabase.SaveAssets();
        }

        [MenuItem("Arena/Build Windows 64-bit Exe")]
        public static void BuildWindows()
        {
            EnsureUrp();
            EnsureMaterials();
            string outDir = Path.GetFullPath(Path.Combine(Application.dataPath, "../Builds/Windows"));
            Directory.CreateDirectory(outDir);
            var options = new BuildPlayerOptions
            {
                scenes = new[] { "Assets/Scenes/ArenaSlice.unity" },
                locationPathName = Path.Combine(outDir, "ArenaBrawler.exe"),
                target = BuildTarget.StandaloneWindows64,
                options = BuildOptions.None,
            };
            PlayerSettings.SetGraphicsAPIs(BuildTarget.StandaloneWindows64, new[]{ UnityEngine.Rendering.GraphicsDeviceType.Direct3D11 });
            PlayerSettings.SetScriptingBackend(
                NamedBuildTarget.Standalone, ScriptingImplementation.Mono2x);
            BuildReport report = BuildPipeline.BuildPlayer(options);
            Debug.Log("[Arena] Windows build: " + report.summary.result +
                " size=" + report.summary.totalSize +
                " errors=" + report.summary.totalErrors);
            if (report.summary.result != BuildResult.Succeeded)
                throw new System.Exception("Windows build failed: " + report.summary.result);
        }

        // Batch entry: Unity -batchmode -executeMethod ArenaBrawler.EditorTools.AutoSetup.BuildWindowsBatch
        public static void BuildWindowsBatch()
        {
            BuildWindows();
        }

        // QA only: Linux player for Xvfb screenshot verification on Clint VM.
        public static void BuildLinuxBatch()
        {
            EnsureUrp();
            EnsureMaterials();
            string outDir = Path.GetFullPath(Path.Combine(Application.dataPath, "../Builds/Linux"));
            Directory.CreateDirectory(outDir);
            var options = new BuildPlayerOptions
            {
                scenes = new[] { "Assets/Scenes/ArenaSlice.unity" },
                locationPathName = Path.Combine(outDir, "ArenaBrawler"),
                target = BuildTarget.StandaloneLinux64,
                options = BuildOptions.None,
            };
            BuildReport report = BuildPipeline.BuildPlayer(options);
            Debug.Log("[Arena] Linux build: " + report.summary.result +
                " size=" + report.summary.totalSize +
                " errors=" + report.summary.totalErrors);
            if (report.summary.result != BuildResult.Succeeded)
                throw new System.Exception("Linux build failed: " + report.summary.result);
        }
        // QA screenshot: enter play mode, wait frames, render camera to PPM.
        private static int _shotFrames;
        public static void ScreenshotBatch()
        {
            EnsureUrp();
            EditorSceneManager.OpenScene("Assets/Scenes/ArenaSlice.unity");
            _shotFrames = 0;
            EditorApplication.update += ShotUpdate;
            EditorApplication.EnterPlaymode();
        }
        private static void ShotUpdate()
        {
            if (!EditorApplication.isPlaying) return;
            _shotFrames++;
            if (_shotFrames < 240) return;
            EditorApplication.update -= ShotUpdate;
            string path = "/tmp/arena-unity-screenshot.ppm";
            var cam = Camera.main;
            if (cam == null) { Debug.LogError("[Arena] Screenshot: no camera"); EditorApplication.Exit(2); return; }
            int w = 1280, h = 720;
            var rt = new RenderTexture(w, h, 24);
            var prevTarget = cam.targetTexture;
            var prevActive = RenderTexture.active;
            cam.targetTexture = rt;
            cam.Render();
            RenderTexture.active = rt;
            var tex = new Texture2D(w, h, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, w, h), 0, 0);
            tex.Apply();
            cam.targetTexture = prevTarget;
            RenderTexture.active = prevActive;
            var pixels = tex.GetPixels32();
            using (var fs = File.Create(path))
            {
                var header = System.Text.Encoding.ASCII.GetBytes("P6\n" + w + " " + h + "\n255\n");
                fs.Write(header, 0, header.Length);
                var row = new byte[w * 3];
                for (int y = h - 1; y >= 0; y--)
                {
                    for (int x = 0; x < w; x++)
                    {
                        var c = pixels[y * w + x];
                        row[x * 3] = c.r; row[x * 3 + 1] = c.g; row[x * 3 + 2] = c.b;
                    }
                    fs.Write(row, 0, row.Length);
                }
            }
            Debug.Log("[Arena] Screenshot saved: " + path);
            EditorApplication.Exit(0);
        }

    }
}