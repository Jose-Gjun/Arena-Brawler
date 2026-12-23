using UnityEngine;
namespace ArenaBrawler.Core
{
    // Drives KayKit Animator by code movement (root motion OFF).
    public sealed class FighterAnim : MonoBehaviour
    {
        private Animator _anim; private Vector3 _prev; private float _lastHp = -1f;
        private string _cur = ""; private float _lockUntil;
        public void Init(Animator a) { _anim = a; _prev = transform.position; Play("Idle", 0f); }
        public void Play(string state, float lockSeconds = 0.35f)
        {
            if (_anim == null || _cur == "Death") return;
            _cur = state; _lockUntil = Time.time + lockSeconds;
            _anim.CrossFadeInFixedTime(state, 0.08f);
        }
        private void Update()
        {
            if (_anim == null) return;
            var h = GetComponent<Health>();
            if (h != null)
            {
                if (_lastHp < 0f) _lastHp = h.Hp;
                if (h.Hp <= 0f && _cur != "Death") { Play("Death", 99f); return; }
                if (h.Hp < _lastHp - 0.01f && Time.time >= _lockUntil) Play("Hit", 0.3f);
                _lastHp = h.Hp;
            }
            float speed = (transform.position - _prev).magnitude / Mathf.Max(Time.deltaTime, 0.001f);
            _prev = transform.position;
            if (Time.time < _lockUntil) return;
            string want = speed > 0.6f ? "Run" : "Idle";
            if (want != _cur) Play(want, 0f);
            _anim.speed = want == "Run" ? Mathf.Clamp(speed / 5f, 0.7f, 1.6f) : 1f;
        }
    }
}
