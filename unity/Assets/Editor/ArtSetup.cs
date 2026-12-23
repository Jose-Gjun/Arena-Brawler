using System.Collections.Generic;
using UnityEditor;
using UnityEditor.Animations;
using UnityEngine;
namespace ArenaBrawler.EditorTools
{
    public static class ArtSetup
    {
        private static readonly string[] Chars = { "Knight", "Skeleton_Warrior", "Skeleton_Mage" };
        private static readonly Dictionary<string, string[]> Map = new Dictionary<string, string[]> {
            { "Idle", new[]{"Idle"} }, { "Run", new[]{"Running_A","Running_B"} },
            { "Attack", new[]{"1H_Melee_Attack_Chop"} },
            { "Attack2", new[]{"1H_Melee_Attack_Slice_Horizontal","1H_Melee_Attack_Slice_Diagonal"} },
            { "Cast", new[]{"Spellcast_Shoot","Spellcasting","1H_Melee_Attack_Stab"} },
            { "Hit", new[]{"Hit_A"} }, { "Death", new[]{"Death_A"} },
            { "Block", new[]{"Block","Blocking"} }, { "Dodge", new[]{"Dodge_Forward"} },
        };
        [MenuItem("Arena/Setup Art v0.2.0")]
        public static void Setup()
        {
            AssetDatabase.Refresh();
            foreach (var guid in AssetDatabase.FindAssets("t:Model", new[]{"Assets/Resources/KayKit"}))
            {
                string path = AssetDatabase.GUIDToAssetPath(guid);
                var imp = AssetImporter.GetAtPath(path) as ModelImporter;
                if (imp == null) continue;
                bool isChar = false; foreach (var c in Chars) if (path.EndsWith(c + ".fbx")) isChar = true;
                imp.animationType = ModelImporterAnimationType.Generic;
                imp.importAnimation = isChar;
                imp.materialImportMode = ModelImporterMaterialImportMode.None;
                imp.SaveAndReimport();
                Debug.Log("[Art] imported " + path + " char=" + isChar);
            }
            foreach (var c in Chars)
            {
                string fbx = "Assets/Resources/KayKit/" + c + ".fbx";
                var clips = new Dictionary<string, AnimationClip>();
                foreach (var o in AssetDatabase.LoadAllAssetsAtPath(fbx))
                {
                    var clip = o as AnimationClip;
                    if (clip != null && !clip.name.StartsWith("__preview")) clips[clip.name] = clip;
                }
                Debug.Log("[Art] " + c + " clips=" + clips.Count);
                string ctrlPath = "Assets/Resources/KayKit/" + c + "Ctrl.controller";
                AssetDatabase.DeleteAsset(ctrlPath);
                var ctrl = AnimatorController.CreateAnimatorControllerAtPath(ctrlPath);
                var sm = ctrl.layers[0].stateMachine;
                foreach (var kv in Map)
                {
                    AnimationClip found = null;
                    foreach (var n in kv.Value) if (clips.TryGetValue(n, out found)) break;
                    if (found == null) { Debug.LogWarning("[Art] " + c + " missing " + kv.Key); continue; }
                    var st = sm.AddState(kv.Key); st.motion = found;
                    if (kv.Key == "Idle") sm.defaultState = st;
                }
            }
            AssetDatabase.SaveAssets(); AssetDatabase.Refresh();
            Debug.Log("[Art] Setup done");
        }
        public static void SetupBatch() { Setup(); }
    }
}
