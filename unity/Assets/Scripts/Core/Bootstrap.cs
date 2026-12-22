using System.Collections;
using ArenaBrawler.Boss;
using ArenaBrawler.Enemy;
using ArenaBrawler.Player;
using ArenaBrawler.UI;
using UnityEngine;

namespace ArenaBrawler.Core
{
    // Builds the whole 60-second slice at runtime from primitives.
    // One clean arena, one melee enemy, one boss pattern. No floors/shop yet.
    // Loading feedback: steps shown before first playable frame.
    public sealed class Bootstrap : MonoBehaviour
    {
        private IEnumerator Start()
        {
            GameState.Loading = true;
            GameState.Combatants.Clear();
            GameState.ResetRun();
            GameState.Loading = true;

            GameState.LoadingStep = "Building arena...";
            yield return null;
            BuildArena();
            BuildCameraAndLight();

            GameState.LoadingStep = "Spawning fighters...";
            yield return null;
            BuildPlayer(new Vector3(0f, 0f, -6f));
            BuildMeleeEnemy(new Vector3(-4f, 0f, 1f));
            BuildBoss(new Vector3(3.5f, 0f, 5f));

            GameState.LoadingStep = "Warming audio...";
            yield return null;
            Audio.SynthAudio.Play("click", 0f);

            gameObject.AddComponent<PerfOverlay>();
            gameObject.AddComponent<GameUI>();
            GameState.Loading = false;
        }

        private void BuildArena()
        {
            // floor: one plane, generated checker texture (1 draw call)
            var floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.name = "ArenaFloor";
            floor.transform.localScale = new Vector3(2.4f, 1f, 2.4f); // 24m
            var col = floor.GetComponent<Collider>();
            if (col != null) Destroy(col);
            var tex = new Texture2D(128, 128);
            for (int y = 0; y < 128; y++)
                for (int x = 0; x < 128; x++)
                {
                    bool dark = ((x / 16) + (y / 16)) % 2 == 0;
                    tex.SetPixel(x, y, dark
                        ? new Color(0.16f, 0.18f, 0.28f)
                        : new Color(0.20f, 0.23f, 0.35f));
                }
            tex.Apply();
            tex.wrapMode = TextureWrapMode.Repeat;
            var floorMat = PrimitiveFactory.Mat(Color.white);
            floorMat.mainTexture = tex;
            if (floorMat.HasProperty("_BaseMap")) floorMat.SetTexture("_BaseMap", tex);
            floorMat.mainTextureScale = new Vector2(6f, 6f);
            floor.GetComponent<MeshRenderer>().sharedMaterial = floorMat;

            var wallColor = new Color(0.30f, 0.26f, 0.42f);
            PrimitiveFactory.Part(PrimitiveType.Cube, null, new Vector3(0f, 1f, 11.4f),
                new Vector3(24f, 2f, 0.8f), wallColor, "WallNorth");
            PrimitiveFactory.Part(PrimitiveType.Cube, null, new Vector3(0f, 1f, -11.4f),
                new Vector3(24f, 2f, 0.8f), wallColor, "WallSouth");
            PrimitiveFactory.Part(PrimitiveType.Cube, null, new Vector3(11.4f, 1f, 0f),
                new Vector3(0.8f, 2f, 24f), wallColor, "WallEast");
            PrimitiveFactory.Part(PrimitiveType.Cube, null, new Vector3(-11.4f, 1f, 0f),
                new Vector3(0.8f, 2f, 24f), wallColor, "WallWest");
            var pillarColor = new Color(0.45f, 0.38f, 0.60f);
            foreach (var p in new[] {
                new Vector3(-8f, 0f, -8f), new Vector3(8f, 0f, -8f),
                new Vector3(-8f, 0f, 8f), new Vector3(8f, 0f, 8f) })
            {
                PrimitiveFactory.Part(PrimitiveType.Cylinder, null, p + Vector3.up * 1.6f,
                    new Vector3(0.9f, 3.2f, 0.9f), pillarColor, "Pillar");
            }
            RenderSettings.ambientLight = new Color(0.45f, 0.48f, 0.60f);
            RenderSettings.fog = false;
        }

        private void BuildCameraAndLight()
        {
            var camGo = new GameObject("Main Camera");
            camGo.tag = "MainCamera";
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.05f, 0.06f, 0.11f);
            cam.fieldOfView = 42f;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 80f;
            camGo.AddComponent<AudioListener>();
            var follow = camGo.AddComponent<CameraFollow>();
            follow.Offset = new Vector3(0f, 17f, -11.5f);

            var lightGo = new GameObject("Directional Light");
            var light = lightGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.color = new Color(1f, 0.95f, 0.88f);
            light.intensity = 1.15f;
            light.shadows = LightShadows.Soft;
            lightGo.transform.rotation = Quaternion.Euler(52f, -32f, 0f);
            // No realtime point lights, no volumetrics: GT 440 budget.
        }

        private GameObject Fighter(string name, Vector3 pos, Color body, Color accent,
            float scale, Faction faction, float hp)
        {
            var root = new GameObject(name);
            root.transform.position = pos;
            var bodyRoot = new GameObject("Body");
            bodyRoot.transform.SetParent(root.transform, false);
            PrimitiveFactory.Part(PrimitiveType.Capsule, bodyRoot.transform,
                new Vector3(0f, 0.95f, 0f), new Vector3(0.85f, 0.95f, 0.85f) * scale,
                body, "Torso");
            PrimitiveFactory.Part(PrimitiveType.Sphere, bodyRoot.transform,
                new Vector3(0f, 1.95f, 0f), Vector3.one * 0.55f * scale,
                new Color(0.96f, 0.82f, 0.68f), "Head");
            PrimitiveFactory.Part(PrimitiveType.Cube, bodyRoot.transform,
                new Vector3(0f, 1.25f, -0.42f), new Vector3(0.8f, 1.3f, 0.12f) * scale,
                accent, "Cloak");
            var pivot = new GameObject("WeaponPivot");
            pivot.transform.SetParent(root.transform, false);
            pivot.transform.localPosition = new Vector3(0.45f, 1.35f, 0f);
            PrimitiveFactory.Part(PrimitiveType.Cube, pivot.transform,
                new Vector3(0f, 0f, 0.75f), new Vector3(0.09f, 0.16f, 1.5f) * scale,
                new Color(0.92f, 0.94f, 1f), "Blade");
            var health = root.AddComponent<Health>();
            health.MaxHp = hp;
            health.Hp = hp;
            health.FactionValue = faction;
            GameState.Combatants.Add(health);
            return root;
        }

        private void BuildPlayer(Vector3 pos)
        {
            var go = Fighter("Player", pos, new Color(0.10f, 0.65f, 0.70f),
                new Color(0.05f, 0.45f, 0.50f), 1f, Faction.Player, 120f);
            var health = go.GetComponent<Health>();
            health.PostHitInvulnSeconds = 0.8f;
            go.AddComponent<PlayerController>();
            GameState.PlayerTransform = go.transform;
            GameState.PlayerHealth = health;
        }

        private void BuildMeleeEnemy(Vector3 pos)
        {
            var go = Fighter("ArenaBrute", pos, new Color(0.75f, 0.30f, 0.22f),
                new Color(0.45f, 0.16f, 0.12f), 1.15f, Faction.Enemy, 90f);
            go.AddComponent<MeleeEnemy>();
        }

        private void BuildBoss(Vector3 pos)
        {
            var go = Fighter("VesperThorn", pos, new Color(0.42f, 0.22f, 0.55f),
                new Color(0.93f, 0.90f, 0.82f), 1.05f, Faction.Enemy, 420f);
            // single bone horn, original silhouette
            var horn = PrimitiveFactory.Part(PrimitiveType.Cylinder, go.transform,
                new Vector3(0.18f, 2.45f, 0f), new Vector3(0.10f, 0.55f, 0.10f),
                new Color(0.93f, 0.90f, 0.82f), "BoneHorn");
            horn.transform.localRotation = Quaternion.Euler(0f, 0f, -18f);
            go.AddComponent<BossController>();
        }
    }

    public sealed class CameraFollow : MonoBehaviour
    {
        public Vector3 Offset = new Vector3(0f, 17f, -11.5f);
        private void LateUpdate()
        {
            var target = GameState.PlayerTransform;
            Vector3 focus = target != null ? target.position : Vector3.zero;
            // soft arena framing: mostly fixed, slight follow for feel
            Vector3 desired = focus * 0.35f + Offset;
            transform.position = Vector3.Lerp(transform.position, desired,
                1f - Mathf.Exp(-6f * Time.deltaTime));
            transform.LookAt(focus * 0.35f + new Vector3(0f, 0.6f, 0.5f));
        }
    }
}
