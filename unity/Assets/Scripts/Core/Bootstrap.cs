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
            BootGuard.Log("Bootstrap Start");
            GameState.Loading = true;
            GameState.Combatants.Clear();
            GameState.ResetRun();
            GameState.Loading = true;

            GameState.LoadingStep = "Building arena...";
            yield return null;
            BootGuard.Log("BuildArena();"); BuildArena();
            BootGuard.Log("BuildCameraAndLight();"); BuildCameraAndLight();

            GameState.LoadingStep = "Spawning fighters...";
            yield return null;
            BuildPlayer(new Vector3(0f, 0f, -6f));
            BuildMeleeEnemy(new Vector3(-4f, 0f, 1f));
            BuildBoss(new Vector3(3.5f, 0f, 5f));

            GameState.LoadingStep = "Warming audio...";
            yield return null;
            try { Audio.SynthAudio.Play("click", 0f); } catch (System.Exception e) { BootGuard.Log("Audio failed (ignored): "+e.Message); }

            gameObject.AddComponent<PerfOverlay>();
            gameObject.AddComponent<GameUI>();
            GameState.Loading = false;
            BootGuard.Log("Bootstrap done. Camera="+(Camera.main!=null));
            BootGuard.MarkReady();
            StartCoroutine(AutoScreenshotIfRequested());
        }

        // QA hook: -arenaScreenshot <path> captures after 2s then quits.
        // F12 captures to persistentDataPath during normal play.
        private IEnumerator AutoScreenshotIfRequested()
        {
            string[] args = System.Environment.GetCommandLineArgs();
            for (int i = 0; i < args.Length - 1; i++)
            {
                if (args[i] == "-arenaScreenshot")
                {
                    yield return new WaitForSecondsRealtime(2f);
                    yield return new WaitForEndOfFrame();
                    CapturePng(args[i + 1]);
                    yield return new WaitForSecondsRealtime(1f);
                    Debug.Log("[Arena] Screenshot saved: " + args[i + 1]);
                    Application.Quit();
                    yield break;
                }
            }
        }

        private static void CapturePng(string path)
        {
            var cam = Camera.main;
            if (cam == null) { Debug.LogError("[Arena] No camera for screenshot"); return; }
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
            // ImageConversion module is stripped; write binary PPM (P6), flipped rows.
            var pixels = tex.GetPixels32();
            using (var fs = System.IO.File.Create(path))
            {
                var header = System.Text.Encoding.ASCII.GetBytes(
                    "P6\n" + w + " " + h + "\n255\n");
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
            Destroy(tex);
            Destroy(rt);
        }

        private void Update()
        {
            if (Input.GetKeyDown(KeyCode.F12))
            {
                string path = System.IO.Path.Combine(
                    Application.persistentDataPath,
                    "arena-" + System.DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".ppm");
                CapturePng(path);
                Debug.Log("[Arena] Screenshot saved: " + path);
            }
        }

        private void BuildArena()
        {
            // v0.2.0 art pass: dark desaturated floor, circular rim, center
            // emblem, cover blocks, KayKit dungeon props outside the ring.
            var floor = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            floor.name = "ArenaFloor";
            floor.transform.localScale = new Vector3(23f, 0.25f, 23f);
            floor.transform.position = new Vector3(0f, -0.13f, 0f);
            var col = floor.GetComponent<Collider>(); if (col != null) Destroy(col);
            var tex = new Texture2D(128, 128);
            for (int y = 0; y < 128; y++) for (int x = 0; x < 128; x++)
            {
                bool dark = ((x / 16) + (y / 16)) % 2 == 0;
                tex.SetPixel(x, y, dark ? new Color(0.13f,0.14f,0.20f) : new Color(0.17f,0.18f,0.26f));
            }
            tex.Apply(); tex.wrapMode = TextureWrapMode.Repeat;
            var floorMat = PrimitiveFactory.Mat(Color.white);
            floorMat.mainTexture = tex;
            if (floorMat.HasProperty("_BaseMap")) floorMat.SetTexture("_BaseMap", tex);
            floorMat.mainTextureScale = new Vector2(7f, 7f);
            floor.GetComponent<MeshRenderer>().sharedMaterial = floorMat;
            // void outside rim
            var voidPlane = GameObject.CreatePrimitive(PrimitiveType.Plane);
            voidPlane.transform.localScale = new Vector3(14f,1f,14f);
            voidPlane.transform.position = new Vector3(0f,-0.35f,0f);
            var vc = voidPlane.GetComponent<Collider>(); if (vc != null) Destroy(vc);
            voidPlane.GetComponent<MeshRenderer>().sharedMaterial =
                PrimitiveFactory.Mat(new Color(0.05f,0.05f,0.09f));
            // rim ring (gold trim) + center emblem
            Ring(11.4f, 0.35f, new Color(0.85f,0.65f,0.25f));
            Ring(3.2f, 0.22f, new Color(0.20f,0.75f,0.80f));
            Ring(1.1f, 0.18f, new Color(0.85f,0.65f,0.25f));
            // cover blocks (3, mid-value stone)
            foreach (var p in new[]{ new Vector3(-5.5f,0f,3.5f), new Vector3(5.5f,0f,-3.5f), new Vector3(0f,0f,7.5f) })
                PrimitiveFactory.Part(PrimitiveType.Cube, null, p + Vector3.up*0.8f,
                    new Vector3(2.2f,1.6f,1.1f), new Color(0.32f,0.30f,0.42f), "CoverBlock");
            // KayKit props: pillars + torches + banners around rim, gold chest pickup
            for (int i = 0; i < 8; i++)
            {
                float a = i * Mathf.PI / 4f;
                var pos = new Vector3(Mathf.Cos(a)*13.5f, 0f, Mathf.Sin(a)*13.5f);
                ModelFactory.Spawn("pillar_decorated","dungeon_texture", new Color(0.75f,0.75f,0.85f), pos, 5.5f, -a*Mathf.Rad2Deg);
                var tpos = new Vector3(Mathf.Cos(a+0.39f)*12.3f, 0f, Mathf.Sin(a+0.39f)*12.3f);
                var torch = ModelFactory.Spawn("torch_lit","dungeon_texture", Color.white, tpos, 1.6f);
                if (torch != null) ModelFactory.Halo(torch.transform, new Color(1f,0.55f,0.15f), 1.5f, 1.1f);
            }
            ModelFactory.Spawn("banner_blue","dungeon_texture", Color.white, new Vector3(-13.5f,2.2f,0f), 3f, 90f);
            ModelFactory.Spawn("banner_red","dungeon_texture", Color.white, new Vector3(13.5f,2.2f,0f), 3f, -90f);
            ModelFactory.Spawn("barrel_large","dungeon_texture", Color.white, new Vector3(-9f,0f,-8.5f), 1.3f);
            ModelFactory.Spawn("crates_stacked","dungeon_texture", Color.white, new Vector3(9f,0f,8.5f), 1.8f);
            var chest = ModelFactory.Spawn("chest_gold","dungeon_texture", Color.white, new Vector3(7.5f,0f,-7.5f), 1f, -35f);
            if (chest != null) ModelFactory.Halo(chest.transform, new Color(1f,0.8f,0.2f), 0.8f, 1.6f);
            RenderSettings.ambientLight = new Color(0.38f,0.42f,0.58f);
            RenderSettings.fog = true;
            RenderSettings.fogColor = new Color(0.05f,0.05f,0.09f);
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogStartDistance = 30f;
            RenderSettings.fogEndDistance = 65f;
            BuildPostVolume();
        }
        private void Ring(float radius, float width, Color color)
        {
            var ring = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            ring.name = "ArenaRing";
            var c = ring.GetComponent<Collider>(); if (c != null) Destroy(c);
            ring.transform.position = new Vector3(0f, 0.02f, 0f);
            ring.transform.localScale = new Vector3(radius*2f, 0.03f, radius*2f);
            var m = ShaderLib.Clone("ArenaUnlit","Universal Render Pipeline/Unlit");
            color.a = 0.9f; m.color = color;
            ring.GetComponent<MeshRenderer>().sharedMaterial = m;
            var inner = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            var c2 = inner.GetComponent<Collider>(); if (c2 != null) Destroy(c2);
            inner.transform.position = new Vector3(0f, 0.035f, 0f);
            float ir = radius - width;
            inner.transform.localScale = new Vector3(ir*2f, 0.03f, ir*2f);
            inner.GetComponent<MeshRenderer>().sharedMaterial =
                PrimitiveFactory.Mat(new Color(0.15f,0.16f,0.23f));
        }
        private void BuildPostVolume()
        {
            // Bloom only on High (QualityController toggles weight); Low = fake halos.
            var go = new GameObject("PostVolume");
            var vol = go.AddComponent<UnityEngine.Rendering.Volume>();
            vol.isGlobal = true; vol.weight = 0f;
            var profile = ScriptableObject.CreateInstance<UnityEngine.Rendering.VolumeProfile>();
            var bloom = profile.Add<UnityEngine.Rendering.Universal.Bloom>(true);
            bloom.threshold.Override(0.9f); bloom.intensity.Override(0.45f); bloom.scatter.Override(0.6f);
            var grade = profile.Add<UnityEngine.Rendering.Universal.ColorAdjustments>(true);
            grade.contrast.Override(8f); grade.saturation.Override(12f);
            vol.profile = profile;
            UI.QualityController.PostVolume = vol;
        }

        private void BuildCameraAndLight()
        {
            var camGo = new GameObject("Main Camera");
            camGo.tag = "MainCamera";
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.10f, 0.16f, 0.30f);
            cam.fieldOfView = 38f;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 80f;
            camGo.AddComponent<AudioListener>();
            camGo.transform.position = new Vector3(0f, 15.5f, -12f);
            camGo.transform.LookAt(new Vector3(0f, 0.6f, 0.5f));
            var follow = camGo.AddComponent<CameraFollow>();
            follow.Offset = new Vector3(0f, 15.5f, -12f);

            var lightGo = new GameObject("Directional Light");
            var light = lightGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.color = new Color(1f, 0.95f, 0.88f);
            light.intensity = 1.15f;
            light.shadows = LightShadows.Soft;
            lightGo.transform.rotation = Quaternion.Euler(52f, -32f, 0f);
            // No realtime point lights, no volumetrics: GT 440 budget.
        }

        private GameObject Fighter(string name, Vector3 pos, string model, string tex,
            Color tint, Color ringColor, float height, Faction faction, float hp)
        {
            var root = new GameObject(name);
            root.transform.position = pos;
            var bodyRoot = new GameObject("Body");
            bodyRoot.transform.SetParent(root.transform, false);
            var visual = ModelFactory.Spawn(model, tex, tint, Vector3.zero, height);
            if (visual != null)
            {
                visual.transform.SetParent(bodyRoot.transform, false);
                var anim = visual.GetComponentInChildren<Animator>();
                if (anim == null) anim = visual.AddComponent<Animator>();
                anim.applyRootMotion = false;
                var ctrl = Resources.Load<RuntimeAnimatorController>("KayKit/" + model + "Ctrl");
                if (ctrl != null) anim.runtimeAnimatorController = ctrl;
                else BootGuard.Log("ANIM CTRL MISSING KayKit/" + model + "Ctrl");
                root.AddComponent<FighterAnim>().Init(anim);
            }
            else // fallback primitive so gameplay never breaks
            {
                PrimitiveFactory.Part(PrimitiveType.Capsule, bodyRoot.transform,
                    new Vector3(0f,0.95f,0f), new Vector3(0.85f,0.95f,0.85f), tint, "Torso");
            }
            ModelFactory.BlobShadow(root.transform, 0.75f);
            // faction ring: cyan player, red enemy (telegraph hue family)
            var ring = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            var rc = ring.GetComponent<Collider>(); if (rc != null) Destroy(rc);
            ring.transform.SetParent(root.transform, false);
            ring.transform.localPosition = new Vector3(0f,0.05f,0f);
            ring.transform.localScale = new Vector3(1.7f,0.03f,1.7f);
            var rm = ShaderLib.Clone("ArenaUnlit","Universal Render Pipeline/Unlit");
            ringColor.a = 0.85f; rm.color = ringColor;
            ring.GetComponent<MeshRenderer>().sharedMaterial = rm;
            var pivot = new GameObject("WeaponPivot");
            pivot.transform.SetParent(root.transform, false);
            pivot.transform.localPosition = new Vector3(0.45f, 1.35f, 0f);
            PrimitiveFactory.Part(PrimitiveType.Cube, pivot.transform,
                new Vector3(0f,0f,0.75f), new Vector3(0.07f,0.13f,1.5f),
                new Color(0.75f,0.95f,1f), "Blade");
            var health = root.AddComponent<Health>();
            health.MaxHp = hp; health.Hp = hp; health.FactionValue = faction;
            GameState.Combatants.Add(health);
            return root;
        }

        private void BuildPlayer(Vector3 pos)
        {
            var go = Fighter("Player", pos, "Knight", "knight_texture",
                new Color(0.85f,1.05f,1.1f), new Color(0.15f,0.85f,0.95f), 2.05f, Faction.Player, 120f);
            var health = go.GetComponent<Health>();
            health.PostHitInvulnSeconds = 0.8f;
            go.AddComponent<PlayerController>();
            GameState.PlayerTransform = go.transform;
            GameState.PlayerHealth = health;
        }

        private void BuildMeleeEnemy(Vector3 pos)
        {
            var go = Fighter("ArenaBrute", pos, "Skeleton_Warrior", "skeleton_texture",
                new Color(1.1f,0.75f,0.65f), new Color(1f,0.25f,0.15f), 2.2f, Faction.Enemy, 90f);
            go.AddComponent<MeleeEnemy>();
        }

        private void BuildBoss(Vector3 pos)
        {
            var go = Fighter("VesperThorn", pos, "Skeleton_Mage", "skeleton_texture",
                new Color(0.75f,0.55f,1.15f), new Color(1f,0.25f,0.15f), 2.6f, Faction.Enemy, 420f);
            ModelFactory.Halo(go.transform, new Color(0.6f,0.3f,1f), 1.6f, 3.2f);
            // single bone horn, original silhouette
            var horn = PrimitiveFactory.Part(PrimitiveType.Cylinder, go.transform,
                new Vector3(0.18f, 2.85f, 0f), new Vector3(0.10f, 0.55f, 0.10f),
                new Color(0.93f, 0.90f, 0.82f), "BoneHorn");
            horn.transform.localRotation = Quaternion.Euler(0f, 0f, -18f);
            go.AddComponent<BossController>();
        }
    }

    public sealed class CameraFollow : MonoBehaviour
    {
        public Vector3 Offset = new Vector3(0f, 15.5f, -12f);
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
