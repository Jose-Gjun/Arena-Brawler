using System.Collections.Generic;
using UnityEngine;

namespace ArenaBrawler.Core
{
    public enum Faction { Player, Enemy }

    // Materials ship as Resources assets so URP shaders are never stripped
    // from player builds (v0.1.1 crash: Shader.Find returned null in exe).
    public static class ShaderLib
    {
        public static Material Clone(string resource, params string[] shaderNames)
        {
            var asset = Resources.Load<Material>(resource);
            if (asset != null) return new Material(asset);
            foreach (var n in shaderNames)
            {
                var sh = Shader.Find(n);
                if (sh != null) { BootGuard.Log("ShaderLib: Resources/" + resource + " missing, using Shader.Find " + n); return new Material(sh); }
            }
            BootGuard.Log("ShaderLib ERROR: no shader for " + resource + " (" + string.Join(",", shaderNames) + "), using magenta fallback");
            var fb = Shader.Find("Hidden/InternalErrorShader");
            return fb != null ? new Material(fb) : new Material(Shader.Find("Sprites/Default"));
        }
    }


    public interface IDamageable
    {
        Faction Faction { get; }
        Vector3 Position { get; }
        bool Alive { get; }
        void TakeDamage(float amount, Vector3 fromPos, float knockback);
    }

    public sealed class Health : MonoBehaviour, IDamageable
    {
        public float MaxHp = 100f;
        public float Hp;
        public Faction FactionValue = Faction.Enemy;
        public float PostHitInvulnSeconds = 0f; // player: 0.8
        private float _invulnUntil;
        public System.Action<Health, float> OnDamaged;
        public System.Action<Health> OnDied;

        public Faction Faction { get { return FactionValue; } }
        public Vector3 Position { get { return transform.position; } }
        public bool Alive { get { return Hp > 0f; } }
        public bool Invulnerable { get { return Time.time < _invulnUntil; } }
        public void GrantInvuln(float seconds)
        {
            _invulnUntil = Mathf.Max(_invulnUntil, Time.time + seconds);
        }

        private void Awake() { Hp = MaxHp; }

        public void TakeDamage(float amount, Vector3 fromPos, float knockback)
        {
            if (!Alive || Invulnerable || GameState.Paused) return;
            Hp = Mathf.Max(0f, Hp - amount);
            if (PostHitInvulnSeconds > 0f) GrantInvuln(PostHitInvulnSeconds);
            DamageNumbers.Show(transform.position + Vector3.up * 1.8f,
                Mathf.RoundToInt(amount).ToString(),
                FactionValue == Faction.Player ? Color.red : Color.white);
            if (OnDamaged != null) OnDamaged(this, amount);
            if (Hp <= 0f && OnDied != null) OnDied(this);
        }

        public void Heal(float amount) { Hp = Mathf.Min(MaxHp, Hp + amount); }
        public void ResetFull() { Hp = MaxHp; _invulnUntil = 0f; }
    }

    public static class GameState
    {
        public static bool Paused;
        public static bool PlayerDead;
        public static float DeathAt;
        public static string KillerName = "";
        public static bool Loading = true;
        public static string LoadingStep = "Loading...";
        public static readonly List<IDamageable> Combatants = new List<IDamageable>();
        public static Transform PlayerTransform;
        public static Health PlayerHealth;
        public static Health BossHealth;
        public static string BossName = "";
        public static int Kills;

        public static void ResetRun()
        {
            Paused = false; PlayerDead = false; KillerName = ""; Kills = 0;
            Time.timeScale = 1f;
        }
    }

    public sealed class HitStop : MonoBehaviour
    {
        private static HitStop _instance;
        private float _restoreAt;
        private bool _active;

        public static void Kick(float seconds)
        {
            if (_instance == null)
            {
                var go = new GameObject("HitStop");
                _instance = go.AddComponent<HitStop>();
            }
            _instance._active = true;
            _instance._restoreAt = Time.realtimeSinceStartup + seconds;
            Time.timeScale = 0.05f;
        }

        private void Update()
        {
            if (_active && Time.realtimeSinceStartup >= _restoreAt)
            {
                _active = false;
                if (!GameState.Paused) Time.timeScale = 1f;
            }
        }
    }

    // Simple pooled burst particles with a hard cap (settings actually change cost).
    public sealed class BurstPool : MonoBehaviour
    {
        private static BurstPool _instance;
        private readonly List<ParticleSystem> _systems = new List<ParticleSystem>();
        private int _next;
        public static int ParticleCap = 220; // Low preset lowers this
        public static int ActiveParticles;

        public static void Burst(Vector3 pos, Color color, int count, float speed = 4f)
        {
            if (_instance == null)
            {
                var go = new GameObject("BurstPool");
                _instance = go.AddComponent<BurstPool>();
                _instance.Build();
            }
            count = Mathf.Min(count, ParticleCap);
            if (count <= 0) return;
            var ps = _instance._systems[_instance._next];
            _instance._next = (_instance._next + 1) % _instance._systems.Count;
            ps.transform.position = pos;
            var main = ps.main;
            main.startColor = color;
            main.startSpeed = speed;
            ps.Emit(count);
        }

        private void Build()
        {
            var mat = ShaderLib.Clone("ArenaParticles", "Universal Render Pipeline/Particles/Unlit", "Particles/Standard Unlit", "Sprites/Default");
            for (int i = 0; i < 16; i++)
            {
                var go = new GameObject("Burst" + i);
                go.transform.SetParent(transform);
                var ps = go.AddComponent<ParticleSystem>();
                var main = ps.main;
                main.duration = 0.5f;
                main.loop = false;
                main.startLifetime = 0.45f;
                main.startSize = 0.12f;
                main.maxParticles = 300;
                main.simulationSpace = ParticleSystemSimulationSpace.World;
                var emission = ps.emission;
                emission.enabled = false;
                var shape = ps.shape;
                shape.shapeType = ParticleSystemShapeType.Sphere;
                shape.radius = 0.2f;
                var renderer = ps.GetComponent<ParticleSystemRenderer>();
                renderer.material = mat;
                renderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                renderer.receiveShadows = false;
                _systems.Add(ps);
            }
        }

        private void Update()
        {
            int total = 0;
            for (int i = 0; i < _systems.Count; i++) total += _systems[i].particleCount;
            ActiveParticles = total;
        }
    }

    public static class DamageNumbers
    {
        public struct Entry { public Vector3 World; public string Text; public Color Color; public float Born; }
        public static readonly List<Entry> Entries = new List<Entry>();
        public static void Show(Vector3 world, string text, Color color)
        {
            if (Entries.Count > 40) Entries.RemoveAt(0);
            Entries.Add(new Entry { World = world, Text = text, Color = color, Born = Time.time });
        }
    }

    // Exact-area telegraph meshes. Geometry params == damage params.
    public static class Telegraph
    {
        private static Material _mat;

        private static Material Mat()
        {
            if (_mat == null)
            {
                _mat = ShaderLib.Clone("ArenaUnlit", "Universal Render Pipeline/Unlit", "Unlit/Color");
                _mat.color = new Color(1f, 0.25f, 0.15f, 0.55f);
                _mat.SetFloat("_Surface", 1f); // transparent if URP
                _mat.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
                _mat.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
                _mat.SetInt("_ZWrite", 0);
                _mat.renderQueue = 3000;
            }
            return _mat;
        }

        public static GameObject Sector(float range, float halfAngleDeg, Color color)
        {
            const int steps = 24;
            var verts = new List<Vector3> { Vector3.zero };
            var tris = new List<int>();
            for (int i = 0; i <= steps; i++)
            {
                float a = Mathf.Deg2Rad * Mathf.Lerp(-halfAngleDeg, halfAngleDeg, i / (float)steps);
                verts.Add(new Vector3(Mathf.Sin(a) * range, 0f, Mathf.Cos(a) * range));
                if (i > 0) { tris.Add(0); tris.Add(i); tris.Add(i + 1); }
            }
            return MakeMesh(verts, tris, color, "TelegraphSector");
        }

        public static GameObject Rect(float length, float halfWidth, Color color)
        {
            var verts = new List<Vector3>
            {
                new Vector3(-halfWidth, 0f, 0f), new Vector3(halfWidth, 0f, 0f),
                new Vector3(halfWidth, 0f, length), new Vector3(-halfWidth, 0f, length),
            };
            var tris = new List<int> { 0, 2, 1, 0, 3, 2 };
            return MakeMesh(verts, tris, color, "TelegraphRect");
        }

        private static GameObject MakeMesh(List<Vector3> verts, List<int> tris, Color color, string name)
        {
            var go = new GameObject(name);
            var mf = go.AddComponent<MeshFilter>();
            var mesh = new Mesh();
            mesh.SetVertices(verts);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateNormals();
            mf.sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            var mat = new Material(Mat());
            mat.color = color;
            mr.sharedMaterial = mat;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = false;
            go.SetActive(false);
            return go;
        }
    }

    public static class PrimitiveFactory
    {
        public static Material Mat(Color color)
        {
            var m = ShaderLib.Clone("ArenaLit", "Universal Render Pipeline/Lit", "Standard");
            m.color = color;
            if (m.HasProperty("_BaseColor")) m.SetColor("_BaseColor", color);
            m.SetFloat("_Smoothness", 0.25f);
            return m;
        }

        public static GameObject Part(PrimitiveType type, Transform parent, Vector3 localPos,
            Vector3 scale, Color color, string name)
        {
            var go = GameObject.CreatePrimitive(type);
            go.name = name;
            var col = go.GetComponent<Collider>();
            if (col != null) Object.Destroy(col);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPos;
            go.transform.localScale = scale;
            go.GetComponent<MeshRenderer>().sharedMaterial = Mat(color);
            return go;
        }
    }
}
