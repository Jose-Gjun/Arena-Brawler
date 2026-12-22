using ArenaBrawler.Audio;
using ArenaBrawler.Core;
using ArenaBrawler.Enemy;
using UnityEngine;

namespace ArenaBrawler.Boss
{
    // One boss pattern for the slice: bone-spike line with exact rectangle
    // telegraph (0.75s), then parryable shard spread. Calm, readable, no adds.
    public sealed class BossController : MonoBehaviour
    {
        public string DisplayName = "Vesper Thorn, the Pale Dancer";
        public float SpikeLength = 11f;
        public float SpikeHalfWidth = 0.9f;
        public float TelegraphSeconds = 0.75f;
        public float SpikeDamage = 24f;
        public int ShardCount = 5;

        private enum State { Idle, Telegraph, Erupt, Shards, Rest, Dead }
        private State _state = State.Idle;
        private float _stateT = 1.2f;
        private int _cycle;
        private Health _health;
        private GameObject _telegraph;
        private Vector3 _spikeDir;
        private Transform _body;

        private void Awake()
        {
            _health = GetComponent<Health>();
            _body = transform.Find("Body");
            _telegraph = Telegraph.Rect(SpikeLength, SpikeHalfWidth,
                new Color(1f, 0.25f, 0.12f, 0.55f));
            GameState.BossHealth = _health;
            GameState.BossName = DisplayName;
            _health.OnDied += h =>
            {
                _state = State.Dead;
                _telegraph.SetActive(false);
                BurstPool.Burst(transform.position + Vector3.up * 1.5f,
                    new Color(0.9f, 0.85f, 1f), 60, 6f);
                SynthAudio.Play("death");
                gameObject.SetActive(false);
            };
        }

        private void Update()
        {
            if (GameState.Paused || GameState.Loading || _state == State.Dead) return;
            var player = GameState.PlayerTransform;
            if (player == null || GameState.PlayerDead) return;
            float dt = Time.deltaTime;
            _stateT -= dt;

            Vector3 toPlayer = player.position - transform.position;
            toPlayer.y = 0f;
            if (toPlayer.sqrMagnitude > 0.01f && _state != State.Telegraph)
                transform.rotation = Quaternion.LookRotation(toPlayer.normalized);
            if (_body != null)
                _body.localPosition = new Vector3(0f,
                    Mathf.Sin(Time.time * 2.2f) * 0.06f, 0f);

            switch (_state)
            {
                case State.Idle:
                    // slow dancer drift toward mid-range
                    if (toPlayer.magnitude > 6f)
                        transform.position += toPlayer.normalized * 1.4f * dt;
                    if (_stateT <= 0f)
                    {
                        _cycle++;
                        if (_cycle % 2 == 1) StartTelegraph(player);
                        else { _state = State.Shards; _stateT = 0.5f; }
                    }
                    break;
                case State.Telegraph:
                    if (_stateT <= 0f)
                    {
                        _state = State.Erupt;
                        _stateT = 0.45f;
                        _telegraph.SetActive(false);
                        SynthAudio.Play("erupt");
                        // spikes visual: ivory cones along the exact rect
                        for (int i = 1; i <= 8; i++)
                        {
                            Vector3 p = transform.position + _spikeDir * (SpikeLength * i / 8f);
                            var cone = PrimitiveFactory.Part(PrimitiveType.Cylinder, null,
                                p + Vector3.up * 0.7f, new Vector3(0.35f, 1.4f, 0.35f),
                                new Color(0.93f, 0.90f, 0.82f), "BoneSpike");
                            Destroy(cone, 0.45f);
                        }
                        BurstPool.Burst(transform.position + _spikeDir * 4f + Vector3.up * 0.3f,
                            new Color(0.93f, 0.90f, 0.82f), 30, 5f);
                        // exact area damage, same numbers as telegraph
                        if (ArenaMath.InRect(player.position.x, player.position.z,
                                transform.position.x, transform.position.z,
                                _spikeDir.x, _spikeDir.z, SpikeLength, SpikeHalfWidth))
                        {
                            GameState.KillerName = DisplayName;
                            GameState.PlayerHealth.TakeDamage(SpikeDamage, transform.position, 7f);
                        }
                    }
                    break;
                case State.Erupt:
                    if (_stateT <= 0f) { _state = State.Rest; _stateT = 1.4f; }
                    break;
                case State.Shards:
                    if (_stateT <= 0f)
                    {
                        FireShards(toPlayer.normalized);
                        _state = State.Rest;
                        _stateT = 1.6f;
                    }
                    break;
                case State.Rest:
                    if (_stateT <= 0f) { _state = State.Idle; _stateT = 0.8f; }
                    break;
            }
        }

        private void StartTelegraph(Transform player)
        {
            Vector3 d = player.position - transform.position;
            d.y = 0f;
            _spikeDir = d.normalized;
            _telegraph.transform.position = transform.position + Vector3.up * 0.06f;
            _telegraph.transform.rotation = Quaternion.LookRotation(_spikeDir);
            _telegraph.SetActive(true);
            _state = State.Telegraph;
            _stateT = TelegraphSeconds;
            SynthAudio.Play("telegraph");
        }

        private void FireShards(Vector3 baseDir)
        {
            SynthAudio.Play("shard");
            for (int i = 0; i < ShardCount; i++)
            {
                float angle = (i - (ShardCount - 1) / 2f) * 11f;
                Vector3 dir = Quaternion.Euler(0f, angle, 0f) * baseDir;
                var go = PrimitiveFactory.Part(PrimitiveType.Sphere, null,
                    transform.position + Vector3.up * 1.4f + dir * 0.8f,
                    Vector3.one * 0.32f, new Color(1f, 0.45f, 0.4f), "BoneShard");
                var proj = go.AddComponent<Projectile>();
                proj.Dir = dir;
                proj.Friendly = false;
            }
        }
    }
}
