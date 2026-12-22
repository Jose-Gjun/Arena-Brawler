using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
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
            if (GraphicsSettings.defaultRenderPipeline != asset)
            {
                GraphicsSettings.defaultRenderPipeline = asset;
                Debug.Log("[Arena] URP assigned as default render pipeline.");
            }
            for (int i = 0; i < QualitySettings.names.Length; i++)
                QualitySettings.SetQualityLevel(i, false);
        }

        [MenuItem("Arena/Build Windows 64-bit Exe")]
        public static void BuildWindows()
        {
            EnsureUrp();
            string outDir = Path.Combine(Directory.GetCurrentDirectory(), "Builds/Windows");
            Directory.CreateDirectory(outDir);
            var options = new BuildPlayerOptions
            {
                scenes = new[] { "Assets/Scenes/ArenaSlice.unity" },
                locationPathName = Path.Combine(outDir, "ArenaBrawler.exe"),
                target = BuildTarget.StandaloneWindows64,
                options = BuildOptions.None,
            };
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
    }
}
