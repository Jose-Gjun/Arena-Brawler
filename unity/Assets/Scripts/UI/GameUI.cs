using ArenaBrawler.Audio;
using ArenaBrawler.Core;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace ArenaBrawler.UI
{
    // IMGUI: no font assets, ASCII only (no tofu), no click-through surprises.
    public sealed class GameUI : MonoBehaviour
    {
        private GUIStyle _big, _mid, _small;
        public const float DeathInputDelay = 1.4f;

        private void EnsureStyles()
        {
            if (_big != null) return;
            _big = new GUIStyle(GUI.skin.label)
            { fontSize = 40, fontStyle = FontStyle.Bold, alignment = TextAnchor.MiddleCenter };
            _big.normal.textColor = Color.white;
            _mid = new GUIStyle(GUI.skin.label)
            { fontSize = 20, fontStyle = FontStyle.Bold, alignment = TextAnchor.MiddleCenter };
            _mid.normal.textColor = Color.white;
            _small = new GUIStyle(GUI.skin.label)
            { fontSize = 15, alignment = TextAnchor.MiddleCenter };
            _small.normal.textColor = new Color(0.85f, 0.9f, 1f);
        }

        private void Update()
        {
            if (Input.GetKeyDown(KeyCode.Escape) || Input.GetKeyDown(KeyCode.P))
            {
                if (!GameState.PlayerDead && !GameState.Loading)
                {
                    GameState.Paused = !GameState.Paused;
                    Time.timeScale = GameState.Paused ? 0f : 1f;
                    SynthAudio.Play("click");
                }
            }
            if (Input.GetKeyDown(KeyCode.F6)) QualityController.ToggleShadows();
            if (Input.GetKeyDown(KeyCode.F7)) QualityController.CycleParticles();
            if (Input.GetKeyDown(KeyCode.F8))
            {
                if (QualityController.PresetName.StartsWith("Low"))
                    QualityController.ApplyStandard();
                else
                    QualityController.ApplyLow();
            }

            if (GameState.PlayerDead)
            {
                float since = Time.realtimeSinceStartup - GameState.DeathAt;
                bool deliberate = since >= DeathInputDelay &&
                    (Input.GetMouseButtonDown(0) || Input.GetKeyDown(KeyCode.Return) ||
                     Input.GetKeyDown(KeyCode.Space));
                if (deliberate)
                {
                    GameState.ResetRun();
                    SceneManager.LoadScene(SceneManager.GetActiveScene().buildIndex);
                }
            }
        }

        private void OnGUI()
        {
            EnsureStyles();
            float w = Screen.width, h = Screen.height;

            if (GameState.Loading)
            {
                GUI.color = new Color(0.04f, 0.05f, 0.10f, 1f);
                GUI.Box(new Rect(0, 0, w, h), GUIContent.none);
                GUI.color = Color.white;
                GUI.Label(new Rect(0, h * 0.40f, w, 60), "ARENA BRAWLER", _big);
                GUI.Label(new Rect(0, h * 0.40f + 64, w, 34),
                    "Unity slice v0.1.0 - " + GameState.LoadingStep, _mid);
                return;
            }

            // player HP bar bottom-left
            var hp = GameState.PlayerHealth;
            if (hp != null)
            {
                Bar(new Rect(18, h - 46, 280, 22), hp.Hp / hp.MaxHp,
                    new Color(0.25f, 0.9f, 0.45f),
                    "HP " + Mathf.CeilToInt(hp.Hp) + "/" + Mathf.CeilToInt(hp.MaxHp));
            }
            // boss HP bar top-center, numeric, visibly moves
            var boss = GameState.BossHealth;
            if (boss != null && boss.Alive)
            {
                Bar(new Rect(w * 0.5f - 260, 62, 520, 24), boss.Hp / boss.MaxHp,
                    new Color(0.85f, 0.3f, 0.75f),
                    GameState.BossName + "  " + Mathf.CeilToInt(boss.Hp) +
                    "/" + Mathf.CeilToInt(boss.MaxHp));
            }
            GUI.Label(new Rect(0, h - 24, w, 20),
                "WASD move - Mouse aim - Click combo - RMB cleave - E parry - Space dash - Q vacuum - Esc pause - F6 shadows - F7 particles - F8 preset",
                _small);

            DrawDamageNumbers();

            if (GameState.Paused)
            {
                GUI.color = new Color(0f, 0f, 0f, 0.65f);
                GUI.Box(new Rect(0, 0, w, h), GUIContent.none);
                GUI.color = Color.white;
                GUI.Label(new Rect(0, h * 0.34f, w, 56), "PAUSED", _big);
                GUI.Label(new Rect(0, h * 0.34f + 66, w, 30),
                    "Esc resume - F8 preset (" + QualityController.PresetName + ") - F6 shadows - F7 particles",
                    _mid);
                if (GUI.Button(new Rect(w * 0.5f - 110, h * 0.34f + 120, 220, 42), "Resume"))
                {
                    GameState.Paused = false;
                    Time.timeScale = 1f;
                }
                if (GUI.Button(new Rect(w * 0.5f - 110, h * 0.34f + 172, 220, 42), "Restart slice"))
                {
                    GameState.ResetRun();
                    SceneManager.LoadScene(SceneManager.GetActiveScene().buildIndex);
                }
            }

            if (GameState.PlayerDead)
            {
                float since = Time.realtimeSinceStartup - GameState.DeathAt;
                GUI.color = new Color(0.10f, 0f, 0f, 0.78f);
                GUI.Box(new Rect(0, 0, w, h), GUIContent.none);
                GUI.color = Color.white;
                GUI.Label(new Rect(0, h * 0.34f, w, 56), "YOU DIED", _big);
                GUI.Label(new Rect(0, h * 0.34f + 66, w, 30),
                    "Killed by " + (string.IsNullOrEmpty(GameState.KillerName)
                        ? "the arena" : GameState.KillerName) +
                    " - kills " + GameState.Kills, _mid);
                if (since >= DeathInputDelay)
                    GUI.Label(new Rect(0, h * 0.34f + 116, w, 30),
                        "Click or press Enter to retry", _mid);
            }
        }

        private void Bar(Rect rect, float frac, Color fill, string label)
        {
            GUI.color = new Color(0f, 0f, 0f, 0.65f);
            GUI.Box(rect, GUIContent.none);
            GUI.color = fill;
            GUI.Box(new Rect(rect.x + 2, rect.y + 2,
                (rect.width - 4) * Mathf.Clamp01(frac), rect.height - 4), GUIContent.none);
            GUI.color = Color.white;
            GUI.Label(rect, label, _small);
        }

        private void DrawDamageNumbers()
        {
            var cam = Camera.main;
            if (cam == null) return;
            float now = Time.time;
            for (int i = DamageNumbers.Entries.Count - 1; i >= 0; i--)
            {
                var e = DamageNumbers.Entries[i];
                float age = now - e.Born;
                if (age > 0.9f) { DamageNumbers.Entries.RemoveAt(i); continue; }
                Vector3 sp = cam.WorldToScreenPoint(e.World + Vector3.up * age * 1.2f);
                if (sp.z < 0f) continue;
                var style = new GUIStyle(_mid);
                style.normal.textColor = new Color(e.Color.r, e.Color.g, e.Color.b, 1f - age);
                GUI.Label(new Rect(sp.x - 40, Screen.height - sp.y - 16, 80, 30), e.Text, style);
            }
        }
    }
}
